# 02 · Teknik tasarım: iOS'tan Android'e

## Özet

Uygulamanın **%95'i Dart/Flutter** olduğu için Android'de değişmeden çalışır. iOS'a özgü yalnızca dört parça vardı; her biri için bir Android karşılığı yazıldı ya da hazır bir yedek kullanıldı. Dart tarafındaki kanal adları ve veri formatları **aynı kaldı**, böylece ekranlar, açı hesapları ve testler iki platformda ortak.

| Parça | iOS | Android | Dosya |
|---|---|---|---|
| İskelet çıkarma | Apple Vision (Swift) | **Google ML Kit Pose Detection** (Kotlin) | `android/.../pose/PoseExtractor.kt` |
| Pil tasarrufu algılama | `isLowPowerModeEnabled` | `PowerManager.isPowerSaveMode` | `android/.../MainActivity.kt` |
| Cam efektli alt menü | `UIGlassEffect` platform görünümü | Flutter bulanıklık yedeği (zaten vardı) | `lib/core/widgets/liquid_glass.dart` |
| App Check | App Attest | Debug token (APK) / Play Integrity (Play Store) | `lib/core/firebase_bootstrap.dart` |

## Karar 1 · İskelet: Google ML Kit

**Seçenekler:** ML Kit Pose Detection, MediaPipe Pose Landmarker, TensorFlow Lite MoveNet.

**Seçim: ML Kit (accurate model).**

- Google'ın resmi, cihazda çalışan ve internet gerektirmeyen kütüphanesi. Model APK'nın içinde gelir.
- Tek satırlık Gradle bağımlılığı; ayrı model dosyası yönetimi yok.
- Bir fotoğraf karesi verip eklem koordinatlarını almak, Apple Vision'daki akışla birebir aynı.

**Eklem eşlemesi.** Uygulama 19 eklemlik Apple Vision sırasını kullanır (`class J`, `pose_track.dart`). ML Kit 33 nokta verir:

| Agon eklemi | ML Kit karşılığı |
|---|---|
| burun, gözler, kulaklar, omuzlar, dirsekler, bilekler, kalçalar, dizler, ayak bilekleri | aynı adlı nokta (sağ/sol: sporcunun kendi sağı/solu, Vision ile aynı) |
| boyun (`neck`) | iki omzun orta noktası |
| kök (`root`) | iki kalçanın orta noktası |
| güven puanı | `inFrameLikelihood` (orta noktalarda ikisinin küçüğü) |

ML Kit'in parmak ve yüz noktaları kullanılmaz.

**Bilinen farklar** (hocaya da söylenebilir):

1. **Kalabalık kontrolü:** ML Kit karedeki en belirgin tek kişiyi izler. iOS'taki "karede birden fazla kişi var" uyarısı Android'de tetiklenmez.
2. **Ölçüm farkı:** Aynı videoda açılar iki model arasında birkaç derece farklı çıkabilir. Kurallar (hangi karede, hangi açı) aynıdır.
3. **Hız:** ML Kit'in accurate modeli kare başına ~50–150 ms sürer; 5 saniyelik bir video ~5–10 saniyede işlenir.

**Video karelerini okuma.** `MediaMetadataRetriever.getFrameAtTime(OPTION_CLOSEST)` ile saniyede 15 kare alınır ve uzun kenar 720 piksele küçültülür (iOS'taki `maximumSize` ile aynı). Bazı cihazlar dikey videoyu yan döndürülmüş verdiği için video döndürme bilgisine bakılıp kare düzeltilir.

## Karar 2 · App Check: APK için debug token

App Check, sunucu fonksiyonlarına yalnız gerçek uygulamamızın erişmesini sağlar. Android'deki standart sağlayıcı **Play Integrity**'dir, ama **yalnız Google Play'den kurulan uygulamaları** kabul eder. Hocaya elden verilen APK bu kontrolden geçemez.

**Seçim:** APK derlemesine Firebase'e kayıtlı bir **debug token** gömülür (`tool/android/app_check_token.sh`).

- **Risk:** APK'yı açan biri token'ı okuyabilir.
- **Önlemler:**
  - APK yalnız gizli GitHub deposunda paylaşılır.
  - Sunucudaki aylık kota kötüye kullanımı sınırlar.
  - Token, değerlendirme bittikten sonra Firebase konsolundan iptal edilir ([03](03-yayin.md)).
- Token koda ya da git'e girmez; `.dev/android_app_check.json`'da durur ve derleme sırasında `--dart-define` ile verilir.
- Play Store sürümünde token verilmez; uygulama otomatik olarak Play Integrity'ye geçer.

## Karar 3 · İmzalama

Android, kurulan her APK'nın imzalı olmasını ister. Aynı uygulamanın güncellemesi yalnız aynı anahtarla imzalanmış APK ile yapılabilir.

- Anahtar `tool/android/create_keystore.sh` ile bir kez üretildi (RSA 4096, 10.000 gün).
- Dosyalar git dışında: `.dev/android/agon-release.jks` ve `android/key.properties`.
- **Bu iki dosyanın yedeği alınmalı.** Kaybolursa hocanın telefonundaki uygulama güncellenemez; kaldırıp yeniden kurmak gerekir.

## Karar 4 · Tek APK, yalnız telefon işlemcileri

Hocanın tek bir dosya indirip kurabilmesi için tek APK üretilir. İçinde iki işlemci türü vardır:

- **arm64-v8a:** son yıllardaki bütün telefonlar.
- **armeabi-v7a:** eski ya da bütçe modeller.

Yalnız PC emülatörlerinde kullanılan **x86_64** çıkarıldı. Mac'teki Android emülatörü de arm64 olduğu için bir şey kaybedilmiyor.

| İçerik | Boyut |
|---|---|
| Fotoğraflar ve içerik | ~62 MB |
| arm64 kütüphaneleri (Flutter, uygulama, ML Kit) | ~29 MB |
| armv7 kütüphaneleri | ~24 MB |
| ML Kit poz modelleri | ~9 MB |
| **Toplam** | **~130 MB** (x86_64 ile 159 MB'tı) |

İleride boyutu küçültmenin yolu, fotoğrafları uygulama içinden indirmek (iOS'taki On-Demand Resources kararının Android karşılığı).

## Değişmeyenler

- **Firebase projesi aynı** (`agon-app-bcc57`): Android uygulaması aynı projeye ikinci uygulama olarak eklendi (`1:1040948981640:android:…`).
- **Sunucu (Python) değişmedi.**
- **Uygulama kimliği** iOS'la aynı: `com.yusufkaya.agon`.
