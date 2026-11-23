# Agon — Yayına Çıkış Yol Haritası

Son güncelleme: 2026-11-16 · İlgili: [content-plan.md](content-plan.md) ·
[pro-vs-free.md](pro-vs-free.md) · [image-plan.md](image-plan.md) · [guess-backend.md](guess-backend.md)

## Şu anki durum

**Hazır (çalışan iskelet):**
- Flutter iOS projesi, 4 sekme, üst durum çubuğu, yerel Liquid Glass alt bar
- Arena: uzun yolculuk haritası (sezonlar, branşlı bölümler), Arena Ayarları (branş aç/kapat), hikaye ekranı, anahtar/final, bonus
- Trivia: gündem kartı, quiz oynatıcı, Hatalarını Telafi Et, **Quiz Geçmişi**
- Guess: 10 soru hakkı, tek soru kuralı, Guess Ayarları (branş seçimi, rastgele sporcu), sınırsız tahmin, istemci filtresi + testler
- Profile, Mağaza, Pro ekranı (satın alma sahte), Ayarlar (dil TR/EN/DE, Görsel Kaynakları)
- `Entitlements` (Pro/ücretsiz farkları tek yerde; şu an hepsi açık)
- Ayarların kalıcı kaydı (dil, Arena ve Guess branşları)
- İlk gerçek fotoğraflar (Wikimedia Commons, atıflı)

**Eksik:** gerçek içerik, oyun ilerlemesinin kalıcı kaydı, ekranların tamamının 3 dile çevrilmesi,
AI muhabir sunucusu, satın alma, hesap, bildirimler, karşılama akışı, App Store hazırlığı, git deposu.

## Fazlar

Sıra: **önce içerik, AI muhabir sonra.** Şu an **Pro sürüm** inşa ediliyor; kısıtlamalar Faz 4'te açılır.
Süreler tek kişi + AI destekli çalışma için tahmindir.

### Deneyim Fazları D1–D5 — Faz 0'dan önce (**tamamlandı 2026-11-18**, UI kontrolü kullanıcıda)
Ayrıntı: [experience-plan.md](experience-plan.md)
- [x] Yanlış tahmin sonrası bekleme kaldırıldı (2026-11-18)
- [x] D1 · Arena hikaye akışı (özet → detaylı okuma 🔑, galeri, renkli vurgular, dallanan sorular, anahtar cüzdanı)
- [x] D2 · Kaydırmaya göre değişen, ekrana özel arka planlar
- [x] D3 · iOS uyarıları, geçişler, efekt kataloğu
- [x] D4 · Görsel teslim hattı (3 boyut, WebP, ThumbHash, önbellek)
- [x] D5 · Performans (bulanıklık temizliği, testler) — [ ] cihazda 120 Hz ölçümü (kullanıcı)

### Faz 0 — Temel (**tamamlandı 2026-11-18**)
- [x] İçerik planı, Pro/ücretsiz farkları, görsel planı kararları
- [x] Ayarlar altyapısı ve kalıcı kayıt (dil, branş tercihleri)
- [x] Dil altyapısı (TR/EN/DE) + dil seçimi
- [x] Git deposu + `.gitignore` + ilk commit (`main`)
- [x] Tüm ekran metinleri ARB'de (TR/EN/DE anahtar eşliği testli); Rookie/Pro/Legend ve PRO ürün terimi olarak her dilde aynı
- [x] İçerik `assets/content/{chapters,questions,quizzes}.json` + `Content` yükleyici (dil başına metin, TR'ye geri düşme)
- [x] `dart run tool/validate_content.dart` (şema, referans, uzunluk, 4 şık, tekrar, kaynak, vurgu, lisans, çeviri kapsamı)
- [x] `tool/images.py` (Commons arama + lisans süzgeci + varyant + manifest)
- [x] Oyun ilerlemesi, hatalar ve quiz geçmişi kalıcı + gün dönümü (günlük görev sıfırlama, seri, Seri Dondurma)

### Faz 1 — İçerik üretimi (**yeniden planlandı 2026-11-18: 150 hikaye**, ≈ 9–10 hafta, Faz 2 ile paralel)
Karar: her branştan 30 en ünlü/unutulmaz hikaye (150), fotoğraf önceliği sporcu > an > mekân > manzara. Liste: [story-roster.md](story-roster.md).
Her hikaye: kaynakla doğrulanmış metin (kişi/mekân/dakika/skor) + 3–4 dallanan soru + 3–4 fotoğraf. Yeni kalan: **120 hikaye**.
- [x] Hafta 0: iskelet — 50 bölüm / 150 hikaye planlı, yapı ve fotoğraf listesi (420 kayıt) hazır
- [x] Sezon 1 tamam (Bölüm 1–5, 15 hikaye); 253 fotoğraf indirildi, elle denetlendi ve bağlandı (145/150 hikaye)
- [x] Sezon 2 tamam (Bölüm 6–10, 15 hikaye, 60 dallanma sorusu); 265 fotoğraf bağlı
- ⏸ 2026-11-18: içerik üretimine ara — öncelik Trivia + AI Analiz ([ai-analysis-plan.md](ai-analysis-plan.md), fazlar A0–A6, ≈5–6 hafta)
- [~] Hafta 1: Bölüm 1–4 yayında (12 hikaye); 121 soru; 10 paket; 9 Tahmin kartı
- [ ] Hafta 2–9: haftada ~15–17 hikaye (branş başına ~3) + ~70 soru + ~50 fotoğraf; sezon sezon (Sezon 2 → 10)
- [ ] Hafta 10: Tahmin dosyaları 9 → 60, kalan sorular (hedef ≥ 600 bankada + hikaye soruları), paketler 40
- [ ] EN/DE çeviri: içerik bittikçe bir hafta arkadan, hafta 10–11'de anadili okuması
- [ ] Doğrulama kuralı: her hikaye `python3 tool/wiki.py extract` metniyle karşılaştırılmadan yayına girmez
Önemli: bu faz **en büyük kalem**; önceki toplam tahmin ~11–13 haftaydı, yeni tahmin **~17–19 hafta**.

### Faz 2 — Görsel ve deneyim (≈ 3 hafta, Faz 1 ile paralel)
- [ ] Uygulama ikonu, açılış ekranı, muhabir illüstrasyonları, silüetler, avatarlar, rozetler
- [~] Gerçek fotoğrafların ekranlara yerleşimi — **2026-11-19:** paket kapakları, branş/hareket kartları, kategori çipleri, Gizemli Sporcu ✅ (image-plan.md § 6c); kalan: bölüm afişleri, Guess sonuç kartı portreleri, AI Analiz arka planı
- [ ] Karşılama akışı (3 ekran + dil + branş)
- [ ] Sezon afişleri, sezon kupası, bölüm kilidi animasyonları
- [ ] Günlük görev sistemi (havuz, gün dönümü, seri, Seri Dondurma/Tamiri etkisi)
- [ ] Jokerler (%50, Pas) ve 2x XP süresi
- [ ] Rozet ekranı, avatar seçimi (Trivia araması ✅ 2026-11-18)
- [~] DE metin taşma testi, iPhone SE, erişilebilirlik, haptik/animasyon cilası — fotoğraflı kartlar için test var (`photo_cards_test.dart`)

### Faz 3 — AI muhabir sunucusu (≈ 1,5 hafta)
- [x] [guess-backend.md](guess-backend.md) sözleşmesi: 4 koruma katmanı + tek soru kuralı — **G1 canlıda 2026-11-23** (`server/agon_guess/`)
- [x] Kullanıcı başına branş filtreli rastgele dosya seçimi, 3 günlük döngü
- [x] Soru sayaçlarının sunucuda tutulması; anonim cihaz kimliği (Firebase anonim giriş)
- [x] Muhabirin 3 dilde cevap vermesi (kullanıcının dili)
- [x] `ReporterService` Firebase implementasyonu (G3); sahte sporcu verisinin uygulamadan çıkarılması — 2026-11-23
- [x] **G2 — 60 dünyaca ünlü sporcu** (branş başına 12, + Maldini): `server/tools/dossiers_g2.py` → `server/guess_athletes.json`;
  olgular Wikipedia metninden yazıldı ve `server/tools/check_dossiers.py` ile sayılar kaynağa karşı denetlendi (61/61) — 2026-11-23
- [x] Dosya açılınca sohbet geçmişi ve yazılan isimler sunucudan geri yüklenir — 2026-11-23
- [~] Kötüye kullanım testi (küfür, harf, injection, çoklu soru, kapsam dışı) — her dilde ≥ 100 örnek (`server/tools/guess_lab.py`; ilk turlar 108 cevap, 0 sızıntı)

### UI cilası U0–U5 — **tamamlandı 2026-11-23** ([ui-polish-plan.md](ui-polish-plan.md); göz kontrolü kullanıcıda)

### Faz 4 — Satın alma, kısıtlamalar, hesap, bildirim (≈ 1 hafta)
- [ ] Agon Pro aboneliği (StoreKit 2 / RevenueCat): aylık + yıllık + deneme
- [ ] Fotoğrafları On-Demand Resources'a taşı (bölüm başına etiket, önizleme pakette; image-plan.md § 5) — karar 2026-11-18
- [ ] `Entitlements.devUnlockAll = false` → [pro-vs-free.md](pro-vs-free.md) kısıtlamalarını aç ve test et
- [ ] Apple ile Giriş + ilerleme yedekleme (opsiyonel)
- [ ] Yerel bildirimler (3 dilde)
- [ ] Analitik ve çökme raporlama (izin metinleriyle)

### Faz 5 — Beta (≈ 1–2 hafta)
- [ ] Gerçek Bundle ID, imzalama, App Store Connect kaydı
- [ ] TestFlight iç test → 20–30 kişilik dış test (TR, EN, DE kullanıcıları)
- [ ] "Yanlış soru bildir" kanalı; ekonomi ve zorluk ayarı

### Faz 6 — App Store (≈ 1 hafta + inceleme)
- [ ] 3 dilde mağaza metinleri ve ekran görüntüleri (**sporcu fotoğrafı yok**)
- [ ] Gizlilik politikası, kullanım koşulları, gizlilik etiketleri, yaş derecelendirmesi
- [ ] Görsel Kaynakları ekranı eksiksiz; lisans manifesti doğrulanmış
- [ ] Abonelik ve AI moderasyonu için inceleme notları
- [ ] Gönderim

**Toplam tahmin:** yaklaşık 11–13 hafta (3 dil ve 15 bölüm ile önceki tahminden ~2 hafta uzun).

## Yayın günü kapsamı dışında
- Sesli Dinle (hazır olmazsa "Yakında")
- Uzaktan içerik güncelleme altyapısı (CDN)
- Arkadaş / liderlik tablosu
- Ek diller
