# Deneyim Fazları (Faz 0'dan önce)

Son güncelleme: 2026-11-18 · Durum: **D1–D5 uygulandı** (görsel/UI kontrolü kullanıcıda)

Kullanıcının 2026-11-18 istekleri: Arena'da kısa özet → isteğe bağlı detaylı okuma (ücretsizde 1 🔑),
2–3 ek fotoğraf, renkli vurgular, dallanan sorular; ekran ve kaydırmaya göre değişen arka planlar;
iOS standardında uyarılar; patlama/sevinç/ışıltı efektleri; akıcı geçişler; düşük GPU yükü;
yüksek kalitede ama düşük MB görseller.

Zaten yapılan (2026-11-18): yanlış tahmin sonrası bekleme **kaldırıldı**.

Mevcut temel (Antigravity'de eklenenler): `AppToast` / `AppHud` (Dynamic Island tarzı bildirim),
`CelebrationOverlay` (konfeti), `SunburstRays`, `ShimmerGlow`, `PulsingGlow`, `SpringButton`.
Bunlar korunur ve genişletilir.

---

## D1 · Arena hikaye akışı ve anahtar ekonomisi (~4 gün)

**Akış**
1. Etaba dokun → harita üzerinde **hikaye kartı** büyüyerek açılır (Hero geçişi): kapak fotoğrafı,
   başlık, yıl, 2–3 cümlelik **kısa özet**.
2. Kartta iki seçenek:
   - **Devam et** → doğrudan etabın sorularına geçilir.
   - **Detaylı oku** → tam hikaye. Ücretsizde **1 🔑 harcanır** (iOS onay penceresiyle); Pro'da ücretsiz.
3. **Detaylı okuma ekranı:** paralaks kapak fotoğrafı, metin arasında 2–3 ek fotoğraf (kaydırmalı galeri),
   kritik yerler **renkli vurgulu** (skor = altın, dakika/tarih = turuncu, isim/takım = branş rengi,
   rekor = mor). Vurgulara dokununca küçük bir bilgi balonu açılır.
4. **Dallanan sorular:** her etaptan haritada 3–4 küçük soru düğümü dallanır; her biri hikayenin kritik
   bir anından (vurgulanan yerlerden) gelir. Sorular etabı tamamlar.

**Anahtar ekonomisi (öneri — onay gerekli)**
- Anahtar bir **cüzdan** olur: dallanan soruları bitirince +1 🔑, bonus düğümler ve günlük görevler de 🔑 verir.
- Detaylı okuma ücretsizde 1 🔑 harcar.
- Final kilidi artık **elde tutulan anahtara değil, 3 etabın tamamlanmasına** bağlanır
  (anahtar harcayan kullanıcı finalden kilitlenmesin diye).
- Pro: detaylı okuma ücretsiz (`Entitlements.freeDetailedReads`).

**İçerik formatı değişikliği:** hikaye = `summary` + `paragraphs` (vurgu işaretli, örn. `[[score:3-0]]`)
+ `image_ids` (1 kapak + 2–3 galeri) + `branch_questions` (3–4, her biri bir vurguya bağlı).
İçerik hedefleri buna göre güncellenir: ~135 hikaye fotoğrafı, ~160 dallanan soru ek olarak.

## D2 · Kaydırmaya göre değişen arka planlar (~3 gün)

**Arena:** Arka plan, yolculukta bulunduğun bölümün branşına göre değişir. Yukarı kaydırdıkça figürler
**çapraz geçişle** dönüşür ve hafif paralaks ile (içerikten yavaş) kayar:
- Futbol: kale, top, saha çizgileri, korner bayrağı, düdük
- Basketbol: pota, file, saha yayları, top, skor saati
- Formula 1: damalı bayrak, pist virajları, lastik, pit tabelası, start ışıkları
- Tenis: raket, file, kort çizgileri, top, skor tabelası
- Voleybol: file, top, blok elleri, saha
- Sezon geçişlerinde kupa, madalya, yıldız takımyıldızları; zemin rengi branş rengine çok hafif (%5–8) kayar.

**Diğer ekranlar** (aynı koyu taktik tahtası ve altın renk dili, bölüme göre değişen figürler):
- **Trivia:** soru işaretleri, kronometre, skor tabelası, kupa, şık kartları (A/B/C/D)
- **Tahmin:** mikrofon, not defteri, kamera flaşı, büyüteç, dosya klasörü, parmak izi, film şeridi
- **Profil:** forma, madalya, rozet, istatistik grafikleri, kupa dolabı

**Performans:** her figür seti bir kez vektör olarak çizilip önbelleğe alınır (`Picture`), yalnızca
kaydırma değerine göre kaydırılıp saydamlığı değiştirilir; ayrı `RepaintBoundary` katmanı. Kaydırma
sırasında içerik yeniden çizilmez.

## D3 · Efektler, geçişler, iOS uyarıları (~4 gün)

**iOS standardı:** tüm onaylar `CupertinoAlertDialog`, seçimler `CupertinoActionSheet`; kalan
SnackBar'lar `AppToast`'a taşınır; sayfa geçişleri iOS kaydırarak geri dönme hareketini destekler.

**Geçişler:** etap → hikaye kartı (Hero, fotoğraf büyür), kart → detaylı okuma (paylaşılan kapak),
sekme değişiminde hafif kayma + solma, alt sayfalar yay fiziğiyle, sayaçlar (yıldız, XP) kayarak artar.

**Efekt kataloğu (nerede ne patlar):**
| An | Efekt |
|---|---|
| Doğru cevap | Şık yeşil parlar + halka dalgası + hafif haptik |
| Yanlış cevap | Şık sarsılır + kırmızı nabız + güçlü haptik |
| Anahtar kazanımı | Anahtar ekrandan üst bara uçar, cüzdan sayacı ışıldar |
| Yıldız kazanımı | Yıldız parçacıkları "Yıldız" çipine akar, çip parlar |
| Kilit açılışı | Kilit kırılma parçacıkları + altın ışık patlaması |
| Final açıldı | Final düğümünde dönen ışınlar (Sunburst) + nabız |
| Bölüm / final bitti | Konfeti + kupa yükselişi |
| Sezon kupası | Tam ekran ışınlar + konfeti yağmuru + kupa döner |
| Seviye atlama | Tam ekran altın patlama, seviye rozeti büyür |
| Seri artışı | Alev çipi "tutuşur" (kıvılcım parçacıkları) |
| Tahmin doğru | "DOSYA ÇÖZÜLDÜ" damgası çarpar + flaş + fotoğraf bulanıktan netleşir |
| Kusursuz quiz | Sunburst + çok renkli konfeti |
| Pro'ya geçiş | Altın parıltı dalgası tüm arayüzde bir kez geçer |

**Kurallar:** aynı anda tek büyük efekt; parçacık sayısı ≤ 120; efektler bitince bellekten silinir;
iOS "Hareketi Azalt" açıksa ve Düşük Güç Modu'nda efektler sadeleşir.

## D4 · Görsel teslim hattı (~3 gün)

Hedef: yüksek kalitede görünsün, ama kullanıcı yüksek MB indirmesin.
- **Boyutlar:** her fotoğraf için 3 genişlik (480 / 828 / 1290 px), cihaz ekranına ve piksel yoğunluğuna
  göre yalnız gereken boyut seçilir. Asla orijinal çözünürlük gönderilmez.
- **Format:** WebP (kalite ~78–82); tipik boyut 60–180 KB.
- **Anında önizleme:** her görsel için ~30 baytlık **ThumbHash**; önce bulanık önizleme görünür,
  gerçek fotoğraf yumuşakça netleşerek gelir.
- **Bellek:** görseller ekrandaki boyutta çözülür (`cacheWidth`); sıradaki etabın görselleri önceden yüklenir.
- **Dağıtım:** ilk 2 bölüm uygulama paketinde; gerisi ihtiyaç anında indirilip cihazda önbelleğe alınır
  (CDN'e geçiş Faz 1 sonu).
- **Araç:** `tool/process_images` — kaynak fotoğraftan 3 boyut + ThumbHash + manifest kaydı üretir;
  lisans süzgeci image-plan.md ile aynı.

## D5 · Performans doğrulaması (~2 gün)

- Gerçek cihazda profil modu: 120 Hz'de kare süresi < 8 ms, kaydırmada takılma yok.
- Kaydırılan listelerdeki gerçek zamanlı bulanıklıklar (`BackdropFilter`, şu an Arena bölüm afişlerinde
  ve üst çiplerde) önceden hazırlanmış yarı saydam yüzeylerle değiştirilir; gerçek cam yalnızca alt barda (yerel Liquid Glass).
- Bellek bütçesi: görseller < 150 MB; efektler bittikten sonra sıfıra döner.
- Testler: efekt ve geçiş widget testleri, Almanca taşma testleri, Hareketi Azalt modu testi.

---

## Uygulama notları (2026-11-18)

| Faz | Durum | Not |
|---|---|---|
| D1 | ✅ | `story_card.dart`, `story_screen.dart`, `highlighted_text.dart`, `quick_question_sheet.dart`, `data/story_markup.dart`; anahtar cüzdanı `PlayerState.keyWallet`. Dallanan sorular **haritada** etap yanında yelpaze şeklinde. Final kilidi = 3 etap tamamlandı. Bonus doğruysa +1 🔑, 3 günlük görev +1 🔑. |
| D2 | ✅ | `core/scene/scene_background.dart`: 15 figür seti + çizgi motifleri, `Picture` önbelleği, paralaks, çapraz geçiş. Arena branşa, Trivia/Tahmin/Profil kaydırma bantlarına göre değişir; ikincil ekranlar sabit tema. |
| D3 | ✅ | `core/ios_ui.dart` (Cupertino onay/uyarı, iOS sayfa geçişi, yakınlaşan kart), `core/fx/` (patlama, uçan ödül, damga, sarsılma, kayan sayaç, alev tutuşması, kupa/seviye ekranı sırası, Pro dalgası). Sekmeler arası solma+kayma. Hareketi Azalt + Düşük Güç Modu (`agon/device` kanalı) efektleri kapatır. |
| D4 | ✅ | `tool/images.py` (search/fetch/build) → `assets/images/photos/*_w{480,828,1290}.webp` + `assets/content/images.json`. ThumbHash yerine ~170 baytlık WebP önizleme (Dart ThumbHash paketi eski SDK'ya bağlı). `AgonImage`: ekran genişliğine göre varyant, `ResizeImage` ile ekran boyutunda çözme, önizlemeden yumuşak geçiş, sonraki etap kapakları önceden yüklenir. Uzaktan indirme + cihaz önbelleği Faz 1'de (CDN). |
| D5 | ✅ | Kaydırılan alanlardaki tüm `BackdropFilter` kaldırıldı (bölüm afişleri, üst çipler); yalnız animasyonlu düğümler ve arka plan ayrı `RepaintBoundary`. Hareketsiz durumda sürekli animasyon yok (yalnız dokunulacak etap nabız atar). Testler: `test/experience_test.dart`. **Cihazda 120 Hz profil ölçümü kullanıcıya bırakıldı.** |

**Açık kalanlar**
- Bölüm 1 için yalnız 1 hikaye fotoğrafı var: bu oturumda Wikimedia Commons'a ağ erişimi kapalıydı. Ağ açıkken:
  `python3 tool/images.py search "Camp Nou"` → `python3 tool/images.py fetch "File:…" --id camp-nou` → `python3 tool/images.py build`, sonra hikayenin `imageIds` listesine ekle.
- `assets_src/images/` (büyük kaynaklar) uygulamaya girmez; git açılınca LFS veya dışarıda saklanmalı.

**Toplam:** ~16 iş günü (≈ 3–3,5 hafta). Ardından mevcut Faz 0'a dönülür (git, içerik JSON, kalıcı kayıt);
Faz 1 içerik hedeflerine D1'in yeni formatı (özet, vurgu, galeri, dallanan sorular) eklenir.

Önerilen sıra: **D1 → D3 → D2 → D4 → D5** (önce akış ve hissiyat, sonra görsel katmanlar, en sonda ölçüm).
