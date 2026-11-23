# UI Cila Planı — tüm ekranlar (2026-11-23) — ✅ uygulandı

Simülatörde (iPhone 17 Pro) Arena, Trivia, quiz, Gizemli Sporcu, AI Analiz (branş → hareket → hareket sayfası) ve Profil
gezildi. Uygulama sırası: önce **U0** (bozuk görünenler), sonra kullanıcının istekleri (**U1**), sonra ekran ekran cila
(**U2–U4**), en son içerik (**U5**). Her adımdan sonra testler + simülatör güncellenir; gözle kontrol kullanıcıda.

## U0 — Bozuk / hatalı görünenler (önce)

| # | Ekran | Sorun | Düzeltme |
|---|---|---|---|
| 1 | Tüm sekmeler | Üstteki Seri/Görev/Yıldız/Pro rozetleri sabit; içerik altlarından arkasız kayıyor (yazılar üst üste) | Rozetlerin arkasına yukarıdan aşağı koyulaşan bir gölge şeridi (bulanıklık yok, D5); rozetler biraz küçülür |
| 2 | Arena | "Final Maçı" etiketi rozetlerin altında kalıyor; "Sezon 1 · 0/…" kesiliyor; alttaki Sezon afişi tab barın arkasında | Harita üst boşluğu + etiket konumu; çip metni sığar; alt boşluk tab bar kadar |
| 3 | Gizemli Sporcu | Başlık "Giz…" diye kesiliyor; çip sırası kalabalık | Başlık tek satır tam; sayaç/süre çipleri başlığın altına |
| 4 | Gizemli Sporcu | Sayfaya geri dönünce sohbet boş ama "4/10 Soru" yazıyor | Sunucu dosyanın soru–cevap geçmişini döndürür; sohbet geri yüklenir |
| 5 | Gizemli Sporcu | Yazılırken balon baştan tam boyda açılıyor (içi boş kutu) | Balon metinle birlikte büyür |
| 6 | Arena hikâye kartı | Fotoğraf yüzü kesiyor (ör. Gerrard'ın sadece gövdesi + arma) | Kartlarda yüz/üst odaklı kırpma (`image_focus`), arma odaklı kareler değişir |
| 7 | AI Analiz, Trivia | Listelerin sonu tab barın arkasında kalıyor | Alt boşluk = tab bar yüksekliği + güvenli alan |
| 8 | Hareket sayfası | Arkadaki silik figür geri okunun ve başlığın üstünde; "Kamerayla çek" ekranın altında görünmüyor | Figür kaldırılır/kaydırılır; "Kamerayla çek / Galeriden seç" altta sabit |
| 9 | Hareket sayfası | Türkçede "Yaklaşma · 20%" | "%20" (dile göre yüzde) |
| 10 | Profil | "Mağaza Alımları" kesik ve uygulamada mağaza yok; "Hesap Oluştur" ve "Hediye Premium" çalışmıyor | Kaldırılır (hesap Faz 4'te gelince geri döner) |

## U1 — AI Analiz (senin isteklerin)

1. **Branş kartları:** renkli çerçeve çizgisi ve renkli yuvarlak ikonlar kalkar. Sade kart: ince nötr kenar,
   koyu alt geçiş, beyaz başlık + "5 hareket". Kart ölçüsü ve köşeler Trivia kartlarıyla aynı aile.
2. **Hareketler sayfası:** üstteki "Videonu yükle, tekniğini yapay zekâ çözümlesin" fotoğraf bandı **kaldırılır**;
   başlık + kısa alt yazı kalır. Hareket kartlarının renkli çerçevesi kalkar. Tek kalan kart (5 hareketli futbolda
   "Orta") tam genişlik olur, boşluk kalmaz.
3. **Fotoğraflar:** futbol (amatör, kalabalık), tenis (KIA/IBM reklam panoları) ve voleybol (yakın yüz) kapakları
   daha temiz, aksiyon odaklı karelerle değişir; "Orta" kartındaki yüzü kesik kare düzeltilir.
4. **Ana sayfa:** başlık altı açıklama tek satır; "Bu ay 2/30" kotası daha sakin; geçmiş analizler satırı (puan halkası,
   hareket, tarih) sadeleşir; geçmiş yokken güzel bir boş durum.
5. **Hareket sayfası:** "Nasıl çekmeli?" ve "Neleri inceleyeceğiz?" kartları kompakt; ölçüm çiplerine kısa açıklama.

## U2 — Trivia

1. "GÜNDEM" başlığı ile kart içindeki "GÜNDEM" rozeti tekrar ediyor → biri kalkar.
2. Hızlı Aksiyonlar: yazılar çok büyük, 2 kart boş görünüyor → kompakt kartlar (ikon + başlık + sayı); 3. kart
   "Günün Quizi" (günlük görevle bağlı).
3. "Sana Özel" kartlarındaki "⭐ 15" ne olduğu belli değil → "+15 ⭐ ödül" ve soru sayısı.
4. **Quiz ekranı** (en zayıf ekran): alt yarı boş. Üstte paketin fotoğrafı/başlığı, A–B–C–D harfli şıklar, ilerleme
   noktaları, cevap sonrası doğru/yanlış rengi + tek cümlelik açıklama, alt bölümde kazanılan yıldız/XP.
5. Arama ekranı, Hatalarım ve Quiz Geçmişi aynı kart diline getirilir (taramada açılmadı; uygularken gözden geçirilir).

## U3 — Profil

1. Üst kart: isim düzenlenebilir, avatar seçimi (hazır stilize avatarlar), Pro rozeti, seviye çubuğu.
2. İstatistikler anlamlı hale gelir: Doğru oranı %, çözülen quiz, Arena ilerlemesi (x/150), çözülen Gizemli Sporcu
   dosyası, AI Analiz sayısı + en iyi puan. Kesilen/boş istatistikler kalkar.
3. Rozetler bölümü (kilitli/açık; ilk analiz, ilk dosya, 7 gün seri…).
4. Favori branşlar çipleri ayarlarla aynı görünüm; F1 AI Analiz'de olmadığı için not.

## U4 — Genel cila

1. Arka plandaki silik çizimler bazı ekranlarda içerikle yarışıyor (Arena, hareket sayfası) → yoğunluk düşer.
2. Arena haritası: soru işaretli düğümler ve kesik çizgiler kalabalık → daha sade düğümler.
3. Muhabir avatarı jenerik ikon → stilize "Muhabir Deniz" çizimi; Gizemli Sporcu üst kartı daha ince.
4. Tutarlılık: başlık boyutları, kart köşeleri (20/24), boşluklar, düğme stilleri tek sisteme.
5. Taramada açılmayan ekranlar uygularken kontrol edilir: Pro sayfası, Ayarlar, hikâye okuma, rapor ekranı, arama.

## U5 — İçerik: Gizemli Sporcu dosyaları (G2)

Dünyanın en tanınan sporcuları, branş başına 12 (toplam 60), her olgu kaynaklı (Hakan Şükür yok):

- **Futbol:** Lionel Messi, Cristiano Ronaldo, Pelé, Diego Maradona, Zinedine Zidane, Ronaldinho, Neymar, Kylian Mbappé,
  David Beckham, Zlatan Ibrahimović, Gianluigi Buffon, Ronaldo Nazário
- **Basketbol:** Michael Jordan, LeBron James, Kobe Bryant, Stephen Curry, Shaquille O'Neal, Magic Johnson, Larry Bird,
  Kareem Abdul-Jabbar, Dirk Nowitzki, Giannis Antetokounmpo, Tim Duncan, Hidayet Türkoğlu
- **Tenis:** Roger Federer, Rafael Nadal, Novak Djokovic, Serena Williams, Venus Williams, Steffi Graf, Maria Sharapova,
  Andre Agassi, Pete Sampras, Andy Murray, Carlos Alcaraz, Martina Navratilova
- **Formula 1:** Michael Schumacher, Lewis Hamilton, Ayrton Senna, Max Verstappen, Sebastian Vettel, Fernando Alonso,
  Alain Prost, Niki Lauda, Kimi Räikkönen, Mika Häkkinen, Jenson Button, Charles Leclerc
- **Voleybol:** Giba, Karch Kiraly, Earvin Ngapeth, Wilfredo León, Ivan Zaytsev, Zhu Ting, Kim Yeon-koung, Eda Erdem,
  Zehra Güneş, Lang Ping, Misty May-Treanor, Kerri Walsh Jennings

Aynı soyadı paylaşanlar (Serena/Venus Williams) için takma ad listesi soyadı tek başına içermez.

## Süre (tahmini)
U0 ½ gün · U1 1 gün · U2 1–1,5 gün · U3 1 gün · U4 1 gün · U5 2–3 gün.

## Uygulama notları (2026-11-23)

- U0: üst rozetler küçüldü + koyu gölge şeridi (Arena kendi, daha derin şeridini çizer); sezon çipi tam; sezonun ilk
  bölümündeyken sezon afişi görünür kalır; Gizemli Sporcu başlığı tek satır, sayaçlar altında; sohbet ve isim çipleri
  sunucudan geri yüklenir; yazma balonu metinle büyür; fotoğraflarda `focus` (dikey karede varsayılan üst kısım,
  `tool/images/sources.json` içinde `"focus": [x, y]` ile elle); yüzdeler dile göre (`%20` / `20%`); Profil'deki çalışmayan
  kartlar kaldırıldı.
- U1: branş/hareket kartlarında renkli çerçeve ve renkli ikon yok (ince nötr kenar); "Videonu yükle" bandı kalktı;
  tek kalan kart tam genişlik (`PhotoGrid`); futbol/tenis/voleybol kapakları yenilendi; boş geçmiş durumu; hareket
  sayfasında "Kamerayla çek / Galeriden seç" altta sabit, arka plan figürsüz.
- U2: Gündem tekrarı kalktı (kartta "10 soru · +20 ⭐ ödül"); Hızlı erişim: Günün Quizi · Hatalarım · Geçmiş; quiz ekranı
  paket fotoğrafı, A–D şıklar, soru başına ilerleme çubukları, açıklamalı geri bildirim ve kazanılan ⭐/XP.
- U3: isim ve avatar düzenlenir, PRO etiketi, 6 anlamlı istatistik, 8 rozet.
- U4: arka plan figürleri azaltıldı ve soluklaştırıldı; Arena yolunda uzun çizgi, ince bağlantılar, yalnız cevaplanabilir
  soru "?"; çizilmiş "Muhabir Deniz" avatarı ve ince dosya kartı.
- U5: 60 sporcu (+ Maldini), bkz. guess-backend.md.
