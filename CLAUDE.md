# Agon: Sports Trivia & AI

Oyunlaştırılmış spor bilgi yarışması — iOS için Flutter. Kullanıcıyla Türkçe konuş.

## Önce bunları oku
- [docs/launch-roadmap.md](docs/launch-roadmap.md) — mevcut durum, fazlar, yapılacaklar (**güncel tut**: biten maddeyi işaretle)
- [docs/content-plan.md](docs/content-plan.md) — alınan kararlar (§ 0), içerik hedefleri, formatlar, çeviri hattı
- [docs/pro-vs-free.md](docs/pro-vs-free.md) — Agon Pro / ücretsiz farkları (kodda `lib/state/entitlements.dart`)
- [docs/image-plan.md](docs/image-plan.md) — gerçek fotoğraflar: kabul edilen lisanslar, kişilik hakkı kuralları, atıf, toplama hattı
- [docs/experience-plan.md](docs/experience-plan.md) — Arena okuma akışı, arka planlar, efektler, görsel teslimi (D1–D5)
- [docs/guess-backend.md](docs/guess-backend.md) — AI muhabir sunucu sözleşmesi, 4 koruma katmanı, tek soru kuralı

## Nerede kaldık (2026-11-18)
- D1–D5 ve Faz 0 tamam. **Faz 1 · Hafta 1 kısmen tamam:** Bölüm 1–4 yayında (12 hikaye), 122 soru, 10 dolu quiz paketi, 10 Tahmin kartı (`content_src/guess/cases.json`, sunucu için; pakete girmez).
- Açık: Bölüm 5 (voleybol) taslak — final skorları/rakipler çevrimiçi doğrulanmadan yazılmayacak. Fotoğraflar ve kaynak linkleri ağ kapalı olduğu için kontrol edilmedi.
- Kural: yalnız emin olunan olgular yazılır; emin olunmayan taslak kalır ve raporda söylenir.
- Şu an **Pro sürüm** inşa ediliyor: `Entitlements.devUnlockAll = true`. Görsel/UI testlerini kullanıcı yapar.
- Sıradaki: Hafta 1'in kalanı (Bölüm 5, ~30 soru, fotoğraflar) → Hafta 2 (Sezon 2: Bölüm 6–10).

## Proje bilgisi
- Flutter 3.50 (Homebrew), yalnızca iOS. Material importu `package:material_ui/material_ui.dart` (`flutter/material.dart` değil).
- **Yerelleştirme:** ARB dosyaları `lib/l10n/app_{tr,en,de}.arb` (kaynak: TR). `flutter gen-l10n` ile üretilir. `main.dart` içinde delegeler **elle** verilir (material_ui + cupertino_ui); üretilen `localizationsDelegates` listesini kullanma — bottom sheet ve TextField'ları bozar.
- Yeni metin = 3 ARB dosyasına birden ekle. Ekranlarda `context.l10n` (`lib/core/l10n.dart`).
- Durum: Riverpod (`lib/state/`). Hepsi kalıcı (shared_preferences): ayarlar, oyuncu (`player.v1`), hatalar (`mistakes.v1`), geçmiş (`history.v1`). Şema değişirse `fromJson` toleranslı kalmalı; kırıcı değişiklikte anahtar sürümünü artır. Gün dönümü `PlayerController.rollover()` (testte `PlayerController.clock`).
- İçerik: `lib/data/content.dart` (`Content.chapters/heroes/forYou/question(id)`), JSON'u düzenledikten sonra `dart run tool/validate_content.dart`. Testlerde `loadBundledContent()` (`test/helpers.dart`).
- Branşlar: `SportType` enum (`lib/data/models.dart`). Arena ve Guess filtreleri bunun üzerine kurulu.
- Alt bar: Swift platform görünümü (`ios/Runner/AppDelegate.swift`, `UIGlassEffect`) ↔ `lib/core/widgets/liquid_glass.dart`.
- Fotoğraflar: `python3 tool/images.py search|fetch|build` → `assets/images/photos/` (WebP varyantları) + `assets/content/images.json` (main'de `ImageCredits.load()`). Ekranda `AgonImage` / `CreditedPhoto`; asla `Image.asset` ile ham fotoğraf. Kaynaklar `assets_src/images/` (pakete girmez). Commons'a erişim sandbox'ta engellenebilir.
- Arka planlar: `SceneBackground` / `ScrollScene` / `TacticBackground(set:)` (`lib/core/scene/`). Yeni ekran = uygun `FigureSet`.
- Efektler: `lib/core/fx/` (`FxBurst`, `FxFly` + `FxTargets`, `TrophyOverlay` sıralı, `ProWave`, `StampIn`, `ShakeX`, `RollingNumber`, `IgniteOnIncrease`). Her efekt `Fx.reduced(context)`'e uyar.
- iOS UI: `IosUi.confirm/alert/page/zoom` (`lib/core/ios_ui.dart`); `MaterialPageRoute` ve SnackBar kullanma.
- Guess istemci filtresi ve tek soru kuralı: `lib/features/guess/moderation/message_guard.dart`.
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
- Her soru/hikaye olgusu kaynaklı olmalı.
- Hikayeler yüzeysel olamaz: kişi, mekân, tarih/dakika ve skor adıyla (content-plan.md § Anlatım derinliği; doğrulayıcı ≥ 3 `[[name:…]]` + skor + zaman ister). Her hikayeye kapak + kilit sporcu fotoğrafları (`tool/images/wanted.json`).
