# Agon — Sunum Konuşma Metni (≈10 dk)

**Yusuf Arda:** slayt 1–7, yaklaşık 5 dakika · **Kerem:** slayt 8–15, yaklaşık 5 dakika

Metin rahat bir hızla okunduğunda (dakikada ~120 kelime) 10 dakikaya denk gelir. Ezberlemeyin; her slaytın **kalın** cümlesi ana fikirdir, gerisi onu açar. Köşeli parantezler sahne notudur, okunmaz.

---

## Yusuf Arda

### Slayt 1 — Açılış (≈0:30)
Merhaba, ben Yusuf Arda, bu da Kerem. Bugün size Agon'u anlatacağız.
**Agon, spor bilgisini oyuna çeviren ve amatör sporcuya cebinde bir koç veren bir iOS uygulaması.** Flutter ve Dart ile yazdık.
[Sağdaki ekranları göster] Buradaki iki ekran temsili değil, uygulamanın gerçek ekranları. Biri bir frikik videosundan çıkan koç raporu, diğeri yapay zekâ muhabiriyle oynanan bir oyun. İkisine de birazdan geleceğiz.

### Slayt 2 — Problem (≈0:45)
Projeye iki gözlemle başladık.
Birincisi: **bugün herkes antrenmanını telefonla çekiyor, ama o videoya bakıp "dizin fazla düz" diyen kimse yok.** Profesyonel video analizi pahalı, genç ve amatör sporcunun çoğunun antrenöre erişimi yok. Genel bir yapay zekâya sorduğunuzda da yorum alıyorsunuz ama o yorum bir ölçüme ya da videonun belli bir saniyesine dayanmıyor.
İkincisi: spor bilgi uygulamaları genelde kaynaksız soru listelerinden ibaret. Cevabı bilirsiniz ama o anın neden önemli olduğunu öğrenmezsiniz.
Agon bu iki boşluğu tek uygulamada kapatmaya çalışıyor.

### Slayt 3 — Beş modül (≈0:35)
Uygulama beş bölümden oluşuyor.
**Arena** spor tarihini hikâyelerle anlatıyor. **Trivia** kaynaklı quizler sunuyor. **Gizemli Sporcu**'da bir yapay zekâ muhabirini sorgulayarak gizli bir sporcuyu buluyorsunuz. **AI Analiz** videonuzdan koç raporu çıkarıyor. **Profil** de bütün ilerlemeyi ve rozetleri topluyor.
Uygulama Türkçe, İngilizce ve Almanca çalışıyor. Önce bilgi tarafını, sonra yapay zekâ tarafını göstereceğiz.

### Slayt 4 — Arena (≈0:40)
Arena bir harita gibi ilerliyor; **her durak spor tarihinden tek bir an.**
Mesela İstanbul Mucizesi: 2005 Şampiyonlar Ligi finali, Liverpool devreye 3-0 geride giriyor ve maçı penaltılarla kazanıyor. Hikâyede kim, nerede, hangi dakikada, skor kaç; hepsi yazıyor.
Burada bizim için en önemli kural şuydu: **her olgu kaynak metniyle karşılaştırıldı.** Hatta bir hikâye en az üç kişi, bir skor ve bir zaman içermiyorsa kontrol aracımız onu kabul etmiyor. Okuduktan sonra o anla ilgili sorular geliyor; bölüm sonunda final, sezon sonunda kupa var.

### Slayt 5 — Trivia (≈0:35)
Trivia'da 10 pakette 193 soru var ve hepsinin kaynağı belli.
**Fark şu: cevap verdikten sonra neden doğru ya da yanlış olduğunu tek cümleyle açıklıyoruz.** Yanlış yaptığınız soru "Hatalarım" listesine düşüyor, sonra tekrar çözüyorsunuz.
Kullanıcıyı geri getirmek için de seri, günlük görev, yıldız, seviye ve rozet sistemi kurduk.

### Slayt 6 — Gizemli Sporcu (≈0:50)
Şimdi en sevdiğimiz kısım. Sistem bir sporcuyu gizli tutuyor; siz de bir muhabire evet-hayır soruları sorarak kim olduğunu bulmaya çalışıyorsunuz.
[Ekrandaki sohbeti göster] Bu gerçek bir oyun. "Takım sporu mu?" Evet. "Basketbol mu?" Evet. "NBA şampiyonluğu var mı?" Üç kez kazanmış.
Muhabir ipucu veriyor ama **sporcunun adını asla söylemiyor.** Bunu modelin iyi niyetine bırakmadık: küfür, anlamsız harfler, "cevabı söyle" gibi hileler ve aynı anda birden fazla soru, daha yapay zekâya ulaşmadan dört ayrı katmanda durduruluyor.
Küçük ama önemli bir detay: aynı soruyu tekrar sorarsanız cevap hafızadan geliyor, hakkınız gitmiyor.

### Slayt 7 — Tahmin (≈0:45)
Tahmin edeceğiniz ismi serbestçe yazıyorsunuz, üç hakkınız var.
"Serena Wiliams" gibi bir harf eksik yazarsanız sistem **"yakın"** diyor ve hakkınızı düşürmüyor. Bunu yapay zekâyla değil, iki kelime arasındaki harf farkını hesaplayan basit bir algoritmayla yapıyoruz.
Önceki slayttaki oyunu dördüncü soruda çözdük: "Hâlâ oynuyor mu?" — "Hayır, 1992'de bıraktı." Üç şampiyonluklu basketbol efsanesi: Larry Bird. İsim doğru yazılınca dosya açılıyor, sporcunun kaynaklı özeti ve fotoğrafı ancak o zaman görünüyor.
Son olarak: **gizli sporcunun kimliği uygulamanın içinde hiç yok, sadece sunucuda.** Yani uygulamayı açıp kurcalayan biri cevabı bulamaz.
Şimdi uygulamanın asıl iddialı kısmı için sözü Kerem'e bırakıyorum.

---

## Kerem

### Slayt 8 — AI Analiz akışı (≈0:40)
Teşekkürler. AI Analiz, Agon'un sporcuya en doğrudan fayda sağlayan kısmı.
Akış üç adım: **branşı seçiyorsunuz, hareketi seçiyorsunuz, sonra videoyu nasıl çekeceğinizi öğreniyorsunuz.** Futbolda frikik, basketbolda serbest atış, tenis servisi gibi dört branşta toplam 16 hareket var.
Her hareketin sayfası kameranın nereye konacağını, hangi aşamaların kaç puan ağırlığında değerlendirileceğini ve hangi açıların ölçüleceğini önceden söylüyor. Çünkü kötü çekilmiş bir videodan iyi analiz çıkmaz.

### Slayt 9 — İskelet ve açı ölçümü (≈1:00)
Sistemin kalbi bu slayt.
**Videonun her karesinde, telefonun kendi içinde, Apple Vision ile vücuttaki 19 eklem noktasını buluyoruz:** omuz, dirsek, kalça, diz, ayak bileği. Saniyede 15 kare inceliyoruz ve bu noktalardan açıları hesaplıyoruz.
[Soldaki görseli göster] Soldaki frikikte, topa vurulan anda destek bacağın dizi 169 derece. Hedef aralık 135 ile 155 arası; yani bacak fazla düz, oyuncu dizini yeterince kırmıyor.
[Sağdaki görseli göster] Sağdaki serbest atışta dirsek hazırlıkta 72 derece, top bırakılırken 173 dereceye açılıyor; bu da iyi bir bitiş.
**Bu sayıları bir modelden tahmin olarak almıyoruz; uygulamanın kendi kodu ölçüyor.** Kadrajda iki kişi varsa ya da eklemler görünmüyorsa uygulama ölçüm uydurmuyor, videoyu geri çeviriyor.

### Slayt 10 — Koç raporu (≈0:45)
Ölçümler ve video sunucuya gidiyor; orada Gemini modeli yaklaşık 30 saniyede koç raporunu yazıyor. Bu ekran sunum için gerçekten çalıştırdığımız bir analiz: 87 puan, profil "Falso sanatçısı".
Ama bize göre en önemli özellik şu: **raporda her yorum videonun belli bir saniyesine bağlı.** "3.1 sn" düğmesine basınca video o ana atlıyor ve iskelet üzerine çiziliyor; yani yoruma güvenmek zorunda değilsiniz, gidip kendiniz bakıyorsunuz.
Her düzeltmenin yanında "4 set, 6 tekrar" gibi bir sonraki antrenmanda yapılabilecek bir alıştırma var. Rapor PDF olarak antrenöre gönderilebiliyor, video da sunucudan 24 saat içinde siliniyor.

### Slayt 11 — Teknik yapı (≈0:45)
Teknik tarafa bakarsak: uygulama tamamen Dart ve Flutter ile yazıldı, yaklaşık 70 dosya ve 15 bin satır.
Flutter'ın doğrudan sunmadığı iOS özelliklerini **platform kanallarıyla** kullandık. [Kodu göster] Buradaki birkaç satır, Dart tarafından Swift tarafına video yolunu gönderip Apple Vision'ın bulduğu iskeleti geri alıyor.
Sunucu tarafında Firebase var. **Yapay zekâya sadece sunucu erişiyor; uygulamanın içinde hiçbir API anahtarı yok.** Gelen isteğin gerçekten bizim uygulamamızdan geldiğini de App Check ile doğruluyoruz.

### Slayt 12 — Kullandığımız Dart ve Flutter yapıları (≈0:40)
Agon'u yazarken Dart'ın ve Flutter'ın temel yapılarını her yerde kullandık.
Modellerde `final` ve `const`, null güvenliği, List ve Map var. Sınıflarımızda zorunlu ve varsayılan değerli parametreler, JSON'dan nesne üreten isimlendirilmiş kurucular, `extends` ve `@override` var.
**Ekranlar Stateless ve Stateful widget'lardan oluşuyor;** tek ekranın durumunu `setState`, uygulamanın genel durumunu Riverpod yönetiyor. Sunucu ve dosya işleri `Future` ve `async/await` ile yürüyor. Tam liste, hangi dosyada olduğuyla birlikte raporda Tablo 5'te.

### Slayt 13 — Koddan örnek (≈0:35)
İki kısa örnek göstereyim, ikisi de projenin kendi dosyalarından.
[Sol kod] Soldaki, fotoğrafı ve altındaki atıf etiketini gösteren widget. `StatelessWidget`'tan türüyor, kurucusunda `required` ve varsayılan değerli parametreler var, `build` metodunu eziyor ve fotoğrafla etiketi `Stack` ile üst üste koyuyor.
[Sağ kod] Sağdaki rapor ekranı. İskelet dosyası bir `Future` olarak yükleniyor; sonuç geldiğinde `setState` ekranı yeniden çiziyor. İskeleti açıp kapatan düğme de aynı `setState` ile çalışıyor.

### Slayt 14 — Güvenilirlik ve maliyet (≈0:40)
Yapay zekâyı kör bir güvenle kullanmadık.
**179 otomatik testimiz var ve hepsi geçiyor.** Muhabiri 108 hileli ve normal soruyla denedik; sporcunun adı bir kez bile sızmadı. Ölçüm yapılamadıysa raporun güven puanı en fazla yüzde 75 olabiliyor, kanıtı olmayan yorumlar eleniyor.
Maliyeti de ölçtük: bir analiz yaklaşık 1,2 cent, muhabire sorulan bir soru 0,14 cent. Kullanıcı başına günlük sınırlar sunucuda tutuluyor, yani maliyet kontrolden çıkmıyor.

### Slayt 15 — Kapanış (≈0:40)
Son olarak Agon kime ne kazandırıyor?
**Amatör ve genç sporcu**, koça erişimi olmasa bile somut bir sayı, net bir düzeltme ve ertesi gün yapacağı bir alıştırma alıyor.
**Antrenör**, kalabalık bir grupta bile PDF rapordaki doğru saniyeye bakıp hızlıca karar verebiliyor.
**Spor seven herkes** de kaynaklı hikâyeler ve sorularla spor tarihini oyun oynar gibi öğreniyor.
Kısacası amacımız, telefonu olan her sporcuya ölçüme dayanan bir koç vermek. Dinlediğiniz için teşekkür ederiz.

---

## Olası sorulara kısa cevaplar

- **"Yapay zekâ yanlış açı söylerse?"** Açıyı yapay zekâ söylemiyor, cihazdaki kod ölçüyor. Model yalnız bu ölçümleri yorumluyor; her yorum bir saniyeye bağlı olduğu için kullanıcı kontrol edebiliyor. *(Kerem)*
- **"Gizli sporcuyu modelden zorla söyletmek mümkün mü?"** İsim istemciye hiç gelmiyor. Model cevabı da kullanıcıya gitmeden önce isim için taranıyor; 108 soruluk testte sıfır sızıntı. *(Yusuf Arda)*
- **"Neden sadece iOS?"** İskelet ölçümünü Apple Vision ile cihazda yapıyoruz. Flutter kodu Android'e taşınabilir; yalnız poz tarafına Android karşılığı eklenmesi gerekir. *(Kerem)*
- **"Videolar nerede saklanıyor?"** Analiz için sunucuya gidiyor ve 24 saat içinde siliniyor. Telefondaki kopya kullanıcının kendi elinde. *(Kerem)*
- **"Hikâyelerin doğruluğunu nasıl garanti ediyorsunuz?"** Her hikâye kaynak metniyle karşılaştırılarak yazıldı; kontrol aracımız kişi, skor ve zaman olmayan hikâyeyi kabul etmiyor. *(Yusuf Arda)*

## Sunum ipuçları

- Geçiş cümlesi önemli: slayt 7'nin sonundaki "sözü Kerem'e bırakıyorum" cümlesini Kerem slayt 8'in ilk cümlesiyle hemen karşılasın.
- Slayt 9 ve 10'da yavaşlayın; hocanın en çok merak edeceği yer burası. Sayıları (169°, 135–155°, 3.1 sn) parmakla gösterin.
- Süre kısalırsa 5. ve 14. slaytı kısaltın; 9 ve 10'dan kısmayın.
- Tanıtım videosu (docs/video/Agon_Tanitim_Videosu.mp4) için ayrı süre varsa slayt 10'dan sonra oynatılabilir.
