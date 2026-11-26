package kz.fangapp.backend.telegram;

import kz.fangapp.backend.domain.Client;
import kz.fangapp.backend.repository.ClientRepository;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Links a phone number (shared as a Telegram contact) to a chat id so
 * AuthService can later find where to deliver an OTP for that phone. */
@Service
public class TelegramLinkService {

    private final ClientRepository clientRepository;

    public TelegramLinkService(ClientRepository clientRepository) {
        this.clientRepository = clientRepository;
    }

    @Transactional
    public void link(String rawPhone, long chatId) {
        String phone = normalize(rawPhone);

        Client client = clientRepository.findByPhone(phone).orElse(null);
        if (client != null) {
            client.setTelegramChatId(chatId);
        } else {
            client = Client.builder()
                .phone(phone)
                .telegramChatId(chatId)
                .anonymous(false)
                .role("client")
                .build();
        }
        clientRepository.save(client);
    }

    /** Telegram contacts arrive without a leading "+" (e.g. "77071234567"); normalize to
     * E.164 so this matches whatever format the app sends to /api/v1/auth/otp/send. */
    private String normalize(String phone) {
        return phone.startsWith("+") ? phone : "+" + phone;
    }
}
