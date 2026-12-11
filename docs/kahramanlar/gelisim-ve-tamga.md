# Kahraman gelişimi ve tamga

> **Kaynak:** [https://claude.ai/artifact/DQruuxjWwzbZ5MXzxfm9GT](https://claude.ai/artifact/DQruuxjWwzbZ5MXzxfm9GT) · 11 Aralık 2026'daki hali, repoya aktarıldı.
>
> Kahraman edinimi, seviye/evrim, tamga, satış/PvP dengesi ve turnuva. **Güncellik:** bölüm 1'deki edinim kuralları ve bölüm 6'daki kahraman tablosu eskidir. Güncel 18 kahraman listesi ve edinim kuralı için `../kararlar.md` (Hortlak → Itbarak, Od Ana → Yalçuk, Umay oynanamaz, yerine Talay Han; kahramanlar finalden sonra yan hikayelerle kazanılır).

Dec 8, 2026 · Murat · Murat'ın kararlarıyla

Bu belge kahramanın nasıl edinildiğini, nasıl güçlendiğini ve Töz'lerinin nasıl açıldığını özetler. Savaş kuralları için [Savaş kural tablosu](https://claude.ai/artifact/WwYB7xgnedFq6du2DvFYf2), genel plan için [Yol haritası](https://claude.ai/artifact/HVLCXbX92WrtyXjVyXTTXz).

## 1. Edinim

- Her kahraman hem hikayeyle hem paketle alınabilir.
- Paketler **sabit içeriklidir**: ne verdiği önceden görünür, çekiliş yok.
- Hikayesi oynanmadan paketle alınan kahraman **uyum kazandırmaz**. Hikayesi oynanınca kazandırmaya başlar (varsayım).

## 2. Seviye ve evrim

- Her kahramanın 3 evrim kademesi var; her kademenin kendi adı, görünümü ve kart çerçevesi (örn. Kurt → Bozkurt → Gökbörü).
- **Seviye:** kahraman XP ile seviye atlar. Kademe başına 10 seviye, en fazla 30. Her seviye statlara +%2 (30'da +%60). Bugünkü sınırsız ×(1 + 0,2 · seviye) formülü kalkar.
- **Evrim:** 2. kademe temel statları ×1,6, 3. kademe bunun üstüne ×2,0 (üst üste: 1. kademeye göre ×3,2) (Murat). Tam gelişmiş kahraman (3. kademe, seviye 30, tam uyum) yeni alınmış hâline göre ≈ ×9,7.
- **Evrim koşulları**, hepsi birlikte:
  - kademenin seviye tavanına ulaşmak (10 ya da 20),
  - kam seviyesi kapısı: kam seviye 20 olmadan 2. kademe, 50 olmadan 3. kademe kahramana sahip olunamaz (Murat). Paketler her zaman 1. kademe kahraman verir, böylece kapı paketle alınana da işler (Murat),
  - kahramana özel görevler: toplam savaş sayısı, belli bir elemente ya da belli bir kahramana karşı savaş sayısı, "canı %5'in altındayken savaş kazan" gibi. Her kahraman için ayrı hazırlanır.
- Önerimiz: görevler ortak bir **koşul türleri listesinden** kurulur; sunucu bunları savaş sonu olaylarından sayar. Yeni kahramana yeni kod yazmadan farklı koşul verilir.

## 3. Tamga ve Töz

- Her kahramanın **3 Töz'ü** var, her kademeye bir tamga.
- 1\. tamga kahraman edinilince açılır; 2. ve 3. tamga evrimle gelir. Evrim görevleri aynı zamanda tamga görevidir.
- Tamgası açık olmayan Töz'ü motor reddeder (kural tablosu bölüm 12).

## 4. Kam uyumu ile ilişki

- Uyum kuralları kural tablosu bölüm 11'deki gibi (kahraman en fazla +%60, element en fazla +%30), tek fark: kam seviyesi artık 1–100; uyum tavanı her 10 seviyede %10 açılır, 100'de tam (Murat; eski 1–10 ölçeğinin yerine).
- Kahraman uyumu evrimde sıfırlanmaz; Kurt'la kazanılan uyum Bozkurt'a ve Gökbörü'ye taşınır (varsayım).
- Stat formülü: `stat = temel(kademe) × (1 + 0,02 · seviye) × (1 + kahraman uyumu + element uyumu) + buff'lar` (öneri; kademe sıçraması temele dahil).

## 5. Satış ve PvP dengesi

- PvP eşleşmesi **kam seviyesine göre**; statlar olduğu gibi kullanılır.
- Satın almanın gücü iki kuralla sınırlı: paketle alınana hikayesiz uyum yok, evrim kam seviyesine bağlı.
- **İlke (Murat): oyun p2w olmayacak.** Paket yalnızca 1. kademe kahramanı almayı sağlar; uyum ve evrim bonusları yalnızca oyunda vakit geçirerek kazanılır.
- **Dostluk maçı:** oyuncular mevcut kahraman ve seviyeleriyle arkadaşlarına karşı oynar. Oyuna etkisi yok (XP, uyum, görev ilerlemesi yok).
- **Turnuva:** ayrıntılar bölüm 5a'da.

### 5a. Turnuva (Murat)

- Kontenjanlı turnuvalar: 8, 16 ya da 32 oyuncu. Eşleşme ağacı rastgele kurulur; tek eleme.
- **Etkinlik turnuvası:** oyuncu 5 kahramanlık başlangıç takımı seçer; tüm kahramanlar 3. kademe ve en üst seviyede. Oyun içi etkinlik olarak düzenlenir, ilk üçe ödül verilir. Oyuna başka etkisi yok (XP, uyum yok).
- **Kendi takımıyla turnuva:** aynı kurallar, oyuncunun kendi kahramanları ve seviyeleriyle.
- **Ganimet:** kazanan, kaybedenin takımından bir kahramanı ganimet alır ve sonraki tura çıkar. Kaybeden elenir, isterse diğer maçları izler.
- Ganimet nereye girer (varsayım): kazananın havuzu büyür, her maçtan önce havuzdan 5'ini seçer (3 saha + 2 yedek); hangi kahramanı alacağını kazanan seçer.
- Ganimet kalıcı değil: turnuva bitince her kahraman sahibine döner (Murat). Kendi takımıyla turnuva oyuna etki eder: kahramanlar normal PvP gibi XP kazanır; ganimet verilen kahramanın kendi XP'si yeni takımda da artmaya devam eder (kaybeden oyuncunun kam XP'si artmaz; kahraman turnuva sonunda bu XP ile sahibine döner), ama başka bir kamla savaştığı için aslı sahibiyle uyumu azalır (Murat). Önerilen miktar: o kamla çıkılan her savaşta kahraman uyumundan −%0,3 (kazanımın yarısı); kazanan bu kahramanla uyum kazanmaz. Etkinlik turnuvası ise oyuna hiç etki etmez.
- Sunucu, en sade hâli (öneri): turnuva tek bir eşleşme ağacı kaydı; her maç normal bir PvP savaşı. Tur başında gelmeyen hükmen yenilir; maç içi 60 sn sıra süresi aynen. İzleme, maçın yayın kanalını salt okunur dinlemek.

## 6. Kahraman listesinin yeniden düzenlenmesi

Karar: şimdilik 30 değil **18 temel kahraman** (6 element × 3), her biri 3 kademe = **54 kademe**. Kaynak: Notion "Karakterler" tablosu.

| Takım | Element | Temel kahramanlar |
| --- | --- | --- |
| Yer | Orman | Bozkurt (Lider), Şahmeran (Savaşçı), Arçura (Destek) |
| Yer | Toprak | Tepegöz (Savaşçı), Dağ Hanı (Destek), Taş Golem (Savunma) |
| Gök | Rüzgar | Merküt (Lider), Tulpar (Savaşçı), Hüma (Destek) |
| Gök | Su | Abra (Savaşçı), Umay (Destek), Yutpa (Savunma) |
| Kaos | Karanlık | Yelbegen (Lider), Al Karısı (Savaşçı), Hortlak (Destek) |
| Kaos | Ateş | Semruk (Savaşçı), Od Ana (Destek), Kambar (Savunma) |

- Su İyesi yerine Yutpa seçildi ve Savunma rolüne alındı (Murat). Her takımda 1 Lider, 2 Savaşçı, 2 Destek, 1 Savunma.
- Dışarıda kalan 12 kahraman (Bayanay, Meşe İyesi, Kaya Babası, Mağara İyesi, Şeşe, Yel Ana, Su İyesi, Göl Karısı, Itbarak, Karabasan, Yalçuk, Alaz Han) aynı element ve roldeyse kademe adı ve görseli olabilir. Örnek: Mağara İyesi → Taş Golem, Yalçuk → Semruk, Kaya Babası → Tepegöz, Itbarak → Hortlak, Alaz Han → Od Ana (öneri).
- Ad farkları: Notion'daki Bozkurt, Merküt, Şeşe, Kambar esas alınır; oyundaki gokboru görseli Bozkurt hattının 3. kademesi (Kurt → Bozkurt → Gökbörü) olur (öneri).

## Açık noktalar

-
-
- Kahraman XP'sinin kaynağı (verilen hasar mı, savaş sonucu mu).
- Ganimet kahramanın kaybettiği uyum miktarı (öneri: savaş başı −%0,3).
- Her hattın 2. ve 3. kademe adları ve görselleri (Murat sonraya bıraktı).
