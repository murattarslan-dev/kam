# Kam: arayüz parçaları ve Nano Banana promptları

Kaynak: Murat'ın 5 referans ekranı (ana sayfa, kahraman kartı, hikaye sahnesi, Sezon 1 haritası, savaş ekranı).

## 1. Temel kural: neyi kod çizer, ne görsel olur

**Kod (Flutter) çizer, görsele GÖMÜLMEZ:**
- Tüm yazılar: başlıklar, isimler, replikler, buton etiketleri, sayılar, "TÖZ", "YEDEK", "MUCİZE". Oyun TR + EN olacağı için yazılı her görseli iki kez üretmek gerekir; bu yüzden görsellerde yazı olmayacak.
- Barların dolu kısmı (can, bağ, XP), sayaç, tur numarası, Kut kürelerinin kaçının dolu olduğu.
- Yerleşim, boşluklar, parıltı ve titreşim gibi basit efektler (gerekirse Rive).
- Takım üçgeni diyagramı (3 amblem görseli + kodla çizilen oklar).
- Orhun yazısı şeritleri: Old Turkic Unicode fontuyla kod yazar. Böylece gerçek ve anlamlı kelimeler olur (YZ rastgele işaretler üretiyor).

**Görsel olur:**
- Çerçeveler ve paneller (9-slice: köşeler sabit kalır, kenarlar uzar, orta boş).
- Butonların gövdesi (normal / basılı / pasif).
- Kart çerçeveleri (Gök, Yer, Kaos çeşitleri).
- İkonlar, amblemler, tamgalar, madalyonlar.
- Portreler ve karakter çizimleri (her karakter ayrı).
- Arka planlar (sahne, arena, harita zemini; üstünde arayüz olmadan).
- Döşenebilir şeritler (kilim, deri, kemik).

## 2. Üretim kuralları (her parça için)

1. Ana sayfa ve savaş ekranı görsellerini her istekte **stil referansı** olarak ekle.
2. Nano Banana gerçek şeffaflık vermiyor. Parçayı **düz, tek renk zemin** üzerine ürettir (yeşil #00FF00 ya da düz beyaz; parça yeşil içeriyorsa beyaz kullan). Sonra arka planı sil (remove.bg, Photoshop ya da rembg).
3. Büyük üret, sonra küçült: ikonlar 1024×1024, paneller en az 1536 px.
4. 9-slice paneller için kenar kalınlığının her yerde aynı ve ortanın düz boş olması şart. Promptta mutlaka belirt.
5. Bir parçanın tüm durumlarını (normal/basılı/pasif, Gök/Yer/Kaos) **aynı görselde yan yana** iste; böylece tutarlı çıkarlar. Sonra kes.
6. Her promptun sonuna şunu ekle: `No text, no letters, no numbers, no watermark.`

### Ortak stil öneki (her promptun başına)

> Game UI asset for a dark epic painterly 2D fantasy mobile game, Turkic steppe mythology, matching the attached reference screens exactly: worn dark leather, aged bronze with gold highlights, carved bone, red-black-ochre kilim patterns, tamga symbols. Single isolated asset, centered, front view, flat pure #00FF00 background, no shadow on background, crisp edges.

## 3. Parça listesi ve promptlar

### A. Paneller ve çerçeveler (9-slice)

**A1. Ana panel (koyu deri + bronz kenar)**: diyalog kutusu, stat paneli, bölüm paneli, bağ paneli.
> Rectangular UI panel frame, 1536×1024. Border of aged bronze with riveted corners and small carved bone corner ornaments; inner area plain dark brown leather, completely flat and empty. Border thickness identical on all four sides. Suitable for 9-slice scaling.

**A2. Başlık plakası**: "STATS PANEL", "BAĞ", "TÖZ YETENEĞİ" gibi bölüm başlıkları.
> Horizontal ornamental title plaque, bronze frame with pointed arrow-shaped ends, dark leather center, empty center, 1536×384, left and right ends identical (3-slice).

**A3. Ekran üst çerçevesi (başlık bandı)**: kahraman kartının ve ana sayfanın üst kemeri.
> Wide top header frame for a phone screen, carved wood and bronze with a central diamond kilim medallion, crossed bone tusks on top, empty dark leather band for a title, 1536×512, symmetrical.

**A4. Ekran kenarı (sol/sağ dikey şerit)**: kahraman kartı yan kenarları.
> Vertical seamless tileable border strip, dark carved wood with bronze diamond studs and empty runic channel, 256×1024, tiles seamlessly top to bottom.

**A5. Sezon başlığı (kemikli asma pankart)**: haritadaki "SEZON 1: DOĞU".
> Hanging banner sign suspended on a horizontal wooden pole with bone tusks and charms hanging from ropes, banner plate of red leather with bronze frame, empty center, 1536×640.

**A6. İsim plakası (hikaye sahnesi)**: konuşan karakterin adı + tamga yuvası.
> Speaker name plate, bronze frame with a square tamga socket on the left and an empty dark leather area on the right, 1024×320.

### B. Butonlar (normal / basılı / pasif tek görselde)

**B1. Ana buton (turuncu-köz)**: YÜKSELT, BAŞLA.
> Three versions of the same horizontal game button side by side: normal (glowing ember orange center, bronze frame with pointed ends), pressed (slightly darker, inset), disabled (desaturated gray-brown). Empty center, each 1024×256, horizontally stretchable middle.

**B2. İkincil buton (yeşil)**: YETENEK GELİŞTİR.
> Same as B1 but with a deep jade green center.

**B3. Seçenek butonu (ikilem)**: hikaye sahnesindeki iki seçenek.
> Wide dialogue choice button, dark red leather center with subtle kilim pattern at the right end, bronze frame with small diamond tips at both ends, square icon socket on the left, empty, 1536×256. Two versions: normal and highlighted (warm glow).

**B4. Yuvarlak SALDIR butonu**
> Large round attack button, bronze ring with runic engravings and flames licking the rim, molten ember center, empty, 1024×1024. Three versions: normal, pressed, disabled.

**B5. Küçük TÖZ / TAKAS rozet butonu**
> Small rounded badge button, bronze frame, three color versions side by side: gold (ready), red (enemy), gray (not enough Kut). Empty center, each 512×192.

**B6. Kare ikon butonu (geri, kapat, ayar, posta)**
> Square bronze icon button frame with carved corners, dark leather center, empty, 512×512. Normal and pressed versions.

**B7. Alt menü sekmesi**
> Square navigation tab tile, bronze frame with dark center, two versions: inactive (dull bronze) and active (glowing gold frame with warm inner light). Empty center, each 512×512.

### C. Kartlar (savaş)

**C1. Kahraman kartı çerçevesi, 3 takım**
> Three portrait-orientation hero card frames side by side, 2:3 ratio, each 768×1152: bronze frame with an empty transparent window for the portrait, a slot at the bottom for a health bar, a corner socket at top-left for a team emblem. Variants: Gök (icy blue glow edge), Yer (jade green glow edge), Kaos (crimson glow edge). Window area flat #00FF00.

**C2. Seçili / hedef kart parıltısı**
> Glowing outline frame matching a 2:3 hero card, soft blue-white glow, empty inside, 768×1152.

**C3. Yedek kartı çerçevesi (küçük)**
> Small 2:3 reserve card frame, darker bronze, empty portrait window, empty label slot at the bottom, 512×768.

### D. Barlar ve göstergeler

**D1. Bar yuvası (boş)**: can, bağ, XP, düşman can barı.
> Horizontal empty progress bar housing, bronze frame with dark inset groove, empty, 1536×128, stretchable middle.

Barın dolgusu kodla çizilir (can kırmızı/yeşil, bağ turkuaz→altın, XP altın).

**D2. Kut küresi, dolu ve boş**
> Two round energy orbs side by side: lit (glowing golden-white light with sparks inside a bronze ring) and empty (dark hollow bronze socket), each 512×512.

**D3. Kut kemik rayı**: kürelerin dizildiği kemik/ahşap çubuk.
> Horizontal rail made of carved bone and leather straps with 6 round empty sockets, 1536×256.

**D4. Tur madalyonu**
> Large round bronze medallion with a ring of runic engravings around the rim and a dark empty center, warm fire glow behind, 1024×1024.

**D5. Kum saati ve süre ikonları**
> Two small bronze icons: hourglass and stopwatch, each 256×256.

### E. Amblemler, ikonlar, tamgalar

**E1. Takım amblemleri (Gök, Yer, Kaos)**
> Three round enamel-and-bronze emblems side by side, each 512×512: Gök (sky blue, four-pointed star tamga), Yer (jade green, stacked chevron tamga), Kaos (crimson, swirling sun-burst tamga).

**E2. Tanrı mucize mühürleri (Ülgen, Kayra Han, Erlik; her tanrıya 3 = 9)**
> Round miracle seal, rune-engraved bronze ring, glowing inner symbol: [god symbol: Ülgen = radiant sun over open sky; Kayra Han = earth, mountain and tree of life; Erlik = underworld fire and black serpent]. 1024×1024. Generate the three seals of one god together.

**E3. Alt menü ikonları**: Hikaye (açık kitap), Kahramanlar (boynuzlu miğfer), Savaş (çapraz kılıç ve alev), Tanrılar (gözlü totem/miğfer).
> Four engraved bronze icons side by side, monochrome gold-bronze relief, each 512×512: open book, horned helmet, crossed swords with flame, sacred totem with an eye.

**E4. Stat ikonları**: can (kalp), saldırı (kılıç), savunma (kalkan), kritik (yıldız patlaması).
> Four small engraved bronze icons, 256×256 each.

**E5. Yan menü ikonları**: görevler (parşömen), etkinlik (takvim). (Sistemler henüz kararlaştırılmadı.)

**E6. Töz yetenek ikonları**: her Töz için bir tane, kare.
> Square ability icon, painterly, dramatic lighting, [Töz'ün görseli: e.g. a glowing single eye bursting with flame], 512×512, full bleed (no background removal needed).

**E7. Para birimi ikonları**: altın, kristal, boynuz. (Sistem henüz kararlaştırılmadı.)

### F. Harita parçaları

**F1. Harita zemini (Sezon başına bir tane)**: düğümsüz, yolsuz, yazısız.
> Hand-painted map on aged parchment with burnt edges and a thin kilim border, eastern steppe with yurts, a snowy sacred mountain, a frozen lake, a burning village, pine forests, balbal stones, a runic compass rose. NO path, NO nodes, NO labels. Portrait 1344×2400.

Yol (kesik çizgi) ve yer adları kodla çizilir; böylece bölüm sayısı ve diller değişebilir.

**F2. Bölüm düğümü, 4 durum**
> Four round bronze map node seals side by side, each 512×512, empty center: completed (polished gold with soft glow), current (red-hot ember with fiery aura), open (plain dark bronze), locked (dark bronze wrapped with iron chains and a padlock).

**F3. Tamamlandı tiki ve kilit**: küçük bronz rozetler, 256×256.

**F4. Ödül yuvası**: kare bronz çerçeve, boş, 512×512.

### G. Portreler ve karakterler (her karakter ayrı)

Her karakter için tek bir **karakter sayfası** ürettir ve sonraki tüm görsellerde bunu referans olarak ekle. Tutarlılık için en kritik adım budur.

**G1. Karakter sayfası**
> Character reference sheet of [karakter tanımı], full body front view, 3/4 view, and close-up face, neutral pose, same outfit in all views, plain light gray background, painterly style matching references.

**G2. Tam boy (kahraman kartı ve ana sayfa)**: düz zemin, sonra arka plan silinir. 1344×2000.

**G3. Bel üstü konuşma portresi (hikaye)**: 3-4 duygu (sakin, öfkeli, üzgün, kararlı) aynı açıdan. Rive ile göz kırpma ve nefes için katmanlara ayrılabilir.

**G4. Kart portresi (savaş)**: 2:3, arka planlı, tam dolu çerçeve.

**G5. Avatar**: yuvarlak profil (kam), 512×512.

### H. Arka planlar (arayüzsüz)

**H1. Ana sayfa**: alacakaranlık bozkır, obalar, uzak dağlar; ortası karakter için boş. 1344×2912.
**H2. Hikaye sahneleri**: sahne başına bir tane (ör. yanan oba gece). Altta diyalog kutusu için 1/3 sakin alan.
**H3. Arenalar**: savaş zemini, kuşbakışı/yarı eğik, ortası sakin (kartlar okunsun).
**H4. Genel deri doku**: ekran arka planı, seamless tileable, 1024×1024.

### I. Süs şeritleri ve ayraçlar

**I1. Kilim şeridi**
> Seamless horizontally tileable kilim band, red-black-ochre diamond motifs, 1536×128, tiles left-right perfectly.

**I2. Takım bayrakları (DÜŞMAN / OYUNCU şeridi)**: kırmızı ve mavi kumaş flama, yazısız, 1024×256.
**I3. Köşe süsleri**: kemik diş ve bronz köşe parçaları, 4 köşe tek görselde.

## 4. Referans ekranlarda içerik uyumsuzlukları

Bunlar stil sorunu değil, parçaları üretirken dikkat edilecek noktalar:
- Savaş ekranındaki üçgen etiketi "Gök > Yer > Kaos" yanlış. Kuralımız: Gök > Yer, Kaos > Gök, Yer Kaos'a dirençli. Diyagram zaten kodla çizilecek.
- Savaş ekranında kam kart olarak savaşıyor. Kararımıza göre kamın savaşta rolü yok.
- Haritada 6. ve 7. bölüm numarasız kilit. Düğüm numaraları kodla yazılacağı için sorun olmaz.
- Para birimleri, savaş gücü ve bölüm ödülleri henüz kararlaştırılmadı.

## 5. Önerilen sıra

1. A1, B1, B7, E3: ana sayfanın iskeleti.
2. C1, D1, D2, D4, B4, B5, E1: savaş ekranı.
3. F1, F2: harita.
4. G1 karakter sayfaları: Tepegöz, Gökbörü, Arçura, Semruk.
