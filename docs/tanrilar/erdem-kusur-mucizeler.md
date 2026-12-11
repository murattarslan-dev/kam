# Tanrıların erdem, kusur ve mucizeleri (taslak v1)

> **Kaynak:** [https://claude.ai/artifact/65r3wVPVtfeyjhPnzUFB8V](https://claude.ai/artifact/65r3wVPVtfeyjhPnzUFB8V) · 11 Aralık 2026'daki hali, repoya aktarıldı.
>
> Tanrı takımlarının erdem/kusurları ve 9 mucize (hepsi onaylı; sayılar ilk tahmin). **Güncellik:** "Hikayede" alt başlıkları eski hikaye taslağına aittir; hikaye için `../hikaye/hikaye-v2.md` geçerlidir.

Dec 8, 2026 · Murat

Her tanrının hizmetkârları tek bir erdem ve tek bir kusur taşır; ikisi de savaşta tek cümlelik bir kurala, hikayede tekrar eden bir davranışa dönüşür. Her tanrının 3 mucizesi var: 4'ü hasar ya da kontrol, 5'i destek. Bütün sayılar (yüzdeler, Kut maliyetleri, bekleme süreleri) ilk tahmindir, oyun testinde ayarlanacak.

| Tanrı (takım) | Erdem | Kusur | Mucizeler (Kut / bekleme) |
| --- | --- | --- | --- |
| Erlik (Kaos) | Ölüme meydan okur: savaşta bir kez öldürücü vuruşu 1 canla atlatır | Kana bulanır: ölümü atlatınca hedef seçilemez, öfkesi onu öldürebilir | Kargaşa (8 / 5), Ölüm Çağrısı (7 / 5), Kan Bedeli (4 / 3) |
| Ülgen (Gök) | Strateji: Töz'ü 1 Kut ucuz | Kibir: canı kendisinden düşük düşmana karşı savunma ×0,75 | Yıldırım (5 / 3), Ak Örtü (5 / 4), Yazgı Bükümü (10 / savaşta bir kez) |
| Kayra Han (Yer) | Tevazu: kaosa dayanıklı; Erlik mucizelerinden ve Kaos tamgalarından yarım etkilenir | İnat: canlıyken takasla çıkarılamaz | Toprağın Koruması (4 / 3), Yarık (6 / 5), Toprak Ana'nın Kucağı (10 / savaşta bir kez) |

## Ortak kurallar

- **Kime işler (Murat'ın kararı):** erdem ve kusur, kahramanın kendi takımından gelir. Kaos kahramanı hangi tanrı seçilirse seçilsin öfkelidir. Bot ve rakip kahramanlar için de aynı kurallar geçerlidir.
- **Pasiftir:** erdem ve kusur eylem, Kut ya da bekleme süresi istemez; motor bunları sahibi kahraman olan kalıcı otomatik buff'lar olarak tutar (kural tablosu bölüm 6, süre −1).
- **Ekranda görünür:** her tetiklenme ayrı bir olay olarak döner (örn. "Öfkelendi", "Sarsıldı") ve kahramanın üstünde simgeyle gösterilir. Oyuncu kusuru sürprizle değil, bilerek yönetmeli.
- **Savaş raporu:** kusurdan gelen hasar (örn. öfkenin kendine verdiği zarar) kaynağı "kusur" olarak yazılır; öldürme sayılmaz, kimse Kut almaz.
- **Mucize öldürmeleri:** S1'deki genel kural tüm mucizelerde geçerli: rakibin mucizeyle ölen her kahramanı için +2 Kut, XP yok.
- **Tamga:** Töz'leri açığa çıkaran büyülü işaretler (Murat). Savaşta bir kahramanın Töz'ü, onun tamgası üzerinden çalışır; bu yüzden "Kaos tamgası" bir Kaos kahramanının Töz'ü demektir. Kural tablosundaki Töz kuralları (eylem harcamaz, Kut'tan ödenir, kahraman başına savaşta bir kez) değişmez. Tamga kazanılır (Murat'ın kararı): kahraman bir Töz'ün tamgasını kazanmadıkça o Töz kapalıdır. Savaş kuralına tek ek: motor, kahraman kaydında tamgası açık olmayan Töz'ü reddeder (statlar gibi sunucudan okunur). Tamganın nasıl kazanılacağı (hikaye, seviye, satın alma) kahraman geliştirme tasarımına kalır.

## Erlik (Kaos): cesaret ve öfke

### Savaşta

- **Erdem, Ölüme meydan okur (Murat'ın kararı):** Kaos kahramanı savaşta bir kez, onu öldürecek hasarı alınca 1 canda kalır. Hangi kaynaktan gelirse gelsin (saldırı, Töz, mucize, DoT) geçerlidir. Kahramanı öldürecek vuruşu yapan düşman "kan düşmanı" olarak kaydedilir.
- **Kusur, Kana bulanır (Murat'ın kararı):** Ölümü atlatan kahraman o andan sonra öfkelidir. Oyuncu onun hedefini seçemez; kahraman kan düşmanına saldırır (o ölü ya da yedekteyse en yüksek saldırılı canlı düşmana). Her saldırısında verdiği hasarın %20'si kendine döner ve bu onu öldürebilir. İyileştirilmezse son bir intikam vuruşu yapıp düşer. Kendi öfkesiyle ölen kahraman için rakip Kut almaz (tahmin).
- **Oyuncuya kalan karar:** ölümü atlatan kahramanı iyileştirmek, takasla çekmek ya da son intikam vuruşuna bırakmak oyuncunun seçimidir.

### Hikayede

- Erlik'in hizmetkârları ilk hücum eden, geri çekilmeyi utanç sayan savaşçılardır. Diyaloglarında kışkırtılmaya hep açıktırlar.
- Hikayede tekrar eden kalıp: düşman bir Kaos kahramanını kışkırtır, kahraman pusuya kendisi yürür. Kam ara sahnede onu durdurmaya çalışır ya da saldırmasına izin verir; seçim sonraki savaşın başlangıç canını ya da düşman dizilimini değiştirir (tahmin, hikaye tasarımına bağlı).
- Erlik adına sonu seçen oyuncu, bu öfkeyi bir silah olarak kabullenir; meydan okuma sonunda ise kam, Erlik'in hizmetkârlarını öfkeleriyle kendi kendilerine yıktırır.

### Mucizeler

**Kargaşa (8 Kut, bekleme 5, kontrol + hasar):** kural tablosundaki S1 senaryosu aynen geçerli. Ek kural: Yer kahramanları Kargaşa'da saldırmaz (tevazu), yalnız hedef olabilir ve aldıkları hasar yarıya iner.

#### S2 · Ölüm Çağrısı (7 Kut, bekleme 5, hasar · Murat'ın kararı)

**Başlangıç:** A tarafı Erlik'i seçmiş. B'nin sahasında üç kahraman var: Gök kahramanı %15 canda, Yer kahramanı %15 canda, Kaos kahramanı %10 canda ve ölümü henüz atlatmamış.

**Hamleler:**

1. A'nın sırası: Ölüm Çağrısı'nı kullanır.

**Beklenen sonuç:**

- Canı maks. canının %20'sinin altındaki her düşman anında ölür; savunma ve üçgen önemsizdir.
- Gök kahramanı ölür.
- Yer kahramanı ölmez: tevazu, Erlik mucizelerinin etkisini yarıya indirir, Yer için eşik %10'dur.
- Kaos kahramanı Ölüme meydan okur ile 1 canda kalır ve Kana bulanır; kan düşmanı yok, bu yüzden en yüksek saldırılı A kahramanına saldırır.
- A, Ölüm Çağrısı'yla ölen her B kahramanı için +2 Kut alır (burada +2); XP yok, öldürme raporda Ölüm Çağrısı'na yazılır. Her infaz ayrı bir olay ve animasyon olarak sırayla oynatılır.

#### S3 · Kan Bedeli (4 Kut, bekleme 3, destek · Murat'ın kararı)

**Başlangıç:** A tarafı Erlik'i seçmiş. A'nın sahasında iki Kaos kahramanı (biri %60, biri %55 canda) ve bir Gök kahramanı (%80 canda) var.

**Hamleler:**

1. A'nın sırası: Kan Bedeli'ni kullanır, ardından üç kahraman saldırır.

**Beklenen sonuç:**

- A'nın sahadaki her canlı kahramanı maks. canının %20'sini kaybeder (en az 1 canda kalır) ve 2 sıra boyunca saldırı ×1,5 kazanır.
- Feda ölümcül değildir, bu yüzden Ölüme meydan okur tetiklenmez ve hak harcanmaz.
- Mucizenin kendi takımına verdiği can kaybı raporda "Kan Bedeli" olarak yazılır, öldürme sayılmaz.
- Bu, Erlik'in tasarım fikridir: güç hep bir bedelle gelir ve canı bilerek harcamak bir stratejidir.

## Ülgen (Gök): bilgelik ve kibir

### Savaşta

- **Erdem, Strateji (Murat'ın kararı):** Gök kahramanının Töz'ü 1 Kut daha ucuzdur (en az 1). Bilge olan gücünü tutumlu kullanır.
- **Kusur, Kibir, hafife alır (Murat'ın kararı):** Gök kahramanı, o anki canı kendisininkinden düşük bir düşmanın saldırısını ya da Töz'ünü alırken savunması ×0,75 olur. Zayıf gördüğü rakipten güçlü bir hamle beklemez. Canlar vuruş anında mutlak değerle karşılaştırılır; mucize ve DoT hasarında işlemez (tahmin).

### Hikayede

- Ülgen'in hizmetkârları her şeyi bildiğini sanan danışmanlar ve komutanlardır; planları kusursuzdur, ta ki rakip beklenmedik bir şey yapana kadar.
- Tekrar eden kalıp: Gök karakteri bir planın neden başarısız olamayacağını anlatır, ardından tam o noktadan vurulur. Kam uyarırsa küçümsenir; bu sahneler Gök karakterlerinin kendi kibirleriyle yüzleşmesine yer açar.
- Ülgen adına son, bilgeliğin kibirden arındığı yol olarak; meydan okuma sonunda ise Ülgen'in "her şeyi gören" düzeninin bir kamın beklenmedik hamlesiyle sarsılması olarak kurulabilir.

### Mucizeler

#### S4 · Yıldırım (5 Kut, bekleme 3, hasar · Murat'ın kararı)

**Başlangıç:** A tarafı Ülgen'i seçmiş. B'nin sahasında en yüksek canlı kahraman tam canlı bir Kaos kahramanı.

**Hamleler:**

1. A'nın sırası: Yıldırım'ı kullanır.

**Beklenen sonuç:**

- Yıldırım, B'nin sahadaki en yüksek canlı kahramanına maks. canının %35'i kadar hasar verir; savunma ve üçgen yok sayılır, hedefi oyuncu seçmez (gökten iner).
- Hedef Yer kahramanı olsaydı da tam %35 alırdı: tevazu yalnızca kaosa karşı korur.
- Yıldırım bir Kaos kahramanını öldürecek olsaydı, Ölüme meydan okur ile 1 canda kalırdı.
- Hasar ve olası öldürme raporda Yıldırım'a yazılır.

#### S5 · Ak Örtü (5 Kut, bekleme 4, destek · Murat'ın kararı)

**Başlangıç:** A tarafı Ülgen'i seçmiş. B'nin sırası gelecek; B'nin sahasında saldırısı yüksek iki kahraman var.

**Hamleler:**

1. A'nın sırası: Ak Örtü'yü kullanır, sırayı bitirir.
2. B'nin sırası: üç kahraman da saldırır.

**Beklenen sonuç:**

- A'nın sahadaki her kahramanı 1 sıra (kendi bir sonraki sıra başına kadar) %40 yansıtma kazanır.
- B'nin her vuruşunun %40'ı saldırana döner (kural tablosu hasar sırası: yansıtma → emme → hedef). Kahramanda daha yüksek bir yansıtma varsa yalnızca yüksek olan geçerli (mevcut kural).
- Yansıtmayla ölen B kahramanı için A +2 Kut alır; hasar Ak Örtü'ye yazılır.

#### S6 · Yazgı Bükümü (10 Kut, savaşta bir kez, destek · Murat'ın kararı)

**Başlangıç:** A tarafı Ülgen'i seçmiş. Son 3 turda B, A'nın iki kahramanını öldürmüş, üçüncüsünü %20 cana indirmiş. B'nin kahramanları da bu sürede yara almış, biri ölmüş.

**Hamleler:**

1. A'nın sırası: Yazgı Bükümü'nü kullanır.

**Beklenen sonuç:**

- A'nın kahramanları 3 tur önceki hâllerine döner: can, canlı ya da ölü olma, saha ve yedek dizilimi, buff'lar ve DoT'lar. O sırada ölen iki kahraman dirilir.
- B olduğu gibi kalır: aldığı hasar ve ölen kahramanı geri gelmez. Yalnızca A'nın zamanı geri sarılır.
- Geri sarılmayanlar: Kut havuzu, B'nin öldürmelerden kazandığı Kut, A'nın kullandığı Töz hakları ve mucize bekleme süreleri (tahmin; aksi hâlde mucize sınırsız kaynak üretir).
- Savaş henüz 3 turu doldurmadıysa A savaş başındaki hâline döner.
- **Geri sarma animasyonu:** motor, son 3 turda A'nın kahramanlarına dokunan her olayı (vuruş, ölüm, takas, iyileşme) sondan başa doğru ters olaylar olarak döner. İstemci bunları geri sarar gibi oynatır: düşen can geri yükselir, ölen kahraman ayağa kalkar, takas geri alınır. Oyuncu, öldürdüğü iki kahramanın hiçbir şey olmamış gibi karşısında yeniden dirildiğini görür.
- Motor bunun için her sıra başında tarafın durumunu kaydeder (son 3 tur yeterli); olay kaydı zaten savaş raporu için tutuluyor (kural tablosu bölüm 10).
- Dirilen kahramanları öldüren B kahramanları onları tekrar öldürürse yine +2 Kut alır. Geri dönen can raporda Yazgı Bükümü'ne yazılır, XP vermez.
- Oyundaki tek diriltme bu mucizededir.

## Kayra Han (Yer): tevazu ve bir kusur

### Savaşta

- **Erdem, Tevazu:** Yer kahramanı kibir ve hırsla sarsılmaz. Kaosa dayanıklıdır: Erlik mucizelerinden ve Kaos kahramanlarının tamgalarından (Töz'lerinden) gelen hasar ve zararlı etkiler yarıya iner (hasar %50, süre yarıya, aşağı yuvarlanır, en az 1). Aklını çelen mucizeler (Kargaşa gibi) onu saldırtmaz.
- **Kusur, İnat (kök salmış), Murat'ın kararı:** canlı Yer kahramanı takasla sahadan çıkarılamaz, yalnızca ölünce çıkar. Değerlendirilen seçenekler:

| Seçenek | Savaş kuralı | Hikayedeki karşılığı |
| --- | --- | --- |
| İnat / kök salmış (seçildi) | Canlı Yer kahramanı takasla sahadan çıkarılamaz; yalnızca ölünce çıkar. | Toprak gibi yerinden oynamaz; geri çekilme emrine uymaz, değişime direnç gösterir. |
| Tembellik / ağır kalkar | Yer kahramanının savaştaki ilk sırasında saldırısı ×0,5. | Harekete geçmek için son ana kadar bekler; "acele işe şeytan karışır" der. |
| Kanaatkârlık / hırssızlık | Yer kahramanının öldürmesi +2 yerine +1 Kut kazandırır. | Zafer ve güç peşinde koşmaz; yetinir, bu yüzden fırsat kaçırır. |

İnat'ı öneriyorum çünkü mevcut takas kuralına tek bir yasak ekler, Yer temasına en çok uyanıdır ve oyuncuya gerçek bir bedel ödetir: S1'deki gibi zayıf kahramanı taze yedekle değiştirme hamlesi Yer kahramanıyla yapılamaz.

### Hikayede

- Kayra Han'ın hizmetkârları çiftçiler, çobanlar, yaratmayı ve korumayı seçen sessiz savaşçılardır. Övünmezler; Erlik'in kışkırtması ve Ülgen'in ayartması onlara işlemez.
- Kusurları hikayede "geri çekilmeyi reddetme" sahnelerinde görünür: köyü terk etmezler, kamın planına uymayıp yerlerinde kalırlar.
- Kayra Han adına son, yaratılışı korumanın yolu; meydan okuma sonunda ise kam, onların hiç kıpırdamayan düzenini yıkmak zorundadır.

### Mucizeler

#### S7 · Toprağın Koruması (4 Kut, bekleme 3, destek · Murat'ın kararı)

**Başlangıç:** A tarafı Kayra Han'ı seçmiş. B'nin sırası gelecek; B'nin sahasında saldırısı yüksek üç kahraman var.

**Hamleler:**

1. A'nın sırası: Toprağın Koruması'nı kullanır, kahramanlarıyla normal saldırır.
2. B'nin sırası: üç kahraman da saldırır.

**Beklenen sonuç:**

- A'nın sahadaki her kahramanının savunması 2 sıra boyunca ×1,5 olur (süre, kahramanın kendi sıra başında azalır).
- B'nin vuruşları yükselmiş savunmaya karşı hesaplanır; düşük saldırılı vuruşlar en az 1'e iner.
- Buff yedekteki kahramanlara verilmez; takasla giren kahraman almaz.

#### S8 · Yarık (6 Kut, bekleme 5, hasar + kontrol · Murat'ın kararı)

**Başlangıç:** A tarafı Kayra Han'ı seçmiş. B'nin sahasında saldırısı en yüksek kahraman bir Kaos kahramanı; B onu bir sonraki sırasında takasla güvenli yere çekmeyi planlıyor.

**Hamleler:**

1. A'nın sırası: Yarık'ı kullanır, hedef olarak Kaos kahramanını seçer.
2. B'nin sırası: B oynar.

**Beklenen sonuç:**

- Hedef maks. canının %10'u kadar hasar alır (savunma yok sayılır) ve toprağa gömülür.
- Gömülü kahraman B'nin bir sonraki sırasında eylem yapamaz ve takasla çıkarılamaz. Töz de kullanamaz (tahmin; aksi hâlde gömülme yarım kalır).
- B'nin diğer kahramanları normal oynar. Sıra sonu sayımında gömülü kahraman "eylemini kullanmış" sayılır, sırayı bekletmez.
- Gömülme, kahramanın kendi sırasının sonunda kalkar. Yer kahramanı da tam etkilenir: Yarık kaos değildir.
- Hasar ve olası öldürme raporda Yarık'a yazılır.

#### S9 · Toprak Ana'nın Kucağı (10 Kut, savaşta bir kez, destek · Murat'ın kararı)

**Başlangıç:** A tarafı Kayra Han'ı seçmiş, Kut havuzu dolu (10). A'nın sahasında iki canlı kahraman (%25 ve %40 canda) ve bir ölü kahraman var.

**Hamleler:**

1. A'nın sırası: Toprak Ana'nın Kucağı'nı kullanır, ardından kahramanlarıyla saldırır.

**Beklenen sonuç:**

- A'nın sahadaki canlı kahramanları maks. canlarına kadar iyileşir. Ölü kahraman dirilmez, yedektekiler etkilenmez.
- Buff ve DoT'lar olduğu gibi kalır (tahmin, basit tutmak için).
- Mucize eylem harcamadığı için iyileşen kahramanlar aynı sırada saldırabilir.
- İyileşme raporda Toprak Ana'nın Kucağı'na yazılır, XP vermez.
- Diriltme yalnızca Ülgen'in Yazgı Bükümü'nde var; Kayra canlıları korur, Ülgen zamanı geri alır.

## Açık sorular ve tahminler

- [x] Erdem ve kusur kahramanın kendi takımına işler.
- [x] Tamga: Töz'leri açığa çıkaran büyülü işaret; kazanılmadıkça Töz kapalı.
- [x] Yer kahramanları kaosa dayanıklı (Erlik mucizeleri ve Kaos tamgaları yarı etki).
- [x] Erlik, Ülgen ve Kayra'nın erdem, kusur ve mucizeleri tek tek onaylandı (8 Aralık 2026).
- [ ] **Tamga nasıl kazanılır?** Kahraman geliştirme konusunda ayrıca ele alınacak.
- [ ] **"Tahmin" işaretli ayrıntılar** (öfkeyle ölende Kut yok, Yarık'ta Töz yasağı, Hafife alır'ın mucizede işlememesi, Toprak Ana'da buff'ların kalması) testte doğrulanacak.

* Tüm yüzdeler, Kut maliyetleri ve bekleme süreleri ilk tahmindir. Ortalama Kut kazanımı sıra başı 3 (havuz sınırı 10) olduğundan maliyetler 4-10 aralığında tutuldu.
* Senaryolar onaylanınca kural tablosuna S2-S9 olarak test vakası diye eklenebilir.
