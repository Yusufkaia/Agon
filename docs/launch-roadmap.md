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

### Faz 1 — İçerik üretimi (≈ 6 hafta, Faz 2 ile paralel)
Haftalık hedef: 150 soru · 10 hikaye · 15 Guess dosyası · 35 görsel; çeviri bir hafta arkadan.
- [~] Hafta 1 (2026-11-18): Bölüm 1–4 yayında (12 hikaye, ~1.500 kelime, kişi/mekân/skor vurgulu) · **122 soru** (hedef 150) · 10 paket dolu · **10 Tahmin kartı** (`content_src/guess/`, pakete girmez)
  - [ ] Bölüm 5 (voleybol): skor/rakip ayrıntıları çevrimiçi doğrulanamadı → taslak
  - [ ] Fotoğraflar: Commons erişimi kapalı (94 fotoğraflık liste hazır)
  - [ ] Kaynak bağlantılarının açıldığı çevrimiçi kontrol edilmedi
- [ ] Hafta 2: Sezon 2 (bölüm 6–10) · 150 soru · 15 Guess · 10 paket · Sezon 1 çevirisi
- [ ] Hafta 3: Sezon 3 (bölüm 11–15) · 150 soru · 15 Guess · 15 paket · Sezon 2 çevirisi
- [ ] Hafta 4: 150 soru · 15 Guess + 20 antrenman · 15 paket · 8 gündem kartı · Sezon 3 çevirisi
- [ ] Hafta 5: 45 Detaylı Analiz metni · sporcu arama listesi · rozet/görev/bildirim/muhabir metinleri
- [ ] Hafta 6: kalan çeviriler + anadili okuması · tüm içerik doğrulama betiğinden geçer

### Faz 2 — Görsel ve deneyim (≈ 3 hafta, Faz 1 ile paralel)
- [ ] Uygulama ikonu, açılış ekranı, muhabir illüstrasyonları, silüetler, avatarlar, rozetler
- [ ] Gerçek fotoğrafların ekranlara yerleşimi (hikaye kapağı, bölüm afişi, paket kapağı, Guess sonucu)
- [ ] Karşılama akışı (3 ekran + dil + branş)
- [ ] Sezon afişleri, sezon kupası, bölüm kilidi animasyonları
- [ ] Günlük görev sistemi (havuz, gün dönümü, seri, Seri Dondurma/Tamiri etkisi)
- [ ] Jokerler (%50, Pas) ve 2x XP süresi
- [ ] Rozet ekranı, avatar seçimi, Trivia araması
- [ ] DE metin taşma testi, iPhone SE, erişilebilirlik, haptik/animasyon cilası

### Faz 3 — AI muhabir sunucusu (≈ 1,5 hafta)
- [ ] [guess-backend.md](guess-backend.md) sözleşmesi: 4 koruma katmanı + tek soru kuralı
- [ ] Kullanıcı başına branş filtreli rastgele dosya seçimi, 3 günlük döngü
- [ ] Soru sayaçlarının sunucuda tutulması; anonim cihaz kimliği
- [ ] Muhabirin 3 dilde cevap vermesi (kullanıcının dili)
- [ ] `ReporterService` HTTP implementasyonu; sahte sporcu verisinin uygulamadan çıkarılması
- [ ] Kötüye kullanım testi (küfür, harf, injection, çoklu soru, kapsam dışı) — her dilde ≥ 100 örnek

### Faz 4 — Satın alma, kısıtlamalar, hesap, bildirim (≈ 1 hafta)
- [ ] Agon Pro aboneliği (StoreKit 2 / RevenueCat): aylık + yıllık + deneme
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
