# Agon: Sports Trivia & AI

Oyunlaştırılmış spor bilgi yarışması — iOS için Flutter. Kullanıcıyla Türkçe konuş.

## Önce bunları oku
- [docs/launch-roadmap.md](docs/launch-roadmap.md) — mevcut durum, fazlar, yapılacaklar (**güncel tut**: biten maddeyi işaretle)
- [docs/content-plan.md](docs/content-plan.md) — alınan kararlar (§ 0), içerik hedefleri, formatlar, çeviri hattı
- [docs/pro-vs-free.md](docs/pro-vs-free.md) — Agon Pro / ücretsiz farkları (kodda `lib/state/entitlements.dart`)
- [docs/image-plan.md](docs/image-plan.md) — gerçek fotoğraflar: kabul edilen lisanslar, kişilik hakkı kuralları, atıf, toplama hattı
- [docs/experience-plan.md](docs/experience-plan.md) — Arena okuma akışı, arka planlar, efektler, görsel teslimi (D1–D5)
- [docs/guess-backend.md](docs/guess-backend.md) — AI muhabir sunucu sözleşmesi, 4 koruma katmanı, tek soru kuralı
- [docs/android/README.md](docs/android/README.md) — Android APK: kararlar, kurulum, yayın, ilerleme raporu
- [docs/ai-analysis-plan.md](docs/ai-analysis-plan.md) — **AI Analiz**: kullanıcı videosundan teknik rapor (Gemini + cihazda Apple Vision), fazlar A0–A6

## Nerede kaldık (2026-11-18)
- D1–D5 ve Faz 0 tamam. **Karar (2026-11-18): her branştan 30 hikaye = 150** (en ünlü/unutulmaz anlar), 50 bölüm × 3 hikaye, 10 sezon; liste `docs/story-roster.md`. Fotoğraf önceliği: **sporcu > an > mekân > manzara**.
- Yazılı: Sezon 1–2 = Bölüm 1–10 (30 hikaye). Taslak iskelet: kalan 120 hikaye (özet/plan var, metin yok). 193 soru, 10 paket, 9 Tahmin kartı. `tool/images/wanted.json` ~420 fotoğraf.
- Fotoğraf: ağ yalnız kullanıcının terminalinde çalışır (sandbox Wikimedia'yı engelliyor); `run_in_terminal` ile `python3 tool/images.py auto`. Seçimleri `tool/images/review.md`'den kullanıcı kontrol eder. 253 foto bağlı (150 hikayenin 145'i, 139'unda kapak sporcu); otomatik seçimi her zaman göz kontrolünden geçir, yanlışları `tool/images/rejected.json`'a ekle. Paket ~53 MB → yayından önce CDN/istek üzerine indirme kararı gerekir.
- Doğrulama: `python3 tool/wiki.py check|extract` (terminalde); hikaye yazmadan önce kaynak metnini indir, olguları karşılaştır. Hakan Şükür içerikte yer almaz (kullanıcı kararı).
- Şu an **Pro sürüm** inşa ediliyor: `Entitlements.devUnlockAll = true`. Görsel/UI testlerini kullanıcı yapar.
- **Yön değişikliği (2026-11-18):** Arena içerik üretimi Sezon 2 sonunda **durduruldu** (30/150). **A0–A2 tamam:** sekmeler Arena · Trivia · **AI Analiz** · Profil; Tahmin Trivia'nın en üstündeki "Gizemli Sporcu" kartından sayfa olarak açılır. AI Analiz şu an `SampleAnalysisService` ile cihazda **örnek rapor** üretir (ekranda "ÖRNEK RAPOR"); **A3 tamam:** Apple Vision ile cihazda iskelet + açı ölçümü (`agon/pose` kanalı, `lib/features/analysis/pose/`; ölçüm asla uydurulmaz). **A4 canlıda (2026-11-23):** Firebase projesi `agon-app-bcc57`, paket kimliği `com.yusufkaya.agon`, fonksiyon `analyze_video` (europe-west1); parametreler `server/.env.agon-app-bcc57`. Deploy: `FUNCTIONS_DISCOVERY_TIMEOUT=60 firebase deploy --only functions` (terminalde). Simülatörde App Check için `zsh tool/app_check_debug_token.sh` bir kez → `flutter run --dart-define-from-file=.dev/app_check.json` (`.dev/` git dışı). Simülatörde Apple Vision vücut pozu çalışmaz ("Unable to setup request"); simülatör derlemesi iskeleti Mac'ten alır: önce terminalde `python3 tool/sim_pose.py` (127.0.0.1:8765, aynı Vision isteği Mac'te). Gerçek iPhone'da etkisi yok. **A5 sürüyor:** prompt v2 + `server/agon_analysis/faults.py`; prompt değişince `server/tools/lab.py` ile test et (docs/ai-analysis-plan.md § 8b). Katalog değişirse `server/analysis_skills.json`'a da kopyala (test yakalar). İçeriğe dönüldüğünde: Sezon 3 (Bölüm 11–15). Hikaye akışı: `content_src/stories/sN_chX.json` yaz → `python3 tool/apply_stories.py <dosya>`; kaynaklar `tool/wiki.py extract|raw @liste` (raw = skor tabloları). Fotoğraf: `images.py auto --story a,b,c` → göz kontrolü → `images.py review`. Karar: fotoğraflar Faz 4'te On-Demand Resources'a taşınacak.

## Proje bilgisi
- Flutter 3.50 (Homebrew). Ana hedef iOS; **Android APK** (ders teslimi) `docs/android/` altında: ML Kit iskelet (`android/.../pose/PoseExtractor.kt`, iOS'la aynı `agon/pose` formatı), imzalı APK `zsh tool/android/build_apk.sh` → `dist/android/` (git dışı, GitHub Releases). Android'de değişiklik → `docs/android/RAPOR.md`'ye kayıt. Material importu `package:material_ui/material_ui.dart` (`flutter/material.dart` değil).
- **Yerelleştirme:** ARB dosyaları `lib/l10n/app_{tr,en,de}.arb` (kaynak: TR). `flutter gen-l10n` ile üretilir. `main.dart` içinde delegeler **elle** verilir (material_ui + cupertino_ui); üretilen `localizationsDelegates` listesini kullanma — bottom sheet ve TextField'ları bozar.
- Yeni metin = 3 ARB dosyasına birden ekle. Ekranlarda `context.l10n` (`lib/core/l10n.dart`).
- Durum: Riverpod (`lib/state/`). Hepsi kalıcı (shared_preferences): ayarlar, oyuncu (`player.v1`), hatalar (`mistakes.v1`), geçmiş (`history.v1`). Şema değişirse `fromJson` toleranslı kalmalı; kırıcı değişiklikte anahtar sürümünü artır. Gün dönümü `PlayerController.rollover()` (testte `PlayerController.clock`).
- İçerik: `lib/data/content.dart` (`Content.chapters/heroes/forYou/question(id)`), JSON'u düzenledikten sonra `dart run tool/validate_content.dart`. Testlerde `loadBundledContent()` (`test/helpers.dart`).
- Branşlar: `SportType` enum (`lib/data/models.dart`). Arena ve Guess filtreleri bunun üzerine kurulu.
- Alt bar: Swift platform görünümü (`ios/Runner/AppDelegate.swift`, `UIGlassEffect`) ↔ `lib/core/widgets/liquid_glass.dart`.
- Arayüz fotoğrafları (Trivia paketleri, branş/hareket kartları, Gizemli Sporcu): `tool/ui_photos.py sheets|pick|crop` → göz kontrolü → `tool/ui_crops.py` ile kırpma önizlemesi (image-plan.md § 6c). Kartlar `PhotoTile`/`PhotoGrid` (`lib/core/widgets/photo_tile.dart`).
- Fotoğraflar: `python3 tool/images.py search|fetch|build` → `assets/images/photos/` (WebP varyantları) + `assets/content/images.json` (main'de `ImageCredits.load()`). Ekranda `AgonImage` / `CreditedPhoto`; asla `Image.asset` ile ham fotoğraf. Kaynaklar `assets_src/images/` (pakete girmez). Commons'a erişim sandbox'ta engellenebilir.
- Arka planlar: `SceneBackground` / `ScrollScene` / `TacticBackground(set:)` (`lib/core/scene/`). Yeni ekran = uygun `FigureSet`.
- Efektler: `lib/core/fx/` (`FxBurst`, `FxFly` + `FxTargets`, `TrophyOverlay` sıralı, `ProWave`, `StampIn`, `ShakeX`, `RollingNumber`, `IgniteOnIncrease`). Her efekt `Fx.reduced(context)`'e uyar.
- iOS UI: `IosUi.confirm/alert/page/zoom` (`lib/core/ios_ui.dart`); `MaterialPageRoute` ve SnackBar kullanma.
- Guess istemci filtresi ve tek soru kuralı: `lib/features/guess/moderation/message_guard.dart`. **Sunucu (G1, canlı):** `server/agon_guess/` + `server/guess_athletes.json` (gizli sporcular yalnız burada; uygulamaya asla girmez), fonksiyonlar `guess_case/ask/submit/search`; muhabir istemi değişince `server/tools/guess_lab.py` ile isim sızıntısı testi. Dosyalar (G2, 60 sporcu) `server/tools/dossiers_g2.py` ile üretilir, `server/tools/check_dossiers.py` ile kaynağa karşı denetlenir. Deploy filtresi codebase'li: `--only functions:agon:guess_ask`. Uygulama `FirebaseReporterService` kullanır (G3); sahte muhabir yalnız `test/fakes/`.
- AI Analiz: katalog `assets/content/analysis_skills.json` (`python3 tool/build_analysis_skills.py` ile üret; F1 yok), model `lib/data/analysis_models.dart`, durum + aylık kota `lib/state/analysis_state.dart` (`analysis.v1`, `AnalysisController.clock`), ekranlar `lib/features/analysis/`. Kota/rapor kapsamı `Entitlements.analysis*`. Rapor kuralları: docs/ai-analysis-plan.md § 3b (her yorum zaman damgası/ölçüm kanıtı taşır). Koç raporu PDF: `lib/features/analysis/report_pdf.dart` (Noto Sans gömülü, `assets/fonts/`, OFL; ücretsiz plan yalnız ekranda gördüğünü dışa aktarır), paylaşım `printing` ile.
- Komutlar: `flutter analyze` · `flutter test` · `dart run tool/validate_content.dart` · `flutter build ios --simulator --debug`
- Git: `main`; üretilen `lib/l10n/app_localizations*.dart` repoda yok (derlemede otomatik üretilir).
- Simülatörde açılıştan sonra ilk dokunuşlar bazen açılış animasyonuna gider; tekrar dokun.

## Kurallar
- `PlayerController` içinde `entitlementsProvider` okuma (döngüsel bağımlılık → çökme); `Entitlements(isPro: …)` yerelde kur.
- Kaydırılan içerikte `BackdropFilter` yok (D5); sürekli animasyon yalnız dokunulması beklenen öğede.
- Overlay'e her ekleme `Fx.insert(overlay, entry)` ile (build sırasında eklemek "setState() called during build" hatası verir). Efekti `didUpdateWidget` içinden tetikleme; post-frame'e ertele.
- Arena harita konumları yalnız `ArenaSegmentLayout`'ta; değiştirince `flutter test test/arena_layout_test.dart` (öğeler arası ≥ 10 px boşluk, tüm genişlik/durumlarda).
- Pro/ücretsiz sayılarını ekrana gömme; `Entitlements` üzerinden oku ve pro-vs-free.md'yi güncelle.
- Fotoğraf: yalnız image-plan.md § 1'deki lisanslar; her görsel `ImageCredits`'e kayıtlı ve atıflı olmalı. App Store görselleri, paywall ve reklamda tanınabilir sporcu fotoğrafı yok. Logo/arma tek başına kullanılmaz.
- Guess: sporcunun kimliği ve branşı oyun öncesi ekranda ipucu olarak gösterilmez; foto yalnız doğru tahminden sonra. Yayın sürümünde gizli sporcu verisi uygulamada olmamalı.
- Her soru/hikaye olgusu kaynaklı ve kaynak metniyle karşılaştırılmış olmalı.
- Fotoğraf sırası: o anın sporcusu > anın kendisi > stadyum > manzara.
- Hikayeler yüzeysel olamaz: kişi, mekân, tarih/dakika ve skor adıyla (content-plan.md § Anlatım derinliği; doğrulayıcı ≥ 3 `[[name:…]]` + skor + zaman ister). Her hikayeye kapak + kilit sporcu fotoğrafları (`tool/images/wanted.json`).
