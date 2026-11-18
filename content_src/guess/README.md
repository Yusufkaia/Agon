# Tahmin (Guess) dosyaları — kaynak

Bu klasör **uygulama paketine girmez** (pubspec `assets` listesinde yok). Gizli sporcunun
kimliği yalnızca sunucuda tutulur (docs/guess-backend.md). Faz 3'te bu dosyalar sunucuya
yüklenir ve AI muhabir cevaplarını bu kartlara dayandırır.

- Şema: docs/content-plan.md § 4 (Dosya formatı).
- Doğrulama: `dart run tool/validate_content.dart` bu dosyayı da kontrol eder.
- `aliases`: muhabirin **asla** söylemeyeceği isimler/lakaplar.
