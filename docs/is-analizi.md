# YDS ve YÖKDİL kelime uygulaması: iş analizi

19 Ara 2026 · @hasan

## Amaç ve konumlandırma

Uygulama, YDS ve YÖKDİL adayları için bir akademik kelime ve okuma uygulamasıdır. Tam kapsamlı bir sınav hazırlık platformu değildir. Kullanıcı her gün kısa bir akademik paragraf okur, içindeki kelimeleri ve kalıpları öğrenir, metni anlayıp anlamadığını sınar ve öğrendiğini aralıklı tekrarla pekiştirir.

- **Değer önerisi:** “Sınav alanındaki akademik kelimeleri, gerçek metin içinde ve her gün 15–20 dakikada öğren.”
- **Hedef kullanıcı:** YÖKDİL Sağlık, Fen ve Sosyal adayları ile YDS adayları. Çoğunlukla çalışan yetişkinler: lisansüstü öğrenciler, akademisyenler, kamu çalışanları.
- **Ayrıştığı noktalar:** alana göre içerik, kelimenin paragraf ve kalıp içinde öğretilmesi, okuduğunu anlama soruları, günlük çalışma planı, hesapsız ve reklamsız kullanım.
- **Söylemediklerimiz:** Uygulama sınav puanı vaat etmez, ÖSYM sorusu içermez. Deneme sınavları özgün sorulardan oluşur ve gerçek sınav puanını tahmin ettiğini söylemez.
- **Yayın hedefi:** 12 Ocak 2027, YÖKDİL/1 (28 Şubat 2027) ve YDS/1 (28 Mart 2027) öncesi.

## Kapsam, kısıtlar ve varsayımlar

İlk sürüm 19 işlevi kapsar ve hepsi 12 Ocak 2027’de yayında olur. İşlevlerin ayrıntısı ve kabul kriterleri “Fonksiyonel gereksinimler” bölümünde.

**Kapsamda:** seviye belirleme testi, günlük çalışma planı, dört bölüm (YÖKDİL Sağlık, Fen, Sosyal ve genel YDS), okuma paragrafları, okuduğunu anlama soruları, kalıp ve örneklerle kelime kartı, aralıklı tekrar, alıştırma soruları, favori ve zor kelime listeleri, telaffuz, fotoğraftan kelime ekleme, çevrimdışı çalışma, sınav geri sayımı, widget, hatırlatma bildirimi, ilerleme ve istatistik, iCloud eşitleme, satın alım ve geri yükleme, hata bildirimi.

**Kapsam dışında:** ÖSYM soruları (çıkmış soru), gramer dersleri, kullanıcı hesabı ve kendi sunucumuz, yapay zekâ sohbeti, çok oyunculu mod, reklam, Android sürümü.

| Kısıt | Etkisi |
| --- | --- |
| Mac yok; tek geliştirici | Widget gibi uzantıların derleme yolu bu hafta doğrulanmalı |
| İçerik 14 günde hazırlanır (22 Aralık – 4 Ocak) | İçerik partilerle üretilir ve kontrol edilir |
| En düşük iOS sürümü 17 | iOS 18 isteyen cihaz içi çeviri koşullu açılır |
| ÖSYM ve başka uygulamaların içeriği kullanılamaz | Bütün metin ve sorular özgün yazılır |

Varsayımlar:

- Kullanıcı telefonda günde 15–20 dakika çalışır.
- Adaylar uygulamayı bir sınav dönemi, yaklaşık 3 ay kullanır. Bu bir tahmin, mağaza verisi değil.
- Her bölüm için alanı bilen bir içerik kontrolüsü bulunur.

## Temel öğrenme akışı

Uygulamanın çekirdeği her gün tekrar eden beş adımlı bir döngüdür: Oku → Keşfet → Anla → Test et → Tekrar et. Bütün ekranlar bu döngünün bir adımına hizmet eder.

*Diagram: Her gün aynı döngü: plan, oku, anla, test et, tekrar et (temel öğrenme akışı · 5 adım, günlük döngü)*

Seviye testi yalnızca ilk açılışta çalışır ve planın hangi kelimelerden başlayacağını belirler. Plandaki sayılar örnektir; gerçek değerler sınava kalan güne göre hesaplanır (FR-03).

## Fonksiyonel gereksinimler ve kabul kriterleri

19 işlevin her biri aşağıdaki kriterlerin tamamı sağlanınca bitmiş sayılır. Bir çalışma günü sırasıyla şunlardan oluşur: günlük plan, paragraf, anlama soruları, yeni kelimeler, tekrar, alıştırma.

| ID | İşlev | Kabul kriterleri |
| --- | --- | --- |
| FR-01 | Bölüm ve sınav seçimi | İlk açılışta dört bölümden biri ve sınav tarihi seçilir; 2027 YÖKDİL ve YDS tarihleri hazır gelir, özel tarih de girilebilir. Bölüm ayarlardan değiştirilebilir; her bölümün ilerlemesi ayrı saklanır. |
| FR-02 | Seviye belirleme testi | Seçimden sonra 20 soruluk test açılır: 7 temel, 7 akademik, 6 alan terimi sorusu, her biri 5 şıklı anlam sorusu. Bir bantta %70 ve üstü doğru yapılırsa o bantın kelimeleri “tanıdık” işaretlenir ve tekrara uzun aralıkla girer. Sonuç Başlangıç, Orta ya da İleri olarak gösterilir. Test atlanabilir (Başlangıç sayılır) ve ayarlardan tekrar çözülebilir. |
| FR-03 | Günlük çalışma planı | Bugün ekranı yeni kelime, tekrar, 1 paragraf ve 5 soru hedefini gösterir. Günlük yeni kelime = kalan yeni kelime ÷ (sınava kalan gün − 7), en az 5, en çok 30. Son 7 gün yalnızca tekrar ve paragraf verilir. Günlük tekrar en çok 50; fazlası ertesi güne kayar. Plan gece yarısı yenilenir; kaçırılan günün kelimeleri kalan günlere dağıtılır. Dört hedef de bitince seri bir artır. |
| FR-04 | Okuma paragrafları | Paragrafta hedef kelimeler işaretli görünür. Kelimeye dokununca alt panelde anlam, tür ve kalıp açılır. Cümleye uzun basınca Türkçe çevirisi görünür. Paragrafın sonunda anlama sorularına geçilir. |
| FR-05 | Okuduğunu anlama soruları | Her paragrafta 3 soru var: ana fikir, yazarın vurguladığı sonuç ya da çıkarım, bir kelimenin bu bağlamdaki anlamı. Her soru 5 şıklı. Yanıttan sonra doğru şık ve kısa Türkçe açıklama gösterilir. Bağlam sorusunu yanlış yapılan kelime zor kelimelere eklenir. |
| FR-06 | Kelime kartı | Kartta kelime, tür, Türkçe anlam, 1–2 kalıp ve çevirisi, örnek cümle ve çevirisi, eş anlamlılar, kelimenin geçtiği paragraflar ve telaffuz düğmesi bulunur. Paragraf bağlantısı paragrafı kelime işaretli olarak açar. |
| FR-07 | Aralıklı tekrar | Kartın ön yüzünde kelime ve bir kalıp, arka yüzünde anlamı vardır. Kullanıcı Bilmiyorum, Zor ya da Biliyorum seçer. Aralıklar 1, 3, 7, 14 ve 30 gündür; Biliyorum bir sonraki aralığa, Zor aynı aralığa geçirir, Bilmiyorum başa döndürür ve kartı aynı oturumda tekrar gösterir. |
| FR-08 | Alıştırma soruları | Boşluk doldurma ve eş anlam soruları örnek cümle ve kalıplardan otomatik üretilir. Çeldiriciler aynı bölümden ve aynı türden kelimelerdir. Günlük planda 5 soru vardır. |
| FR-09 | Favori ve zor kelimeler | Her kartta yıldız düğmesi favoriye ekler. Tekrarda iki kez Bilmiyorum denen kelime zor kelimelere kendiliğinden eklenir. İki liste ayrı çalışılabilir. |
| FR-10 | Telaffuz | Kelime, kalıp ve cümle İngilizce sesle, internet olmadan okunur (AVSpeechSynthesizer). |
| FR-11 | Fotoğraftan kelime ekleme | Kamera ya da galeriden fotoğraf alınır; metin cihazda tanınır (Vision) ve kelimeler dokunulabilir olur. Seçilen kelime köküne indirilir (NaturalLanguage) ve kullanıcı kökü düzeltebilir. Kelime listemizdeyse kartı açılır. Değilse iOS 18’de cihaz içi çeviri, iOS 17.4–17.x’te Apple’ın çeviri penceresi açılır; daha eskide anlamı kullanıcı yazar. Kelime kişisel listeye ve tekrara girer. Fotoğraf saklanmaz. |
| FR-11b | Paragraftan kelime ekleme (sonradan eklendi) | Okuma ekranında hedef dışındaki her kelimeye dokunulabilir. Kelime listemizdeyse kartı açılır; değilse FR-11’deki ekleme penceresi açılır. Kelimenin geçtiği cümle ve Türkçesi saklanır ve tekrar kartında örnek olarak görünür. Listeye eklenmiş kelimelerin altı paragrafta noktalı çizilir; aynı kök iki kez eklenmez. |
| FR-12 | Çevrimdışı çalışma | Bütün içerik uygulama paketindedir. İnternet yokken iCloud eşitleme ve satın alma dışındaki bütün işlevler çalışır. |
| FR-13 | Sınav geri sayımı | Bugün ekranında sınava kalan gün görünür. Sınav tarihi geçince yeni sınav seçmek önerilir. |
| FR-14 | Ana ekran widget’ı | Küçük boy kalan günü ve bugünkü planın tamamlanma oranını, orta boy günün kelimesini, bir kalıbını ve bekleyen tekrar sayısını gösterir. Dokununca ilgili ekran açılır. |
| FR-15 | Hatırlatma bildirimi | Kullanıcı saati seçer (varsayılan 20:00). O günün planı tamamsa bildirim gitmez. |
| FR-16 | İlerleme ve istatistik | Öğrenilen kelime sayısı (tekrar aralığı 7 gün ve üstü olanlar), seri, bölüm ilerlemesi yüzdesi ve anlama sorularındaki başarı oranı gösterilir. Bitmiş deneme sınavlarının sonuçları da burada listelenir. |
| FR-17 | iCloud eşitleme | İlerleme, listeler ve kişisel kelimeler CloudKit özel veritabanıyla eşitlenir. Çakışmada kelime bazında son güncellenen kayıt kazanır. Yeni cihazda, eşitlenmeden çözülen seviye testi çalışılmış kelimenin ilerlemesini ezmez. Yeni kurulan cihaz mevcut ayarları ve seriyi silmez; bitişik seriler birleşir. iCloud kapalıysa uygulama yerel çalışır ve bir kez bilgi verir. |
| FR-18 | Satın alım ve geri yükleme | StoreKit 2 ile iki ürün: 3 aylık paket (otomatik yenilenmeyen abonelik, 149,99 TL) ve ömür boyu (kalıcı ürün, 349,99 TL). Paketin bitiş tarihi = satın alma tarihi + 90 gün. Satın alım aynı Apple hesabındaki her cihazda giriş gerekmeden açılır; ayarlarda “Satın alımları geri yükle” vardır. Ücretsiz kullanımda her bölümün ilk 100 kelimesi ve 5 paragrafı açıktır; seviye testi ve günlük plan herkese açıktır. Açık kelimeler bitince Bugün ekranı paketlere yönlendirir. |
| FR-19 | Hata bildirimi | Kelime, paragraf ve soru ekranlarında “Hata bildir” düğmesi, içerik kimliği ve uygulama sürümü yazılı bir e-posta taslağı açar. |
| FR-20 | Çeviri soruları (sonradan eklendi) | Okunan paragrafların cümlelerinden İngilizce→Türkçe ve Türkçe→İngilizce sorular. Çeldiriciler erişilebilir paragrafların öteki cümleleridir; uzunluk farkı en fazla %30, aynı hedef kelimeyi içerenler önce. 5 kelimeden kısa cümleler sorulmaz. Günlük alıştırmada 1 çeviri sorusu (önceki günlerde okunan paragraflardan); Ek çalışmada ayrı mod. Yanıttan sonra paragrafa bağlantı. |
| FR-21 | Bağlaç boşluğu (sonradan eklendi) | Yaklaşık 50 bağlaçlık sabit liste; anlam grubu (karşıtlık, sonuç, ekleme, koşul, neden, örnek…) ve cümledeki görevi (zarf, yan cümle bağlacı, edat) kodda. Şıklar aynı görevden ve farklı anlam grubundan seçilir. Cümle başındaki bağlaçta önceki cümle de gösterilir. Büyük harf korunur; yanıttan sonra Türkçe açıklama. |
| FR-22 | Edat ve kalıp boşluğu (sonradan eklendi) | Tek edatlı, en az iki kelimeli ve edatı doğrudan kelimeden sonra gelen kalıplar. İçerikte aynı kelime başka bir edatla da geçiyorsa ya da kelime elle tutulan dışlama listesindeyse kalıp sorulmaz. "of" soruları bir oturumun en çok üçte biri. Kalıbın Türkçesi ipucu olarak gösterilir; ayardan kapatılabilir. |
| FR-24 | Yanlışlarım (sonradan eklendi) | Yanlış yanıtlanan anlama, alıştırma, çeviri, bağlaç ve edat soruları Kelimeler sekmesindeki “Yanlış” listesine girer ve oradan yeniden çalışılır. Üst üste iki doğru yanıtta listeden çıkar. iCloud ile eşitlenir. |
| FR-36 | Puan isteği (sonradan eklendi) | Günlük plan tamamlandığında, seri en az 3 günse Apple’ın puan penceresi istenir. Aynı sürümde bir kez ve iki istek arasında en az 120 gün; Apple ayrıca yılda en çok üç kez gösterir. Ayarlar’da “Uygulamayı puanla” satırı App Store yorum sayfasını açar. |
| FR-37 | Deneme sınavı (sonradan eklendi) | Her bölüm için özgün sorulardan oluşan, gerçek sınav biçiminde deneme: 80 soru, 180 dakika. YDS ve YÖKDİL soru türü dağılımları ayrı. Süre yalnız ekran açıkken işler ve deneme sırasında ekran kendiliğinden kapanmaz; parçalı sorularda parça sorunun yanında (telefonda üstünde) yerinde kalır; yarıda bırakılan deneme kaldığı yerden sürer. Soru ızgarası, işaretleme, boş sayısını söyleyen bitirme onayı. Sonuçta doğru/yanlış/boş, 1,25 puanlık puan karşılığı (gerçek puan tahmini değildir), türlere göre döküm ve soru soru inceleme. Yanlışlar Yanlış listesine girer. |
| FR-34 | Kilitli içeriği gösterme (sonradan eklendi) | Bugün ekranındaki Paragraflar listesinde kilitli paragraflar başlık, hedef kelime sayısı ve kilit simgesiyle görünür. Dokununca ilk iki cümle ve paketler gösterilir. Paketler ekranında bölümün içerik sayıları yazar. |

## Veri modeli

İçerik uygulamayla gelen salt okunur JSON dosyalarındadır. Kullanıcı verisi cihazda SwiftData ile tutulur ve iCloud’a eşitlenir. Satın alım durumu bizde saklanmaz, her açılışta StoreKit’ten okunur.

| Varlık | Alanlar | Nerede |
| --- | --- | --- |
| Kelime | id, bölüm, bant (temel / akademik / alan), kelime, tür, Türkçe anlamlar, kalıplar (İngilizce + Türkçe), örnek cümle (İngilizce + Türkçe), eş anlamlılar, geçtiği paragraflar, sıklık sırası | Uygulama paketi |
| Paragraf | id, bölüm, başlık, cümleler (İngilizce + Türkçe), hedef kelimeler, sorular | Uygulama paketi |
| Soru | id, tür (ana fikir / çıkarım / bağlam / seviye), paragraf ya da kelime, soru metni, 5 şık, doğru şık, Türkçe açıklama | Uygulama paketi |
| Kelime ilerlemesi | kelime id, durum (yeni / tanıdık / öğreniliyor / öğrenildi), aralık basamağı, sonraki tekrar tarihi, yanlış sayısı, favori, zor, son güncelleme | Cihaz + iCloud |
| Kişisel kelime | id, kelime, kök, Türkçe anlam, kaynak (fotoğraf ya da paragraf), geçtiği cümle ve Türkçesi, eklenme tarihi |
| Yanlış soru | soru kimliği, bölüm, tür, soru (alıştırma soruları için JSON), yanlış sayısı, üst üste doğru sayısı, son yanıt tarihi | Cihaz + iCloud |
| Paragraf ilerlemesi | paragraf id, okundu tarihi, soru yanıtları ve doğru sayısı | Cihaz + iCloud |
| Kullanıcı ayarları | aktif bölüm, sınav tarihi, seviye, seri, son tamamlanan gün, hatırlatma saati | Cihaz + iCloud |
| Günlük plan | tarih, yeni kelime ve tekrar hedefi, seçilen paragraf ve sorular, tamamlanan maddeler | Yalnızca cihaz; her gün yeniden hesaplanır |

- **İçerik kimlikleri kalıcıdır.** Bir güncellemede kelime ya da paragraf düzeltilse de kimliği değişmez, böylece kullanıcının ilerlemesi korunur.
- **İçerik sürümü** JSON dosyasında tutulur; hata bildirimlerinde bu sürüm de gönderilir.

## İçerik gereksinimleri

İçerik, uygulamanın aslı olduğu için nicelikten çok nitelik ölçütüdür: her kelime en az üç bağlamda görünür ve yayına giren her kayıt bir uzman tarafından onaylanır.

| İçerik | YÖKDİL Sağlık | YÖKDİL Fen | YÖKDİL Sosyal | Genel YDS | Toplam |
| --- | --- | --- | --- | --- | --- |
| Kelime (örnek cümleyle) | 600 | 600 | 600 | 1.000 | 2.800 |
| Kalıp (kelime başına 1–2) | 600–1.200 | 600–1.200 | 600–1.200 | 1.000–2.000 | 2.800–5.600 |
| Paragraf (80–120 kelime) | 40 | 40 | 40 | 40 | 160 |
| Anlama sorusu (paragraf başına 3) | 120 | 120 | 120 | 120 | 480 |
| Seviye testi sorusu | 20 | 20 | 20 | 20 | 80 |

**Bağlam kuralı.** Her hedef kelime en az üç bağlamda görünür: tercihen bir paragraf, bir örnek cümle ve 1–2 kalıp. 40 paragraf bir bölümde 400–600 kelimeyi kapsar. Paragrafta geçmeyen kelimeler (özellikle genel YDS’deki 1.000 kelimenin 400–600’ü) üç bağlamı bir örnek cümle ve iki kalıpla tamamlar. Örneğin “significant”: paragrafta “a significant reduction in cardiovascular risk”, kalıp olarak “a significant difference” ve “clinically significant”. Her bölümün en sık 40 kelimesi ayrıca en az iki farklı konudaki paragrafta geçer.

**Paragraf şablonu:**

1. Etiket: bölüm ve sıra, örneğin “HEALTH SCIENCES · READING 01”.
2. Başlık: konu, örneğin “The effects of regular exercise on cardiovascular health”.
3. Metin: 80–120 kelime, akademik dil, 10–15 hedef kelime, uydurma istatistik ya da gerçek kişi adı yok (deneme sınavı parçalarında tarihî ve bilimsel kişi adları kullanılabilir).
4. Cümle cümle Türkçe çeviri.
5. Üç anlama sorusu: ana fikir, çıkarım, bağlamda kelime anlamı; her biri 5 şık ve Türkçe açıklamayla.

**Üretim ve kontrol.** İçeriği Claude yazar, dört kontrolcü (her bölüm için bir kişi) onaylar. İçerik her bölüm için 100 kelime, yaklaşık 7 paragraf ve bunların sorularından oluşan partilerle üretilir. 14 günde günlük yük yaklaşık 200 kelime, 12 paragraf ve 40 sorudur. Kontrolcüler en geç 24 Aralık’ta başlar.

**Telif.** ÖSYM kitapçıkları, başka uygulamaların listeleri ve gerçek makale metinleri kullanılmaz. Kelime seçimi Creative Commons lisanslı [NGSL ve NAWL](https://www.newgeneralservicelist.com/word-lists) listelerine ve alan terimlerine dayanır; atıf uygulamanın Hakkında ekranında yer alır.

## Fonksiyonel olmayan gereksinimler

Uygulama iOS 17 ve üzerinde, internet olmadan ve hesap açmadan çalışır. İçerik tamamen çevrimdışıdır; yalnızca ilerleme iCloud ile eşitlenir.

| Alan | Gereksinim |
| --- | --- |
| Platform | iPhone ve iPad, en düşük iOS 17. Cihaz içi çeviri `#available(iOS 18, *)` ile açılır. |
| Çevrimdışı | İçerik ve öğrenme işlevleri internetsiz çalışır. İnternet gerekenler: iCloud eşitleme, satın alma, çeviri dil paketinin ilk indirilmesi. |
| Performans | Uygulama 2 saniyeden kısa sürede açılır. Kelimeye dokununca panel 200 ms içinde görünür. Fotoğraftan metin tanıma 3 saniyeyi geçmez. |
| Boyut | İçerik dosyaları toplam 15 MB’ı geçmez. |
| Gizlilik | Hesap, reklam ve üçüncü taraf analiz aracı yok. Fotoğraflar işlendikten sonra silinir. App Store gizlilik etiketi “Veri toplanmaz” olur; iCloud verisi yalnızca kullanıcının kendi hesabındadır. |
| Erişilebilirlik | Dynamic Type, VoiceOver etiketleri, karanlık mod, WCAG AA kontrast. |
| Dil | Arayüz Türkçe; içerik İngilizce ve Türkçe. |
| Mağaza gereklilikleri | Gizlilik politikası ve kullanım şartları sayfası, satın alma ekranında fiyat ve süre bilgisi, geri yükleme düğmesi. |
| Ölçüm | Kullanım verisi yalnızca App Store Connect’in kendi ölçümlerinden okunur. |

## Test senaryoları

Yayın öncesinde 20 senaryonun hepsi en az bir iPhone ve bir iPad’de geçmeli. Fotoğraftan kelime ekleme en çok hata çıkarabilecek işlev olduğu için ayrı bir grup halinde test edilir.

| ID | Senaryo | Beklenen sonuç |
| --- | --- | --- |
| T-01 | Fotoğraf: “reductions”, “studies”, “was increasing” seçilir | Kök olarak “reduction”, “study”, “increase” önerilir; kullanıcı düzeltebilir |
| T-02 | Fotoğraf: satır sonunda tireyle bölünmüş kelime (“cardio-vascular”) | Tek kelime olarak birleştirilir ya da kullanıcıya düzeltme imkânı verilir |
| T-03 | Fotoğraf: bulanık ya da eğik sayfa | Tanınan kelimeler gösterilir; hiçbiri tanınmazsa “Daha net bir fotoğraf dene” mesajı çıkar |
| T-04 | Fotoğraf: kısaltma ya da özel ad (“WHO”, “Pfizer”) | Eklenebilir ama çeviri zorlanmaz; anlam alanı boş bırakılabilir |
| T-05 | Fotoğraf: Türkçe metin | İngilizce kelime bulunamadı mesajı çıkar |
| T-06 | Fotoğraf: listemizdeki bir kelime | Kendi kelime kartımız açılır, çeviri çağrılmaz |
| T-07 | Fotoğraf: listede olmayan kelime; iOS 18, iOS 17.4 ve iOS 17.0’da ayrı ayrı | iOS 18’de cihaz içi çeviri, 17.4’te Apple çeviri penceresi, 17.0’da boş anlam alanı |
| T-08 | Kamera ve fotoğraf izni reddedilir | Açıklama ve Ayarlar’a giden düğme gösterilir; uygulama çökmez |
| T-09 | Seviye testi atlanır | Seviye Başlangıç olur; plan temel bantın ilk kelimeleriyle başlar |
| T-10 | Seviye testinde temel bant %100, akademik %50 | Temel kelimeler “tanıdık” olur; plan akademik banttan başlar |
| T-11 | Sınava 60 gün kalır, 600 yeni kelime var | Günlük yeni kelime 12 olur (600 ÷ 53, yukarı yuvarlanır) |
| T-12 | Sınava 5 gün kalır | Yeni kelime verilmez; yalnızca tekrar ve paragraf |
| T-13 | Kullanıcı iki gün uygulamayı açmaz | Kaçırılan kelimeler kalan günlere dağılır; tekrar hedefi 50’yi geçmez; seri sıfırlanır |
| T-14 | Sınav tarihi geçer | Yeni sınav seçme önerisi çıkar; ilerleme korunur |
| T-15 | Uçak modunda bir günlük plan tamamlanır | Her şey çalışır; internet gelince ilerleme iCloud’a eşitlenir |
| T-16 | Aynı kelime iPhone ve iPad’de çevrimdışı farklı değerlendirilir | Eşitlemede son güncellenen kayıt kazanır; veri kaybolmaz ya da kopyalanmaz |
| T-17 | iPhone’da satın alınır, iPad’de uygulama ilk kez açılır | Paket giriş ya da düğmeye basmadan açılır |
| T-18 | 3 aylık paketin 90. günü geçer | Ücretli içerik kilitlenir; ilerleme silinmez; yeniden satın alma önerilir |
| T-19 | Plan tamamlanır | Widget güncellenir; o günün hatırlatma bildirimi gitmez |
| T-20 | Paragrafta bir kelimeye ve bir cümleye uzun basılır | Kelime paneli 200 ms içinde, cümle çevirisi doğru cümleyle görünür |

## Yayın kabul kriterleri ve açık sorular

Uygulama 10 Ocak 2027’de aşağıdaki maddelerin hepsi işaretlenmişse App Store’a gönderilir.

- [ ] FR-01 – FR-19’un kabul kriterleri sağlanıyor
- [ ] T-01 – T-20 iPhone ve iPad’de geçiyor
- [ ] 2.800 kelime, 160 paragraf, 480 anlama sorusu ve 80 seviye testi sorusu kontrolcü onayından geçti
- [ ] Widget boş bir projeyle Mac olmadan derlendi ve cihazda çalıştı
- [ ] Satın alım ürünleri App Store Connect’te tanımlı ve sandbox’ta test edildi
- [ ] Gizlilik politikası, kullanım şartları ve NGSL/NAWL atıfı yayında
- [ ] Mağaza adı, alt başlık, anahtar kelimeler ve iPhone ile iPad ekran görüntüleri hazır
- [ ] Small Business Program başvurusu yapıldı

Açık sorular:

- Uygulamanın adı ne olacak?
- Dört kontrolcü kim olacak ve kontrol ücreti ne kadar?
- Seviye testindeki %70 eşiği ilk kullanıcı verisiyle değişecek mi?
- Ömür boyu paket 3 aylık paketin satışını yer mi? İlk dönemin satış dağılımına göre YÖKDİL/2 öncesinde karar verilecek.
- Kullanıcı aynı anda iki bölüme (örneğin YÖKDİL Sağlık ve YDS) çalışabilmeli mi?
