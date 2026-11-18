# Agon Pro ve Ücretsiz Sürüm

Son güncelleme: 2026-11-16 · Durum: **kararlaştırıldı (v1)**

**Geliştirme kuralı:** Şu an uygulamanın **Pro sürümü** inşa ediliyor; her şey açık.
Kısıtlamalar en son, tek bir yerden açılacak: `lib/state/entitlements.dart`
(`Entitlements.devUnlockAll = true` iken herkes Pro sayılır). Yeni bir özellik
eklerken Pro'ya mı ücretsize mi ait olduğunu bu tabloya yaz ve kodda
`Entitlements` üzerinden kontrol et — sayıları ekranlara gömme.

## İlke
Ücretsiz kullanıcı oyunun **her bölümünü** oynayabilir ve sevebilir. Pro;
**daha fazla** (hak, arşiv, sınırsız), **daha derin** (analiz, ses) ve
**daha rahat** (koruma, istatistik) deneyim satar. Hikaye yolculuğu ve
temel oyun asla paywall arkasına girmez.

## Karşılaştırma

| Alan | Ücretsiz | Agon Pro |
|---|---|---|
| **Arena** — yolculuk, hikayeler, anahtarlar, finaller | ✅ Tamamı | ✅ Tamamı |
| Arena — bonus `?` soruları | ✅ | ✅ |
| Arena — hikaye **detaylı okuma** (tam metin, galeri, vurgular) | 1 🔑 / hikaye (bir kez) | ✅ Ücretsiz |
| Arena — **Detaylı Analiz** (hikaye başına 300–400 kelime) | 🔒 | ✅ |
| Arena — **Sesli Dinle** | 🔒 | ✅ |
| Arena — yeni bölümlere **erken erişim** (1 hafta önce) | — | ✅ |
| Arena ayarları (spor seçimi) | ✅ | ✅ |
| **Trivia** — quiz paketi | Günde **5** paket | Sınırsız |
| Trivia — Gündem kartı | ✅ | ✅ |
| Trivia — Hatalarını Telafi Et | Son **20** hata | Tüm hatalar |
| Trivia — Quiz Geçmişi | Son **7 gün** | Tüm geçmiş + branş istatistiği |
| **Guess** (Trivia içinde "Gizemli Sporcu" kartı) — aktif dosya (3 günde bir) | ✅ | ✅ |
| Guess — soru hakkı / dosya | **5** | **10** |
| Guess — spor seçimi (Guess ayarları) | ✅ | ✅ |
| Guess — tahmin hakkı | Sınırsız, bekleme yok | Sınırsız, bekleme yok |
| Guess — geçmiş dosyalar **arşivi** | 🔒 | ✅ |
| Guess — **Antrenman modu** (sınırsız yeni dosya) | 🔒 | ✅ |
| **AI Analiz** — video analizi | Ayda **1** | Ayda **30** |
| AI Analiz — rapor | Puan, kanca cümlesi, profil, **1** düzeltme | Tam rapor: aşamalar, tüm düzeltmeler + alıştırmalar, ölçümler |
| AI Analiz — geçmiş | Son **3** | Tümü |
| AI Analiz — önceki denemeyle karşılaştırma | 🔒 | ✅ |
| **Ekonomi** — yıldız kazanımı | 1× | **1,5×** |
| Ekonomi — Seri Dondurma | Mağazadan | Ayda **2** ücretsiz + mağaza |
| **Profile** — avatar / forma | 10 | 12 (+2 Pro'ya özel) |
| Profile — Pro rozeti ve altın çerçeve | — | ✅ |
| Dil seçimi (TR / EN / DE) | ✅ | ✅ |
| Reklam | Yok | Yok |

## Kodda karşılığı (`Entitlements`)

| Anahtar | Ücretsiz | Pro |
|---|---|---|
| `guessQuestionsPerCase` | 5 | 10 |
| `dailyQuizPacks` | 5 | ∞ |
| `mistakesLimit` | 20 | ∞ |
| `historyDays` | 7 | ∞ |
| `starMultiplier` | 1.0 | 1.5 |
| `freeDetailedReads`, `storyAnalysis`, `storyAudio`, `guessArchive`, `guessTraining`, `earlyAccess` | false | true |

## Fiyatlandırma (öneri — App Store Connect'te kesinleşecek)
- Aylık: ₺149,99 · Yıllık: ₺899,99 (≈ %50 indirim) · 7 gün ücretsiz deneme (yalnızca yıllıkta)
- Almanya/AB: €4,99 / €29,99 · ABD: $4.99 / $29.99
