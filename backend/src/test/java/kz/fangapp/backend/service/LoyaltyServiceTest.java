package kz.fangapp.backend.service;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

import java.math.BigDecimal;
import java.time.Duration;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import kz.fangapp.backend.domain.LoyaltyAccount;
import kz.fangapp.backend.domain.LoyaltyProgram;
import kz.fangapp.backend.domain.LoyaltyTransaction;
import kz.fangapp.backend.domain.Order;
import kz.fangapp.backend.domain.Restaurant;
import kz.fangapp.backend.exception.ConflictException;
import kz.fangapp.backend.repository.LoyaltyAccountRepository;
import kz.fangapp.backend.repository.LoyaltyProgramRepository;
import kz.fangapp.backend.repository.LoyaltyTransactionRepository;
import kz.fangapp.backend.repository.RestaurantRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

class LoyaltyServiceTest {

    private final UUID clientId = UUID.randomUUID();
    private final UUID cafeId = UUID.randomUUID();

    private LoyaltyProgramRepository programs;
    private LoyaltyAccountRepository accounts;
    private LoyaltyTransactionRepository transactions;
    private LoyaltyService service;

    private LoyaltyAccount account;
    private final List<LoyaltyTransaction> ledger = new ArrayList<>();

    @BeforeEach
    void setUp() {
        programs = mock(LoyaltyProgramRepository.class);
        accounts = mock(LoyaltyAccountRepository.class);
        transactions = mock(LoyaltyTransactionRepository.class);
        service = new LoyaltyService(programs, accounts, transactions, mock(RestaurantRepository.class));

        account = LoyaltyAccount.builder()
            .id(UUID.randomUUID()).clientId(clientId).restaurantId(cafeId)
            .balance(new BigDecimal("1000")).lifetimeEarned(new BigDecimal("1000"))
            .lastActivityAt(Instant.now())
            .build();

        when(programs.findById(cafeId)).thenReturn(Optional.of(program(true, "5", "30", 90)));
        when(accounts.lockByClientIdAndRestaurantId(clientId, cafeId)).thenAnswer(i -> Optional.of(account));
        when(accounts.save(any())).thenAnswer(i -> i.getArgument(0));
        when(transactions.save(any())).thenAnswer(i -> {
            ledger.add(i.getArgument(0));
            return i.getArgument(0);
        });
        when(transactions.findByOrderIdAndType(any(), any())).thenAnswer(i -> ledger.stream()
            .filter(t -> i.getArgument(0).equals(t.getOrderId()) && i.getArgument(1).equals(t.getType()))
            .findFirst());
    }

    @Test
    void redeem_lowersTotalAndBalance() {
        Order order = order("2000", "500");

        BigDecimal spent = service.redeem(order, restaurant(false), new BigDecimal("400.7"));

        assertEquals(new BigDecimal("400"), spent);
        assertEquals(new BigDecimal("2100"), order.getTotalAmount().stripTrailingZeros().setScale(0));
        assertEquals(0, account.getBalance().compareTo(new BigDecimal("600")));
        assertEquals(LoyaltyTransaction.REDEMPTION, ledger.get(0).getType());
    }

    @Test
    void redeem_rejectsAboveVenueLimit() {
        Order order = order("1000", "0"); // 30% → at most 300

        assertThrows(ConflictException.class, () -> service.redeem(order, restaurant(false), new BigDecimal("301")));
        assertEquals(0, account.getBalance().compareTo(new BigDecimal("1000")));
    }

    @Test
    void redeem_rejectsAboveBalance() {
        account.setBalance(new BigDecimal("100"));
        assertThrows(ConflictException.class, () -> service.redeem(order("2000", "0"), restaurant(false), new BigDecimal("200")));
    }

    @Test
    void redeem_stillWorksWhenVenuePausedProgram() {
        when(programs.findById(cafeId)).thenReturn(Optional.of(program(false, "5", "30", 90)));
        assertEquals(new BigDecimal("100"), service.redeem(order("2000", "0"), restaurant(false), new BigDecimal("100")));
    }

    @Test
    void redeem_burnsStaleBalanceFirst() {
        account.setLastActivityAt(Instant.now().minus(Duration.ofDays(91)));

        assertThrows(ConflictException.class, () -> service.redeem(order("2000", "0"), restaurant(false), new BigDecimal("100")));
        assertEquals(0, account.getBalance().signum());
        assertEquals(LoyaltyTransaction.EXPIRY, ledger.get(0).getType());
    }

    @Test
    void redeem_blockedForIikoVenues() {
        assertThrows(ConflictException.class, () -> service.redeem(order("2000", "0"), restaurant(true), new BigDecimal("100")));
    }

    @Test
    void delivered_accruesOnPaidFoodOnly_once() {
        Order order = order("2000", "500");
        order.setBonusSpent(new BigDecimal("400"));
        order.setBonusAccrualPercent(new BigDecimal("5"));

        service.onOrderDelivered(order);
        service.onOrderDelivered(order); // repeated status update

        // 5% of (2000 − 400) = 80, delivery fee excluded
        assertEquals(new BigDecimal("80"), order.getBonusEarned());
        assertEquals(0, account.getBalance().compareTo(new BigDecimal("1080")));
        assertEquals(1, ledger.size());
    }

    @Test
    void delivered_withoutProgramAtCreation_accruesNothing() {
        Order order = order("2000", "0");
        service.onOrderDelivered(order);
        assertTrue(ledger.isEmpty());
    }

    @Test
    void cancel_refundsSpentAndTakesBackEarned() {
        Order order = order("2000", "0");
        order.setBonusAccrualPercent(new BigDecimal("5"));
        service.redeem(order, restaurant(false), new BigDecimal("300"));  // 1000 → 700
        service.onOrderDelivered(order);                                   // +85 → 785

        service.onOrderCancelled(order);
        service.onOrderCancelled(order); // idempotent

        assertEquals(0, account.getBalance().compareTo(new BigDecimal("1000")));
        assertEquals(4, ledger.size());
    }

    @Test
    void paymentFailed_refundsSpent() {
        Order order = order("2000", "0");
        service.redeem(order, restaurant(false), new BigDecimal("300"));
        service.onPaymentFailed(order);
        assertEquals(0, account.getBalance().compareTo(new BigDecimal("1000")));
    }

    private Order order(String items, String delivery) {
        BigDecimal itemsTotal = new BigDecimal(items);
        BigDecimal deliveryFee = new BigDecimal(delivery);
        return Order.builder()
            .id(UUID.randomUUID()).userId(clientId).cafeId(cafeId)
            .itemsTotal(itemsTotal).deliveryFee(deliveryFee).totalAmount(itemsTotal.add(deliveryFee))
            .build();
    }

    private Restaurant restaurant(boolean iiko) {
        return Restaurant.builder().id(cafeId).iikoEnabled(iiko).build();
    }

    private LoyaltyProgram program(boolean enabled, String accrual, String maxRedeem, int expiryDays) {
        return LoyaltyProgram.builder()
            .restaurantId(cafeId).enabled(enabled)
            .accrualPercent(new BigDecimal(accrual)).maxRedeemPercent(new BigDecimal(maxRedeem))
            .inactivityExpiryDays(expiryDays).rulesUpdatedAt(Instant.now())
            .build();
    }
}
