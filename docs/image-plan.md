# Görsel Planı — Gerçek Fotoğraflar

Son güncelleme: 2026-11-16 · Durum: **kararlaştırıldı, uygulama başladı**

Karar: Uygulamada maçların, sporcuların ve tarihi anların **gerçek fotoğrafları**
kullanılacak. Yalnızca **ticari kullanıma ve değiştirmeye (kırpma, yeniden
boyutlandırma) izin veren**, bize yasak koymayan lisanslar kabul edilir.

## 1. Kabul edilen lisanslar

| Lisans | Durum | Yükümlülük |
|---|---|---|
| Public Domain / PD-Mark / CC0 | ✅ | Yok (yine de kaynak gösterilir) |
| CC BY (2.0 / 2.5 / 3.0 / 4.0) | ✅ | Yazar + lisans + kaynak bağlantısı + "kırpıldı" notu |
| CC BY-SA (2.0 – 4.0) | ✅ | CC BY ile aynı; **değiştirilmiş görsel** de BY-SA ile paylaşılır (uygulamanın kendisi değil) |
| ABD federal hükümeti eserleri (PD-USGov) | ✅ | Yok |
| Unsplash / Pexels lisansı | ✅ (nadiren işe yarar) | Yok; gerçek sporcu çok az bulunur |
| CC BY-NC (ticari olmayan) | ❌ | Abonelikli uygulama = ticari |
| CC BY-ND (türetme yok) | ❌ | Kırpma bile türetme sayılabilir |
| "Fair use", lisansı belirsiz, sosyal medya görseli | ❌ | — |
| Getty / Imago / AP / Reuters | 💰 Opsiyonel | Ücretli; yalnızca Commons'ta bulunmayan çok kritik anlar için |

Kaynak öncelik sırası: **Wikimedia Commons → Flickr (CC BY / CC0 / resmi kurum hesapları) → Openverse aramaları → ücretli ajans (son çare)**.

## 2. Hukuki sınırlar (lisanstan bağımsız)

1. **Kişilik hakkı:** Lisans fotoğrafçının telif hakkını çözer, sporcunun görüntü hakkını değil.
   Commons'taki "personality rights" uyarısı bunu söyler. Kurallarımız:
   - Fotoğraf yalnızca **bilgi/editoryal bağlamda** kullanılır (hikaye, sonuç kartı, soru açıklaması).
   - Sporcunun Agon'u **desteklediği izlenimi** verilmez: App Store ekran görüntüsü, reklam,
     bildirim görseli, uygulama ikonu ve paywall'da **tanınabilir sporcu fotoğrafı yok**.
   - Pro satış ekranında sporcu fotoğrafı yok.
2. **Marka:** Fotoğrafta tesadüfen görünen arma/logo sorun değil; arma veya logoya **odaklanan kırpma** yapılmaz, logo tek başına grafik olarak kullanılmaz.
3. **Guess kuralı:** Sporcu fotoğrafı yalnızca **doğru tahminden sonra** sonuç kartında gösterilir (oyun öncesi ifşa yok).
4. **Hassas içerik:** sakatlık anı, kavga, yas/anma fotoğrafları kullanılmaz.

## 3. Uygulama içi atıf (zorunlu)

- Her fotoğrafın altında küçük bir **ⓘ** düğmesi: dokununca yazar, lisans, kaynak, "kırpıldı" bilgisi açılır.
- Ayarlar → **Görsel Kaynakları** ekranı: uygulamadaki tüm fotoğrafların listesi ve lisans bağlantıları.
- Atıf metni şablonu: `Foto: {yazar} · {lisans} · Wikimedia Commons (kırpıldı)`.

Kodda: `lib/data/image_credits.dart` (`CreditedImage` modeli + kayıt defteri),
`lib/core/widgets/credited_photo.dart` (ⓘ düğmeli görsel), `lib/features/settings/image_credits_screen.dart`.

## 4. Her görselin kaydı (manifest)

`assets/content/images.json` (şimdilik `lib/data/image_credits.dart` içinde):

```json
{
  "id": "maldini-portrait",
  "asset": "assets/images/commons/paolo_maldini.jpg",
  "title": "Paolo Maldini press conference in Tehran (cropped).jpg",
  "author": "Foad Ashtari",
  "license": "CC BY 4.0",
  "license_url": "https://creativecommons.org/licenses/by/4.0/",
  "source_url": "https://commons.wikimedia.org/wiki/File:Paolo_Maldini_press_conference_in_Tehran_(cropped).jpg",
  "modified": false,
  "subjects": ["athlete:paolo-maldini"],
  "usage": ["guess-result"]
}
```

Lisansı manifestte olmayan hiçbir görsel uygulamaya giremez (doğrulama betiği bunu kontrol eder).

## 5. Toplama hattı (otomasyon)

1. **Arama:** `tool/commons_fetch.py "<arama>"` → Commons API (`generator=search`, `prop=imageinfo`, `iiprop=url|extmetadata|size`).
2. **Lisans süzgeci:** `extmetadata.LicenseShortName` beyaz listede değilse otomatik ret. `Artist`, `LicenseUrl`, `AttributionRequired` alanları manifeste yazılır.
3. **İnsan kontrolü:** doğru kişi/an mı, kalite yeterli mi, hassas içerik var mı, logo odağı var mı.
4. **İşleme:** kırp (gerekirse) → WebP, uzun kenar 1200 px, ~120–200 KB. Kırpıldıysa `modified: true`.
5. **Depolama — karar (2026-11-18): Apple On-Demand Resources (ODR).** Sunucu yok, ek maliyet yok.
   - Pakette kalan: her fotoğrafın ~170 baytlık önizlemesi (`images.json`) + ilk 2 bölümün (ilk açılış) fotoğrafları.
   - Diğerleri bölüm başına bir ODR etiketiyle (`ch6`, `ch7`, …) App Store'dan iner. Kullanıcı bir bölüme yaklaşınca
     (aktif bölüm + 1 ileri) önceden istenir; inene kadar önizleme bulanık görünür. iOS yer daralınca eski etiketleri silebilir, gerekince yeniden iner.
   - Uygulama: Flutter asset'leri ODR'a giremediği için fotoğraflar `assets/images/photos/` yerine Xcode projesinde etiketli
     kaynak olarak eklenir; `AgonImage` dosyayı native kanaldan (`NSBundleResourceRequest`) ister ve `Image.file` ile gösterir.
   - Zamanı: Faz 4 (yayın hazırlığı) — içerik büyürken paket şimdilik gömülü kalır (~53 MB, 2026-11-18).
   - **Wikimedia'ya canlı hotlink yapılmaz.**
6. **Doğrulama:** `tool/validate_content.dart` — her içerik görseli manifestte var mı, lisans beyaz listede mi.

## 6. Görsel ihtiyaç listesi (yayın günü)

| Kullanım yeri | Adet | Tür |
|---|---|---|
| Arena hikayeleri (hikaye başı kapak) | ~45 (15 bölüm × 3) | maç/an/stadyum fotoğrafı |
| Arena bölüm afişleri | 15 | stadyum, pist, kort, salon |
| Guess sonuç kartı | 30 + 10 antrenman | sporcu portresi |
| Trivia paket kapakları | 40 (paylaşılabilir: ~20 özgün) | stadyum/saha/aksiyon |
| Gündem kartları | 8 | olay/turnuva atmosferi |
| **Toplam** | **~140** | ~20–25 MB (WebP) |

Commons'ta bulunamayan bir an için sıra: aynı maç/turnuvanın başka bir fotoğrafı → stadyum/mekan
fotoğrafı → branş fotoğrafı. Yine yoksa ücretli ajans değerlendirilir.

## 6b. Hikaye başına fotoğraf seti (öncelik sırası)
Her hikayede, bu sırayla aranır ve bu sırayla gösterilir:
1. **O anın sporcusu** — hikayenin kahramanı (mümkünse o dönemden; yoksa herhangi bir lisanslı portre). **Kapak bu.**
2. **Anın kendisi** — aksiyon / maç / kutlama fotoğrafı.
3. **Stadyum / salon / pist / kort.**
4. **Manzara / şehir.**

Hikaye başına 1 kapak + 2–3 galeri. Liste: `tool/images/wanted.json` (şu an ~420 fotoğraf, 150 hikaye).
Gerçek durum: tarihî maçların (1950'ler–80'ler) "an" fotoğrafları açık lisansla nadiren bulunur; o hikayelerde
sporcu portresi + mekân yeterli sayılır. Bu boşluğu kapatmanın yolları: Flickr CC arşivleri, ulusal arşivler
(kamu malı), federasyon/olimpiyat arşivleri ve — **bütçe kararı gerektirir** — editoryal lisanslı ajans (Getty/Alamy)
yalnızca en ikonik ~30–40 an için.
Ağ açıkken: `python3 tool/images.py auto` → `tool/images/review.md` (seçimleri kontrol et) → `dart run tool/validate_content.dart`.

## 6c. Arayüz fotoğrafları (2026-11-19)

Hikâye dışındaki kartlar da gerçek fotoğrafla: Trivia paketleri (`quizzes.json` → `image`, gerekirse `image_focus`),
kategori çipleri ve AI Analiz branş kartları (`sport-<branş>`), 16 hareket kartı (`analysis_skills.json` → `image`,
`image_focus`), Gizemli Sporcu kartı (`mystery-interview`).

- Seçim **göz ile**: `python3 tool/ui_photos.py sheets [id…]` numaralı aday sayfaları üretir (yalnız § 1 lisansları) →
  bakılıp `pick id=N` (başka sayfadan: `id=diğerId:N`) → `python3 tool/images.py build`.
- Kırpma kontrolü: `python3 tool/ui_crops.py` → `tool/cache/ui/crops.jpg` (her fotoğraf kartının oranında ve odağında).
- **Gizemli Sporcu fotoğrafında yüz yok:** muhabir mikrofonu ve iki gövde görünür; kaynak `CROPS` ile üstten kırpılır
  (`modified: true`, atıfta "kırpıldı"). Kart her dosyada aynı ve sporcunun kimliğine ipucu vermez; futbol sahası arka
  planı yalnız kullanıcı isteğiyle seçildi.
- Reddedilenler (`rejected.json`): ör. "Türk sporunun zirveleri" için çıkan *Letonya'nın Türkiye'yi eleyip kutladığı* kare.
- Test: `test/photo_cards_test.dart` — her kartın fotoğrafı kayıtlı/atıflı; küçük ekran ve büyük yazıda taşma yok.

## 7. Uygulamaya giren ilk örnekler

| Dosya | Yazar | Lisans | Kullanım |
|---|---|---|---|
| `istanbul_ataturk_olympic_stadium.jpg` | Валерий Дед | CC BY 3.0 | Arena · İstanbul Mucizesi |
| `paolo_maldini.jpg` | Foad Ashtari | CC BY 4.0 | Guess sonuç kartı (sahte dosya #14) |
