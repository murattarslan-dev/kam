# Savaş kural tablosu (v1)

> **Kaynak:** [https://claude.ai/artifact/WwYB7xgnedFq6du2DvFYf2](https://claude.ai/artifact/WwYB7xgnedFq6du2DvFYf2) · 11 Aralık 2026'daki hali, repoya aktarıldı.
>
> Savaş kurallarının onaylı tablosu (v1). **Güncellik:** belgede geçen "RPC motoru" ve "statlar sunucuda okunur" ifadeleri eskidir; güncel karar motorun telefonda, saf ve deterministik Dart olarak çalışmasıdır (bkz. `veri-modeli-ve-mimari.md`, `../kararlar.md`). Uyum ile hikayedeki "bağ" aynı mekaniktir; 11 Aralık'ta uyuma 0–100 puan ve mizaç eklendi (bkz. `../kararlar.md` bölüm 4, `../hikaye-aktarimi.md`).

8 Aralık 2026 · Murat'ın kararlarıyla kesinleşti. Yeni RPC motoru ve test senaryoları bu tabloya göre yazılacak.

## 1. Kurulum

- Her taraf 5 kahramanla girer: 3'ü sahada, 2'si yedekte.
- Savaştan önce taraf bir tanrı seçer (Kayra Han = Yer, Ülgen = Gök, Erlik = Kaos); tanrı savaşta 3 mucize verir.
- Kahraman statları sunucuda, oyuncunun kendi kahraman kaydından okunur; istemci stat göndermez.
- Savaşa bir rastgelelik tohumu atanır; savaştaki tüm rastgelelik bu tohumdan türetilir.
- Buff ve mucize tanımlarının savaş başındaki kopyası kullanılır; savaş sırasında yapılan yönetici değişiklikleri o savaşı etkilemez.
- İlk sırayı oyuncu (PvP'de lobiyi kuran) alır.

## 2. Tur akışı

- **Tur** = iki tarafın birer kez oynaması. Bir tarafın oynadığı kısım **sıra**dır.
- Sıra başında, sırası gelen tarafta şunlar bu sırayla olur:
  1. Kut eklenir (bölüm 4).
  2. O tarafın kahramanlarındaki DoT/HoT işler, ardından süreleri 1 azalır; süresi biten etki kalkar.
  3. Tur başı tetikli otomatik buff'lar çalışır.
- Sırası gelen tarafın sahadaki her canlı kahramanı **bir eylem** yapar: saldırı ya da takasla sahaya girme.
- Sahadaki canlı kahramanların hepsi eylemini kullandığında sıra karşıya geçer. Sayılırken yalnızca **şu an canlı ve henüz eylem yapmamış** kahramanlar dikkate alınır (eylem yapıp sonra ölen kahraman, diğerlerinin sırasını yemez).
- Oyuncu sırayı erken bitirebilir.

## 3. Eylemler

| Eylem | Eylem harcar mı | Kural |
| --- | --- | --- |
| Saldırı | Evet | Bir canlı düşman hedef seçilir, hasar bölüm 5'e göre. |
| Töz | Hayır | Kahraman aynı sırada Töz + saldırı yapabilir. Ortak Kut havuzundan ödenir. Her Töz, kahraman başına savaşta bir kez. Tek hedefli Tözlerde hedefi oyuncu seçer. |
| Takas | Evet, giren kahramanın | Sahadaki bir kahraman (canlı ya da ölü) ile canlı bir yedek yer değiştirir. Giren kahraman o sıra eylem yapamaz; diğerleri oynamaya devam eder. |
| Mucize | Hayır | Bölüm 8. |

## 4. Kut

- Kut **takımın ortak havuzudur**.
- Sıra başında: sahadaki her canlı kahraman için +1.
- Bir düşmanı öldürmek: +2 (saldırı, yansıtma, DoT ya da hasar emme ile, ölüm nasıl olursa olsun).
- Töz ve mucize maliyetleri bu havuzdan düşer.
- Başlangıç Kut'u 0; ikinci oynayan taraf ilk sırasında +1 ek alır (ilk oynamanın avantajını dengeler).
- Havuzun üst sınırı 10.

## 5. Hasar

```
Saldırı = saldırgan saldırısı × üçgen çarpanı × arena çarpanı(saldırganın alt grubu)
Savunma = hedef savunması × arena çarpanı(hedefin alt grubu)
Hasar   = en az 1, (Saldırı − Savunma) yuvarlanmış
```

- **Takım üçgeni:** avantajlı ×1,25, dezavantajlı ×0,8, aynı takım ×1. Kahramanın takımı elementinden gelir: Kaos = ateş, karanlık; Yer = orman (dağ), bozkır; Gök = rüzgar, su. Yön: Gök > Yer > Kaos > Gök (Gök Yer'i, Yer Kaos'u, Kaos Gök'ü yener).
- **Arena:** arenanın alt gruba (ateş, su, rüzgar, bozkır, orman, karanlık) göre çarpanları sürer. Arena muafiyeti buff'ı olan kahraman arena çarpanını 1 olarak görür.
- Eski 6'lı element hasar matrisi **kalkar**.
- Hasar sırası: gelen hasar çarpanları → yansıtma → takım arkadaşlarının emmesi (soak) → kalkan → hedefe kalan.
- Can 0'ın altına inmez. İstatistik ve XP'de **gerçekte düşülen can** sayılır (fazla vuruş sayılmaz); yansıtılan ve emilen hasar da sayılır.

## 6. Buff'lar

- Süre, **etkilenen kahramanın kendi sırasının başında** 1 azalır. "2 tur" yazan buff, sahibinin iki sırası boyunca geçerlidir. Süre −1 ise savaş boyunca sürer.
- Stat buff'ları (saldırı, savunma, maks. can) her hesapta aktif buff'lardan yeniden hesaplanır; kaybolmaz.
- Her otomatik buff'ın bir **sahibi** vardır (onu taşıyan kahraman ya da tanrı). Tetik koşulu sahibine göre değerlendirilir; "tüm takım" sahibin takımıdır.
- Aynı buff aynı kahramanda üst üste binmez, süresi yenilenir. Farklı buff'lar toplanır. Yansıtmada yalnızca en yüksek yüzde geçerli **(mevcut kural)**.
- Yedekteki kahramanın buff süreleri durur, DoT/HoT işlemez.

## 7. Ölüm ve kazanma

- Can 0 olan kahraman ölür; ölüm nasıl olursa olsun aynı işler: öldürene kredi ve +2 Kut, ölüm tetikleri.
- Ölü kahraman sahada kalır, takasla çıkarılabilir.
- **Kazanma:** bir tarafın sahadaki 3 kahramanı da ölünce o taraf kaybeder (yedekte canlı olsa bile).
- Aynı eylemde iki taraf da kaybetme koşuluna girerse eylemi yapan taraf kazanır.
- **Tur sınırı:** 25 tam turun sonunda savaş biter. Her taraf için kaybedilen can yüzdesi hesaplanır (yalnızca o an sahadaki 3 kahraman: toplam kaybedilen can / toplam maks. can; son anda taze yedek sokmak bilinçli bir strateji). Fark en az 20 puansa daha az kaybeden ezici üstünlükle kazanır, değilse berabere (örn. %30'a %35 kayıp berabere; eşik 20 puan).
- Çekilme ve süre aşımı sunucu saatine göre işlenir; PvP'de sıra süresi 60 sn **(mevcut)**.

## 8. Tanrı mucizeleri

- Seçilen tanrının 3 mucizesi vardır. Her mucizenin bir Kut maliyeti ve bir bekleme süresi (tur) vardır; değerler mucize verisinde tanımlanır.
- Kullanılan mucize, bekleme süresi dolunca yeniden kullanılabilir.
- Mucize kahraman eylemi harcamaz; sırada en fazla bir mucize.
- Bekleme süresi kullanan tarafın sıra başında azalır.

## 9. Motorun uyacağı teknik kurallar

- Her hamle tek RPC çağrısında, satır kilidi altında işlenir; istemci beklenen hamle numarasını gönderir, uyuşmazsa ret.
- Bot hamlesi aynı çağrıda hesaplanır. Botun geçerli hamlesi yoksa sıra karşıya geçer.
- Motor metin değil **yapılandırılmış olaylar** döner (tip, aktör, hedef, sayılar); metni istemci TR/EN kurar.
- XP sunucuda yazılır.
- Eksik ya da hatalı veri sessizce varsayılanla doldurulmaz; hata döner.

## Açık noktalar

Yok; tüm kararlar verildi. Sıradaki adım: Murat'ın oyun senaryolarını örnek test vakaları olarak eklemek.

## 10. Hasar kaynağı ve savaş raporu

- Her hasar ve öldürme bir **kaynakla** kaydedilir: saldırı (kahraman), Töz, mucize, DoT, yansıtma, emme.
- Savaş raporu hasarı ve öldürmeleri kaynağa göre gösterir. Mucizeden gelen hasar, aracı olan kahraman vursa bile mucizeye yazılır.
- Tek bir hamle birden çok alt saldırı doğurursa (mucize, yansıtma, emme, DoT), motor her birini **sıralı ayrı bir olay** olarak döner: saldıran, hedef, hasar, kalan can, ölüm, kaynak. İstemci bunları normal saldırılar gibi tek tek, sırayla animasyonla oynatır.

## 11. Kam ilerlemesi ve uyum

Kam savaşta eylem yapmaz; gücü kahramanlarla kurduğu uyumdan gelir.

- **Kahraman uyumu:** Bir kahramanla çıkılan her savaş +%0,6. 100 savaşta en fazla +%60.
- **Element uyumu:** Bir elementten kahramanla çıkılan her savaş o element için +%0,3, bağlı element (aynı takımdaki kardeş alt grup: Kaos = ateş + karanlık, Yer = orman/dağ + bozkır, Gök = rüzgar + su) için +%0,15. En fazla +%30.
- **Etki:** Uyum kahramanın saldırı, savunma ve maks. canını aynı yüzdeyle artırır: `stat = temel × kademe çarpanı (1 / 1,6 / 3,2) × (1 + 0,02 × seviye) × (1 + kahraman uyumu + element uyumu) + buff'lar`. Toplam en fazla +%90.
- **Kam seviyesi:** Kam her savaştan XP kazanır. Kam seviyesi uyumun ulaşabileceği tavanı açar: seviye 1–100, her 10 seviye iki tavanın da %10'unu açar (seviye 100'de tam %60 / %30). Kam seviyesi kademe kilidi de koyar: seviye 20 olmadan 2. kademe, 50 olmadan 3. kademe kahramana sahip olunamaz; paketler her zaman 1. kademe verir (öneri). Tavan dolu olsa da birikim devam eder, seviye atlayınca hemen geçerli olur **(varsayım)**.
- Kadrodaki 5 kahraman da (yedekler dahil) savaşa çıkmış sayılır; kaybedilen savaş da sayılır, terk edilen savaş sayılmaz **(varsayım)**.
- Uyum hikayede ve PvP'de geçerlidir. Sunucuda hesaplanır ve savaş başında kahraman statlarına yazılır.
- Örnek: 100 savaşlık uyumlu bir Gökbörü (×1,9), kamıyla uyumsuz ama birkaç seviye yukarıdaki bir Bürküt'ü yenebilir.
- **Kahraman seviyesi ve kademe:** kademe başına 10 seviye, en fazla 30. Seviye çarpanı = 1 + 0,02 × seviye (seviye başı +%2). Evrim kademesi temel statları üst üste artırır: 2. kademe ×1,6, 3. kademe ×2,0 daha (toplam ×3,2). Tam gelişmiş kahraman yaklaşık ×9,7. Eski sınırsız ×(1 + 0,2 × seviye) kalkar. Her kahramanın 3 Töz'ü vardır; tamgaları: 1. edinimde, 2. ve 3. evrimle açılır. Ayrıntı: [Kahraman gelişimi](https://claude.ai/artifact/DQruuxjWwzbZ5MXzxfm9GT).

## 12. Tamga ve takım erdemleri

Ayrıntılar: [Tanrıların erdem, kusur ve mucizeleri](https://claude.ai/artifact/65r3wVPVtfeyjhPnzUFB8V).

- **Tamga:** Töz'ü açan büyülü işaret. Kahraman bir Töz'ün tamgasını kazanmadıkça o Töz kapalıdır; motor, kahraman kaydında (sunucudan okunur) tamgası açık olmayan Töz'ü reddeder. "Kaos tamgası" = bir Kaos kahramanının Töz'ü. Tamganın nasıl kazanılacağı kahraman geliştirme tasarımında açık.
- **Erdem ve kusur:** kahramanın kendi takımından gelir (seçilen tanrıdan değil), bot ve rakip için de geçerli. Pasiftir: sahibi kahraman olan kalıcı otomatik buff'lar olarak tutulur (bölüm 6, süre −1). Her tetiklenme ayrı bir olay olarak döner; kusurdan gelen hasar raporda "kusur" kaynağıyla yazılır, öldürme sayılmaz.
- **Yer, Tevazu (kaosa dayanıklılık):** Erlik mucizelerinden ve Kaos tamgalarından gelen hasar ve zararlı etkiler Yer kahramanına yarı işler: hasar %50, süre yarıya (aşağı yuvarlanır, en az 1). Üçgen ve diğer kaynaklar etkilenmez.
- **Yer, İnat:** canlı Yer kahramanı takasla sahadan çıkarılamaz; yalnızca ölünce takasla çıkar.
- **Kargaşa ve Yer:** Yer kahramanları Kargaşa'da saldırı sırasına girmez, yalnızca hedef olur ve aldıkları hasar yarıya iner. Kargaşa, saldırabilecek kahramanın hedefi kalmayınca da durur.
- Üç tanrının erdem, kusur ve 9 mucizesi onaylı; ayrıntılar 12a–12c'de.

### 12a. Erlik / Kaos (onaylı, sayılar ilk tahmin)

- **Erdem, Ölüme meydan okur:** Kaos kahramanı savaşta bir kez, kaynağı ne olursa olsun öldürücü hasarı 1 canla atlatır. O vuruşu yapan düşman kahramanın **kan düşmanı** olur.
- **Kusur, Kana bulanır:** Ölümü atlattıktan sonra oyuncu bu kahraman için hedef seçemez; kahraman kan düşmanına saldırır (o ölü ya da yedekteyse en yüksek saldırılı canlı düşmana). Her vuruşta verdiği hasarın %20'si kendine döner ve bu onu öldürebilir. Kendi öfkesiyle ölen kahraman için rakip Kut almaz (tahmin); hasar raporda "kusur" kaynağıyla yazılır.
- **Kargaşa (8 Kut, bekleme 5):** S1 ve bölüm 12'deki Yer istisnası.
- **Ölüm Çağrısı (7 Kut, bekleme 5):** rakibin sahadaki, canı maks. canının %20'sinin altındaki tüm kahramanları anında öldürür; Yer kahramanlarında eşik %10. Her ölüm için kullanan taraf +2 Kut alır, raporda Ölüm Çağrısı'na yazılır.
- **Kan Bedeli (4 Kut, bekleme 3):** kullanan tarafın sahadaki canlı kahramanları maks. canlarının %20'sini feda eder (en az 1 canda kalır), 2 sıra boyunca saldırı ×1,5 alır. Can kaybı raporda Kan Bedeli'ne yazılır, öldürme sayılmaz.
- **Kan düşmanı kaynağı:** ölümcül vuruşu bir düşman kahraman yapmadıysa (mucize, DoT, Kargaşa'da takım arkadaşı) kan düşmanı rakibin sahadaki en yüksek saldırılı canlı kahramanıdır. Takım arkadaşı asla kan düşmanı olmaz.

### 12b. Ülgen / Gök (onaylı, sayılar ilk tahmin)

- **Erdem, Strateji:** Gök kahramanının Töz'ü 1 Kut daha ucuzdur (en az 1).
- **Kusur, Hafife alır:** Vuruş anında canı (mutlak değer) kendisininkinden düşük bir düşmanın saldırısını ya da Töz'ünü alırken Gök kahramanının savunması ×0,75 olur. Mucize ve DoT'ta işlemez (tahmin).
- **Yıldırım (5 Kut, bekleme 3):** rakibin sahadaki en yüksek canlı kahramanına maks. canının %35'i kadar hasar; savunma ve üçgen yok sayılır, hedefi oyuncu seçmez.
- **Ak Örtü (5 Kut, bekleme 4):** kullanan tarafın sahadaki kahramanları bir düşman sırası boyunca %40 yansıtma alır; en yüksek yansıtma kuralı geçerli.
- **Yazgı Bükümü (10 Kut, savaşta bir kez):** yalnızca kullanan tarafın kahramanları 3 tur önceki hâllerine döner: can, canlı/ölü, saha ve yedek dizilimi, buff ve DoT'lar. Ölüler dirilir. Rakip olduğu gibi kalır. Geri sarılmayanlar: Kut havuzu, rakibin kazandığı Kut, kullanılmış Töz hakları, bekleme süreleri ve savaşta bir kezlik erdem hakları (örn. Ölüme meydan okur; tahmin). 3 tur dolmadan kullanılırsa savaş başındaki hâle dönülür. Dirilen kahraman yeniden ölürse rakip yine +2 Kut alır.
- **Motor için:** her sıra başında tarafın durumu kaydedilir (son 3 tur yeterli). Yazgı Bükümü, son 3 turun ilgili olaylarını sondan başa **ters olaylar** olarak döner; istemci geri sarma animasyonunu bunlarla oynatır.

### 12c. Kayra Han / Yer (onaylı, sayılar ilk tahmin)

- **Erdem, Tevazu** ve **kusur, İnat:** bölüm 12'deki gibi.
- **Toprağın Koruması (4 Kut, bekleme 3):** kullanan tarafın sahadaki kahramanlarının savunması 2 sıra boyunca ×1,5.
- **Yarık (6 Kut, bekleme 5):** oyuncunun seçtiği bir düşmana maks. canının %10'u kadar hasar, savunma yok sayılır. O düşman bir sonraki sırasında eylem yapamaz, takasla çıkarılamaz ve Töz kullanamaz (tahmin); sıra sonu sayımında eylemini kullanmış sayılır.
- **Toprak Ana'nın Kucağı (10 Kut, savaşta bir kez):** kullanan tarafın sahadaki canlı kahramanları tam iyileşir; ölüler dirilmez, buff'lar kalır.
- Oyundaki tek diriltme Yazgı Bükümü'dür.

## 13. Saha, takım ve buff türleri

### Buff ve debuff türleri

| Tür | Etki |
| --- | --- |
| Stat değişimi | Saldırı, savunma ya da maks. canı artırır/azaltır (mutlak ya da yüzde). |
| DoT / HoT | Etkilenenin sıra başında hasar / iyileştirme. |
| Hasar emme | Takım arkadaşına gelen hasarın bir yüzdesini üstlenir. |
| Yansıtma | Gelen hasarın bir yüzdesini saldıran takıma dağıtır. |
| Kalkan | Belli miktar hasarı candan önce karşılar; bitince kalkar. |
| Alay | Düşmanın normal saldırıları ve tek hedefli Töz'leri bu kahramanı hedeflemek zorundadır. Mucizeler ve Yer kahramanları (tevazu, kışkırtılamaz) alayı yok sayar. Kana bulanmış Kaos kahramanı alayla karşılaşınca tek eylemde ikisine de vurur: önce alay edene, sonra kan düşmanına. Her vuruş o hedefin savunması ve üçgenine göre ayrı hesaplanır. Alay eden kan düşmanıysa tek vuruştur. Kendine dönen %20, iki vuruşun toplam hasarından hesaplanır. |
| Susturma | Kahraman Töz kullanamaz; saldırı ve takas serbest. |
| Eylem engeli | Kahraman sırasında eylem yapamaz, eylemini kullanmış sayılır. |
| Takas yasağı | Kahraman takasla çıkarılamaz. |
| Silme | Oyuncu hedef seçer: düşmansa olumlu buff'larını, dostsa debuff'larını en yeniden başlayarak N tane siler. Erdem, kusur, sinerji ve saha kuralları silinmez. |
| Arena muafiyeti | Kahraman arena element çarpanını 1 görür. |

- Hasar sırası: gelen hasar çarpanları (örn. tevazu) → yansıtma → emme → kalkan → can. Motor modeli: \[Sade savaş algoritması\](https://claude.ai/artifact/EiKESb5z38egpmUFbzTHLz). Tüm etkiler kodda tek katalog dosyasında; panelden buff eklenmez.

### Takım sinerjisi

- Sahadaki 3 kahramanın üçü de aynı takımdansa (Gök, Yer ya da Kaos) tüm statları +%10. Takasla dizilim bozulursa bonus hemen kalkar, kurulunca geri gelir.

### Saha kuralları (onaylı, sayılar ilk tahmin)

Her arenada element çarpanına ek olarak tek bir pasif kural vardır. Her iki tarafa eşit işler, silinemez, raporda kaynağı "saha"dır ve sahadan gelen ölümde kimse Kut almaz.

| Arena | Saha kuralı |
| --- | --- |
| Bozkır | Açık ova: takas eylem harcamaz, giren kahraman aynı sıra oynayabilir. |
| Orman | Yaşamın kaynağı: sahadaki herkes sırasının başında maks. canının %3'ü kadar iyileşir. |
| Tuna | Akan su: DoT'lar yarı hasar verir. |
| Karanlık Mağara | Yankı: yansıtma yüzdeleri +10 puan. |
| Yeraltı (Erlik'in katı) | Tamu'nun sıcağı: sahadaki herkes sırasının başında maks. canının %3'ü kadar hasar alır (en az 1 canda bırakır). |
| Gök Tengri | Gök katı: Töz'ler 1 Kut ucuz (en az 1). |
| Ergenekon | Demir dağ: mucize bekleme süreleri 1 kısa. |

## Örnek senaryolar (test vakaları)

### S1 · Erlik'in Kargaşa mucizesi

**Başlangıç:** A tarafı Erlik'i seçmiş. A'nın sahadaki 3 kahramanının canı çok düşük; B'nin 3 kahramanı yaklaşık %50 canda. A'nın yedeğinde tam canlı kahramanlar var. Mucizeye yetecek Kut var, bekleme süresi dolmuş.

**Hamleler:**

1. A'nın sırası: zayıf bir kahramanı tam canlı bir yedekle takas eder (giren kahraman o sıra oynamaz) ve sırayı erken bitirir.
2. B'nin sırası: normal oynar.
3. A'nın sırası: Kargaşa mucizesini kullanır. İki takımın sahadaki kahramanları kendi takım arkadaşlarına saldırır.

**Beklenen sonuç:**

- A'da yeni giren kahraman iki zayıf takım arkadaşını öldürür, kendisi kayda değer can kaybetmez.
- B'de en zayıf iki kahraman ölür, hayatta kalanın canı çok düşer.
- Mucize eylem harcamadığı için A'nın hayatta kalan kahramanı aynı sırada saldırabilir.
- Kargaşadaki bütün hasar ve öldürmeler raporda Kargaşa mucizesine yazılır.
- Kargaşadaki her saldırı ayrı bir olay olarak, gerçekleştiği sırayla döner; ekranda her biri normal saldırı gibi animasyonla, düşen can ve hasar sayısıyla oynatılır.

**Kargaşa kuralı:** Her takım sahadaki kendi kahramanlarıyla kendi içinde dövüşür. Saldırı sırası: en yüksek saldırılı canlı kahraman önce, sonra sıradaki. Her vuruş, en düşük canlı takım arkadaşını hedefler; hasar normal formülle (üçgen ×1) hesaplanır. Her takımda sahada tek canlı kahraman kalınca durur. Rastgelelik yok.

**Mucize öldürmeleri (genel kural):** Mucizeyi kullanan taraf, rakibin mucizeyle ölen her kahramanı için +2 Kut alır; kendi kayıpları için almaz. Mucize hasarı ve öldürmeleri XP vermez. S1'de A, B'nin iki kahramanı için +4 Kut alır.
