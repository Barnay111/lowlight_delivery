package kz.fangapp.backend.service;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;
import kz.fangapp.backend.domain.LoyaltyAccount;
import kz.fangapp.backend.domain.LoyaltyProgram;
import kz.fangapp.backend.domain.LoyaltyTransaction;
import kz.fangapp.backend.domain.Order;
import kz.fangapp.backend.domain.Restaurant;
import kz.fangapp.backend.dto.loyalty.LoyaltyBalanceResponse;
import kz.fangapp.backend.dto.loyalty.LoyaltyProgramResponse;
import kz.fangapp.backend.dto.loyalty.LoyaltyProgramUpsertRequest;
import kz.fangapp.backend.exception.ConflictException;
import kz.fangapp.backend.exception.ForbiddenException;
import kz.fangapp.backend.exception.NotFoundException;
import kz.fangapp.backend.repository.LoyaltyAccountRepository;
import kz.fangapp.backend.repository.LoyaltyProgramRepository;
import kz.fangapp.backend.repository.LoyaltyTransactionRepository;
import kz.fangapp.backend.repository.RestaurantRepository;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Per-venue bonus engine. Each venue configures and funds its own program; the platform
 * never adds money of its own. Bonuses earned at a venue can only be spent at that venue.
 *
 * Order lifecycle:
 *   create         → {@link #snapshotAccrualPercent} fixes the rate, {@link #redeem} debits the bonuses spent
 *   payment failed → {@link #onPaymentFailed} returns the spent bonuses
 *   delivered      → {@link #onOrderDelivered} credits bonuses on what the client actually paid for food
 *   cancelled      → {@link #onOrderCancelled} returns spent bonuses and takes back earned ones
 * Every step is idempotent (one ledger row per order and type), so repeated status
 * updates or webhooks never double-credit.
 *
 * Bonuses are whole tenge, always rounded down.
 */
@Service
public class LoyaltyService {

    private static final BigDecimal HUNDRED = BigDecimal.valueOf(100);

    private final LoyaltyProgramRepository programRepository;
    private final LoyaltyAccountRepository accountRepository;
    private final LoyaltyTransactionRepository transactionRepository;
    private final RestaurantRepository restaurantRepository;

    public LoyaltyService(
        LoyaltyProgramRepository programRepository,
        LoyaltyAccountRepository accountRepository,
        LoyaltyTransactionRepository transactionRepository,
        RestaurantRepository restaurantRepository
    ) {
        this.programRepository = programRepository;
        this.accountRepository = accountRepository;
        this.transactionRepository = transactionRepository;
        this.restaurantRepository = restaurantRepository;
    }

    // ---- Order lifecycle -------------------------------------------------------------

    /** The accrual rate this order will earn at, or null if the venue has no active program. */
    @Transactional(readOnly = true)
    public BigDecimal snapshotAccrualPercent(UUID restaurantId) {
        return programRepository.findById(restaurantId)
            .filter(LoyaltyProgram::isEnabled)
            .map(LoyaltyProgram::getAccrualPercent)
            .orElse(null);
    }

    /**
     * Spends up to {@code requested} bonuses on a just-saved order and lowers its total.
     * Works while the program is switched off too: earned balances stay spendable under the
     * last rules. Returns the amount actually debited (0 when nothing was requested).
     */
    @Transactional
    public BigDecimal redeem(Order order, Restaurant restaurant, BigDecimal requested) {
        BigDecimal amount = wholeTenge(requested);
        if (amount.signum() <= 0) {
            return BigDecimal.ZERO;
        }
        if (restaurant.isIikoEnabled()) {
            // The iiko payload would show the full item prices against a smaller payment.
            // Needs a "bonus" payment type mapped per venue before it can be allowed.
            throw new ConflictException("Bonuses cannot be used at this venue yet");
        }
        LoyaltyProgram program = programRepository.findById(order.getCafeId())
            .orElseThrow(() -> new ConflictException("This venue has no bonus program"));

        LoyaltyAccount account = accountRepository.lockByClientIdAndRestaurantId(order.getUserId(), order.getCafeId())
            .orElseThrow(() -> new ConflictException("Not enough bonuses"));
        expireIfStale(account, program, Instant.now());

        BigDecimal limit = wholeTenge(order.getItemsTotal().multiply(program.getMaxRedeemPercent()).divide(HUNDRED));
        if (amount.compareTo(limit) > 0) {
            throw new ConflictException("At most " + limit + " bonuses can be used on this order");
        }
        if (amount.compareTo(account.getBalance()) > 0) {
            throw new ConflictException("Not enough bonuses");
        }

        account.setBalance(account.getBalance().subtract(amount));
        account.setLastActivityAt(Instant.now());
        accountRepository.save(account);
        record(account, order.getId(), LoyaltyTransaction.REDEMPTION, amount.negate());

        order.setBonusSpent(amount);
        order.setTotalAmount(order.getItemsTotal().add(order.getDeliveryFee()).add(order.getSmallOrderFee()).subtract(amount));
        return amount;
    }

    /** Credits bonuses on the food the client actually paid for (items minus bonuses spent, no delivery fee). */
    @Transactional
    public void onOrderDelivered(Order order) {
        BigDecimal percent = order.getBonusAccrualPercent();
        if (percent == null || percent.signum() <= 0) {
            return;
        }
        if (transactionRepository.findByOrderIdAndType(order.getId(), LoyaltyTransaction.ACCRUAL).isPresent()) {
            return;
        }
        BigDecimal base = order.getItemsTotal().subtract(order.getBonusSpent());
        BigDecimal amount = wholeTenge(base.multiply(percent).divide(HUNDRED));
        if (amount.signum() <= 0) {
            return;
        }

        LoyaltyAccount account = lockOrCreate(order.getUserId(), order.getCafeId());
        programRepository.findById(order.getCafeId()).ifPresent(p -> expireIfStale(account, p, Instant.now()));

        account.setBalance(account.getBalance().add(amount));
        account.setLifetimeEarned(account.getLifetimeEarned().add(amount));
        account.setLastActivityAt(Instant.now());
        accountRepository.save(account);
        record(account, order.getId(), LoyaltyTransaction.ACCRUAL, amount);

        order.setBonusEarned(amount);
    }

    /** Returns spent bonuses and takes back earned ones (never below a zero balance). */
    @Transactional
    public void onOrderCancelled(Order order) {
        refundRedemption(order);

        transactionRepository.findByOrderIdAndType(order.getId(), LoyaltyTransaction.ACCRUAL).ifPresent(accrual -> {
            if (transactionRepository.findByOrderIdAndType(order.getId(), LoyaltyTransaction.ACCRUAL_REVERSAL).isPresent()) {
                return;
            }
            LoyaltyAccount account = lockOrCreate(order.getUserId(), order.getCafeId());
            // If part of it was already spent, take back what is left; the rest is the venue's loss.
            BigDecimal amount = accrual.getAmount().min(account.getBalance());
            account.setBalance(account.getBalance().subtract(amount));
            account.setLifetimeEarned(account.getLifetimeEarned().subtract(accrual.getAmount()).max(BigDecimal.ZERO));
            accountRepository.save(account);
            record(account, order.getId(), LoyaltyTransaction.ACCRUAL_REVERSAL, amount.negate());
            order.setBonusEarned(BigDecimal.ZERO);
        });
    }

    @Transactional
    public void onPaymentFailed(Order order) {
        refundRedemption(order);
    }

    private void refundRedemption(Order order) {
        transactionRepository.findByOrderIdAndType(order.getId(), LoyaltyTransaction.REDEMPTION).ifPresent(redemption -> {
            if (transactionRepository.findByOrderIdAndType(order.getId(), LoyaltyTransaction.REDEMPTION_REFUND).isPresent()) {
                return;
            }
            LoyaltyAccount account = lockOrCreate(order.getUserId(), order.getCafeId());
            BigDecimal amount = redemption.getAmount().negate();
            account.setBalance(account.getBalance().add(amount));
            accountRepository.save(account);
            record(account, order.getId(), LoyaltyTransaction.REDEMPTION_REFUND, amount);
        });
    }

    // ---- Client side -----------------------------------------------------------------

    /** The client's balances across venues ("Мои бонусы"). Expired balances show as 0 and are hidden. */
    @Transactional(readOnly = true)
    public List<LoyaltyBalanceResponse> balancesFor(UUID clientId) {
        List<LoyaltyAccount> accounts = accountRepository.findByClientId(clientId);
        if (accounts.isEmpty()) {
            return List.of();
        }
        List<UUID> restaurantIds = accounts.stream().map(LoyaltyAccount::getRestaurantId).toList();
        Map<UUID, LoyaltyProgram> programs = programRepository.findAllById(restaurantIds).stream()
            .collect(Collectors.toMap(LoyaltyProgram::getRestaurantId, Function.identity()));
        Map<UUID, Restaurant> restaurants = restaurantRepository.findByIdIn(restaurantIds).stream()
            .collect(Collectors.toMap(Restaurant::getId, Function.identity()));

        Instant now = Instant.now();
        return accounts.stream()
            .map(a -> toBalance(a, programs.get(a.getRestaurantId()), restaurants.get(a.getRestaurantId()), now))
            .filter(b -> b.balance().signum() > 0)
            .toList();
    }

    // ---- Venue side ------------------------------------------------------------------

    @Transactional(readOnly = true)
    public LoyaltyProgramResponse programForOwner(UUID ownerId) {
        Restaurant restaurant = ownedRestaurant(ownerId);
        return programRepository.findById(restaurant.getId())
            .map(LoyaltyService::toProgramResponse)
            .orElseThrow(() -> new NotFoundException("No bonus program yet"));
    }

    /** Create or change the venue's rules. Limits are validated on the request and again by the DB. */
    @Transactional
    public LoyaltyProgramResponse upsertForOwner(UUID ownerId, LoyaltyProgramUpsertRequest request) {
        Restaurant restaurant = ownedRestaurant(ownerId);
        LoyaltyProgram program = programRepository.findById(restaurant.getId())
            .orElseGet(() -> LoyaltyProgram.builder().restaurantId(restaurant.getId()).build());

        boolean rulesChanged = program.getAccrualPercent() == null
            || program.getAccrualPercent().compareTo(request.accrualPercent()) != 0
            || program.getMaxRedeemPercent().compareTo(request.maxRedeemPercent()) != 0
            || program.getInactivityExpiryDays() != request.inactivityExpiryDays()
            || program.isEnabled() != request.enabled();

        program.setEnabled(request.enabled());
        program.setAccrualPercent(request.accrualPercent());
        program.setMaxRedeemPercent(request.maxRedeemPercent());
        program.setInactivityExpiryDays(request.inactivityExpiryDays());
        if (rulesChanged) {
            program.setRulesUpdatedAt(Instant.now());
        }
        return toProgramResponse(programRepository.save(program));
    }

    // ---- Internals -------------------------------------------------------------------

    private LoyaltyAccount lockOrCreate(UUID clientId, UUID restaurantId) {
        accountRepository.insertIfMissing(clientId, restaurantId);
        return accountRepository.lockByClientIdAndRestaurantId(clientId, restaurantId)
            .orElseThrow(() -> new IllegalStateException("Loyalty account vanished after insert"));
    }

    /** Burns the balance if the client has not ordered at the venue for the program's inactivity period. */
    void expireIfStale(LoyaltyAccount account, LoyaltyProgram program, Instant now) {
        if (account.getBalance().signum() <= 0 || !isExpired(account, program, now)) {
            return;
        }
        BigDecimal amount = account.getBalance();
        account.setBalance(BigDecimal.ZERO);
        accountRepository.save(account);
        record(account, null, LoyaltyTransaction.EXPIRY, amount.negate());
    }

    private static boolean isExpired(LoyaltyAccount account, LoyaltyProgram program, Instant now) {
        return program != null && expiresAt(account, program).isBefore(now);
    }

    private static Instant expiresAt(LoyaltyAccount account, LoyaltyProgram program) {
        return account.getLastActivityAt().plus(Duration.ofDays(program.getInactivityExpiryDays()));
    }

    private void record(LoyaltyAccount account, UUID orderId, String type, BigDecimal amount) {
        transactionRepository.save(LoyaltyTransaction.builder()
            .accountId(account.getId())
            .orderId(orderId)
            .type(type)
            .amount(amount)
            .build());
    }

    private Restaurant ownedRestaurant(UUID ownerId) {
        return restaurantRepository.findFirstByOwnerId(ownerId)
            .orElseThrow(() -> new ForbiddenException("You don't manage any restaurant"));
    }

    static BigDecimal wholeTenge(BigDecimal value) {
        return value == null ? BigDecimal.ZERO : value.setScale(0, RoundingMode.FLOOR);
    }

    private static LoyaltyBalanceResponse toBalance(LoyaltyAccount a, LoyaltyProgram p, Restaurant r, Instant now) {
        boolean expired = isExpired(a, p, now);
        return new LoyaltyBalanceResponse(
            a.getRestaurantId().toString(),
            r == null ? null : r.getAppKey(),
            r == null ? null : (r.getNameRu() != null ? r.getNameRu() : r.getNameKk()),
            expired ? BigDecimal.ZERO : a.getBalance(),
            p == null ? null : expiresAt(a, p),
            p != null && p.isEnabled(),
            p == null ? null : p.getAccrualPercent(),
            p == null ? null : p.getMaxRedeemPercent()
        );
    }

    private static LoyaltyProgramResponse toProgramResponse(LoyaltyProgram p) {
        return new LoyaltyProgramResponse(
            p.isEnabled(), p.getAccrualPercent(), p.getMaxRedeemPercent(), p.getInactivityExpiryDays(), p.getRulesUpdatedAt());
    }
}
