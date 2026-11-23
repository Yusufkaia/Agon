# AI Analiz — Video ile Teknik Analiz Planı

Son güncelleme: 2026-11-18 · Durum: **onaylandı (2026-11-18), A1–A2 uygulanıyor** · Sahibi: ürün kararı kullanıcıda

## 0. Karar özeti

| # | Karar | Not |
|---|---|---|
| 1 | Alt bardaki **Tahmin** sekmesi → **AI Analiz** olur | Sekmeler: Arena · Trivia · **AI Analiz** · Profil |
| 2 | **Tahmin (Guess) Trivia'nın içine taşınır** | Trivia'nın en dikkat çeken bölümü: üstte büyük "Gizemli Sporcu" kartı. Mantık, 4 katmanlı koruma ve tek soru kuralı aynen kalır |
| 3 | AI Analiz: kullanıcı kendi hareketinin videosunu yükler → yapay zekâ teknik rapor çıkarır | Örn. frikik, penaltı, uzaktan şut, serbest atış, servis |
| 4 | Model: **Gemini API** (video anlama) | Anahtar **asla uygulamada değil**; istek bizim sunucumuzdan gider |
| 5 | Futbol, basketbol, tenis, voleybol | **F1 yok** (karar 2026-11-18) |
| 7 | Puan **0–100** + derin, videoya özgü, şaşırtıcı yorum | § 3b rapor derinliği kuralları |
| 8 | Ücretsiz: **ayda 1 analiz**; Pro: ayda 30 | Pro'yu inşa ediyoruz ama ücretsiz yol da kodlanır ve test edilir |
| 9 | Sunucu: **Firebase** | Auth + App Check + Storage + Functions/Cloud Run; Tahmin'in AI muhabiri de aynı yerde |
| 6 | Arena içerik üretimine **ara verildi** | Sezon 1–2 bitti (30/150 hikaye); Sezon 3'ten devam edilecek |

## 1. Kullanıcı akışı

```
AI Analiz sekmesi
 ├─ Branş seçimi (Futbol · Basketbol · Tenis · Voleybol · …)
 │   └─ Hareket seçimi (Futbol → Frikik · Penaltı · Uzaktan şut · Kafa vuruşu · Orta)
 │        ├─ Çekim rehberi: açı, mesafe, süre, örnek kare (animasyonlu şema)
 │        ├─ Video: kamerayla çek / galeriden seç (3–15 sn)
 │        ├─ Ön kontrol (cihazda): süre, çözünürlük, gövde görünüyor mu, tek kişi mi
 │        ├─ Yükleme + analiz (ilerleme çubuğu, 20–60 sn)
 │        └─ Rapor
 │             ├─ Genel puan (0–100) + seviye (Başlangıç / Orta / İleri)
 │             ├─ Aşama aşama: hazırlık → yaklaşma → destek ayağı → temas → takip
 │             │    her aşamada: ✓ iyi / ⚠ geliştir + videodaki an (zaman damgası, dokununca o kareye gider)
 │             ├─ En önemli 3 düzeltme + her biri için 1 drill (alıştırma)
 │             ├─ Ölçümler (cihazda hesaplanan: diz açısı, gövde eğimi, kol açısı…)
 │             └─ Paylaş (puan kartı; video paylaşılmaz) · Tekrar dene · Geçmişle karşılaştır
 └─ Geçmiş: hareket başına puan grafiği ("Frikik: 54 → 61 → 68")
```

## 2. Branş × hareket kataloğu (ilk sürüm)

Katalog bir JSON dosyasında tutulur (`assets/content/analysis_skills.json`): her hareket için ad (TR/EN/DE),
çekim rehberi, aşamalar, değerlendirme ölçütleri (rubric) ve ölçülecek açılar. Yeni hareket eklemek = JSON + prompt şablonu, kod değişmez.

| Branş | Hareketler (ilk sürüm) | Sonra |
|---|---|---|
| ⚽ Futbol | Frikik · Penaltı · Uzaktan şut · Kafa vuruşu · Orta | Pas, top sürme, kaleci çıkışı |
| 🏀 Basketbol | Serbest atış · Üçlük (jump shot) · Turnike · Ribaunt sıçrayışı | Crossover, pas |
| 🎾 Tenis | Servis · Forehand · Backhand | Vole, smaç |
| 🏐 Voleybol | Servis (float / jump) · Smaç · Manşet · Parmak pas | Blok |

## 3. Teknik mimari

```
iPhone (Flutter)                          Sunucu (bizim)                        Google
────────────────                          ──────────────                        ──────
1. Video çek/seç
2. Cihazda: kırp (≤15 sn), 720p'ye sıkıştır,
   Apple Vision ile vücut iskeleti
   (eklem noktaları, kare kare) → açılar
3. Yükleme izni iste ────────────────▶  4. Kota + abonelik kontrolü, App Check
                     ◀── imzalı URL ──     (kimlik + istek sayısı)
5. Videoyu depoya yükle (imzalı URL)
6. "Analiz et" (hareket id + açılar) ──▶ 7. Gemini'ye: video + hareket rubric'i ──▶  Gemini (video anlama)
                                           + cihaz ölçümleri + JSON şeması          yapılandırılmış JSON
                                        8. Yanıtı doğrula (şema, aralık, dil) ◀──
                                           video 24 saat içinde silinir
9. Raporu göster ◀────────── rapor ───
```

**Neden hibrit (cihaz + Gemini):** Görsel dil modelleri "neyin yanlış olduğunu" anlatmada iyi, ama açı/hız gibi
sayıları gözle tahmin eder ve tutarsız olabilir. Sayısal ölçümleri cihazda Apple Vision'ın vücut iskeleti
tespitiyle (ücretsiz, çevrimdışı, hızlı) hesaplayıp Gemini'ye **veri olarak** veriyoruz; Gemini yorumu ve
koçluğu yapıyor. Böylece rapordaki sayılar ölçüme dayanır, aynı video iki kez yüklenince puan oynamaz.

**Gemini kullanımı**
- Video, Gemini'nin dosya yükleme yoluyla (ya da küçükse doğrudan) gönderilir; çıktı **JSON şemasıyla zorunlu** (structured output) — serbest metin yok.
- İki adım: (a) ucuz/hızlı modelle **ön eleme** ("bu video gerçekten bir {hareket} denemesi mi, tek kişi mi, uygunsuz içerik var mı?"), (b) uygunsa analiz.
- Model seçimi ve fiyatlar yazım gününde doğrulanacak (hızlı/ucuz sınıf varsayılan, derin analiz Pro'da daha güçlü model).
- Prompt'lar sürümlü (`analysis_prompts/v1/frikik.md`); rapor hangi prompt sürümüyle üretildiğini taşır.
- Anahtar yalnız sunucuda; uygulama sunucuya App Check + kullanıcı kimliğiyle gelir.

**Sunucu:** Tahmin'deki AI muhabir için planlanan sunucu ([guess-backend.md](guess-backend.md)) ile **aynı sunucu**.
Öneri: Firebase (Auth + App Check + Cloud Storage) + Cloud Run/Functions — Gemini ile aynı ekosistem, kurulum hızlı.

**Rapor şeması (özet)**

```json
{
  "skill": "football.free_kick", "prompt_version": "v1",
  "valid": true, "reject_reason": null,
  "score": 68, "level": "intermediate", "confidence": 0.8,
  "phases": [
    {"id": "approach", "verdict": "good", "t": 1.2, "note": {"tr": "…"}},
    {"id": "plant_foot", "verdict": "improve", "t": 2.0, "note": {"tr": "…"}}
  ],
  "top_fixes": [{"title": {"tr": "…"}, "why": {"tr": "…"}, "drill": {"tr": "…"}}],
  "metrics": {"knee_angle_contact": 142, "trunk_lean": 18}
}
```

## 3b. Rapor derinliği — "gerçekten beni izlemiş" hissi

Puan tek başına sıkıcıdır; kullanıcıyı şaşırtan şey, rapordaki her cümlenin **kendi videosuna ait** olmasıdır.
Kurallar (prompt + sunucu doğrulaması + cihaz ölçümüyle zorlanır):

1. **Kanıtsız yorum yok.** Her tespit bir **zaman damgası** (sn) ve/veya bir **ölçüm** taşır. Dokununca video o kareye gider.
   Sunucu, kanıtı olmayan maddeyi rapordan atar.
2. **Kalıp söz yasak.** "Harika iş!", "biraz daha çalış" gibi genel cümleler yasak listesinde; hareketin adıyla, vücut
   bölümüyle ve sonucuyla konuşulur.
3. **Neden → sonuç → düzeltme zinciri.** Örn. "Destek ayağın topun ~25 cm gerisinde (1,8 sn) → gövde geriye yatıyor
   (eğim 21°) → top kalenin üstüne kaçıyor. Düzeltme: destek ayağını topun yanına bas."
4. **Kanca cümlesi.** Raporun başında tek cümlelik, en şaşırtıcı bulgu ("Topa vurduğun an başın kalkmış: gözün topta değil kalede.").
5. **Vuruş/atış profili (arketip).** Her harekette 4–6 profil: frikikte "Güç vurucusu / Plase ustası / Falso sanatçısı /
   Knuckleball denemesi"… Kullanıcı hangi profile yakın olduğunu ve o profilin güçlü yanını öğrenir.
6. **Ölçüm vs hedef aralığı.** Diz açısı, gövde eğimi, kol açısı, yaklaşma adımı, ritim (sn) — senin değerin, hedef
   aralığı ve farkı çubukla gösterilir (cihazdaki Apple Vision ölçümü; Gemini yalnız yorumlar).
7. **Görmediğini uydurmaz.** Top kadraj dışındaysa "topun uçuşu görünmüyor" der; güven düşükse raporda güven etiketi görünür.
8. **İlerleme hafızası.** Önceki denemeyle karşılaştırır: "Geçen denemeye göre diz açın 12° açıldı, puanın +7."
9. **Mikro ayrıntılar.** Bakış/baş pozisyonu, serbest kolun dengesi, son adım uzunluğu, ritim — çoğu kullanıcının
   hiç düşünmediği şeyler; şaşırtan kısım burası.
10. **Drill'ler somut.** Her düzeltmeye bir alıştırma: tekrar sayısı, süre, ne hissetmesi gerektiği.

Puan formülü (şeffaf): aşama puanlarının ağırlıklı ortalaması (rubric'te her aşamanın ağırlığı) ± ölçüm sapma cezası.
Rapor, puanın nereden geldiğini aşama aşama gösterir.

## 3c. Cihazda ölçüm (A3) — nasıl çalışıyor

- `ios/Runner/AppDelegate.swift` → `PoseExtractor`: video saniyede 15 kare örneklenir (en fazla 720 px), her karede
  `VNDetectHumanBodyPoseRequest`; en büyük kişinin 19 eklemi + karedeki kişi sayısı döner. Video telefondan çıkmaz.
- `lib/features/analysis/pose/pose_metrics.dart`: hareket türüne göre kilit an — şut/orta: vuran ayak bileğinin en hızlı anı
  (temas), diğer bacak destek ayağı; atış/pas: bileğin en yüksek anı (bırakış); smaç/turnike/ribaund: bilek tepe noktası +
  kalça yükselmesi; servis: vuran bileğin tepe noktası (temas) + diğer elin tepe noktası (top atma); forehand/backhand/manşet:
  bileğin en hızlı anı. Aşama zaman damgaları bu anlardan türetilir.
- Ölçümler: destek dizi açısı, gövde eğimi (boyun–kalça çizgisinin dikeyle açısı), yaklaşma adımı (ayakların birbirini geçme
  sayısı), dirsek açısı (atışta: bilek omuz üstündeyken bırakış öncesi en bükük an), diz bükümü (en küçük diz açısı), bırakış süresi
  (en derin çömelme → bırakış), sıçrayış yüksekliği, temas yüksekliği (% boy).
- Sınırlar: 2B ölçüm → çekim **yandan** olmalı (rehber bunu söyler). Sıçrayış cm'si **175 cm boy varsayımıyla tahmini**
  (raporda "tahmini" yazar); kullanıcı boyu profilden girilince düzelir. Kimse algılanmazsa ya da karelerin çoğunda 2+ kişi varsa
  analiz reddedilir, hak düşmez, video silinir.
- Rapor: ölçüm hedef dışındaysa ilgili aşama "iyi" olamaz ve notuna "Ölçüm: … hedef …" eklenir; kanca cümlesi hedeften en uzak
  ölçümü seçer. Ölçülemeyen değer **asla uydurulmaz** (ölçüm yoksa Ölçümler bölümü boş kalır). Video üstünde iskelet katmanı
  (`<video>.pose.json`), rapor silinince o da silinir.

## 3d. Sunucu (A4) — nasıl çalışıyor

- Uygulama: telefonda ölç (A3) → videoyu `uploads/<uid>/` altına yükle → `analyze_video` çağır (App Check zorunlu).
- Sunucu (`server/agon_analysis/service.py`): yol sahipliği + süre (≤ 20 sn) kontrolü → **kota dolu ise modeli hiç çağırmaz** →
  Gemini (Vertex AI, video Cloud Storage adresinden, JSON şeması zorunlu, sıcaklık 0,4) → `validate.check`: her aşama tam bir
  kez, zaman damgaları video içinde, notlar ≥ 35 karakter ve kalıp söz yok, düzeltmede somut alıştırma, kanca cümlesi özgül;
  sorun varsa **bir kez** sorunlar listesiyle yeniden sorar → **puanı sunucu hesaplar** (aşama ağırlıkları; hedef dışı ölçüm
  o aşamayı ≤ 66'ya sınırlar) → kota +1 yalnız başarıda → video her durumda silinir.
- Ret nedenleri: `no_person`, `several_people`, `not_this_move`, `unsafe`, `unclear` → uygulamada kendi mesajları; hak düşmez.
- Ücretsiz analizler Flash, Pro analizler Pro modeliyle (parametre). Prompt sürümü raporda saklanır (`prompt`).

## 4. Güvenlik, gizlilik, App Store

| Konu | Kural |
|---|---|
| Üçüncü taraf yapay zekâ | Video Google'a gider: ilk kullanımda **açık rıza ekranı** (ne gönderilir, kime, ne kadar tutulur). App Review'un kişisel verinin üçüncü taraf yapay zekâyla paylaşımı kuralı bunu ister |
| Saklama | Video analizden sonra **24 saat içinde silinir**; rapor ve ölçümler kalır. Kullanıcı tüm verisini silebilir |
| Model eğitimi | Verinin eğitimde kullanılmadığı bir Gemini kullanım şekli seçilir (ücretli katman / kurumsal koşullar; yazım günü doğrulanır) |
| Yaş | 13 yaş altı video yükleyemez (yaş beyanı); çocuk görüntüsü saklanmaz |
| İçerik | Ön elemede uygunsuz/çıplaklık/şiddet → ret, video hemen silinir. Başka kişilerin yüzleri raporda/paylaşımda yok |
| Sağlık | "Tıbbi/fizyoterapi tavsiyesi değildir" notu; sakatlık riskli hareket uyarısı genel düzeyde |
| Paylaşım | Yalnız puan kartı paylaşılır; video paylaşma özelliği yok |
| Gizlilik etiketi | App Store "App Privacy": video + kullanım verisi, işleme amacı: uygulama işlevi |

## 5. Ücretsiz / Pro

Maliyet video süresine bağlı olduğu için **kota şart**. Öneri (sayılar `Entitlements`'ta, ekrana gömülmez):

| | Ücretsiz | Agon Pro |
|---|---|---|
| Analiz | **Ayda 1** | Ayda 30 |
| Rapor | Puan + 1 düzeltme | Tam rapor, aşamalar, drill'ler, ölçümler |
| Geçmiş / ilerleme grafiği | Son 3 | Sınırsız |
| Karşılaştırma (önceki denemeyle yan yana) | — | ✓ |

Hedef: analiz başına sunucu + Gemini maliyeti, Pro aylık gelirinin küçük bir kısmında kalsın; beta'da gerçek maliyet ölçülüp kota ayarlanır.

## 6. Kalite: "rapor doğru mu?"

- **Değerlendirme seti:** hareket başına ~15 video (iyi / orta / kötü), bir antrenörün verdiği puan ve notlarla. Her prompt değişikliğinde set yeniden koşulur.
- **Tutarlılık:** aynı video 3 kez → puan farkı ≤ 5.
- **Ret doğruluğu:** alakasız videolar (yürüyüş, kedi, boş saha) %100 reddedilmeli.
- Yanıt şemaya uymazsa bir kez yeniden denenir, yine uymazsa kullanıcıya "analiz edilemedi" (kota düşmez).

## 7. Trivia'ya Tahmin'in taşınması

Trivia ekranının yeni sırası:

1. **Gizemli Sporcu (Tahmin)** — en üstte büyük kart: "Bugünün dosyası", kalan soru hakkı, seri. Dokununca mevcut Tahmin ekranı açılır (sekme yerine sayfa).
2. Öne çıkan quiz (hero) · hızlı eylemler (Günlük, Hatalarım, Quiz Geçmişi)
3. Sana özel · Kategoriler

Kod: `GuessScreen` sekmeden çıkıp `IosUi.page` ile açılır; `guess_settings_sheet`, `message_guard`, `guess_controller` değişmez.
Alt barın üçüncü sekmesi `AiAnalysisScreen` olur (Swift tarafındaki Liquid Glass bar da güncellenir). Yerelleştirme anahtarı `tabGuess` → `tabAnalysis`.

## 8. Fazlar

| Faz | İçerik | Bitiş ölçütü | Süre (tahmini) |
|---|---|---|---|
| **A0** | Bu planın onayı; F1 kararı; kota sayıları | Kararlar § 0'a işlendi | — |
| **A1** ✅ | Trivia'yı tamamla + Tahmin'i Trivia'ya taşı; alt bar: AI Analiz sekmesi | 2026-11-18: Gizemli Sporcu kartı, çalışan quiz araması, sekme değişti | — |
| **A2** ✅ | AI Analiz arayüzü **örnek raporla**: 16 hareketlik katalog, çekim rehberi, video çek/seç, süre kontrolü, izin ekranı, aylık kota (ücretsiz/Pro), rapor ekranı, geçmiş, silme | 2026-11-18: uçtan uca çalışır; örnek raporlar cihazda, deterministik, TR/EN (DE şimdilik EN) | — |
| **A3** ✅ | Cihazda ölçüm: Apple Vision vücut iskeleti (Swift kanalı `agon/pose`) → açılar ve kilit anlar; **16 hareketin hepsi** | 2026-11-18: sentetik iskelet testleri geçiyor; gerçek videoda cihaz testi kullanıcıda | — |
| **A4** ✅ | Sunucu + Gemini: yükleme, ön eleme, analiz, şema doğrulama, kota, silme | 2026-11-23: **canlıda** (`agon-app-bcc57`, `analyze_video` europe-west1; ücretsiz `gemini-3.8-flash`, Pro `gemini-3.1-pro-preview`). İlk gerçek raporlar simülatörde alındı; analiz başına token/süre Cloud Logging'de (`gemini_usage`) | — |
| **A5** 🟡 | Kalite turu: hareket başına değerlendirme seti, prompt v2; diğer hareketlerin eklenmesi | 2026-11-23: **prompt v2** canlıda (puan ölçeği, sporcu tespiti, çekim kontrolü, hareket başına hata listesi `server/agon_analysis/faults.py`, ölçümsüz güven ≤ 0,75). Laboratuvar `server/tools/lab.py`: tutarlılık farkı 0–2 (hedef ≤ 5), yanlış hareket 2/2 reddedildi. Kalan: gerçek videolardan değerlendirme seti (hareket başına iyi/orta/kötü), gerçek iPhone'da ölçümlü deneme | 1 hafta |
| **A6** | Rıza ekranı, gizlilik metni, App Privacy, Pro kotaları, maliyet izleme | App Review kontrol listesi tamam | 3–4 gün |

Toplam ≈ 5–6 hafta. A1–A3 sunucusuz ilerler; A4 için Google Cloud/Firebase hesabı ve Gemini anahtarı gerekir
(hesabı sen açarsın; anahtarı bana değil, sunucunun gizli değişkenlerine girersin).

## 8b. Laboratuvar bulguları (2026-11-23, 2 yapay zekâ videosu)

| Bulgu | Önlem (v2) |
|---|---|
| Ölçüm yokken model güveni 0,95 diyordu | Sunucu sınırı: ölçümsüz ≤ 0,75; her çekim sorunu −0,1; en az 0,3 |
| Flash, serbest atışta bırakış anındaki sıçramayı kaçırdı (Pro yakalamıştı) | Hareket başına "yaygın hatalar" listesi prompt'a eklendi → Flash 3,8 sn'deki sıçramayı yakaladı, bırakış puanı 70 |
| Kanca cümleleri övgüye kaydı ("kusursuz", "derslik") | Kanca önce geliştirilecek bir bulgu; abartı sözcükler yasak |
| Kalabalık sahnede (baraj, kaleci) kimin analiz edildiği belirsizdi | `subject` alanı: model sporcuyu tarif eder; diğer kişiler normal |
| Yanlış hareket (basket videosu → frikik) | `not_this_move` ile reddedildi; hak düşmez |
| Maliyet (ölçüldü) | Flash ≈ 1,2 ¢ (1 Ocak 2027'den sonra ≈ 2,4 ¢), Pro ≈ 5 ¢; süre Flash 17–22 sn, Pro 41 sn |

Açık konu: cihazdaki "kalabalık" reddi (karelerin yarısından çoğunda 2+ kişi) frikik/penaltı gibi barajlı ya da
kalecili çekimleri reddeder. Gerçek iPhone denemesinde görülecek; gerekirse kural "sporcu en büyük kişi değilse" diye gevşetilir.

## 9. A0 kararları (2026-11-18, kullanıcı onayı)

1. F1 AI Analiz'de **yok**.
2. Ücretsiz **ayda 1** analiz (Pro ayda 30). Pro inşa ediliyor; ücretsiz yol da kodlanıp testle doğrulanır.
3. Sunucu **Firebase**.
4. **0–100 puan** + § 3b'deki derin, videoya özgü yorumlar.
