package kz.fangapp.backend.telegram;

import jakarta.annotation.PreDestroy;
import java.util.List;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.context.event.ApplicationReadyEvent;
import org.springframework.context.event.EventListener;
import org.springframework.stereotype.Component;

/**
 * Runs the bot side of Telegram OTP login: a single background thread long-polls
 * getUpdates and, on a shared contact, links the phone number to that chat id so
 * AuthService knows where to deliver future login codes for it.
 *
 * Long polling (rather than a webhook) needs no public HTTPS endpoint, which matches how
 * mazir-backend is otherwise run (localhost / LAN IP in dev, see Secrets.xcconfig notes).
 * A single in-process poller is fine for one backend instance; if this ever runs behind a
 * load balancer with multiple instances, getUpdates must move behind a webhook instead so
 * only one consumer drains Telegram's update queue.
 */
@Component
public class TelegramBotPoller {

    private static final Logger log = LoggerFactory.getLogger(TelegramBotPoller.class);
    private static final String SHARE_PHONE_BUTTON = "📱 Нөмірді бөлісу";

    private final TelegramClient telegramClient;
    private final TelegramLinkService linkService;
    private volatile boolean running = true;

    public TelegramBotPoller(TelegramClient telegramClient, TelegramLinkService linkService) {
        this.telegramClient = telegramClient;
        this.linkService = linkService;
    }

    @EventListener(ApplicationReadyEvent.class)
    public void start() {
        Thread thread = new Thread(this::pollLoop, "telegram-bot-poller");
        thread.setDaemon(true);
        thread.start();
    }

    @PreDestroy
    public void stop() {
        running = false;
    }

    private void pollLoop() {
        long offset = 0;
        while (running) {
            try {
                TelegramClient.UpdatesResponse response = telegramClient.getUpdates(offset, 30);
                if (response == null || response.result() == null) continue;

                for (TelegramClient.Update update : response.result()) {
                    offset = update.updateId() + 1;
                    try {
                        handle(update);
                    } catch (Exception e) {
                        log.warn("Failed to handle Telegram update {}", update.updateId(), e);
                    }
                }
            } catch (Exception e) {
                log.warn("Telegram getUpdates failed, retrying shortly", e);
                sleepQuietly(5000);
            }
        }
    }

    private void handle(TelegramClient.Update update) {
        TelegramClient.Message message = update.message();
        if (message == null || message.chat() == null) return;
        long chatId = message.chat().id();

        if (message.contact() != null && message.contact().phoneNumber() != null) {
            linkService.link(message.contact().phoneNumber(), chatId);
            telegramClient.sendMessage(chatId, "✅ Нөміріңіз сәтті байланыстырылды! Енді кіру кодтары осында келеді.");
            return;
        }

        if ("/start".equals(message.text())) {
            var keyboard = new TelegramClient.ReplyKeyboardMarkup(
                List.of(List.of(new TelegramClient.KeyboardButton(SHARE_PHONE_BUTTON, true))),
                true,
                true
            );
            telegramClient.sendMessage(
                chatId,
                "Mazir қызметіне қош келдіңіз! 🛵\nКіру кодтарын осы жерден тегін алу үшін төмендегі батырманы басып, нөміріңізбен бөлісіңіз.",
                keyboard
            );
        }
    }

    private void sleepQuietly(long millis) {
        try {
            Thread.sleep(millis);
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
        }
    }
}
