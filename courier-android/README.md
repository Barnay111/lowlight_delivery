# Lowlight Courier (Android)

Courier app: shift on/off, new delivery offers with a chime, take → picked up → delivered, earnings (fee − 10% Lowlight commission).
Talks to the backend at `/api/v1/courier/*` (accounts with role `courier`).

Build (AGP 8.5 needs JDK 17; JDK 26 fails in `jlink`):

    JAVA_HOME=/opt/homebrew/opt/openjdk@17 ./gradlew :app:assembleDebug

Backend URL: `api.baseUrl=...` in `local.properties` (default `http://10.0.2.2:8081`, the emulator's view of the Mac).

Debug auto-login for testing:

    adb shell am start -n kz.fangapp.courier/.MainActivity -e courierEmail <email> -e courierPassword <password> --ei courierTab 0
