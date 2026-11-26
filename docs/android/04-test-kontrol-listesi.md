# 04 · Test kontrol listesi (Android)

Her APK'dan önce emülatörde, yayından önce en az bir gerçek telefonda kontrol et. Sorun bulursan satırın yanına not düş ve [RAPOR.md](RAPOR.md)'ye ekle.

## Kurulum ve açılış
- [ ] APK kuruluyor ("Bilinmeyen uygulamalar" izni sonrası)
- [ ] Simge ve ad doğru: **Agon**, koyu simge
- [ ] Açılış ekranı koyu arka plan + simge (beyaz ekran yok)
- [ ] İlk açılış 5 saniyenin altında

## Genel arayüz
- [ ] Alt menü (Arena · Trivia · AI Analiz · Profil) görünüyor, geçişler akıcı
- [ ] Alt menü cam efekti yerine bulanık koyu yüzey; içerik okunur
- [ ] Android geri tuşu / geri hareketi: açılan sayfayı kapatıyor, uygulamadan beklenmedik çıkış yok
- [ ] Durum çubuğu ve alt gezinme çubuğu içeriğin üstüne binmiyor
- [ ] Yazı tipi (Roboto) ile metinler taşmıyor, kesilmiyor
- [ ] Türkçe karakterler doğru (ğ, ş, ı, İ)

## Arena ve Trivia
- [ ] Bölüm 1 açılıyor, hikaye okunuyor, fotoğraflar ve atıflar görünüyor
- [ ] Sorular cevaplanıyor, yıldız / anahtar efektleri çalışıyor
- [ ] Trivia paketi baştan sona oynanıyor
- [ ] Uygulama kapatılıp açılınca ilerleme korunuyor

## Gizemli Sporcu (sunucu)
- [ ] Vaka açılıyor (App Check geçti)
- [ ] Muhabire soru soruluyor, cevap geliyor
- [ ] Tahmin gönderiliyor, doğru tahminde fotoğraf açılıyor

## AI Analiz (sunucu + ML Kit)
- [ ] Galeriden video seçiliyor (izin istemi çıkıyorsa kabul ediliyor)
- [ ] "Poz çıkarılıyor" adımı tamamlanıyor
- [ ] Rapor geliyor; **ÖRNEK RAPOR** yazmıyor
- [ ] Rapor videosunda **iskelet çiziliyor** ve sporcunun üstüne oturuyor
- [ ] Dikey çekilmiş telefon videosunda iskelet yan dönmüş değil
- [ ] Ölçüm kartlarında açılar var, mantıklı değerler
- [ ] PDF dışa aktarma ve paylaşma açılıyor

## Ayarlar ve dil
- [ ] Dil değişimi (TR / EN / DE) tüm ekranlara yansıyor
- [ ] Pil tasarrufu açıkken efektler sadeleşiyor

## Kayıt
| Tarih | Cihaz / Android sürümü | Test eden | Sonuç |
|---|---|---|---|
| | | | |
