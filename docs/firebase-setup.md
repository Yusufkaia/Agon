# Firebase kurulumu — AI Analiz (A4)

Kod hazır; aşağıdaki adımlar **senin hesabınla** yapılır (hesap, ödeme ve anahtarlar sende kalır).
Bitene kadar uygulama "ÖRNEK RAPOR" ile çalışmaya devam eder; Firebase açılınca otomatik olarak Gemini'ye geçer.

Son güncelleme: 2026-11-18

## 0. Ne kuruluyor

| Parça | Ne işe yarar | Kodda |
|---|---|---|
| Authentication (Anonim) | Her cihaza görünmez bir kullanıcı kimliği; kota ve yükleme klasörü buna bağlı | `firebase_analysis_service.dart` |
| App Check (App Attest) | Sunucuyu yalnız gerçek Agon uygulaması çağırabilir | `core/firebase_bootstrap.dart`, `enforce_app_check=True` |
| Cloud Storage | Video geçici olarak `uploads/<uid>/` altına yüklenir; analizden sonra silinir | `storage.rules`, `server/storage-lifecycle.json` |
| Cloud Functions (Python) | `analyze_video`: kota → Gemini → kural denetimi → puan | `server/main.py`, `server/agon_analysis/` |
| Firestore | Aylık kota sayacı (`usage`), ileride Pro durumu (`users`) | `firestore.rules` (istemciye kapalı) |
| Vertex AI (Gemini) | Videoyu izleyip raporu yazar; projenin kendi hizmet hesabıyla, **API anahtarı yok** | `server/main.py` |

## 1. Proje

1. https://console.firebase.google.com → **Proje oluştur** (ör. `agon-app`). Google Analytics gerekmez.
2. **Blaze (kullandıkça öde)** planına geç — Cloud Functions ve Vertex AI bunu ister.
   Hemen ardından Google Cloud Console → Faturalandırma → **Bütçe ve uyarı** kur (ör. aylık 20 $; %50/%90/%100 e-posta).
3. Proje ayarları → **iOS uygulaması ekle**: paket kimliği `com.yusufkaya.agon`.

## 2. Bilgisayarda araçlar (bir kez)

```bash
brew install firebase-cli
```

```bash
dart pub global activate flutterfire_cli
```

```bash
firebase login
```

## 3. Uygulamayı projeye bağla

Proje klasöründe:

```bash
flutterfire configure --project=agon-app --platforms=ios
```

Bu, `lib/firebase_options.dart`'ı (şu an yer tutucu) gerçek ayarlarla değiştirir ve
`ios/Runner/GoogleService-Info.plist`'i ekler. İkisi de commit'lenebilir (gizli anahtar değildir; güvenliği App Check + kurallar sağlar).

## 4. Konsolda servisleri aç

1. **Authentication** → Başlarken → Oturum açma yöntemi → **Anonim** → Etkinleştir.
2. **Firestore Database** → Oluştur → **Üretim modu** → konum `eur3 (europe-west)`.
3. **Storage** → Başlarken → üretim modu → aynı bölge.
4. **App Check** → Apps → iOS uygulaması → **App Attest** (ve yedek olarak DeviceCheck) kaydet.
   - Simülatör/debug için: uygulamayı Xcode'dan debug çalıştır, konsol çıktısındaki *App Check debug token*'ı kopyala →
     App Check → uygulama → ⋮ → **Debug token'ları yönet** → ekle.
   - Her şey çalışınca Storage ve Functions için **Zorunlu kıl (Enforce)**.
5. **Xcode** → Runner → Signing & Capabilities → **+ Capability → App Attest**.
6. Google Cloud Console (aynı proje) → **Vertex AI API**'yi etkinleştir.
   Cloud Functions'ın hizmet hesabına (*Default compute service account*) **Vertex AI User** rolü ver (IAM).

## 5. Sunucuyu yayınla

```bash
cd server && python3.13 -m venv venv && venv/bin/pip install -r requirements.txt && cd ..
```

```bash
firebase use --add
```

```bash
FUNCTIONS_DISCOVERY_TIMEOUT=60 firebase deploy --only functions,firestore:rules,storage
```

(`FUNCTIONS_DISCOVERY_TIMEOUT`: ilk yüklemede `google-genai` içe aktarımı 10 sn varsayılan süreyi aşabiliyor — "User code failed to load" hatası.)

İlk deploy parametreleri sorar (cevaplar `server/.env.<proje>` dosyasına yazılır):

| Parametre | Önerilen | Not |
|---|---|---|
| `GEMINI_MODEL` | güncel **Flash** modeli (2026-11-23: `gemini-3.8-flash`) | Ücretsiz plandaki analizler. Vertex AI → Model Garden'da güncel adı kontrol et (kodda varsayılan `gemini-2.5-flash`) |
| `GEMINI_MODEL_PRO` | güncel **Pro** modeli (2026-11-23: `gemini-3.8-flash` — laboratuvarda hata listesiyle Pro kadar ayrıntı, 1/4 maliyet; kullanıcı kararı) | Agon Pro analizleri (varsayılan `gemini-2.5-pro`) |
| `GEMINI_LOCATION` | `global` | Model o bölgede yoksa `europe-west4` vb. |
| `GEMINI_VIDEO_FPS` | `5` | Hızlı hareketler için saniyede 5 kare; boş = model varsayılanı (1 fps) |
| `DEV_UNLOCK_ALL` | `true` | Herkes Pro sayılır (uygulamadaki `devUnlockAll` gibi). Faz 4'te `false` |

Yükleme klasörü için 1 günlük otomatik silme (yedek güvenlik):

```bash
gcloud storage buckets update gs://agon-app.firebasestorage.app --lifecycle-file=server/storage-lifecycle.json
```

(Kova adını Storage sayfasının üstünde görürsün.)

## 6. Dene

1. Uygulamayı **gerçek iPhone'da** çalıştır (App Attest simülatörde çalışmaz; simülatörde debug token gerekir).
2. AI Analiz → bir hareket → video. Rapor artık **"ÖRNEK RAPOR" etiketi olmadan** gelmeli; "Fark ettiklerimiz" bölümü görünmeli.
3. Firebase → Functions → Günlükler: hata varsa burada. Storage'da `uploads/` analizden sonra boş kalmalı.
4. Aynı videoyu 3 kez analiz et: puan farkı ≤ 5 olmalı (plan § 6).

## 7. Maliyet ve gizlilik notları

- Maliyet video süresine ve modele bağlıdır; 15 saniyelik bir klip küçük bir istektir ama **kesin rakamı beta'da ölç**
  (Cloud Console → Faturalandırma → raporlar, `analyze_video` çağrı sayısıyla böl). Kota (ücretsiz 1 / Pro 30) bunu sınırlar.
- Vertex AI'ın müşteri verisini model eğitiminde kullanmama koşullarını yayın öncesi güncel belgeden doğrula
  ve gizlilik metnine yaz (izin ekranı bunu söylüyor).
- Video uygulamadan **yalnız analiz anında** çıkar; sunucu her istekten sonra siler, kova kuralı 1 günde kalanı temizler.

## 8. Sorun giderme

| Belirti | Neden |
|---|---|
| Raporda hâlâ "ÖRNEK RAPOR" | `flutterfire configure` çalışmadı ya da uygulama yeniden derlenmedi (Firebase açılamazsa örneğe düşer) |
| `unauthenticated` / `permission-denied` | Anonim giriş kapalı ya da App Check debug token eklenmedi |
| `resource-exhausted` | Bu ayın kotası doldu (`usage/<uid>_<yyyy-mm>` belgesi) |
| `internal` + günlükte model hatası | Model adı/bölgesi yanlış ya da Vertex AI API kapalı / IAM rolü eksik |
