/// Kahraman detayındaki "Hakkında" metinleri: yaratığın mitolojideki gerçek
/// hikayesi (Türkçe + İngilizce). Kaynakça oyunda gösterilmez; her metnin
/// kaynağı yanındaki yorumda durur.
///
/// Metinler Murat onayladıkça eklenir; metni olmayan kahramanda bölüm
/// görünmez.
library;

import '../l10n/gen/app_localizations.dart';

/// Kahramanın "Hakkında" metni; yoksa null.
String? heroLore(L l, String id) {
  final texts = l.localeName.startsWith('tr') ? _tr : _en;
  return texts[id] ?? _tr[id];
}

const Map<String, String> _tr = {
  // Kaynak: Çin yıllıkları (Zhou Shu, Bei Shi) Göktürk türeyiş efsanesi;
  // Uygur harfli Oğuz Kağan Destanı; Reşîdüddin, Câmiu't-Tevârîh ve
  // Ebülgazi Bahadır Han, Şecere-i Terâkime (Ergenekon).
  'bozkurt':
      'Türk boylarının en eski anası bozkurttur. Göktürkler anlatır: düşman '
      'bir obayı kılıçtan geçirdiğinde, kolları bacakları kesilmiş bir oğlan '
      'sağ kalmış. Onu bir dişi kurt bulmuş, etle beslemiş ve Altay\'da bir '
      'mağaraya kaçırmış. Kurdun doğurduğu on oğuldan biri Aşina\'ymış, '
      'Göktürk hanlarının atası. Oğuz Kağan sefere çıktığında ordusunun '
      'önünde gök tüylü, gök yeleli bir erkek kurt yürümüş, yolu o '
      'göstermiş. Ergenekon\'da dört yanı dağlarla kapalı vadide dört yüz '
      'yıl yaşayan Türkler, demir dağı eritip çıktıklarında da yolu yine bir '
      'bozkurt bulmuş. Bozkurt yol gösterendir, sürüsünü yalnız bırakmaz.',
  // Kaynak: Kitâb-ı Dedem Korkut, "Basat'ın Tepegözü Öldürdüğü Boy".
  'tepegoz':
      'Dede Korkut anlatır: Oğuz yaylaya göçerken çoban Konur Koca Sarı, '
      'Uzun Pınar başında kuğu kılığında perilere rastlar ve birini yakalar. '
      'Peri ondan bir yıl sonra bir yumru doğurur. Aruz Koca yumruyu '
      'tekmeleyince yarılır, içinden tepesinde tek gözü olan bir oğlan '
      'çıkar. Anası parmağına bir yüzük takar: "Oğul, sana ok batmasın, '
      'kılıç kesmesin." Oğlan büyüdükçe insan yemeye başlar. Oğuz onu '
      'yenemez, günde iki adam ve beş yüz koyun haraç vermeye razı olur. '
      'Sonunda aslanın büyüttüğü Basat, onun tek gözünü kızgın şişle kör '
      'eder, koç postuna girip mağarasından kaçar ve başını yine onun kendi '
      'kılıcıyla keser.',
  // Kaynak: A. V. Anohin, Altay Şamanizmine Ait Materyaller; W. Radloff,
  // Sibirya'dan; Bahaeddin Ögel, Türk Mitolojisi; Abdülkadir İnan, Tarihte
  // ve Bugün Şamanizm (Yer-Su kültü).
  'dagHani':
      'Altay\'da ve Sayan\'da her dağın bir iyesi vardır. Dağ iyesi o dağın '
      'hem sahibi hem hanıdır. Av hayvanları onun sürüsü, kar ve kaya onun '
      'öfkesidir. Avcı dağa çıkmadan önce ona saçı saçar, ateşine yağ atar. '
      'Adını anmaz, "ulu", "hanım" diye seslenir. Yolcular geçitlerdeki taş '
      'yığınlarına bir taş ekler, dala bir çaput bağlar. Saygı gören iye '
      'avcının önüne av gönderir. Saygısızlık gören iye avı saklar, yolu '
      'sise boğar, çığı salar. Kimi zaman ak sakallı bir ihtiyar, kimi zaman '
      'dev bir han suretinde görünür.',
  // Kaynak: Tarsus ve Mardin halk anlatıları (Cemşab); Binbir Gece
  // Masalları, "Hasib Kerimeddin ve Yılanlar Kraliçesi"; Mardin cam altı
  // resimleri.
  'sahmeran':
      'Anadolu\'da anlatılır: Cemşab arkadaşlarıyla bal toplarken bir kuyuda '
      'bırakılır. Kuyunun dibinde bir delik onu yılanlar ülkesine çıkarır. '
      'Orada belden yukarısı güzel bir kadın, belden aşağısı yılan olan '
      'yılanların şahı Şahmeran\'la tanışır. Yıllarca yanında kalır, ondan '
      'otların ve şifanın sırlarını öğrenir. Evine dönerken onun yerini '
      'kimseye söylemeyeceğine söz verir. Ama padişah hastalanınca vezir, '
      'Şahmeran\'ın etinin onu iyileştireceğini söyler. Şahmeran\'ı görenin '
      'teni pullanır. Hamamda Cemşab\'ın sırrı ortaya çıkar ve onu '
      'Şahmeran\'ın yerini göstermeye zorlarlar. Yakalanan Şahmeran '
      'Cemşab\'a son sırrını söyler: "Beni kaynatın. İlk suyu vezire '
      'içirin, ikinci suyu sen iç." İlk su zehirdir, vezir ölür. İkinci suyu '
      'içen Cemşab, bütün otların dilini bilen Lokman Hekim olur.',
  // Kaynak: Celal Beydili, Türk Mitolojisi Ansiklopedik Sözlük; Abdullah
  // Tukay, "Şüreli" (1907); Bahaeddin Ögel, Türk Mitolojisi.
  'arcura':
      'İdil boyu Türkleri, Çuvaşlar ve Tatarlar anlatır: ormanın sahibi '
      'Arçura\'dır. Uzun saçlı, uzun parmaklı, ayakları ters dönük bir orman '
      'iyesidir. İstediğinde en yüksek ağaçlar kadar boylanır, istediğinde '
      'otların arasına gizlenecek kadar küçülür. Ormanda yalnız kalan yolcuyu '
      'adıyla çağırır, sesini yankıya karıştırır, onu yolundan şaşırtıp '
      'ormanın derinine çeker. Yakaladığını gıdıklayarak gülmekten öldürür. '
      'Ormanda ıslık çalmak, onun adını anmak tehlikelidir. Tatarlar ona '
      'Şüreli der. Tukay\'ın şiirinde oduncu, Arçura\'nın parmaklarını yarık '
      'kütüğe sıkıştırıp kurtulur.',
  // Kaynak: A. Ye. Kulakovskiy ve G. V. Ksenofontov'un Saha inanç
  // derlemeleri; Bahaeddin Ögel, Türk Mitolojisi; Celal Beydili, Türk
  // Mitolojisi Ansiklopedik Sözlük.
  'bayanay':
      'Saha (Yakut) Türklerinin av ve orman iyesidir, adı saygıyla "Baay '
      'Bayanay", yani zengin Bayanay diye anılır. Ormanın bütün hayvanları '
      'onundur. Avı avcıya o verir, dilerse de saklar. Avcı ava çıkmadan '
      'önce ateşe yağ ve et atarak onu doyurur, ilk avın payını ona ayırır. '
      'Avda böbürlenmek, gereğinden fazla öldürmek, avı paylaşmamak '
      'Bayanay\'ı küstürür. Küsen Bayanay\'ın ormanında avcı eli boş döner. '
      'Bu yüzden Sahalarda avcı, vurduğunu obasıyla paylaşır ve Bayanay\'ın '
      'adını ancak alçak sesle anar.',
  // Kaynak: Bahaeddin Ögel, Türk Mitolojisi; Celal Beydili, Türk Mitolojisi
  // Ansiklopedik Sözlük; Anohin'in Altay kam duaları derlemesi.
  'merkut':
      'Merküt, kimi boylarda Bürküt diye anılan kutsal kartaldır. Türkler '
      'yırtıcı kuşları göğün habercisi sayar. Kartal da bunların en ulusudur, '
      'gücün ve gök tanrının simgesidir. Altay kamlarının dualarında Merküt '
      'göğün kuşudur. Kam göğe yükselirken onun kanatlarına sığınır, yukarıdan '
      'gelen kutu yeryüzüne o taşır. Hun ve Göktürk sanatında, hakan '
      'sancaklarında ve tamgalarında kartal hep en tepede durur. Kartalın '
      'gölgesinin düştüğü yer, göğün koruduğu yer sayılır.',
  // Kaynak: Başkurt inanışları ve Ural Batır destanı (Akbuzat); Kırgız
  // Manas destanı (Akkula); Kazakistan arması.
  'tulpar':
      'Tulpar, bozkır kahramanlarının kanatlı atıdır. Adı "yel kanat" diye '
      'yorumlanır. Başkurtlar anlatır: Tulpar\'ın kanatlarını kimse görmez. '
      'Kanatlarını yalnızca karanlıkta, aşılmaz dağları ve uçsuz yolları '
      'geçerken açar. Yere indiğinde kanatları kaybolur, sıradan bir at gibi '
      'görünür. Ural Batır destanında kuşların hanı Samrau\'nun kızı Humay, '
      'kahramana Akbuzat adlı kanatlı atı verir. Akbuzat binicisini '
      'denizlerin ve devlerin üstünden aşırır. Kırgızların Manas\'ının atı '
      'Akkula da, Kazakların armasındaki iki altın at da Tulpar\'ın '
      'soyundandır. İyi bir kahraman, Tulpar\'ını kendisinden önce doyurur.',
  // Kaynak: Türk ve İran devlet kuşu inanışı (Hüma/Hümay); Başkurt Ural
  // Batır destanı (Samrau'nun kızı Humay); "Hüma'yı vuran kırk günde ölür".
  'huma':
      'Hüma, Türk ve İran dünyasının devlet kuşudur. Gölgesi kimin başına '
      'düşerse ona baht ve taht gelir derler; hanlar tahta çıkarken '
      'başlarında Hüma\'nın kanadını hayal ederdi. Hiçbir zaman yere konmaz, '
      'ömrünü göklerde geçirir. Yumurtasını uçarken bırakır; yumurta yere '
      'düşmeden çatlar ve yavru kanatlanıp annesinin yanına yükselir. Başkurt '
      'destanında Kuş Padişahı Samrau\'nun kızı Humay\'dır: gündüzleri ak '
      'kuğu kılığında uçar, Ural Batır\'ın yiğitliğini görünce ona yardım '
      'eder ve sonunda onunla evlenir. Hüma\'yı vuran, derler, kırk gün '
      'içinde ölür.',
  // Kaynak: Altay inanışı (yeraltı denizinde Abra ve Yutpa); B. Ögel,
  // Türk Mitolojisi; C. Beydili, Türk Mitolojisi Ansiklopedik Sözlüğü.
  'abra':
      'Altay inanışında Abra, yerin altındaki karanlık denizin derinliklerinde '
      'yaşayan dev bir su ejderidir. Yılan gövdeli, timsah suratlı, kızıl '
      'pençeli anlatılır; gözleri bakır gibi parlar. Eşi Yutpa ile birlikte '
      'Erlik\'in ülkesine inen suların yolunu bekler. Kamlar yeraltına '
      'yolculuk ederken bu denizi geçmek zorundadır ve Abra\'nın uyanık '
      'olduğunu bilir. Bekçiliği yalnız kötü ruhlar için değildir: o sulardan '
      'aşağı inen de, yukarı çıkmak isteyen de Abra\'nın gözünden kaçamaz. '
      'Kötü ruhların yeryüzüne taşmamasının bir sebebi de odur.',
  // Kaynak: Türk, Altay ve Moğol inanışlarında deniz hanı Talay/Dalay Han
  // (on dokuz denizin birleştiği yer).
  'talayHan':
      'Talay Han, Türk, Altay ve Moğol inanışlarında denizlerin ve '
      'okyanusların hanıdır; Moğollarda Dalay Han diye anılır, "talay" da '
      '"dalay" da deniz demektir. On dokuz denizin birleştiği yerde oturur. '
      'Kızınca dalgalar dağ olur, gemiler yolunu yitirir; yatışınca deniz '
      'ayna gibi durulur ve kayıp gemiler kıyıya döner. Denizciler yola '
      'çıkmadan ona saçı saçar, dalga yatsın diye adını anarlardı.',
  // Kaynak: Altay inanışı (yeraltı denizinde Abra ve "ker yutpa"); Türk
  // boylarında tutulmada ışığı yutan canavar inanışı ve gürültüyle kovma.
  'yutpa':
      'Altay inanışında Yutpa, yerin altındaki denizde Abra\'nın yanında '
      'yaşayan dev ejderdir; adı "yutmak"tan gelir, Altaylılar onu "her şeyi '
      'yutan" diye anar. Doymak bilmez: önüne çıkan suyu, balığı, gemiyi, '
      'yolunu şaşırmış ruhu bir lokmada yutar. Türk boylarının bildiği eski '
      'bir inanışa göre gökte Güneş ya da Ay kararınca onu dev bir canavar '
      'yutmaya çalışıyordur; halk davul döver, kazan çalar, havaya ok atar, '
      'canavar korkup ışığı geri bıraksın diye. Gök kararıp yeniden '
      'aydınlandığında, yutulan ışık canavarın boğazında kalmamış demektir.',
  // Kaynak: Altay (Alıp Manaş), Hakas, Başkurt (Ural Batır), Kazak
  // destanlarında çok başlı yamyam dev Yelbegen/Jalmauyz.
  'yelbegen':
      'Yelbegen, Altay, Hakas, Başkurt ve Kazak destanlarının çok başlı '
      'yamyam devidir; kimi anlatıda üç, kimisinde yedi, kimisinde dokuz '
      'başlıdır. Ormanların ve dağların ardında yaşar, obaları basar, insan '
      've hayvan yer. Kahramanlar ona karşı yalnız kılıçla değil akılla da '
      'savaşır, çünkü kesilen başı yerine yeniden bitebilir ve başlarından '
      'biri hep uyanıktır. Altay destanında Alıp Manaş, Başkurt destanında '
      'Ural Batır gibi yiğitler en zorlu sınavlarını Yelbegen\'le verir. '
      'Masallarda bazen Güneş\'i ve Ay\'ı yutmak ister, bazen de bir kızı '
      'kaçırıp kahramanı yedi başının önüne çağırır.',
  // Kaynak: Türk ve İran masallarında Simurg/Zümrüdüanka (yeraltından
  // yiğidi taşıyan kuş, baldır eti); Başkurt Ural Batır'da Samrau; Kaf Dağı.
  'semruk':
      'Semruk, Türk ve İran masallarının dev kuşudur; Başkurtlar ona kuşların '
      'padişahı Samrau der. Kaf Dağı\'nın ardında, hayat ağacının tepesindeki '
      'yuvasında yaşar. Masalda yeraltına düşen yiğit, Semruk\'un '
      'yavrularını her yıl onları yiyen ejderhadan kurtarır; Semruk da '
      'borcunu ödemek için onu sırtında yeryüzüne taşır. Yol uzundur, kuş '
      'acıktıkça et ister; et bitince yiğit kendi baldırından keser verir. '
      'Semruk bunu anlar, eti dilinin altında saklar ve yeryüzüne varınca '
      'yerine yapıştırır. Kimi anlatıda yaşlanınca ateşe girer, küllerinden '
      'yeniden doğar.',
  // Kaynak: eski Türk inanışında Ay tanrıçası Yalçuk (Güneş Koyaş'ın eşi,
  // yedi katlı gök evi, hilal boynuz); yeni aya selam, tutulmada gürültü.
  'yalcuk':
      'Yalçuk, eski Türk inanışında Ay\'ın tanrıçasıdır; Güneş Koyaş\'ın eşi '
      'sayılır. Göğün yedi katlı evinde oturur, başında hilal biçimli '
      'boynuzlar taşır. Ay\'ın büyüyüp küçülmesi onun yüzünü gösterip '
      'saklamasıdır; Türkler zamanı, ekimi, yolculuğu ve doğumu Ay\'ın '
      'evrelerine göre ölçerdi, yeni ayı görünce dilek tutar, ona selam '
      'verirdi. Ay tutulunca bir kötü ruhun onu yutmaya çalıştığına inanılır, '
      'halk gürültüyle o ruhu kovardı. Kararan Ay yeniden dolduğunda Yalçuk '
      'karanlıktan dönmüş demektir.',
  // Kaynak: Anadolu ve Orta Asya Albastı/Al Karısı inanışı (lohusa ve
  // bebek, ciğer, at yelesi, demir, al kurdele, saç teli/iğne ile kul olma).
  'alKarisi':
      'Al Karısı, Anadolu\'da Albastı, Orta Asya\'da Albastı ya da Almastı '
      'diye bilinen kötü ruhtur. Lohusa kadınlara ve yeni doğan bebeklere '
      'musallat olur, geceleri gelip ciğerlerini söküp suya götürmek ister; '
      'lohusalığın ateşli hastalığına bu yüzden "al basması" denir. Atları '
      'da sever: gece ahıra girip biner, yelelerini örer, sabah hayvanlar ter '
      'içinde bulunur. Demirden korkar; bu yüzden lohusanın yastığının altına '
      'bıçak ya da makas konur, başına al kurdele bağlanır. Yakalanıp '
      'saçından bir tel ya da iğnesi alınırsa kul olur, söz verdirilmeden '
      'bırakılmaz. Anaları ve bebekleri koruyan Umay\'ın en eski düşmanıdır.',
  // Kaynak: Uygur harfli Oğuz Kağan Destanı (It-Barak seferi); Ebulgazi
  // Bahadır Han, Şecere-i Terakime (it suratlı erkekler).
  'itbarak':
      'Itbaraklar, Türk destanlarının it başlı halkıdır. Oğuz Kağan '
      'Destanı\'nda Oğuz, kuzeydeki It-Barak ülkesine sefer eder; it başlı, '
      'kıllı, demir kadar sert savaşçılarla büyük bir savaş verir ve onları '
      'yener. Sonraki anlatılara göre bu ülkenin erkekleri it suratlı, köpek '
      'bacaklı ve sık tüylüdür, kadınları ise insan gibidir. Sürü halinde '
      'dolaşır, sürü halinde saldırırlar; bir avın peşine düştüklerinde '
      'dişlerini geçirip bırakmazlar. Kurdun soyundan gelen Oğuz boyları için '
      'Itbarak, bozkırın en eski düşmanlarından biridir.',
  // Kaynak: Kazak, Kırgız ve Özbek halk inanışları (Kambar Ata, yılkı piri;
  // yılkıcıların duası ve kuruk geleneği).
  'kambar':
      'Kambar Ata, Kazak, Kırgız ve Özbek inanışlarında yılkının, yani '
      'bozkırda serbest dolaşan at sürülerinin piridir. Her hayvanın bir '
      'koruyucusu olduğuna inanılırdı; koyunun Çopan Ata\'sı, devenin Oysıl '
      'Kara\'sı varsa atın da Kambar Ata\'sı vardı. Yılkıcılar sürüyü otlağa '
      'salarken, tay doğarken ya da at kaybolunca ona dua eder, adını '
      'anarak kuruklarını, yani uzun sırığın ucuna bağlı ilmekli ipi '
      'savururlardı. Kambar Ata sürüyü kurttan, hırsızdan ve kara kıştan '
      'korur, en zayıf tayı bile geride bırakmaz. Ama sürüsüne el uzatana '
      'acımaz: kızan yılkı bir sel gibi akar, önüne çıkanı toynakları altında '
      'ezer.',
};

const Map<String, String> _en = {
  'bozkurt':
      'The oldest mother of the Turkic tribes is the grey wolf. The Göktürks '
      'tell that when an enemy put a camp to the sword, one boy survived with '
      'his arms and legs cut off. A she-wolf found him, fed him meat and '
      'carried him off to a cave in the Altai. One of the ten sons she bore '
      'was Ashina, forefather of the Göktürk khans. When Oghuz Khagan went to '
      'war, a male wolf with sky-grey fur and a sky-grey mane walked before '
      'his army and showed the way. And when the Turks, after four hundred '
      'years in Ergenekon, a valley walled in by mountains, melted the iron '
      'mountain and came out, it was again a grey wolf that found the path. '
      'The grey wolf is the one who leads; it never abandons its pack.',
  'tepegoz':
      'Dede Korkut tells it: as the Oghuz moved to the summer pastures, the '
      'shepherd Konur Koca Sarı came upon fairies in the shape of swans at '
      'the Long Spring and caught one of them. A year later the fairy gave '
      'birth to a lump of flesh. When Aruz Koca kicked it, it split open, and '
      'out came a boy with a single eye on top of his head. His mother put a '
      'ring on his finger: "My son, may no arrow pierce you, may no sword cut '
      'you." As he grew, he began to eat people. The Oghuz could not defeat '
      'him and agreed to pay a tribute of two men and five hundred sheep a '
      'day. At last Basat, who had been raised by a lion, blinded his one '
      'eye with a red-hot spit, escaped his cave hidden in a ram\'s skin, and '
      'cut off his head with his own sword.',
  'dagHani':
      'In the Altai and the Sayan, every mountain has a master spirit. The '
      'mountain spirit is both owner and khan of its mountain. The game '
      'animals are its herd; snow and rock are its anger. Before climbing, a '
      'hunter scatters an offering and feeds fat to its fire. He never speaks '
      'its name, calling it only "great one" or "my khan". Travellers add a '
      'stone to the cairns at the passes and tie a rag to a branch. A '
      'respected spirit sends game before the hunter. A slighted one hides '
      'the game, drowns the path in fog and lets loose the avalanche. It '
      'appears sometimes as a white-bearded old man, sometimes as a giant '
      'khan.',
  'sahmeran':
      'They tell it in Anatolia: Jamasp is left behind in a well by the '
      'friends he gathered honey with. A hole at the bottom leads him to the '
      'land of serpents. There he meets Shahmaran, queen of the serpents, a '
      'beautiful woman above the waist and a snake below. He stays with her '
      'for years and learns the secrets of herbs and healing. When he goes '
      'home, he promises never to reveal where she lives. But when the king '
      'falls ill, the vizier says that Shahmaran\'s flesh will cure him. '
      'Whoever has seen Shahmaran grows scales on his skin. At the bathhouse '
      'Jamasp\'s secret comes out and he is forced to lead them to her. The '
      'captured Shahmaran tells Jamasp her last secret: "Boil me. Give the '
      'first broth to the vizier, and drink the second yourself." The first '
      'broth is poison and the vizier dies. Jamasp drinks the second and '
      'becomes Lokman the Healer, who knows the tongue of every herb.',
  'arcura':
      'The Turks of the Volga, the Chuvash and the Tatars tell it: the master '
      'of the forest is Archura. It is a forest spirit with long hair, long '
      'fingers and feet that turn backwards. When it wishes it grows as tall '
      'as the highest trees, and when it wishes it shrinks small enough to '
      'hide in the grass. It calls the lone traveller by name, blends its '
      'voice with the echo, leads him astray and draws him deep into the '
      'woods. Whoever it catches, it tickles until they die laughing. It is '
      'dangerous to whistle in the forest or to speak its name. The Tatars '
      'call it Shurale. In Tukay\'s poem a woodcutter escapes by trapping its '
      'fingers in a split log.',
  'bayanay':
      'Bayanay is the spirit of the hunt and the forest among the Sakha '
      '(Yakut) Turks, named with respect as "Baay Bayanay", rich Bayanay. '
      'Every animal of the forest is hers. She gives the game to the hunter, '
      'or hides it if she wishes. Before the hunt, the hunter feeds her by '
      'throwing fat and meat into the fire, and sets aside her share of the '
      'first kill. Boasting on the hunt, killing more than is needed or '
      'refusing to share the catch offends Bayanay. In the forest of an '
      'offended Bayanay the hunter comes home empty-handed. So among the '
      'Sakha a hunter shares what he kills with his camp, and speaks '
      'Bayanay\'s name only in a low voice.',
  'merkut':
      'Merküt, called Bürküt among some tribes, is the sacred eagle. The '
      'Turks held birds of prey to be heralds of the sky, and the eagle is '
      'the greatest of them, a sign of power and of the sky god. In the '
      'prayers of the Altai kams, Merküt is the bird of the sky. As the kam '
      'rises to the heavens he shelters beneath its wings, and it carries '
      'kut, the blessing from above, down to the earth. In Hun and Göktürk '
      'art, on khans\' banners and seals, the eagle always stands at the top. '
      'Where the eagle\'s shadow falls, the sky keeps watch.',
  'tulpar':
      'Tulpar is the winged horse of the heroes of the steppe; its name is '
      'read as "wind wing". The Bashkirs say no one can see a Tulpar\'s '
      'wings. It opens them only in the dark, while crossing impassable '
      'mountains and endless roads. When it lands its wings vanish and it '
      'looks like an ordinary horse. In the Ural Batyr epic, Humay, daughter '
      'of Samrau the king of birds, gives the hero a winged horse named '
      'Akbuzat, which carries its rider over seas and giants. Akkula, the '
      'horse of the Kyrgyz hero Manas, and the two golden horses on the '
      'Kazakh coat of arms are of Tulpar\'s line too. A good hero feeds his '
      'Tulpar before himself.',
  'huma':
      'Hüma is the bird of fortune of the Turkic and Persian worlds. They '
      'say whoever its shadow falls upon is granted fortune and a throne; '
      'khans taking the throne imagined Hüma\'s wing above their heads. It '
      'never lands and spends its whole life in the sky. It lays its egg in '
      'flight; the egg hatches before it reaches the ground and the chick '
      'takes wing to rise beside its mother. In the Bashkir epic it is Humay, '
      'daughter of Samrau the king of birds: by day she flies in the shape '
      'of a white swan, helps Ural Batyr when she sees his courage, and in '
      'the end marries him. Whoever shoots Hüma, they say, dies within forty '
      'days.',
  'abra':
      'In Altai belief, Abra is a giant water dragon living in the depths of '
      'the dark sea beneath the earth. It is described with a serpent\'s '
      'body, a crocodile\'s face and red claws; its eyes shine like copper. '
      'With its mate Yutpa it guards the way of the waters that flow down to '
      'Erlik\'s land. Kams journeying to the underworld must cross this sea, '
      'and they know Abra is awake. Its watch is not only for evil spirits: '
      'neither those going down those waters nor those trying to climb back '
      'up escape Abra\'s eye. It is one of the reasons evil spirits do not '
      'flood the earth.',
  'talayHan':
      'Talay Khan is the khan of the seas and oceans in Turkic, Altai and '
      'Mongol belief; the Mongols call him Dalay Khan, and both "talay" and '
      '"dalay" mean sea. He dwells where nineteen seas meet. When he rages '
      'the waves turn into mountains and ships lose their way; when he calms '
      'the sea lies still as a mirror and lost ships come home. Before '
      'setting out, sailors made offerings to him and spoke his name so the '
      'waves would lie down.',
  'yutpa':
      'In Altai belief, Yutpa is a giant dragon living beside Abra in the sea '
      'beneath the earth; its name comes from "to swallow", and the Altai '
      'people call it "the one that swallows everything". It is never '
      'full: water, fish, ships and lost souls all go down in a single bite. '
      'An old belief known among the Turkic tribes says that when the Sun or '
      'the Moon darkens, a giant monster is trying to swallow it; people beat '
      'drums, bang cauldrons and shoot arrows into the air so the monster '
      'takes fright and lets the light go. When the sky darkens and then '
      'brightens again, the swallowed light did not stay in the monster\'s '
      'throat.',
  'yelbegen':
      'Yelbegen is the many-headed man-eating giant of Altai, Khakas, Bashkir '
      'and Kazakh epics; in some tales it has three heads, in others seven or '
      'nine. It lives beyond forests and mountains, raids camps and devours '
      'people and beasts. Heroes fight it with wits as much as swords, for a '
      'severed head can grow back and one of its heads is always awake. '
      'Heroes like Alyp Manash in the Altai epic and Ural Batyr in the '
      'Bashkir epic face their hardest trial against Yelbegen. In tales it '
      'sometimes tries to swallow the Sun and the Moon, and sometimes it '
      'carries off a maiden and calls the hero before its seven heads.',
  'semruk':
      'Semruk is the giant bird of Turkic and Persian tales; the Bashkirs '
      'call it Samrau, king of birds. It lives beyond Mount Kaf, in its nest '
      'atop the tree of life. In the tale, a hero who has fallen into the '
      'underworld saves Semruk\'s chicks from the dragon that eats them every '
      'year, and Semruk repays the debt by carrying him on its back to the '
      'surface. The way is long and the bird asks for meat whenever it grows '
      'hungry; when the meat runs out, the hero cuts a piece from his own '
      'calf. Semruk understands, hides the flesh under its tongue and puts '
      'it back in place when they reach the world above. In some tellings, '
      'when it grows old it walks into fire and is reborn from its ashes.',
  'yalcuk':
      'Yalçuk is the goddess of the Moon in old Turkic belief, counted as the '
      'wife of Koyash the Sun. She dwells in the seven-storied house of the '
      'sky and wears crescent-shaped horns. The waxing and waning of the '
      'Moon is her showing and hiding her face; the Turks measured time, '
      'sowing, journeys and births by the phases of the Moon, and on seeing '
      'the new moon they made a wish and greeted her. When the Moon was '
      'eclipsed, people believed an evil spirit was trying to swallow her and '
      'drove it away with noise. When the darkened Moon fills again, Yalçuk '
      'has come back from the dark.',
  'alKarisi':
      'Al Karısı is the evil spirit known in Anatolia as Albastı and in '
      'Central Asia as Albasty or Almasty. She preys on women who have just '
      'given birth and on newborn babies, coming at night to tear out their '
      'livers and carry them to the water; that is why the fever after '
      'childbirth is called "al basması", Al\'s grip. She loves horses too: '
      'she slips into the stable at night, rides them and braids their '
      'manes, and in the morning the animals are found drenched in sweat. '
      'She fears iron, so a knife or scissors is laid under the new '
      'mother\'s pillow and a red ribbon tied on her head. If she is caught '
      'and a strand of her hair or her needle is taken, she becomes a '
      'servant and is not let go until she swears an oath. She is the oldest '
      'enemy of Umay, who protects mothers and babies.',
  'itbarak':
      'The Itbaraks are the dog-headed people of the Turkic epics. In the '
      'Oghuz Khagan epic, Oghuz marches north against the land of It-Barak '
      'and fights a great battle against dog-headed, shaggy warriors hard as '
      'iron, and defeats them. Later tellings say the men of that land have '
      'dogs\' faces, dogs\' legs and thick fur, while the women look human. '
      'They roam in packs and attack in packs; once they are on the trail of '
      'prey they sink their teeth in and never let go. For the Oghuz tribes, '
      'descended from the wolf, the Itbarak is one of the oldest enemies of '
      'the steppe.',
  'kambar':
      'In Kazakh, Kyrgyz and Uzbek belief, Kambar Ata is the patron of the '
      'yılkı, the horse herds that roam the steppe free. Every animal was '
      'believed to have a guardian: as sheep had Chopan Ata and camels Oysıl '
      'Kara, horses had Kambar Ata. Herders prayed to him when they let the '
      'herd out to pasture, when a foal was born or when a horse went '
      'missing, and swung their kuruk, the looped rope tied to the end of a '
      'long pole, in his name. Kambar Ata guards the herd from wolves, '
      'thieves and the black winter, and never leaves even the weakest foal '
      'behind. But he shows no mercy to anyone who lays a hand on his herd: '
      'an angry herd flows like a flood and tramples whatever stands in its '
      'way.',
};
