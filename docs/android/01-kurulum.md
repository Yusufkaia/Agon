# 01 · Geliştirme ortamı kurulumu

Bu bilgisayarda (macOS) şu an Android SDK yok. APK'yı derleyebilmek için bir kez kurulması gerekiyor.

## Neden gerekli?

Flutter, Android uygulamasını Google'ın Android SDK'sı ve Gradle ile derler. Xcode iOS için ne ise, Android SDK da Android için odur.

## Önerilen yol: Android Studio

1. https://developer.android.com/studio adresinden **Android Studio**'yu indir (Mac, Apple Silicon). İndirme ~1,3 GB.
2. Uygulamayı aç ve kurulum sihirbazında **Standard** seçeneğini seç. Sihirbaz Android SDK, Platform-Tools, Build-Tools ve bir emülatör imajını kurar; toplam ~4–6 GB.
3. **SDK Manager** (Settings → Languages & Frameworks → Android SDK) → **SDK Tools** sekmesinde şunu işaretle: **Android SDK Command-line Tools (latest)**.
4. Terminalde lisansları kabul et:

   ```bash
   flutter doctor --android-licenses
   ```

5. Kontrol et; "Android toolchain" satırı ✓ olmalı:

   ```bash
   flutter doctor
   ```

## Emülatör (test için)

Android Studio → **Device Manager** → **Create Virtual Device** → **Pixel 8** → sistem imajı **API 36 (arm64)** → Finish.

Komut satırından:

```bash
flutter emulators                     # listele
flutter emulators --launch <id>       # başlat
```

ML Kit iskelet çıkarma emülatörde de çalışır; iOS Simülatörü'ndeki Apple Vision kısıtı Android emülatöründe yoktur.

## İlk çalıştırma

```bash
flutter run -d emulator-5554 --dart-define-from-file=.dev/android_app_check.json
```

- Token dosyası `.dev/android_app_check.json`, `tool/android/app_check_token.sh` ile bir kez oluşturuldu.
- Token olmadan da uygulama açılır, ama sunucu istekleri (AI Analiz, Gizemli Sporcu) App Check'ten geçemez.

## Sorun çıkarsa

| Belirti | Çözüm |
|---|---|
| `Unable to locate Android SDK` | Android Studio sihirbazı bitmemiş; ya da `flutter config --android-sdk ~/Library/Android/sdk` |
| `Android license status unknown` | `flutter doctor --android-licenses` → hepsine `y` |
| Gradle ilk derlemede uzun sürüyor | Normal; ilk seferde bağımlılıkları indirir (5–10 dk) |
| `cmdline-tools component is missing` | Adım 3 |
