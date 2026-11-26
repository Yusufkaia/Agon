# Agon: Sports Trivia & AI

Agon, spor bilgisini oyunlaştıran ve kullanıcının kendi hareket videosunu yapay zekâyla analiz eden bir mobil uygulamadır. Ana hedef iOS; Android sürümü APK olarak dağıtılır ([`docs/android/`](docs/android)). Flutter ile yazıldı; sunucu tarafı Firebase üzerinde Python ile çalışır.

Ekip: **Yusuf Arda** ve **Kerem**

> Tanıtım videosu ve analiz örnekleri: [`docs/video/`](docs/video) · Sunum ve rapor: [`docs/sunum/`](docs/sunum), [`docs/rapor/`](docs/rapor)

---

## Uygulama ne yapıyor?

| Sekme | İçerik |
|---|---|
| **Arena** | Sporun unutulmaz anlarını sezonlar ve bölümler halinde anlatan hikaye haritası. Her hikayenin sonunda sorular, yıldızlar ve kilit açma |
| **Trivia** | Branşlara göre soru paketleri ve **Gizemli Sporcu** oyunu: yapay zekâ bir muhabir gibi soruları cevaplar, kullanıcı sporcunun kim olduğunu tahmin eder |
| **AI Analiz** | Kullanıcı bir hareket videosu çeker (frikik, serbest atış, tenis servisi, smaç…); telefon iskeleti çıkarıp açıları ölçer, Gemini koç raporu yazar. Rapor PDF olarak paylaşılabilir |
| **Profil** | Seri, seviye, rozetler, geçmiş ve ayarlar |

- **5 branş:** futbol, basketbol, Formula 1, tenis, voleybol
- **AI Analiz:** 4 branşta 16 hareket (F1 hariç)
- **Diller:** Türkçe, İngilizce, Almanca

---

## Mimari

```
 iPhone                                                    Google Cloud / Firebase (europe-west1)
┌──────────────────────────────────────────────┐          ┌───────────────────────────────────────────┐
│ Flutter / Dart                               │          │ Cloud Functions (Python)                  │
│  arayüz · oyunlar · durum (Riverpod)          │  App     │  analyze_video  → Gemini (Vertex AI)      │
│  açı hesabı (pose_metrics.dart)              │  Check + │  guess_*        → Gizemli Sporcu muhabiri │
│                     ▲ platform kanalı        │  oturum  │  rapor denetimi (validate.py) · kota      │
│                     │ agon/pose              │ ───────▶ │                                           │
│ Swift: Apple Vision (iskelet, 19 eklem)      │          │ Firestore: kota · Pro durumu · oyun durumu│
└──────────────────────────────────────────────┘          │ Storage: geçici video (analizden sonra    │
                                                          │          silinir)                         │
                                                          └───────────────────────────────────────────┘
```

**AI Analiz akışı**

1. Kullanıcı videoyu seçer.
2. **Apple Vision** her karede 19 eklem noktasını bulur. Bu adım cihazda, internetsiz çalışır.
3. Dart, eklem noktalarından açıları hesaplar: dirsek, diz bükülmesi, gövde eğimi, temas yüksekliği gibi.
4. Video Firebase Storage'a yüklenir; `analyze_video` fonksiyonu videoyu ve ölçümleri birlikte **Gemini**'ye gönderir.
5. Sunucu, Gemini'nin cevabını denetler: her yorumun bir zaman damgası ya da ölçüm kanıtı olmalı ve ölçülmemiş bir sayı rapora giremez.

Kısacası telefon ölçer, Gemini yorumlar, sunucu denetler.

**Güvenlik**

- Uygulamada API anahtarı yoktur. Gemini'ye yalnız sunucu, Vertex AI üzerinden projenin kendi kimliğiyle bağlanır.
- Sunucu fonksiyonları **App Check** (App Attest) ister; istekler yalnız gerçek cihazdaki değiştirilmemiş uygulamadan gelebilir.
- Firestore kuralları tüm istemci erişimini kapatır. Kota, Pro durumu ve gizli sporcu verilerini yalnız sunucu yazar ve okur.
- Gizli sporcu kimlikleri uygulamaya hiç girmez; yalnız sunucuda durur.

Ayrıntılı teknik anlatım: [`docs/sunum/Teknik_Anlatim.pdf`](docs/sunum/Teknik_Anlatim.pdf)

---

## Teknolojiler

| Katman | Teknoloji |
|---|---|
| Uygulama | Flutter 3.50, Dart, Riverpod, shared_preferences |
| iOS'a özgü | Swift: Apple Vision (`VNDetectHumanBodyPoseRequest`), Liquid Glass alt menü |
| Android'e özgü | Kotlin: Google ML Kit Pose Detection (aynı `agon/pose` kanalı) |
| Sunucu | Firebase Cloud Functions (Python 3.13), Firestore, Storage, Auth (anonim), App Check |
| Yapay zekâ | Gemini (Vertex AI, `google-genai`), JSON şemalı yanıt |
| Rapor | `pdf` + `printing` (Noto Sans gömülü) |

---

## Klasör yapısı

| Yol | İçerik |
|---|---|
| [`lib/main.dart`](lib/main.dart) | Uygulamanın giriş noktası |
| `lib/features/` | Ekranlar, özellik başına bir klasör: `arena`, `trivia`, `guess`, `analysis`, `profile`, `shop`, `pro`, `settings`, `shell` |
| `lib/features/analysis/pose/` | Poz verisi ve açı ölçümleri |
| `lib/state/` | Uygulama durumu (Riverpod): oyuncu, geçmiş, hatalar, analiz kotası, Pro hakları |
| `lib/data/` | Modeller ve içerik yükleme |
| `lib/core/` | Tema, efektler, arka planlar, Firebase bağlantısı, ortak bileşenler |
| `lib/l10n/` | Çeviri dosyaları (ARB) |
| [`ios/Runner/AppDelegate.swift`](ios/Runner/AppDelegate.swift) | Apple Vision iskelet çıkarma ve platform kanalları |
| `android/app/src/main/kotlin/` | Android platform kanalları ve ML Kit iskelet çıkarma |
| [`server/main.py`](server/main.py) | Cloud Functions tanımları ve Gemini çağrısı |
| `server/agon_analysis/` | AI Analiz: istem (`prompt.py`), rapor denetimi (`validate.py`), kota, hata kataloğu |
| `server/agon_guess/` | Gizemli Sporcu: muhabir, isim sızıntısı koruması |
| `assets/` | Uygulamaya giren içerik (JSON), fotoğraflar, fontlar |
| `tool/` | İçerik, fotoğraf ve doğrulama araçları |
| `test/`, `server/tests/` | Otomatik testler |
| `docs/` | Planlar, kararlar, sunum, rapor, videolar |

---

## Çalıştırma

Gereken araçlar: macOS, Xcode, Flutter 3.50. Android için ayrıca Android SDK gerekir; kurulum ve APK üretimi [`docs/android/`](docs/android) altında anlatılıyor.

```bash
flutter pub get
flutter run
```

- **Firebase olmadan:** Firebase bağlantısı kurulamazsa uygulama yine açılır; AI Analiz cihazda "örnek rapor" üretir.
- **Simülatörde sunucuya bağlanmak:** App Check için bir debug token gerekir:

  ```bash
  zsh tool/app_check_debug_token.sh
  flutter run --dart-define-from-file=.dev/app_check.json
  ```

- **Simülatörde iskelet:** Apple Vision'ın vücut pozu modeli iOS Simülatörü'nde çalışmaz. Simülatörde test ederken aynı Vision isteğini Mac'te çalıştıran yardımcıyı başlat:

  ```bash
  python3 tool/sim_pose.py
  ```

  Gerçek iPhone'da bu adım gerekmez.

**Testler ve denetim**

```bash
flutter analyze
flutter test
dart run tool/validate_content.dart
cd server && python -m pytest tests
```

**Sunucuyu yayınlamak**

```bash
cd server && FUNCTIONS_DISCOVERY_TIMEOUT=60 firebase deploy --only functions
```

---

## İçerik ve fotoğraflar

- **Kaynaklı içerik:** Her hikaye ve soru kaynaklıdır ve kaynak metniyle karşılaştırılarak yazılmıştır. Yazım kuralları [`docs/content-plan.md`](docs/content-plan.md)'de.
- **Fotoğraf lisansları:** Fotoğraflar yalnız açık lisanslı kaynaklardan (ağırlıkla Wikimedia Commons; kamu malı / CC0, CC BY, CC BY-SA) alınmıştır ve her biri uygulama içinde atıflıdır. Kurallar [`docs/image-plan.md`](docs/image-plan.md)'de.
- **Sunum videosu:** Analiz örnekleri videosundaki stok klipler Pexels lisanslıdır.

---

## Yapay zekâ kullanımı

Bu projede yapay zekâ iki şekilde kullanıldı:

1. **Ürünün parçası olarak:** AI Analiz koç raporları ve Gizemli Sporcu muhabiri Gemini ile çalışır.
2. **Geliştirme aracı olarak:** Kodun önemli bir kısmı Claude Code ile birlikte yazıldı. İlgili commit'lerde `Co-Authored-By` satırı bulunur; proje kuralları [`CLAUDE.md`](CLAUDE.md)'de.

Ürün kararları, mimari, içerik doğrulama ve test süreçlerini ekip yönetti.

---

## Durum

- **Sürüm:** 1.0.0 TestFlight'ta.
- **Pro:** Sunum ve test sürecinde tüm Pro özellikler açık (`Entitlements.devUnlockAll`).
- **Sırada:** Satın alma akışı (StoreKit) ve Arena'nın kalan sezonları.

Yol haritası: [`docs/launch-roadmap.md`](docs/launch-roadmap.md)
