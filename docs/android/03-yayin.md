# 03 · APK üretme ve yayınlama

## Ön koşullar (bir kez)

| Ne | Komut | Durum |
|---|---|---|
| Android SDK | [01-kurulum.md](01-kurulum.md) | ⏳ |
| İmzalama anahtarı | `zsh tool/android/create_keystore.sh` | ✅ oluşturuldu |
| App Check token'ı | `zsh tool/android/app_check_token.sh` | ✅ oluşturuldu |

## 1. Sürüm numarası

`pubspec.yaml` → `version: 1.0.0+1`

- **`1.0.0`:** kullanıcının gördüğü sürüm.
- **`+1`:** derleme numarası. Her yeni APK'da bir artırılmalı; yoksa telefon güncellemeyi "aynı sürüm" sayabilir.
- iOS ve Android aynı numarayı kullanır.

## 2. APK'yı üret

```bash
zsh tool/android/build_apk.sh
```

Çıktı:

```
dist/android/Agon-v1.0.0-build1.apk
dist/android/Agon-v1.0.0-build1.apk.sha256
```

## 3. Yayından önce kontrol

[04-test-kontrol-listesi.md](04-test-kontrol-listesi.md) eksiksiz geçmeli. En az bir gerçek Android telefonda deneme yapılmalı.

## 4. GitHub release

APK git'e **commit edilmez**; GitHub **Releases** bölümüne yüklenir.

```bash
gh release create v1.0.0-android \
  dist/android/Agon-v1.0.0-build1.apk \
  dist/android/Agon-v1.0.0-build1.apk.sha256 \
  --title "Agon 1.0.0 (Android)" \
  --notes-file docs/android/release-notes/v1.0.0.md
```

Depo gizli olduğu için yalnız davetli kişiler indirebilir.

## 5. Hocaya teslim

1. Hocayı depoya davet et (Settings → Collaborators).
2. Hocaya release bağlantısını ve [05-samsung-kurulum.md](05-samsung-kurulum.md) rehberini gönder.

## 6. Değerlendirmeden sonra

APK'daki App Check token'ını iptal et:

- Firebase konsolu → **App Check** → **Apps** → **Agon Android** → ⋮ → **Manage debug tokens** → token'ı sil.

Sonrasında o APK sunucuya bağlanamaz. Arena, Trivia ve profil yine çalışır; AI Analiz ve Gizemli Sporcu çalışmaz.
