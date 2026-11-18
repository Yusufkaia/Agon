# Agon — İçerik Planı

Son güncelleme: 2026-11-16 · Durum: **kararlaştırıldı (v2)**

Bu doküman, yayına çıkış için her bölümde hangi içeriğin, ne kadar ve hangi
formatta hazırlanacağını tanımlar. İlgili dokümanlar:
[launch-roadmap.md](launch-roadmap.md) (fazlar) ·
[pro-vs-free.md](pro-vs-free.md) (sürüm farkları) ·
[image-plan.md](image-plan.md) (gerçek fotoğraflar ve lisanslar) ·
[guess-backend.md](guess-backend.md) (AI muhabir).

> Uygulamadaki mevcut içerik (`lib/data/mock_content.dart`) yer tutucudur.

## 0. Alınan kararlar (2026-11-16)

| # | Konu | Karar |
|---|---|---|
| 1 | Dil | **Türkçe, İngilizce, Almanca** — kullanıcı seçer. Kaynak dil Türkçe; EN/DE çeviri hattından geçer. |
| 2 | Voleybol | Yayın gününde var. |
| 3 | Özel Quiz Oluştur (AI) | **Kaldırıldı.** Yerine **Quiz Geçmişi** kartı. |
| 4 | Sesli Dinle | Opsiyonel; yetişmezse "Yakında". |
| 5 | Görseller | **Gerçek fotoğraflar** (Wikimedia Commons ve ticari kullanıma izin veren lisanslar) — bkz. image-plan.md. İkon/avatar/rozet gibi arayüz grafikleri özgün çizim. |
| 6 | Guess | Yanlış tahmin dosyayı **kapatmaz**. Soru hakkı **10** (Pro). Mesajda birden fazla soru varsa **yalnızca ilki** cevaplanır. Guess ekranında **ayarlar**: kullanıcı istediği branşları seçer (1 veya daha fazla), sporcular bu branşlardan **rastgele** gelir. |
| 7 | Arena | **Uzun yolculuk**, tüm branşları içerir. Kullanıcı ilgilenmediği branşları **Arena Ayarları**'ndan kaldırabilir. |
| 8 | Sürüm | Şu an Pro sürüm inşa ediliyor; kısıtlamalar sonra (pro-vs-free.md). |
| 9 | **Hikaye sayısı** | **Her branştan 30 hikaye = 150.** Yalnız en ünlü ve en unutulmaz anlar; liste: [story-roster.md](story-roster.md). 50 bölüm × 3 hikaye, 10 sezon (her sezonda her branştan bir bölüm, branş sırası döner). |
| 10 | **Fotoğraf önceliği** | Her hikayede sırayla: **1) o anın sporcusu · 2) anın kendisi (aksiyon) · 3) stadyum/mekân · 4) manzara.** Kapak = sporcu veya an. |
| 11 | **Fotoğraf dağıtımı** | **Apple On-Demand Resources** (2026-11-18): önizleme pakette, fotoğraflar bölüm etiketiyle istek üzerine iner; sunucu yok. Uygulaması Faz 4'te ([image-plan.md](image-plan.md) § 5). |
| 12 | **Tahmin → Trivia, yeni sekme AI Analiz** | 2026-11-18: Tahmin Trivia'nın en üst bölümü olur; alt barın 3. sekmesi video ile teknik analiz (Gemini). Plan: [ai-analysis-plan.md](ai-analysis-plan.md). |

## 1. Yayın hedefleri (özet)

| Bölüm | İçerik türü | Yayın günü hedefi | Yayın sonrası tempo |
|---|---|---|---|
| Arena | Bölüm (3 hikaye + 2 bonus + 6 soruluk final) | **50 bölüm = 150 hikaye** (her branştan 30), 100 bonus, ~300 final sorusu | haftada 15–20 hikaye |
| Trivia | Soru bankası | **600 soru** | haftada 40 soru |
| Trivia | Quiz paketi (10 soru) | **40 paket** | haftada 2–3 paket |
| Trivia | Gündem (hero) kartı | **4 haftalık** stok + 4 joker | haftada 1 |
| Guess | Gizemli sporcu dosyası | **60 dosya** (branş başına ≥ 8) + 20 antrenman dosyası | ayda 15 dosya |
| Guess | Sporcu arama listesi | **~1.500 isim** | dosya eklendikçe |
| Profile | Avatar / forma | **12** (10 ücretsiz, 2 Pro) | sezonluk |
| Profile | Rozet | **15** | — |
| Genel | Günlük görev tipi | **10** | — |
| Görsel | Gerçek fotoğraf | **~420–600** (hikaye başına 1 kapak + 2–3 galeri; liste `tool/images/wanted.json`) | içerikle birlikte |
| Dil | Tüm metin ve içerik | **TR + EN + DE** | her yeni içerik 3 dilde |

Guess dosyası 30'dan 60'a çıktı: kullanıcı tek bir branş seçebildiği için her branşta en az
8 dosya (≈ 24 gün) bulunmalı.

Yayın günü asgari eşiği (altında çıkılmaz): 25 Arena bölümü (her branştan ≥ 5, yani her branştan ≥ 15 hikaye),
400 soru, 25 paket, 40 Guess dosyası, tüm arayüz 3 dilde.

## 2. Arena — uzun yolculuk

### Yapı
- **Tek, kesintisiz, dikey kaydırmalı harita.** Aşağıdan başlar, yukarı doğru tırmanır.
- Bölümler **Sezonlar** halinde gruplanır (Sezon 1 = bölüm 1–5, Sezon 2 = 6–10, Sezon 3 = 11–15).
  Her sezon başında büyük bir afiş, sezon sonunda **Sezon Kupası** (özel rozet + 100 ⭐).
- Bölüm: 3 hikaye etabı → 3 anahtar → Final; yol kenarında 2 bonus `?` sorusu.
- Branşlar dönüşümlü sıralanır, böylece yolculuk tek düze olmaz.
- Bir bölümün finali bitince bir sonraki bölüm açılır. Kaldırılmış branşın bölümleri yoldan çıkar,
  yol bir sonraki görünür bölümle devam eder (ilerleme kaybolmaz).
- Dikkat çekiciler: bölüm afişinde branş rengi ve fotoğraf, açılmamış bölümlerde bulanık önizleme,
  "şu an buradasın" işareti, sezon ilerleme çubuğu, final düğümünde parıltı.

### Arena Ayarları (Arena ekranında ⚙)
- **Branşlar:** Futbol, Basketbol, Formula 1, Tenis, Voleybol — aç/kapat (en az 1 açık kalmalı).
  Karışık bölümler, içindeki branşlardan biri açıksa görünür.
- **Tamamlananları göster/gizle**
- **Haptik geri bildirim** aç/kapat
- Yeni branş eklendiğinde varsayılan: açık.

### Bölüm listesi (yayın günü, 50 bölüm × 3 hikaye)

150 hikayenin tamamı **[story-roster.md](story-roster.md)** içinde (hikaye, yıl, kişi · mekân · sonuç, fotoğraf listesi).
Yapı: 10 sezon; her sezonda 5 bölüm (her branştan biri, sıra sezonlarla döner); sezonun 5. bölümü sezon finali (10 soru).
Seçim ölçütü: branşın **en ünlü ve en unutulmaz** anları; Türk sporu her branşta temsil edilir.


### Anlatım derinliği (zorunlu — 2026-11-18 kararı)
Hikayeler yüzeysel anlatılmaz. Her yayınlanan hikayede:
- **Kişiler adıyla:** golü atan, kurtaran, asist yapan, teknik direktör, kaptan; rakip taraftaki kilit isimler.
- **Mekân adıyla:** stadyum / salon / pist / kort ve şehir.
- **An ve sonuç:** tarih, kritik dakikalar (54', 90+3, 5,2 sn kala), ara ve final skorları.
- **Bağlam:** neden önemliydi (rekor, ilk kez, geri dönüş, son maç, sezonun anlamı).
- **Fotoğraf:** kapak (mekân veya an) + hikayenin kilit sporcularının portreleri (`tool/images/wanted.json`).
- Dallanan sorular da bu ayrıntılardan sorulur ("kim attı?", "kim kurtardı?", "hangi dakikada?", "hangi stadyumda?").

Doğrulayıcı zorunlu tutar: en az **3 farklı `[[name:…]]`**, en az 1 `[[score:…]]`, en az 1 `[[time:…]]`;
özet ≥ 80 karakter ve kişi/yer/sonuç içermeli. Aynı ilke Trivia sorularında ve Tahmin dosyalarında geçerli.

### Hikaye formatı (D1 ile güncellendi)
- **Akış:** etap → hikaye kartı (kapak + 2–3 cümlelik `summary`) → "Devam et" (sorular) veya
  "Detaylı oku" (ücretsizde 1 🔑).
- **Vurgular:** paragraflarda `[[score:3-0|not]]`, `[[time:…]]`, `[[name:…]]`, `[[record:…]]`.
- **Fotoğraf:** `image_ids` = 1 kapak + 2–3 galeri (`tool/images.py`).
- **Dallanan sorular:** etap başına 3–4 soru, her biri bir vurguya bağlı; hepsi cevaplanınca etap biter, +1 🔑.

- **Uzunluk:** 120–180 kelime, 3 paragraf. Başlık ≤ 28 karakter.
- **Alanlar:** `id`, `chapter_id`, `title`, `year`, `sport`, `paragraphs`, `image_id` (image-plan manifestinden), `sources`, `analysis` (Pro), `audio` (Pro, opsiyonel).
- **Üslup:** şimdiki zamanda açılış, tek sahneye odak, son cümle "vuruş" cümlesi.
- **Doğrulama:** her olgu (skor, tarih, dakika) en az 2 kaynakla.
- **Pro — Detaylı Analiz:** 300–400 kelime; yayın günü 45 hikayenin tamamı.

### Bonus ve final
- Bonus: tek soru, hikayeyle bağlantılı, 5 ⭐.
- Final: 6 soru, en az 3'ü bölüm hikayelerinden, 50 ⭐. Sezon finali (5., 10., 15. bölüm): 10 soru, 100 ⭐.

## 3. Trivia

### Soru bankası dağılımı (600)

| Branş | Soru | Rookie | Pro | Legend |
|---|---|---|---|---|
| Futbol | 250 | 100 | 100 | 50 |
| Basketbol | 120 | 48 | 48 | 24 |
| Formula 1 | 90 | 36 | 36 | 18 |
| Tenis | 80 | 32 | 32 | 16 |
| Voleybol | 60 | 24 | 24 | 12 |

Futbol alt kırılımı: Süper Lig 60 · Şampiyonlar Ligi 50 · Dünya Kupası/EURO 50 · Premier Lig 40 · La Liga/Serie A/Bundesliga 50.

### Soru yazım kuralları
- 4 şık, tek ve tartışmasız doğru cevap; "hepsi/hiçbiri" yok.
- Soru ≤ 110 karakter, şık ≤ 32, açıklama ≤ 140 (her dilde).
- `source` zorunlu. Eskiyebilecek soruya `valid_until`.
- Yanlış şıklar inandırıcı (aynı dönem / lig).
- Zorluk: Rookie = sıradan taraftar · Pro = branşı takip eden · Legend = meraklısı.

### Quiz paketleri (40)
10 soru, tek branş, tek zorluk. Ödül: Rookie 10 ⭐ / Pro 15 ⭐ / Legend 25 ⭐.
Dağılım: Futbol 16 · Basketbol 8 · F1 6 · Tenis 5 · Voleybol 5. Kapak: gerçek fotoğraf (image-plan).

### Gündem kartı
Haftada 1, o haftanın olayına bağlı 10 soruluk paket. 4 hafta + 4 joker stok. Gerçek fotoğraflı kapak.

### Hızlı aksiyonlar
- **Hatalarını Telafi Et:** yanlış cevaplardan beslenir.
- **Quiz Geçmişi:** oynanan paketler, tarih, skor, kazanılan yıldız; branş bazlı doğruluk oranı. İçerik gerektirmez.

## 4. Guess (içerik tarafı)

AI muhabir sunucusu ayrı iş kalemi (Faz 3, [guess-backend.md](guess-backend.md)).

### Oyun kuralları (güncel)
- Dosya 3 günde bir yenilenir; kullanıcının **seçtiği branşlardan rastgele** bir sporcu gelir.
- Soru hakkı: Pro **10**, ücretsiz 5.
- Tahmin: sınırsız, dosya kapanmaz, yanlış tahmin sonrası **bekleme yok** (2026-11-18 kararı).
- **Tek soru kuralı:** Bir mesajda birden fazla soru varsa yalnızca **ilk soru** cevaplanır; uygulama
  bunu kullanıcıya bildirir ve geri kalanını göndermez. Sunucu da aynı kuralı uygular.
- Branş ayarı değişince: aktif dosyaya henüz soru sorulmadıysa yeni dosya hemen açılır; sorulduysa
  değişiklik bir sonraki dosyada geçerli olur.

### Dosya formatı (her dil için `result_summary` ve `fun_facts` çevrilir)
`athlete_id`, `display_name`, `aliases`, `sport`, `nationality`, `birth_year`, `active`, `era`,
`positions`, `clubs` (yıllarıyla), `national_team`, `trophies`, `individual_awards`, `key_stats`,
`fun_facts`, `difficulty`, `result_summary`, `image_id`, `sources`.

### Dağılım (60 dosya)
Futbol 20 · Basketbol 12 · F1 10 · Tenis 10 · Voleybol 8. Zorluk: Rookie 24 · Pro 24 · Legend 12.
Türk sporcu oranı ≥ %25. Her branşın ilk 3 dosyası Rookie.

### Seçim kuralları
- Kamusal sportif kariyeri olan sporcular; özel hayat, skandal, siyaset karta girmez.
- Aktif sporcunun kartı dosya açılmadan önce güncellenir.
- Her dosya için lisanslı bir portre bulunmalı (yoksa baş harfli avatar ile çıkılır, image-plan § 6).

## 5. Profile
- **Avatar / forma (12):** özgün renk-desen formalar; gerçek kulüp forması yok.
- **Seviye unvanları:** Lvl 1 Çaylak · 5 Yedek · 10 İlk 11 · 20 Kaptan · 35 Yıldız · 50 Efsane.
- **Rozetler (15):** ilk hikaye, ilk final, 7/30/100 gün seri, 100/500/1000 doğru, 5 kusursuz quiz, ilk Guess çözümü, tek soruda Guess, her branşta 1 paket, 3 sezon kupası, ilk mağaza alımı, tüm hataları telafi.
- **Ayarlar:** dil (TR/EN/DE), bildirimler, haptik, Görsel Kaynakları, gizlilik, hesabı sil.

## 6. Genel sistem içeriği

### Günlük görev havuzu (10 tip, günde 3'ü seçilir)
1 hikaye oku · 1 quiz tamamla · muhabire 1 soru sor · 5 doğru cevap · 1 bonus soru · 1 hatayı telafi et ·
kusursuz quiz · favori branştan 1 quiz · Legend'da 3 doğru · Guess tahmini gönder.

### Ekonomi
| Kazanç | ⭐ | XP |
|---|---|---|
| Hikaye | — | 10 |
| Bonus soru | 5 | 5 |
| Quiz paketi (kusursuz) | 10 / 15 / 25 | 5 × doğru |
| Arena finali | 50 (sezon finali 100) | 5 × doğru |
| Guess çözümü | 20 + 5 × kalan soru | 30 |
| 3 günlük görev | 15 | 20 |

Pro: yıldız 1,5×. Mağaza: Seri Dondurma 50 · Seri Tamiri 120 · 2x XP 80 · %50 Joker 30 · Pas Jokeri 25.

### Metinler (3 dilde)
- Arayüz metinleri ARB dosyalarında: `lib/l10n/app_tr.arb`, `app_en.arb`, `app_de.arb`.
- Karşılama akışı: 3 ekran + dil + branş seçimi.
- Bildirimler: 8 şablon. Boş durum / hata metinleri.
- Muhabir sabit replikleri: karşılama, ret (üslup), ret (kapsam dışı), ret (harf/isim), **tek soru uyarısı**, hak bitti, tebrik — her biri 3 varyasyon.

## 7. Çeviri hattı (TR → EN, DE)
1. Türkçe içerik doğrulanıp kilitlenir.
2. AI ile EN ve DE taslak çeviri (spor terminolojisi sözlüğüyle: "Şampiyonlar Ligi" → "Champions League" / "Champions League", "seri" → "streak" / "Serie").
3. Anadili konuşan bir kişinin okuması (en az örneklem: her paketten 2 soru, tüm hikayeler, tüm arayüz).
4. Uzunluk kontrolü — Almanca metinler ~%30 uzun; arayüz taşma testi DE ile yapılır.
5. İçerik dosyaları dil alanlı: `"question": {"tr": "…", "en": "…", "de": "…"}`.

## 8. Görsel varlıklar
Gerçek fotoğraflar: **[image-plan.md](image-plan.md)**.
Özgün çizim olarak kalanlar: uygulama ikonu, muhabir Deniz (3 poz, kurgusal), gizemli sporcu silüetleri,
avatar/formalar, rozet ikonları, App Store ekran görüntüleri (sporcu fotoğrafı içermez).

## 9. İçerik formatı ve üretim hattı

**Depolama (uygulandı, Faz 0):** `assets/content/` altında JSON — şu an `chapters.json`, `questions.json`, `quizzes.json`, `images.json`; yükleyici `lib/data/content.dart`. Planlanan ek dosyalar: `chapters.json`, `stories/<id>.json`,
`questions/<sport>.json`, `quizzes.json`, `trending.json`, `athletes_index.json`, `images.json`,
`badges.json`, `daily_tasks.json`. Guess dosyaları uygulamaya gömülmez (yalnız sunucu).

**Soru şeması:**
```json
{
  "id": "fb-ucl-0001",
  "sport": "futbol",
  "topic": "sampiyonlar-ligi",
  "difficulty": "rookie",
  "question": {"tr": "…", "en": "…", "de": "…"},
  "options": {"tr": ["…","…","…","…"], "en": ["…"], "de": ["…"]},
  "answer": 1,
  "explanation": {"tr": "…", "en": "…", "de": "…"},
  "source": "https://…",
  "image_id": null,
  "valid_until": null
}
```

**Kontrol:** her içerik değişikliğinden sonra `dart run tool/validate_content.dart` (hata varsa çıkış kodu 1; uyarılar Faz 1 hedeflerini gösterir: kelime sayısı, fotoğraf, final soru sayısı).

**Adımlar:** taslak → 2 kaynakla doğrulama → editör → görsel eşleme (lisanslı) → EN/DE çeviri →
JSON + `tool/validate_content.dart` → uygulama içi gözden geçirme.

**Haftalık kapasite hedefi:** 150 soru + 10 hikaye + 15 Guess dosyası + 35 görsel; çeviri bir hafta arkadan gelir.
