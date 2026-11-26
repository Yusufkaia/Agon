# Android ilerleme raporu

Her çalışma oturumundan sonra en üste yeni bir kayıt eklenir: ne yapıldı, nasıl doğrulandı, ne kaldı.

---

## 2026-11-26 · Oturum 3: Release doğrulaması

**Yapılanlar**

| # | İş | Sonuç |
|---|---|---|
| 1 | Android Studio kapatıldı; Mac'in yükü 60–80'den 3'e indi | ✅ |
| 2 | **Release APK ile uçtan uca test (emülatör):** AI Analiz → Tenis → Forehand → galeriden video → ML Kit iskelet → App Check → Gemini raporu (80 puan, güven %75) → **iskelet videoda doğru yerde** | ✅ |
| 3 | İskelet süresi ölçüldü (`adb logcat -s AgonPose`): 6 sn'lik video (91 kare) **101 sn**'de işlendi, 73 karede kişi bulundu. Debug sonucuyla birebir aynı | ✅ |

**Değerlendirme**

- Oturum 2'deki "takılma" bir hata değildi; bellek baskısı yüzünden aşırı yavaşlamaydı. Release kodu doğru çalışıyor.
- 101 sn, emülatörün yazılımla öykünen işlemcisinde ölçüldü. Kişinin olduğu karelerde süre ~1,5 sn/kare. Gerçek telefonda ML Kit donanım hızlandırma kullandığı için çok daha kısa sürmesi beklenir; ilk gerçek cihaz testinde ölçülecek.
- Android'in yeni fotoğraf seçicisinde video seçildikten sonra **Done**'a basmak gerekiyor; hoca rehberine eklendi.

**Yayın**
- Commit `798729e` GitHub'a gönderildi. Commit'te token ya da şifre olmadığı kontrol edildi.
- Release: [v1.0.0-android](https://github.com/Yusufkaia/Agon/releases/tag/v1.0.0-android) yayında.
  - `Agon-v1.0.0-build1.apk` (145 MB) ve `.sha256`.
  - SHA-256 doğrulandı, imza `CN=Agon`.

**Sıradaki adımlar**
1. Hocanın GitHub kullanıcı adı gelince depoya davet ve [05-samsung-kurulum.md](05-samsung-kurulum.md) rehberinin gönderilmesi.
2. Mümkünse gerçek bir Android telefonda [04](04-test-kontrol-listesi.md) ve iskelet süresi.
3. Değerlendirmeden sonra App Check token'ının iptali ([03](03-yayin.md) § 6).

---

## 2026-11-25 · Oturum 2: İlk derleme ve emülatör testi

**Yapılanlar**

| # | İş | Sonuç |
|---|---|---|
| 1 | Android Studio kuruldu (SDK 36, emülatör Android 17 / API 37, arm64) | ✅ |
| 2 | İlk debug derlemesi: Kotlin ML Kit kodu ve Gradle ayarları ilk denemede derlendi | ✅ |
| 3 | **Uçtan uca test (debug, emülatör):** Arena açılıyor. AI Analiz → Tenis → Forehand → galeriden video seçildi → ML Kit iskeleti çıkardı (91 karenin 73'ünde kişi) → App Check geçti → sunucu Gemini raporu döndü (81 puan, güven %75) → **iskelet videoda sporcunun üstüne oturuyor** | ✅ |
| 4 | Uyarlanabilir simge ve Android 12+ koyu açılış ekranı (beyaz daire sorunu giderildi) | ✅ |
| 5 | Release APK boyutu 159 → **138 MB**: yalnız PC emülatörlerinde kullanılan x86_64 çıkarıldı ([02](02-teknik-tasarim.md) Karar 4) | ✅ |
| 6 | **Hata: release APK açılışta çöküyordu.** R8 kod küçültmesi WorkManager'ın Room veritabanı sınıfını kaldırıyordu (`Failed to create an instance of androidx.work.impl.WorkDatabase`). `android/app/proguard-rules.pro` ile düzeltildi | ✅ release açılıyor (soğuk açılış 1,8 sn) |
| 7 | İmza doğrulandı: APK release anahtarıyla imzalı (`apksigner verify`: `CN=Agon`) | ✅ |
| 8 | ML Kit koduna ilerleme logu (`adb logcat -s AgonPose`) ve kare başına 15 sn süre sınırı eklendi | ✅ derlendi |

**Açık konular**

- **Release'te iskelet çıkarma testi tamamlanmadı.** Test sırasında Mac'in belleği doldu: 15 GB takasın 14,4 GB'ı kullanılıyordu, yük ortalaması 60–80 arasıydı. Android Studio, emülatör, iOS simülatörü ve Gradle aynı anda açıktı. Analiz bu koşulda bitmedi; donma mı yoksa aşırı yavaşlık mı olduğu ayırt edilemedi. Bir sonraki adımda Android Studio kapalıyken yeni loglarla tekrar denenecek.
- **İlk saniyeler:** Tenis videosunda ilk 1,2 sn'de (oyuncu uzakta ve küçükken) ML Kit kişiyi bulamadı; Apple Vision buluyordu. Ölçümler oyuncunun hareket ettiği kısımda olduğu için rapor etkilenmedi.
- **Süre:** Debug derlemede emülatörde 6 sn'lik video ~2,5 dk sürdü. Gerçek telefonda çok daha hızlı olması beklenir; ölçülecek.

**Sıradaki adımlar**
1. Android Studio'yu kapat, emülatörde release APK ile AI Analiz → `adb logcat -s AgonPose` ile kare başına süreyi ölç.
2. Süre kabul edilemezse ML Kit'in hızlı (base) modeline ya da daha seyrek kare örneklemeye geç.
3. [04-test-kontrol-listesi.md](04-test-kontrol-listesi.md) → GitHub release → hocaya teslim.

---

## 2026-11-25 · Oturum 1: Altyapı

**Yapılanlar**

| # | İş | Dosyalar | Doğrulama |
|---|---|---|---|
| 1 | Android platform klasörü oluşturuldu (`com.yusufkaya.agon`). `flutter create`'in yan etkileri geri alındı: paket sürümü güncellemeleri ve şablon sayaç testi | `android/` | `git status` temiz |
| 2 | Uygulama adı **Agon**, iOS simgesinden 5 boyutta Android simgesi, koyu açılış ekranı, internet izni | `android/app/src/main/res/`, `AndroidManifest.xml` | dosyalar üretildi |
| 3 | Firebase projesine Android uygulaması eklendi (`1:1040948981640:android:f1ec…`) ve Dart ayarlarına bağlandı | `lib/firebase_options.dart` | Firebase API: uygulama `ACTIVE` |
| 4 | App Check: APK için debug token, Play Store için Play Integrity. Token Firebase'e kaydedildi, git dışında saklanıyor | `lib/core/firebase_bootstrap.dart`, `tool/android/app_check_token.sh` | Firebase API: HTTP 200 |
| 5 | İskelet: Google ML Kit ile Kotlin `PoseExtractor`. iOS'la aynı kanal ve aynı 19 eklem formatı; boyun ve kök orta noktadan hesaplanıyor | `android/.../pose/PoseExtractor.kt`, `MainActivity.kt` | ⏳ derleme bekliyor |
| 6 | Pil tasarrufu kanalı (`agon/device`) | `MainActivity.kt` | ⏳ derleme bekliyor |
| 7 | Release imzalama anahtarı (RSA 4096) üretildi, Gradle'a bağlandı | `tool/android/create_keystore.sh`, `android/app/build.gradle.kts` | anahtar oluştu, git dışında |
| 8 | Tek komutla imzalı APK + SHA-256 | `tool/android/build_apk.sh` | ⏳ SDK bekliyor |
| 9 | Belgeler: kurulum, teknik tasarım, yayın, test listesi, hoca için kurulum rehberi, sürüm notu | `docs/android/` | — |

**Doğrulama**
- `flutter analyze`: sorun yok.
- `flutter test`: tüm testler geçti; iOS davranışı değişmedi.

**Engel**
- Bu Mac'te Android SDK yok. Kotlin kodu ve Gradle ayarları SDK kurulana kadar derlenemiyor → [01-kurulum.md](01-kurulum.md)

**Sıradaki oturum**
1. Android Studio kurulumu (geliştirici).
2. İlk derleme; Kotlin ya da Gradle hataları varsa düzeltme.
3. Emülatörde [04-test-kontrol-listesi.md](04-test-kontrol-listesi.md); özellikle iskeletin videoya oturması ve dikey video yönü.
4. `build_apk.sh` → GitHub release → hocaya teslim.
