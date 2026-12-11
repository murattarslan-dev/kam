# Kam: Kut'un Doğuşu — Yol Haritası ve Oyun Tasarım Belgesi

> **Kaynak:** [https://claude.ai/artifact/HVLCXbX92WrtyXjVyXTTXz](https://claude.ai/artifact/HVLCXbX92WrtyXjVyXTTXz) · 11 Aralık 2026'daki hali, repoya aktarıldı.
>
> 8 Aralık'taki yol haritası ve ilk 10 tasarım kararı. **Güncellik:** karar 5'teki "4 son" ve "Hikaye ve dünya" bölümündeki iskelet geçersizdir (Hikaye v2: tek son, 3 sezon × 10 bölüm). Karar 10'daki "çekiliş" ifadesi geçersiz: paketler sabit içerikli, çekiliş yok. Fazlar ve diğer kararlar geçerlidir.

Dec 8, 2026 · Murat

## Özet

Önerimiz: önce motoru sağlamlaştırıp tek bir hikaye bölümünü baştan sona bitmiş kalitede yapmak (dikey dilim), sonra içeriği çoğaltmak. Ses, animasyon ve ara sahne videoları en pahalı işler; kalite çıtasını dikey dilimde belirleyip ancak hikaye metni kesinleşince toplu üretmeliyiz.

- **Vizyon:** Oyuncu genç bir kam. Kut'u uyanır, Orta Dünya, Yeraltı ve Gök katları arasında yolculuk eder. Mitolojik varlıkları yanına alır, geliştirir ve sıra tabanlı savaşlarda kart, Töz ve mucizelerle savaştırır. Sonunda tanrılar adına savaşmayı ya da onlara meydan okumayı seçer.
- **Bugün:** Savaş çekirdeği çalışıyor (3 saha + 2 yedek, Töz, Kut enerjisi, 6 element, 7 arena, bot ve PvP). Hikaye, tanrılar, kam karakteri, mucize kartları, evrim ve kahraman kazanma yok.
- **Fazlar:** 0 Temel ve kararlar → 1 Motor → 2 Dikey dilim (Bölüm 1) → 3 İçerik → 4 Görsel-işitsel cila → 5 Meta ve PvP → 6 Yayın.
- **Senden beklenen:** 10 tasarım kararı verildi. Kalan: dil, seslendirme ve hedef yayın tarihi; ardından Faz 0'a başlama onayı.

Süre tahminleri bu belgede varsayımdır ve *(tahmin)* diye işaretlidir.

## Bugünkü durum

Kod sağlam bir savaş çekirdeği taşıyor ama oyunun hikaye ve ilerleme katmanı hiç yok. Teknoloji: Flutter (Dart 3.9), Firebase Auth + Firestore, Cubit, go\_router; web sürümü GitHub Pages'te.

| Alan | Kodda var | Eksik |
| --- | --- | --- |
| Savaş | 3 sahada + 2 yedek, sıralı tur, saldırı, takas, Töz yetenekleri, Kut enerjisi (tur başı +1, öldürme +2) | Kam karakteri, mucize kartları, deste ve el, patron savaşı kuralları |
| Element ve arena | 6 element (ateş, karanlık, rüzgâr, bozkır, su, orman) çarpanları, 7 arena ve arena çarpanları | Fraksiyon (Yer/Gök/Kaos) ve takım sinerjisi |
| Buff sistemi | Zengin buff motoru: dispel, hasar yönlendirme, can eşiği koşulları | Testler; buff verisi yalnızca Firestore'da |
| Kahramanlar | 30 kahraman görseli, rol (savaşçı, destek, büyücü, tank), XP ve seviye | Evrim, kahraman kazanma (şu an yalnızca admin veriyor) |
| Modlar | Bot (PvE), davet kodlu PvP, 60 sn tur sayacı | Hikaye/kampanya, sıralı PvP |
| Araçlar | Admin paneli: kahraman, buff, arena, savaş, kullanıcı | Hikaye ve diyalog editörü |
| Güvenlik | Firebase Auth | firestore.rules repoda yok; savaş hesabı istemcide (hile riski) |
| Ses, animasyon, video | Yüzen hasar sayıları | Ses, müzik, karakter animasyonu, ara sahne yok |

**README ile kod çelişiyor.** README eşzamanlı gizli hamle, evrimle açılan 3 ve 5 Kut'luk yetenekler ve Yer/Gök/Kaos takımlarını anlatıyor. Kod sıralı turla çalışıyor ve takım yerine 6 element kullanıyor. Hangisinin geçerli olduğu ilk karar.

## Notion belgesinden gelenler

Notion'daki [Kam: Kut'un Doğuşu](https://indigo-stitch-484.notion.site/Kam-Kut-un-Do-u-u-34ff04efe06680fc926ef761648531bf) sayfası README'nin tasarımını doğruluyor ve kodun 6 elementinin aslında 3 takımın alt grupları olduğunu gösteriyor. Yani takım katmanı kodda eksik, elementler yanlış değil.

**Takımlar ve gruplar** ([Takımlar](https://indigo-stitch-484.notion.site/350f04efe06680af9c5ac60398e0d200)):

| Takım | Karşı takımlara | Grup (koddaki element) | Grup kimliği |
| --- | --- | --- | --- |
| Gök | Yer'e etkili, Kaos'a zayıf | Rüzgâr (wind) | Saldırı; en hızlı enerji yenilenmesi |
| Gök |  | Su (water) | Savunma ve iyileştirme; en yüksek can |
| Yer | Gök'e zayıf, Kaos'a dirençli | Orman (forest) | Saldırı ve iyileştirme; en yüksek iyileştirme bonusu |
| Yer |  | Toprak (steppe) | Savunma; en yüksek savunma |
| Kaos | Gök'e baskın, Yer'e etkisiz | Karanlık (dark) | Savunma ve iyileştirme; rakibin yeteneğini çalıp kullanabilen tek grup |
| Kaos |  | Ateş (fire) | Saldırı; en yüksek hasar |

**Hikaye** ([Hikaye](https://indigo-stitch-484.notion.site/354f04efe06680e48bc6c5c4c6f151e9)): Bölüm 1 "Çağrı" başlamış, 2 sahne yazılı. Köyü yakılan oyuncuya enkazdan bir bozkurt görünür: "Tengri seni seçti", yeryüzü üç kardeş tanrının savaş alanına dönmüş ve oyuncu üç diyarın köprüsü olan kam. Bozkurt onu bozkırın ve ormanın efendisi Kayra Han'a götürürken kendini değersiz sanan, koşullu sadık Tepegöz'le karşılaşırlar. Oyuncunun adı değişken.

**Karakterler** ([Karakter Yetenekleri](https://indigo-stitch-484.notion.site/350f04efe066805592ecf7df26fdc9f2)): her takımın bir baş karakteri var. Bozkurt, Bürküt ve Yelbegen'in 3 yeteneği var (örn. Bozkurt'un "Ergenekon"u ölen takım üyelerini %50 canla geri getirir); diğer 27 kahramanın 2'şer yeteneği tanımlı.

**Geliştirici notlarındaki plan** ([Geliştirici notları](https://indigo-stitch-484.notion.site/354f04efe066807d9d6ecd90fa425968)): hikaye modu oyunu öğretecek; her element için kahraman kazandıran tek oyunculu bölgeler; kahramanlar ve bot konuşacak; lider tablosu; turnuva modu (rastgele 5 adet 1. seviye kahraman, kazanan kaybedenden bir kart alır); savaş günlüğüne sohbet; evrim; admin ve gezinme iyileştirmeleri.

### Notion, README ve kod arasındaki çelişkiler

| Konu | Notion ve README | Kod | Önerimiz |
| --- | --- | --- | --- |
| Tur yapısı | Eşzamanlı gizli hamle | Sıralı tur | Karar verildi: sıra tabanlı kalır, kod doğru |
| Takım katmanı | 3 takım, aralarında üçgen üstünlük | Yok, yalnızca 6 element | Takım çarpanını ekle; grup kimliklerini statlara yansıt |
| Element çarpanları | Takım düzeyinde: Gök > Yer, Kaos > Gök, Yer Kaos'a dirençli | Element çiftlerine özel matris (örn. ateş ormana 1,5) | Karar verildi: element matrisi kalkar, yalnızca takım üçgeni |
| Roller | Savaşçı, tank, destek | Bunlara ek olarak büyücü | Büyücüyü koru veya kaldır: küçük karar |
| Yetenek sayısı | Baştan 1 Kut'luk yetenek, evrimle 3 ve 5 Kut'luk yetenekler | 2-3 Töz, evrim yok | Evrim Faz 1'de; Notion'daki 2. ve 3. yetenekler evrimle açılabilir |
| Pas süresi | 30 sn | 60 sn | Küçük, ayar değeri |
| Arena sayısı | 10-12 arena | 7 arena | Hikaye haritasıyla birlikte belirlenecek |
| Karanlık grubu | Rakibin yeteneğini çalabilir | Yok | Faz 1 motor işi |

## Tasarım kararları

10 kararın hepsi 8 Aralık 2026'da verildi. Açık kalan küçük sorular tablonun altında.

| # | Karar | Seçenekler | Önerimiz | Neyi etkiler |
| --- | --- | --- | --- | --- |
| 1 | Savaş modeli | Koddaki sıralı tur / README'deki eşzamanlı gizli hamle | Karar verildi (8 Aralık 2026): tüm savaşlar sıra tabanlı. Eşzamanlı gizli hamle yok; README ve Notion buna göre güncellenecek. | Motor, bot yapay zekâsı, arayüz |
| 2 | Kart nedir? | Kahramanlar kart / ayrıca mucize destesi / ikisi | Karar verildi (8 Aralık 2026): kartlar kahramanlardır, deste yok. Mucizeler tanrılardan gelir: seçilen tanrı (Kayra Han, Ülgen, Erlik) savaş başına 2-3 sabit mucize verir. | Motor, kart tasarımı, arayüz |
| 3 | Kam savaşta ne yapar? | Sahada kahraman gibi / saha dışı komutan | Karar verildi (8 Aralık 2026): kam yalnızca hikayede yer alır. Savaşta rolü yok; mucizeler doğrudan tanrıdan gelir, kamın ilerlemesi hikaye üzerinden olur. | Motor, hikaye, ilerleme |
| 4 | Yer/Gök/Kaos ve element | Yalnızca element / yalnızca fraksiyon / ikisi | Karar verildi (8 Aralık 2026): yalnızca Notion'daki takım üçgeni hasar çarpanı verir; koddaki element matrisi kaldırılır, 6 element takımların grupları olarak kimlikleriyle (hasar, can, savunma, iyileştirme, enerji) ayrışır. Üç kardeş tanrı (onaylı): Yer=Kayra Han, Gök=Ülgen, Kaos=Erlik. | Motor, kahraman verisi, hikaye |
| 5 | Hikayenin sonu | Tek son / tanrı seçimine göre dallanan son | Karar verildi (8 Aralık 2026): dallanma yalnızca son perdede, 4 son: Kayra Han adına, Ülgen adına, Erlik adına ya da üçüne meydan okuyan kendi yolun. | Senaryo, ara sahne sayısı |
| 6 | Platform | Yalnızca web / mobil + web / masaüstü de | Karar verildi (8 Aralık 2026): yalnızca mobil (Android, iOS). Web sürümü yalnızca test için kalır. | Arayüz ölçüleri, ses ve video boyutları |
| 7 | Animasyon teknolojisi | Flutter widget animasyonu / Rive / Flame oyun motoru | Karar verildi (8 Aralık 2026): Flutter + Rive. Karakterler Rive'da iskelet animasyonuyla, efektler Flutter'da. | Animasyon üretimi, performans |
| 8 | Ara sahne biçimi | Tam animasyon video / hareketli çizgi roman (paralaks + seslendirme) / oyun içi sahne | Karar verildi (8 Aralık 2026): tüm ara sahneler tam animasyon video. Üretim yolu (sanatçı, stüdyo ya da yapay zekâ destekli video) karar 9 ile birlikte netleşecek. | Bütçe, süre, uygulama boyutu |
| 9 | Görsel üretim yolu | Sanatçı / yapay zekâ destekli üretim / karışık | Karar verildi (8 Aralık 2026): yapay zekâ destekli üretim, yönetimi bizde. Tarz tutarlılığı için sanat yönü belgesi ve karakter referans setleri hazırlanır. | Karakter, kart, ara sahne |
| 10 | İş modeli | Tek seferlik ücretli / ücretsiz + mağaza / ücretsiz ve reklamsız | Karar verildi (8 Aralık 2026): ücretsiz oyun + kahraman satışı (paket veya çekiliş). Kahramanlar hikaye ve bölgelerle de kazanılabilir. Ek olarak bölüm aralarında geçiş reklamları ve isteğe bağlı ödüllü reklamlar. | Ekonomi, kahraman kazanma |

Ek kararlar (8 Aralık 2026): oyun baştan Türkçe ve İngilizce; seslendirme olacak, o da Türkçe ve İngilizce. Hedef yayın tarihi yok: aceleye getirmeden ama gereksiz mühendisliğe de düşmeden ilerlenir. Bu yüzden her faz yalnızca bir sonraki fazın ihtiyaç duyduğu altyapıyı kurar.

**Veri katmanı kararı (8 Aralık 2026, güncel):** Firebase'den Supabase'e geçilir. Daha önce konuşulan Realtime Database planı iptal. Auth, veritabanı (Postgres), canlı PvP (Supabase Realtime) ve dosya depolama Supabase'de olur. Geçişin kapsamı ve sırası "Alan alan iş listesi" bölümünde.

Motor kararı (8 Aralık 2026, son hali): savaş motoru telefonda, saf ve deterministik Dart. Hikaye ve bot savaşları tamamen telefonda geçer. PvP'de iki cihaz da aynı motoru çalıştırır, hamleyi yapan cihaz karşıya yalnızca hamlesini gönderir (lockstep). Sunucu savaşı saklar, PvP sinyalini taşır ve ödülleri yazar. Oyun bilinçli olarak yalnızca çevrimiçi. "Tek motor Postgres RPC'de" kararı iptal. Ayrıntı: [savaş modeli belgesi](https://claude.ai/artifact/G5gmbasehTJjpPKjgQxbA1).

## Fazlı yol haritası

Yedi faz sırayla ilerler; her fazın sonunda bir kapı var ve kapı açılmadan sonraki fazın pahalı işlerine başlanmaz.

&#91;embedded content: yol haritası · 7 faz, 6 geçiş kapısı\]

Faz 2 vurgulu çünkü tüm alanların (motor, hikaye, arayüz, ses, animasyon, ara sahne) ilk kez bir arada ve son kalitede yapıldığı yer orada. Ondan çıkan kalite çıtası ve maliyet, Faz 3 ve 4'ün gerçek süresini belirler.

## Alan alan iş listesi

Her alanın işleri, hangi fazda yapılacağı ve neye bağlı olduğu. Faz numaraları yukarıdaki yol haritasıyla aynıdır.

### Motor ve backend

| İş | Faz | Bağlı olduğu |
| --- | --- | --- |
| Supabase şema tasarımı ve satır düzeyi güvenlik (RLS): kullanıcı başkasının kahramanını ve XP'sini değiştiremesin | 0 | — |
| Bozuk sayaç testini kaldırıp hasar, element ve buff hesapları için birim testleri | 0 | — |
| Savaş motorunu Firestore'dan ayırıp saf, deterministik bir Dart paketine taşımak (tohumlu rastgelelik); PvE ve PvP'de iki cihaz aynı kodu çalıştırır | 1 | Testler |
| Hikaye ilerlemesi: kamın açtığı bölümler, tanrılar ve bölgeler (savaşa etkisi yok) | 1 | Karar 3 |
| Tanrı mucizeleri: savaş öncesi tanrı seçimi, tanrı başına 2-3 sabit mucize, maliyet ve bekleme süresi (mevcut buff motorunu kullanır) | 1 | Karar 2 |
| Takım katmanı: element matrisini takım üçgeniyle değiştirmek, grup kimliklerini statlara yansıtmak, takım sinerjisi | 1 | Karar 4 |
| Evrim: 3 kademe, kademe başına ön koşul, yeni isim, görünüm, çerçeve ve Töz | 1 | Karar 3 |
| Patron savaşı kuralları: çok aşamalı can, özel kurallar, tanrı mucizeleri | 2 | Kart sistemi |
| Hikaye motoru: bölüm haritası, düğümler (savaş, diyalog, ara sahne, seçim), kayıt | 2 | Karar 5 |
| PvP sonucu: istemcinin bildirdiği sonuç kaydedilir, sunucu doğrulaması yok (karar, 8 Aralık 2026; günlük ve deterministik motor sayesinde ileride eklenebilir) | 5 | Saf Dart paket |

Çok dilli yapı *(Türkçe ve İngilizce, baştan)*: Faz 1'de tüm metinler Flutter'ın yerelleştirme dosyalarına taşınır; kahraman, yetenek ve hikaye metinleri Firestore'da iki dilli alanlarla tutulur. Admin paneline iki dilli giriş eklenir.

### Supabase'e geçiş

Geçiş Faz 1'in ilk işi: yeni sistemleri (mucize, takım katmanı, evrim, hikaye) Firebase üzerine kurup sonra taşımak işi iki kez yapmak olur. Oyun henüz yayında olmadığı için kullanıcı verisi taşımak gerekmiyor; yalnızca içerik verisi taşınır *(varsayım: gerçek oyuncu verisi yok, doğrula)*.

| İş | Faz | Bağlı olduğu |
| --- | --- | --- |
| Şema tasarımı: kullanıcılar, kahramanlar, kullanıcı kahramanları, buff ve Töz tanımları, arenalar, savaş sonuçları, iki dilli metin alanları | 0 | Kararlar |
| RLS kuralları (firestore.rules yerine) | 0-1 | Şema |
| Auth geçişi: Firebase Auth → Supabase Auth (e-posta, Google, Apple ile giriş) | 1 | Şema |
| Veri erişim katmanını değiştirmek: Firestore datasource ve repository'lerin Supabase karşılıkları | 1 | Şema |
| Sunucu rolü: savaş kaydı, PvP sinyali, sonuç ve ödül yazımı (RPC); savaş mantığı sunucuda yazılmaz | 1 | Testler |
| Kahraman, buff ve arena verisini repodaki tek veri dosyasına çıkarmak; Dart enum'u ve sunucu tablosu bundan üretilir | 1 | Şema |
| Görselleri Supabase Storage'a taşımak (kahraman, arena) | 1 | Şema |
| Admin panelini Supabase'e bağlamak (yalnızca oyuncu ve savaş yönetimi; kahraman düzenleme veri dosyasına geçer) | 1 | Veri erişim katmanı |
| PvP: davet kodu, hamle Broadcast ile karşı cihaza, iki cihaz aynı motoru çalıştırır (lockstep), maç kaydı sunucuda | 1 (mevcut PvP’yi korumak için) | Saf Dart paket |
| Firebase'i kaldırmak (paketler, ayar dosyaları, GitHub Pages dağıtımının gözden geçirilmesi) | 1 sonu | Hepsi |

Aşırı mühendislikten kaçınmak için: doğrudan cihazdan cihaza bağlantı için TURN sunucusu ancak ölçülen bir ihtiyaç olursa eklenir; sıralı PvP Faz 5'e kadar yok. Çevrimdışı senkronizasyon ve kendi sunucumuz yok.

### Kahraman verisi ve evrim

Karar (8 Aralık 2026): kahramanların tüm statik verisi uygulamaya gömülü, Dart'ta bir enum olarak tanımlı: statlar, element ve takım, bonuslar, Töz'ler, görseller, hasar alma ve verme animasyonları, kart çerçeveleri. Sunucuda yalnızca oyuncuya ait değişen veri durur: XP, seviye, evrim kademesi, sahip olunan kahramanlar.

Her kahramanın 3 evrim kademesi var. Kahramanın tek bir adı yok, kademe başına kendi adı var (bir isim listesi); her kademede ayrıca yeni görünüm, yeni kart çerçevesi ve kademeye özel ön koşullar. Örnek: Kurt → Bozkurt → Gökbörü. Notion'daki 2. ve 3. yeteneklerin kademelerle açılması bu yapıya oturuyor.

Karar (8 Aralık 2026): Bozkurt ve Gökbörü ayrı kahraman değil, Kurt'un kademeleri. Mevcut 30 kahraman gerekirse yeniden adlandırılır. Bu yüzden Faz 1'den önce kahraman listesi gözden geçirilir: birbirinin kademesi olabilecekler birleştirilir, her temel kahraman için 3 kademe adı seçilir. Temel kahraman sayısı 30'un altına düşebilir; bu da içerik yükünü azaltır.

**Tek kaynak önerisi:** savaş motoru telefonda olduğu için statları bilmesi gereken tek yer uygulama. Sunucu doğrulaması yapılmadığı için sunucunun statları bilmesi gerekmiyor. Bu yüzden kahraman tanımları repoda tek bir veri dosyasında (örn. JSON) durur ve Dart enum'u bundan üretilir; ileride doğrulama eklenirse sunucu da aynı dosyayı okur, ikinci kopya yazılmaz.

| Risk | Önlem |
| --- | --- |
| Uygulama ve sunucu farklı stat sürümlerini kullanır (eski sürümdeki oyuncu yeni dengeyle savaşır) | Veri ve motorun bir sürüm numarası olur; PvP eşleşmesinde iki cihazın sürümü aynı olmak zorunda, değilse güncelleme istenir |
| Hile: uygulamadaki statlar değiştirilse bile | Hesap telefonda olduğu için değiştirilmiş bir uygulama kendi statlarını kullanabilir. PvP'de rakibin motoru farklı sonuç üretir ve tutarsızlık yakalanır; sunucu doğrulaması yok, kabul edilen risk. Hikaye ödüllerinde sunucu makul sınırları kontrol eder |
| Denge değişikliği uygulama güncellemesi ister (mağaza incelemesi 1-2 gün) | Denge değişiklikleri planlı güncellemelerle toplu çıkar; acil durum için sunucudan indirilen küçük bir çarpan dosyası ancak ihtiyaç çıkarsa eklenir |
| Admin panelindeki kahraman ve buff düzenleme ekranları anlamını yitirir | Panelde yalnızca oyuncu ve savaş yönetimi kalır; kahraman düzenleme veri dosyasına taşınır |
| İçerik yükü üçe katlanır: 30 kahraman × 3 kademe = 90 görsel, 90 kart çerçevesi varyantı ve 90 animasyon seti | Faz 2'de 3 kahramanın 3 kademesi; kalanı Faz 3-4'te. Çerçeveler kademe başına ortak olabilir (3 çerçeve + element rengi) *(öneri)* |

### Optimizasyon planı

Amaç: oyunu yayına kadar Supabase'in ücretsiz planında tutmak, yayında da maliyeti kullanıcı sayısıyla orantılı bırakmak. Medya uygulamada, savaş hesabı telefonda olduğu için Supabase'de geriye oyuncu verisi, savaş kayıtları ve PvP sinyali kalıyor; en dar sınır Realtime mesaj kotası *(tahmin)*.

Ücretsiz plan sınırları ([Supabase fiyatlandırma](https://supabase.com/pricing), [Realtime sınırları](https://supabase.com/docs/guides/realtime/limits), 8 Aralık 2026 itibarıyla): 500 MB veritabanı, 1 GB dosya depolama, 5 GB aylık çıkış trafiği, 200 eşzamanlı Realtime bağlantısı, ayda 2 milyon Realtime mesajı, saniyede 100 mesaj, 500 bin Edge Function çağrısı, 50 bin aylık aktif kullanıcı; 1 hafta hareketsiz kalan proje duraklatılır. Pro plan ayda 25 dolar ve duraklatma yok.

| Öncelik | İş | Ne kazandırır | Faz |
| --- | --- | --- | --- |
| 1 | Bot ve hikaye savaşları telefonda hesaplanır; her hamlede son snapshot ve hamle tek yazımla sunucuya kaydedilir. PvE'de sinyal ve Realtime yok | Hamle başına 1 küçük yazım; sunucuda hesap yok, kopan savaş kaldığı yerden sürer | 1 |
| 2 | PvP lockstep: iki cihaz aynı deterministik motoru çalıştırır, hamleyi yapan cihaz son snapshot'ı ve hamleyi sunucuya tek yazımda kaydeder; yazım yalnızca beklenen hamle numarası tutuyorsa kabul edilir. Savaş başına yalnızca en son snapshot tutulur (üzerine yazılır), hamleler küçük satırlar olarak eklenir | Durum senkronu gerekmez, mesajlar küçük kalır; günlük sayesinde kopan maç kaldığı yerden kurulabilir ve ileride doğrulanabilir | 1 |
| 3 | Karşı cihaz veriyi çekmez, gelen hamleyi kendi motorunda uygular; hamle Supabase Realtime Broadcast ile hamle başına tek küçük mesaj olarak gider (karar, 8 Aralık 2026) | Maç başına kabaca 60-100 mesaj; aylık 2 milyonla yaklaşık 20 bin maç (tahmin) | 1 |
| 4 | Kanal yalnızca PvP maçı sürerken açık; maç bitince, ekrandan çıkınca veya uygulama arka plana düşünce kapanır | 200 eşzamanlı bağlantı yalnızca o an PvP oynayanlara harcanır | 1 |
| 5 | Ertelendi: Realtime kotası %70'e yaklaşırsa iki oyuncu arasında doğrudan bağlantı (WebRTC) eklenebilir; izleyicilere hamleyi yine Broadcast taşır, bu yüzden kazancı sınırlı | Karmaşıklık ancak ölçülen ihtiyaçla gelir | 1 |
| 6 | Tur süresi ve terk etme: iki cihaz aynı kuralı uygular; anlaşmazlıkta sunucudaki hamle zaman damgaları esas alınır | Cihaz arka plana düşse ya da bağlantı kopsa da kurallar adil kalır | 1 |
| 7 | Kahraman ve içerik verisi uygulamaya gömülü (karar); sunucudan yalnızca oyuncu verisi (XP, seviye, kademe) çekilir | Açılış başına onlarca istek yerine 1 küçük istek | 1 |
| 8 | Tüm medya (görsel, video, müzik, seslendirme) uygulamaya gömülü; büyük paketler mağazanın sonradan indirme sistemiyle: Android'de Play Asset Delivery, iOS'ta Background Assets (Apple barındırmalı varlık paketleri) | Supabase'de depolama ve çıkış trafiği sıfır; indirme maliyeti mağazada | 2 |
| 9 | Biten savaşların (PvE dahil) hamle ve snapshot kayıtları belli bir süre sonra özetlenip silinir | 500 MB veritabanı sınırını korur | 2 |
| 10 | Kullanım takibi: Supabase raporlarından veritabanı işlemcisi, boyut ve Realtime kullanımına bakmak, %70'te uyarı | Sınıra sürpriz yakalanmamak | 2 |
| 11 | Yayından önce Pro plana geçiş | Hareketsizlik duraklatması kalkar | 6 |

Yapılmayacaklar (gereksiz mühendislik): kendi sunucumuz, ayrı önbellek sunucusu, çevrimdışı senkronizasyon, kendi TURN sunucumuz. Bunlar ancak ölçülen bir sorun çıkarsa düşünülür.

### PvP mimarisi ve riskleri

Akış (karar, 8 Aralık 2026, son hali): oyuncu hamle yapar → kendi cihazı hamleyi motorda hesaplar ve arayüzü günceller → savaşın son snapshot'ını ve hamleyi sunucuya tek yazımda kaydeder; sunucu yazımı yalnızca beklenen hamle numarası tutuyorsa kabul eder (sunucuda motor yok, yalnızca bu kontrol) → hamle Supabase Broadcast ile karşıya gider → karşı cihaz hamleyi kendi motorunda hesaplar ve sonucunu snapshot'ın özetiyle karşılaştırır → bağlantı koparsa savaş sunucudaki son snapshot'tan devam eder. Bot ve hikaye savaşları da aynı yolla kaydedilir. Maç sonunda sunucu doğrulaması yok.

| Risk | Etkisi | Önlem |
| --- | --- | --- |
| Senkron kayması (desync): iki cihazın motoru bir hamlede farklı sonuç üretirse maç bozulur. Nedenleri: tohumsuz rastgelelik, ondalıklı sayı farkları, sırası belirsiz koleksiyonlar | Yüksek | Tohumlu rastgelelik, tam sayı aritmetiği, sıralı veri yapıları; karşı cihaz kendi sonucunu sunucudaki snapshot'ın özetiyle karşılaştırır; aynı girdiyle aynı sonucu bekleyen testler |
| Hile: hesap telefonda olduğu için değiştirilmiş uygulama kendi sonucunu üretebilir | Orta | PvP'de durum özeti uyuşmazlığı hileyi görünür kılar; kabul edilen risk: sunucu doğrulaması yapılmayacak (karar, 8 Aralık 2026). Hamle günlüğü ve deterministik motor sayesinde ileride maç sonu yeniden oynatma eklenebilir |
| Broadcast mesajı kaybolabilir ya da sırası karışabilir | Orta | Hamle sıra numarası; eksik hamlede cihaz sunucudaki son snapshot'ı çeker |
| Uygulama arka plana düşünce bağlantı kopar | Orta | Geri dönüşte savaş sunucudaki son snapshot'tan devam eder |
| İki cihaz farklı motor veya veri sürümü kullanır | Yüksek | Eşleşmede sürüm kontrolü; farklıysa güncelleme istenir |
| Doğrudan bağlantı (ertelendi) mobil ağlarda NAT yüzünden kurulamayabilir, ücretli TURN sunucusu ister | Düşük | Broadcast varsayılan yol; doğrudan bağlantı ancak Realtime kotası %70'e yaklaşırsa |

#### İzleyiciler ve yeniden bağlanma

Karar (8 Aralık 2026): PvP savaşları Realtime odalarda döner ve başkaları da izleyebilir. İzleyici sunucudaki son snapshot'ı yükler, gelen hamleleri kendi telefonundaki motorla oynatır. Bağlantısı kopan ya da cihazı kapanan oyuncu odaya dönüp son snapshot'tan devam eder; ek süre yok: 60 saniyelik sıra saati işlemeye devam eder, dönmezse sırası geçer, üst üste 2 sıra kaçıran çekilmiş sayılır. İzleme herkese açık bir canlı maç listesinden yapılır; oda başı izleyici sınırı kotaya göre belirlenecek.

**Kota etkisi:** Supabase'de her Broadcast mesajı 1 gönderim + odadaki her alıcı için 1 mesaj sayılır ([Realtime mesaj kullanımı](https://supabase.com/docs/guides/platform/manage-your-usage/realtime-messages)). Yani izleyici sayısı mesaj kotasını doğrudan katlar. Kaba hesap *(tahmin, maç başına \~50 hamle)*: izleyicisiz maç \~100 mesaj, 10 izleyicili maç \~600 mesaj. Aylık 2 milyon ücretsiz mesajla bu, \~20 bin izleyicisiz ya da \~3.300 on izleyicili maç demek. Pro planda 5 milyon mesaj dahil, sonrası milyon başına 2,5 dolar.

Ayrıca "kota %70'e yaklaşınca doğrudan cihaz bağlantısına geç" planı izleyicili odalarda işe yaramaz: izleyicilere hamleyi yine sunucu taşımalı. Doğrudan bağlantı ancak iki oyuncu arasındaki mesajları azaltır.

| Önlem | Ne kazandırır |
| --- | --- |
| Oyuncu kanalı ile izleyici kanalını ayırmak | Oyuncular arası hız korunur, izleyici trafiği ayrı ölçülür ve sınırlanır |
| İzleyiciye hamleleri tur başına toplu tek mesajla, birkaç saniye gecikmeyle göndermek | İzleyici başına mesaj sayısı kabaca yarıya ya da daha aşağı iner *(tahmin)*; gecikme izlemeyi bozmaz |
| Oda başına izleyici sınırı (örn. 20) | Tek popüler maçın kotayı bitirmesini engeller |
| Çok izleyicili maçlarda Realtime yerine birkaç saniyede bir snapshot yoklaması | Mesaj kotası yerine veritabanı okuması kullanılır; ancak ölçülürse eklenir |
| Kullanım takibinde izleyici mesajlarını ayrı izlemek | İzlemenin maliyeti görünür olur, Pro plana geçiş zamanı öngörülür |

Kaynaklar: [Supabase fiyatlandırma](https://supabase.com/pricing), [Realtime sınırları](https://supabase.com/docs/guides/realtime/limits), [Apple Background Assets (WWDC25)](https://developer.apple.com/videos/play/wwdc2025/325/), [On-Demand Resources artık eski teknoloji](https://developer.apple.com/forums/thread/807744).

### Hikaye ve dünya

Önerilen iskelet *(taslak, onayını bekliyor)*: genç bir kamın köyü yakılır, bir bozkurt ona Tengri'nin onu seçtiğini söyler (Notion'daki Bölüm 1 "Çağrı" böyle başlıyor); Orta Dünya'da (bozkır, orman, Tuna) yol arkadaşları toplar, Yeraltı'na (karanlık mağara, Erlik'in katı) iner, Gök katlarına (Gök Tengri, Ülgen) yükselir, Ergenekon'da son seçimini yapar. Mevcut 7 arena bu dört perdeye zaten dağılıyor.

| İş | Faz | Bağlı olduğu |
| --- | --- | --- |
| Dünya kitabı: kozmoloji, tanrılar (Kayra, Ülgen, Erlik, Umay, Ay Dede, Kün Ana), mekanlar | 0-1 | Notion belgesi |
| Kahraman listesini yeniden düzenlemek: temel kahramanlar, her biri için 3 kademe adı, mitolojik kaynağı, takımı ve hikayedeki rolü | 1 | Karar 4 |
| Perde senaryosu (4 perde), patron listesi, 4 son | 1 | Karar 5 |
| Bölüm 1 diyalogları ve ara sahne metinleri | 2 | Senaryo |
| Bölüm 2-4 diyalogları | 3 | Bölüm 1 geri bildirimi |

### Karakter ve kart tasarımı

| İş | Faz | Bağlı olduğu |
| --- | --- | --- |
| Sanat yönü belgesi: tarz, renk paleti, element ve fraksiyon renkleri | 0 | Karar 9 |
| Kam karakter tasarımı (oyuncu avatarı, kıyafet ve davul gelişimi) | 2 | Sanat yönü |
| Kahraman kartı çerçevesi: rol, element, fraksiyon, Kut, seviye ve evrim göstergesi | 2 | Karar 2, 4 |
| Mucize tasarımı: her tanrı için 3 mucize (toplam 9), simgeleri ve efekt fikirleri | 2 | Kart sistemi |
| Tanrı ve patron tasarımları | 3 | Senaryo |
| Evrim görselleri (her kahraman için 1-2 aşama) | 3-4 | Evrim kuralları |

### Arayüz (UI/UX)

| İş | Faz | Bağlı olduğu |
| --- | --- | --- |
| Tasarım sistemi: renk, yazı, buton, kart, panel bileşenleri | 2 | Sanat yönü |
| Savaş ekranı yenileme: el, mucize oynama, Kut göstergesi, hedef seçimi | 2 | Kart sistemi |
| Hikaye haritası ekranı ve diyalog kutusu | 2 | Hikaye motoru |
| Koleksiyon, takım kurma, tanrı seçimi, evrim ekranları | 3 | Evrim, deste |
| İlk oyun eğitimi (tutorial), Bölüm 1'in içine gömülü | 2 | Bölüm 1 |

### Ses ve müzik

| İş | Faz | Bağlı olduğu |
| --- | --- | --- |
| Ses yönü: kopuz, davul, gırtlak sesi, ağıt gibi geleneksel öğeler | 2 | — |
| Savaş efektleri: saldırı, element, Töz, mucize, ölüm, zafer | 2 (temel), 4 (tamamı) | Animasyon listesi |
| Arena ve bölüm müzikleri (7 arena + harita + patron) | 4 | Senaryo |
| Türkçe ve İngilizce seslendirme (diyaloglar ve ara sahneler); Bölüm 1'de örnek, kalanı kesin metinden sonra | 4 | Kesin metin |

### Animasyon

| İş | Faz | Bağlı olduğu |
| --- | --- | --- |
| Animasyon teknolojisi denemesi (Rive ile 1 kahraman) | 1 | Karar 7 |
| Kahraman durgun, saldırı, hasar, ölüm animasyonları | 2 (3 kahraman), 4 (tümü) | Sanat yönü |
| Element ve mucize efektleri | 2-4 | Kart tasarımı |
| Ekran geçişleri ve kart animasyonları | 4 | Tasarım sistemi |

### Ara sahne videoları

| İş | Faz | Bağlı olduğu |
| --- | --- | --- |
| Bölüm 1 açılış ara sahnesi (prototip, kalite çıtası) | 2 | Karar 8, senaryo |
| Her perde başı ve sonu için ara sahne (tahmini 8-10 adet) | 4 | Kesin senaryo |
| 4 son videosu | 4 | Karar 5 |
| Video yükleme ve oynatma (uygulama boyutu için uzaktan indirme) | 2 | Karar 6 |

## Kritik yol

En uzun bağımlılık zinciri senaryodan ara sahnelere gidiyor; bu yüzden senaryo motor kadar erken başlamalı.

1. Tasarım kararları (Faz 0) → motor ve senaryo ikisi de buna bağlı.
2. Senaryo iskeleti ve sanat yönü → karakter, kart ve arayüz tasarımı bunlar olmadan başlayamaz.
3. Tanrı mucizeleri ve takım katmanı (motor) → savaş ekranı ve mucize kartı tasarımı buna bağlı.
4. Bölüm 1 dikey dilimi → ses, animasyon ve ara sahnenin kalite çıtası burada belirlenir.
5. Kesin senaryo (Bölüm 2-4) → seslendirme, müzik ve ara sahne videoları ancak bundan sonra toplu üretilir.
6. Deterministik Dart savaş paketi → hikaye, bot ve PvP (lockstep) savaşlarının hepsi buna bağlı.

Paralel yürüyebilecekler: Supabase şema tasarımı ve testler hemen; dünya kitabı motor işleriyle aynı anda; ses yönü ve Rive denemesi Faz 1 içinde.

## Riskler ve tahminler

En büyük risk kapsam: istenen her alan tek başına aylar sürebilir. Dikey dilim bu riski erken görünür kılmak için var.

| Risk | Etkisi | Önlem |
| --- | --- | --- |
| Ara sahne videoları bütçeyi ve süreyi yutar | Yüksek | Tam video seçildiği için risk en yüksek seviyede: Faz 2'deki tek ara sahneyle sahne başına maliyet ve süre ölçülür; senaryo kesinleşmeden toplu üretim yok |
| Senaryo değişince ses, animasyon ve video çöpe gider | Yüksek | Bölüm 1 bitip test edilene kadar diğer bölümlerin varlıkları üretilmez |
| Görsel tarz tutarsızlığı (mevcut 30 görsel + yeni üretim) | Orta | Faz 0'da sanat yönü belgesi; gerekirse eski görseller yenilenir |
| İstemci taraflı savaş hesabıyla PvP hilesi | Orta | PvP sıralaması açılmadan önce sunucu doğrulaması (Faz 5) |
| Güvenlik kuralı olmayan veritabanıyla veri kaybı veya hile | Yüksek | RLS kuralları şemayla birlikte yazılır, olmadan yayına çıkılmaz |
| Mobilde büyük video ve ses dosyaları (uygulama boyutu) | Orta | Ara sahne ve müzikleri ilk açılışta veya bölüm başında uzaktan indirmek |
| README ve Notion bir tasarımı, kod başka bir tasarımı anlatıyor | Orta | Bu belge tek kaynak olur, kararlardan sonra README güncellenir |

**Kahraman satışı riski:** çekiliş (gacha) satılırsa Apple ve Google olasılıkların oyunda gösterilmesini istiyor; bazı ülkelerde ek yasal kısıtlar var. Ayrıca satılan kahramanlar PvP dengesini bozabilir; Faz 5'te sıralı PvP için seviye veya güç eşitleme gerekebilir. *(Mağaza kuralları Faz 5'ten önce güncel haliyle kontrol edilmeli.)*

**Reklam riski:** reklam SDK'sı (örn. AdMob) Avrupa kullanıcıları için onay ekranı, iOS'ta izleme izni (ATT) ve KVKK/GDPR uyumlu gizlilik metni ister; ayrıca uygulama boyutuna ve açılış süresine eklenir. Geçiş reklamları ara sahne videolarının hemen önüne ya da arkasına konursa hikaye akışını böler; sıklık sınırı ve yerleşim Faz 2'deki oyun testinde denenmeli *(öneri)*.

**Supabase geçişi riski:** Faz 1'i tahminen 2-3 hafta uzatır *(tahmin)*. Savaş motoru telefonda kaldığı için Supabase'de savaş mantığı yazılmaz; sunucunun işi kayıt, sinyal ve ödül. Ücretsiz katmanda uzun süre kullanılmayan projeler duraklatılabiliyor; yayın öncesi ücretli plana geçiş planlanmalı *(güncel fiyat ve kurallar yayın öncesi kontrol edilmeli)*.

**Süre tahminleri** *(tahmin, tek geliştirici ve yapay zekâ destekli üretim varsayımıyla)*: Faz 0 1-2 hafta, Faz 1 6-9 hafta (Supabase geçişi dahil), Faz 2 6-8 hafta, Faz 3 8-12 hafta, Faz 4 8-12 hafta (Faz 3 ile kısmen paralel), Faz 5 4-6 hafta, Faz 6 2-4 hafta. Toplam kabaca 8-12 ay.

## Sonraki adımlar

İlk iki haftada Faz 0'ı bitirmeyi öneriyoruz. Kod değişikliklerini sen onaylamadan yapmayız.

- [ ] Murat: Faz 0'a başlama onayı ver
- [ ] README ve Notion'daki gizli hamle anlatımını sıra tabanlı savaşa göre düzeltmek
- [ ] Yapay zekâ görsel ve video araçlarını karşılaştırmak, karakter tutarlılığını tek kahramanla denemek
- [ ] Supabase şema ve RLS taslagı
- [ ] Savaş hesapları için ilk birim testleri, bozuk sayaç testinin kaldırılması
- [ ] Dünya kitabı ve 4 perdelik senaryo iskeleti (ayrı belge)
- [ ] Sanat yönü belgesi taslagı
- [ ] README'yi verilen kararlara göre güncellemek
