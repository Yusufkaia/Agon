# Agon Android (APK)

Agon iOS için yazıldı. Bu klasör, uygulamanın **Android'de APK olarak** çalışması için yapılan işi, verilen kararları ve adımları toplar.

**Amaç:** Ders hocasının Android telefonuna (Samsung) Play Store'a gerek kalmadan kurulabilen, imzalı bir APK teslim etmek ve bunu GitHub Releases'ta yayınlamak.

## Belgeler

| # | Belge | Kimin için | İçerik |
|---|---|---|---|
| 01 | [Kurulum](01-kurulum.md) | Geliştirici | Android Studio / SDK kurulumu, emülatör, ilk çalıştırma |
| 02 | [Teknik tasarım](02-teknik-tasarim.md) | Geliştirici, hoca | iOS'a özgü parçaların Android karşılıkları ve verilen kararlar |
| 03 | [Yayın](03-yayin.md) | Geliştirici | APK üretme, GitHub release, hocaya teslim, token iptali |
| 04 | [Test kontrol listesi](04-test-kontrol-listesi.md) | Test eden | Emülatör ve telefonda tek tek kontrol edilecekler |
| 05 | [Kurulum rehberi (kullanıcı)](05-samsung-kurulum.md) | Hoca | Samsung telefona APK kurmak, 5 adım |
| — | [İlerleme raporu](RAPOR.md) | Herkes | Tarihli olarak ne yapıldı, ne kaldı |

## Durum özeti

| Faz | İş | Durum |
|---|---|---|
| A1 | Android platform klasörü, uygulama adı, simge, açılış ekranı | ✅ |
| A2 | Firebase'e Android uygulaması, App Check (debug token) | ✅ |
| A3 | İskelet: Google ML Kit (Kotlin), `agon/pose` kanalı | ✅ debug ve release'te uçtan uca doğrulandı |
| A4 | Pil tasarrufu kanalı (`agon/device`), cam menü yedeği | ✅ |
| A5 | İmzalama anahtarı ve derleme betikleri (`tool/android/`) | ✅ |
| A6 | Android SDK kurulumu | ✅ |
| A7 | İlk derleme, emülatör testi, düzeltmeler | ✅ (release çökmesi giderildi) |
| A8 | APK, GitHub release, hocaya teslim | ✅ [v1.0.0-android](https://github.com/Yusufkaia/Agon/releases/tag/v1.0.0-android) yayında · ⏳ hoca daveti (kullanıcı adı bekleniyor) |

Ayrıntı ve tarihler: [RAPOR.md](RAPOR.md)

## Dosyaların yeri

```
android/                                  Android projesi (Gradle)
  app/build.gradle.kts                    ML Kit bağımlılığı, imzalama ayarı
  app/src/main/kotlin/com/yusufkaya/agon/
    MainActivity.kt                       platform kanalları (agon/pose, agon/device)
    pose/PoseExtractor.kt                 ML Kit ile iskelet → iOS ile aynı format
  key.properties                          imzalama ayarı (git dışı)
tool/android/
  app_check_token.sh                      APK için App Check token'ı (bir kez)
  create_keystore.sh                      imzalama anahtarı (bir kez)
  build_apk.sh                            imzalı APK → dist/android/
.dev/                                     gizli dosyalar (git dışı): token, anahtar
dist/android/                             üretilen APK'lar (git dışı → GitHub Releases)
docs/android/                             bu belgeler
```
