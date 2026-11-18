# AI Analiz — Video ile Teknik Analiz Planı

Son güncelleme: 2026-11-18 · Durum: **plan (onay bekliyor)** · Sahibi: ürün kararı kullanıcıda

## 0. Karar özeti

| # | Karar | Not |
|---|---|---|
| 1 | Alt bardaki **Tahmin** sekmesi → **AI Analiz** olur | Sekmeler: Arena · Trivia · **AI Analiz** · Profil |
| 2 | **Tahmin (Guess) Trivia'nın içine taşınır** | Trivia'nın en dikkat çeken bölümü: üstte büyük "Gizemli Sporcu" kartı. Mantık, 4 katmanlı koruma ve tek soru kuralı aynen kalır |
| 3 | AI Analiz: kullanıcı kendi hareketinin videosunu yükler → yapay zekâ teknik rapor çıkarır | Örn. frikik, penaltı, uzaktan şut, serbest atış, servis |
| 4 | Model: **Gemini API** (video anlama) | Anahtar **asla uygulamada değil**; istek bizim sunucumuzdan gider |
| 5 | Tüm branşlarda olacak | F1 hariç: kullanıcı bir F1 hareketi çekemez (§ 2'deki öneriye bak) |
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
| 🏎️ F1 | **Öneri:** "Reaksiyon & start" mini testi (cihazda, ışıklar söner → dokun) + sim-yarış ekran kaydı analizi (fren noktası, viraj çizgisi) | Bu branş video-hareket analizine uymaz; karar senin |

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
| Analiz | Haftada 1 | Ayda 30 |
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
| **A1** | Trivia'yı tamamla + Tahmin'i Trivia'ya taşı; alt bar: AI Analiz sekmesi (boş durum) | Testler geçer; senin UI kontrolün | 3–4 gün |
| **A2** | AI Analiz arayüzü **sahte raporla**: branş/hareket kataloğu, çekim rehberi, video çek/seç, ön kontrol, rapor ekranı, geçmiş | Uçtan uca akış sahte veriyle çalışır | 1 hafta |
| **A3** | Cihazda ölçüm: Apple Vision vücut iskeleti (Swift kanalı) → açılar; 2 hareket için (frikik, serbest atış) | Aynı videoda ölçüm tekrarlanabilir | 1 hafta |
| **A4** | Sunucu + Gemini: yükleme, ön eleme, analiz, şema doğrulama, kota, silme | Gerçek rapor; değerlendirme setinde tutarlılık ölçütleri | 1–1,5 hafta |
| **A5** | Kalite turu: hareket başına değerlendirme seti, prompt v2; diğer hareketlerin eklenmesi | § 6 ölçütleri tüm ilk sürüm hareketlerinde | 1 hafta |
| **A6** | Rıza ekranı, gizlilik metni, App Privacy, Pro kotaları, maliyet izleme | App Review kontrol listesi tamam | 3–4 gün |

Toplam ≈ 5–6 hafta. A1–A3 sunucusuz ilerler; A4 için Google Cloud/Firebase hesabı ve Gemini anahtarı gerekir
(hesabı sen açarsın; anahtarı bana değil, sunucunun gizli değişkenlerine girersin).

## 9. Açık sorular (A0)

1. F1 için: reaksiyon/start testi mi, sim-yarış ekran kaydı mı, yoksa F1 AI Analiz'de hiç olmasın mı?
2. Ücretsiz kota haftada 1 uygun mu?
3. Sunucu: Firebase önerisi uygun mu (Tahmin'in AI muhabiri de aynı sunucuya gelecek)?
4. Puanlama dili: 0–100 puan mı, yoksa yalnız seviye + rozet mi?
