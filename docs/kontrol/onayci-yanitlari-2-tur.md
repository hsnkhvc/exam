# Onaycı raporuna yanıt (2. tur)

Bu belge 2. tur kontrol raporundaki her maddenin nasıl ele alındığını gösterir. Bütün değişiklikler `Content/*.json` dosyalarında yapıldı. Kontrol listeleri daha sonra bu dosyalardan yeniden üretildi. Kimlikler değiştirilmedi.

## 1. Kontrol listeleri

| Madde | Yapılan |
|---|---|
| 1.1 Sağlık listeleri güncel değil | Bütün listeler (4 bölüm, 31 dosya) JSON'dan yeniden üretildi. Bunun için yeni bir araç yazıldı: `tools/regenerate_review_sheets.py`. İçerik düzeltildikten sonra bu araç çalıştırılır, listeler elle düzenlenmez. Bir betik her örnek cümlenin listelerde JSON'daki hâliyle birebir yer aldığını doğruladı. |
| 1.2 Listede olmayan kayıtlar | Her bölüme bir **parti 00** listesi eklendi: `saglik-parti-00.md`, `fen-parti-00.md`, `sosyal-parti-00.md` ve `yds-parti-00.md`. Bu listelerde ilk 21/24 kelime, p001–p002 ve onların soruları ile 20 seviye testi sorusu yer alıyor. Artık 2.800 kelimenin, 177 paragrafın ve 611 sorunun her biri tam olarak bir listede. |
| 1.3 Onay durumu | Değişmedi: onaylı kayıt yok. Onaylar yeni listeler üzerinden verilmeli. |

## 2. Sorular

354 ana fikir ve çıkarım sorusunun tamamında şıklar yeniden yazıldı. Yanlış şıklar artık doğru şıkla aynı uzunlukta ve aynı yapıda. Bunlar "asla", "her zaman" gibi kolay elenen ifadeler yerine metindeki kelimeleri kullanan, inandırıcı ama yanlış ifadeler.

| Bölüm | Doğru şıkkın tek başına en uzun olduğu sorular (önce) | (şimdi) |
|---|---|---|
| Sağlık | 89 / 100 | 22 / 100 |
| Fen | 73 / 86 | 5 / 86 |
| Sosyal | 76 / 88 | 21 / 88 |
| YDS | 71 / 80 | 23 / 80 |
| **Toplam** | **309 / 354** | **71 / 354 (%20)** |

%20, beş şıkta rastlantıyla beklenen orandır.

**Cevap konumları:** Bağlam soruları da dahil olmak üzere bütün anlama sorularında doğru şık beş konuma eşit dağıtıldı. Sosyal'de dağılım 27 / 27 / 26 / 26 / 26 (A–E). (3. tur notu: Bu cümle yazıldığında YDS'nin yeni soruları dengelenmemişti; YDS 3. turda dengelendi, bkz. `onayci-yanitlari-3-tur.md`.) Seviye testi soruları her bant değişikliğinde yeniden üretildiği için dağılımları rastgele.

## 3. Yapı ve tutarlılık

| Madde | Yapılan |
|---|---|
| YDS bantları | Bantlar baştan atandı: **248 temel, 598 akademik, 154 alan**. Önce kelime sıklığıyla bir taslak çıkarıldı (wordfreq, Zipf ≥ 4,5 temel, < 3,3 alan), sonra kelimeler tek tek elden geçirildi. sea, arm, university, laptop, keyboard, kilometre, electricity ve note artık temel. YDS'de "alan" bandı belirli bir bilim alanının terimlerini (placebo, glacier, desalination…) ve sıklığı çok düşük ileri düzey kelimeleri kapsıyor. Seviye testi soruları yeni bantlara göre yeniden üretildi. |
| Çekimli başlıklar | quieter → **quiet**, deeper → **deep**, safer → **safe**, notes → **note**, authorities → **authority**, alga → **algae**. Anlam, kalıp ve örnekler başlığa göre güncellendi. Paragraflardaki hedef biçim (ör. "quieter") çekimli hâliyle kalabilir. |
| rely / rely on | yds-0082 **rely** kaldı. yds-0401 **depend on** oldu ve yds-p022'de "depend on them" olarak geçiyor. |
| Aynı örnek cümleler | Bölüm içindeki 2 çift, bölümler arasındaki 7 çift ve 3 prizma cümlesi giderildi. Değişen kelimeler: fen-0029 convert, sos-0142 historian, yds-0179, fen-0514, yds-0550, yds-0019, yds-0065, yds-0579, yds-0969, fen-0050 spectrum ve fen-0177 split. Bir betikle 2.800 örnek cümlenin hiçbirinin tekrarlanmadığı doğrulandı. |
| Yazım | sos-0017 **urbanisation** (sos-p001, sos-p040 ve soru şıkları dahil). yds-0700 **trade-off** (yds-p035 dahil). sos-0582 downtown yerine **city centre**, bant temel (sos-p043 dahil). |

## 4. İçerik düzeltmeleri

Raporun 4. bölümündeki önerilerin hepsi uygulandı. Aşağıda yalnızca öneriden farklı uygulananlar ya da ek bir değişiklik gerektirenler var.

- **fen-0434 brine:** Örnek çeviri "Derişik tuzlu su…" oldu. Anlamlardaki "salamura" da "derişik tuzlu su" ile değiştirildi.
- **fen-p021:** "As a result" yerine "For example" yazıldı. "result" kelimesinin paragrafla bağı kopmasın diye bir önceki cümle "…without losing their quality; as a result, recycling saves energy…" oldu. Orada gerçekten bir sonuç ilişkisi var.
- **fen-p029:** "Researchers believe" yazıldı. "assume" kelimesi bu paragrafa bağlı tek kelime olduğu için uyku cümlesine doğal bir kullanım eklendi: "…so it would be wrong to assume that sleep is wasted time."
- **sos-0486 expectancy:** "average expectancy" kalıbı yerine "life expectancy at birth = doğumda beklenen yaşam süresi" geldi.
- **yds-0323 paradox:** Yeni örnek bilgi iddiası içermiyor: "The sentence 'I always lie' is a famous paradox."
- **yds-0494 casualty:** Yeni örnek "The earthquake caused heavy casualties." Çevirisi "Deprem çok sayıda kişinin ölümüne ve yaralanmasına yol açtı." Böylece ölüler de kapsanıyor.
- **sag-p044:** "…spreads down the arm or causes numbness in the hand" yazıldı. Hedef kelime foot yerine hand oldu. Bağlantısız kalmasın diye **foot** diyabet paragrafına (sag-p038) eklendi: "…so patients are taught to check each foot daily." Bu paragraf 15 hedef sınırını aşmasın diye "persistent" hedefi kaldırıldı. Bu kelime sag-p041'de bağlı kalıyor. sag-p044'ün çıkarım sorusu ve açıklaması da yeni metne göre güncellendi.
- **sag-p048:** "undergo" yazıldı. Yan etki cümlesi "side effects are easier to manage than in the past" oldu. **undertake**, **readily** ve **negligible** yalnızca bu paragrafa bağlıydı; negligible'ın bağlam sorusu da var. Bu yüzden üç kelime doğal kullanımlarla korundu: "researchers still undertake trials of new drugs", "control nausea readily" ve "side effects such as hair loss are rarely negligible".
- **sag-p047 (isteğe bağlı):** Son cümle sadeleştirildi: "a pharmacist prepares the painkillers, some of which are given with a syringe, and good care in the subsequent days improves the outcome". **determine** ilk cümleye taşındı: "…a careful sequence of checks to determine whether it is safe to proceed."

## YDS'de paragrafsız kelimeler (kapandı)

YDS'de 446 kelime hiçbir paragrafta geçmiyordu. Ürün sahibi bunların da bağlanmasını istedi. Bunun için 30 yeni paragraf (yds-p041–p070) ve 90 anlama sorusu yazıldı. Artık 1.000 kelimenin her biri en az bir paragrafta hedef. Yeni kayıtlar `yds-parti-07.md` … `yds-parti-10.md` listelerinde onay bekliyor.

Aynı nedenle Fen'de bağsız kalan 16 kelime (çoğu bağlaç ve zarf) için 2 paragraf (fen-p044–p045, `fen-parti-07.md`), Sosyal'deki 8 kelime için 1 paragraf (sos-p045, `sosyal-parti-08.md`) yazıldı. Artık dört bölümde de paragrafsız kelime yok.

## Doğrulama

- `swift test`: 42 testin tamamı geçti, içerik doğrulayıcı hata vermedi.
- Bütün listeler `tools/regenerate_review_sheets.py` ile yeniden üretildi.
