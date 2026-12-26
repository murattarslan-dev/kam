import 'dart:ui' show Offset;

import 'package:kam_core/kam_core.dart' show SideStoryDef, sideStoryDefs;

import '../heroes/hero_catalog.dart';
import '../l10n/gen/app_localizations.dart';
import '../l10n/tx.dart';
import '../ui_assets.dart';

/// Hikaye haritası: Murat'ın görseli (assets/ui/map_story.jpg, 3:4) üzerinde
/// bölüm ve yan hikaye pinleri.
///
/// Konumlar görselin oranı: x 0-1 soldan, y 0-1 yukarıdan. Pinler anlatı
/// belgesinin bölüm başlıklarından çıkarıldı (Önsöz 4, 1. kitap 10, 2. kitap
/// 10, 3. kitap 10). Yerleşim şeması: /mnt/project-files/ui/v3/harita/.
class StoryChapter {
  const StoryChapter(
    this.id,
    this.book,
    this.index,
    this.x,
    this.y, {
    this.waypoints = const [],
  });

  /// Kalıcı kimlik (ilerleme kaydı bununla tutulur): p1, b1_1 ...
  final String id;

  /// 0 Önsöz, 1-3 kitaplar.
  final int book;
  final int index;
  final double x;
  final double y;

  /// Bu pinden sonrakine giden yolun geçtiği ara noktalar (ör. dağların
  /// üstünden dolanmak için).
  final List<Offset> waypoints;

  Offset get pos => Offset(x, y);

  String badge(L l) => book == 0 ? '${l.prologueShort}$index' : '$book.$index';

  String title(L l) => switch (id) {
    'p1' => l.chP1,
    'p2' => l.chP2,
    'p3' => l.chP3,
    'p4' => l.chP4,
    'b1_1' => l.ch1_1,
    'b1_2' => l.ch1_2,
    'b1_3' => l.ch1_3,
    'b1_4' => l.ch1_4,
    'b1_5' => l.ch1_5,
    'b1_6' => l.ch1_6,
    'b1_7' => l.ch1_7,
    'b1_8' => l.ch1_8,
    'b1_9' => l.ch1_9,
    'b1_10' => l.ch1_10,
    'b2_1' => l.ch2_1,
    'b2_2' => l.ch2_2,
    'b2_3' => l.ch2_3,
    'b2_4' => l.ch2_4,
    'b2_5' => l.ch2_5,
    'b2_6' => l.ch2_6,
    'b2_7' => l.ch2_7,
    'b2_8' => l.ch2_8,
    'b2_9' => l.ch2_9,
    'b2_10' => l.ch2_10,
    'b3_1' => l.ch3_1,
    'b3_2' => l.ch3_2,
    'b3_3' => l.ch3_3,
    'b3_4' => l.ch3_4,
    'b3_5' => l.ch3_5,
    'b3_6' => l.ch3_6,
    'b3_7' => l.ch3_7,
    'b3_8' => l.ch3_8,
    'b3_9' => l.ch3_9,
    'b3_10' => l.ch3_10,
    _ => id,
  };

  String bookTitle(L l) => switch (book) {
    0 => l.bookPrologue,
    1 => l.book1,
    2 => l.book2,
    _ => l.book3,
  };
}

/// Tamag kapısı (Kaf'ın eteği): 1.6'dan yeraltına inilir.
const Offset kapiPos = Offset(0.21, 0.4);

/// Ana hikaye, oynanış sırasıyla. Konumlar zemin görselinin oranı
/// (Murat 21 Ara rotası: /mnt/project-files/ui/v3/harita/v4/
/// rota-zemin-3-simgeli.jpg).
const List<StoryChapter> storyChapters = [
  // Önsöz: kuzeydoğu çam ormanındaki oba.
  StoryChapter('p1', 0, 1, 0.7, 0.07),
  StoryChapter('p2', 0, 2, 0.88, 0.06),
  StoryChapter('p3', 0, 3, 0.93, 0.2),
  StoryChapter('p4', 0, 4, 0.8, 0.14),
  // 1. kitap: ırmak boyunca batıya, Kaf'a; kapıdan yeraltına (1.7-1.10).
  StoryChapter('b1_1', 1, 1, 0.7, 0.24),
  StoryChapter('b1_2', 1, 2, 0.53, 0.13),
  StoryChapter('b1_3', 1, 3, 0.44, 0.07),
  StoryChapter('b1_4', 1, 4, 0.32, 0.11),
  StoryChapter('b1_5', 1, 5, 0.21, 0.17),
  StoryChapter('b1_6', 1, 6, 0.11, 0.1, waypoints: [kapiPos]),
  StoryChapter('b1_7', 1, 7, 0.11, 0.34),
  StoryChapter('b1_8', 1, 8, 0.05, 0.44),
  StoryChapter('b1_9', 1, 9, 0.13, 0.51),
  StoryChapter('b1_10', 1, 10, 0.22, 0.49),
  // 2. kitap: kapıdan doğuya, doğu kayalıklarından (Şahmeran) güneye,
  // Kutlu Dağ tepesi.
  StoryChapter('b2_1', 2, 1, 0.31, 0.45),
  StoryChapter('b2_2', 2, 2, 0.4, 0.41),
  StoryChapter('b2_3', 2, 3, 0.28, 0.34),
  StoryChapter('b2_4', 2, 4, 0.56, 0.32),
  StoryChapter('b2_5', 2, 5, 0.78, 0.34),
  StoryChapter('b2_6', 2, 6, 0.9, 0.43),
  StoryChapter('b2_7', 2, 7, 0.82, 0.56),
  StoryChapter('b2_8', 2, 8, 0.58, 0.85),
  StoryChapter('b2_9', 2, 9, 0.7, 0.92),
  StoryChapter('b2_10', 2, 10, 0.45, 0.9),
  // 3. kitap: batı yaylasından ortadaki Ergenekon'a, hayat ağacı.
  StoryChapter('b3_1', 3, 1, 0.3, 0.82),
  StoryChapter('b3_2', 3, 2, 0.12, 0.62),
  StoryChapter('b3_3', 3, 3, 0.2, 0.57),
  StoryChapter('b3_4', 3, 4, 0.27, 0.63),
  StoryChapter('b3_5', 3, 5, 0.38, 0.63),
  StoryChapter('b3_6', 3, 6, 0.35, 0.53),
  StoryChapter('b3_7', 3, 7, 0.45, 0.5),
  StoryChapter('b3_8', 3, 8, 0.53, 0.53),
  StoryChapter('b3_9', 3, 9, 0.49, 0.43),
  StoryChapter('b3_10', 3, 10, 0.61, 0.4),
];

/// Yan hikayenin haritadaki yüzü; açılma koşulu ve bölüm sayısı ortak
/// kurallarda (package:kam_core sideStoryDefs).
///
/// Murat (16 Ara): yan hikaye haritada tek pin; her bölümü haritanın başka
/// bir yerinde çıkar, aralarında yol çizilmez, geçilen bölümler de
/// gösterilmez. Haritada yalnız sıradaki bölümün pini durur.
class SideStory {
  const SideStory(
    this.id,
    this.portrait,
    this.episodes, {
    this.titles = const [],
  });

  /// Kahraman kimliği.
  final String id;
  final UiAsset portrait;

  /// Bölümlerin konumları (oran), oynanış sırasıyla.
  final List<Offset> episodes;

  /// Yazılmış bölümlerin adları (Türkçe, İngilizce).
  final List<(String, String)> titles;

  SideStoryDef get def => sideStoryDefs.firstWhere((d) => d.id == id);

  String hero(L l) => heroCatalog.firstWhere((h) => h.id == id).name(l);

  /// [episode]. bölümün (0'dan) adı; yazılmadıysa null.
  String? title(int episode) => episode < titles.length
      ? tx(titles[episode].$1, titles[episode].$2)
      : null;
}

/// Pin yerleri Murat'ın onayladığı tablodan (22 Ara).
const List<SideStory> sideStories = [
  SideStory(
    'bozkurt',
    UiAsset.portraitBozkurt,
    [Offset(0.60, 0.45), Offset(0.82, 0.10), Offset(0.27, 0.44)],
    titles: [
      ('Kaf Dağı', 'Mount Kaf'),
      ('Ad', 'The Name'),
      ('Göç yolu', 'The Migration Road'),
    ],
  ),
  SideStory(
    'itbarak',
    UiAsset.sideItbarak,
    [Offset(0.90, 0.28), Offset(0.22, 0.70), Offset(0.66, 0.60)],
    titles: [
      ('Aman', 'Mercy'),
      ('Zincir', 'The Chain'),
      ('Kurt ile it', 'Wolf and Hound'),
    ],
  ),
  SideStory(
    'dagHani',
    UiAsset.sideDagHani,
    [Offset(0.55, 0.72), Offset(0.76, 0.70), Offset(0.45, 0.76)],
    titles: [
      ('Sınır taşı', 'The Border Stone'),
      ('Adı anılmayan', 'The Unspoken Name'),
      ('Çatı', 'The Roof'),
    ],
  ),
  SideStory(
    'tulpar',
    UiAsset.sideTulpar,
    [Offset(0.72, 0.47), Offset(0.62, 0.02), Offset(0.66, 0.38)],
    titles: [
      ('Ardından gelenler', 'Those Who Follow'),
      ('Gece binen', 'The Night Rider'),
      ('Binici', 'The Rider'),
    ],
  ),
  SideStory(
    'arcura',
    UiAsset.sideArcura,
    [Offset(0.40, 0.20), Offset(0.82, 0.20), Offset(0.30, 0.18)],
    titles: [
      ('Yankı', 'The Echo'),
      ('Sıcak bir ev', 'A Warm House'),
      ('Kök', 'The Root'),
    ],
  ),
  SideStory(
    'abra',
    UiAsset.sideAbra,
    [Offset(0.78, 0.80), Offset(0.05, 0.66), Offset(0.52, 0.62)],
    titles: [
      ('Kuyunun soluğu', 'The Breath of the Well'),
      ('Boş gömlek', 'The Empty Skin'),
      ('Külahın sahibi', 'The Cap\'s Owner'),
    ],
  ),
  SideStory(
    'kambar',
    UiAsset.sideKambar,
    [Offset(0.15, 0.78), Offset(0.47, 0.03), Offset(0.50, 0.86)],
    titles: [
      ('Sudan çıkan at', 'The Horse from the Water'),
      ('İki ucu olan', 'Two Ends'),
      ('Yılkı', 'The Herd'),
    ],
  ),
  SideStory(
    'huma',
    UiAsset.sideHuma,
    [Offset(0.06, 0.30), Offset(0.85, 0.30), Offset(0.70, 0.30)],
    titles: [
      ('Kimin başına', 'On Whose Head'),
      ('Kırk gün', 'Forty Days'),
      ('Kurultay', 'The Gathering'),
    ],
  ),
  SideStory(
    'semruk',
    UiAsset.sideSemruk,
    [Offset(0.06, 0.22), Offset(0.08, 0.05), Offset(0.18, 0.43)],
    titles: [
      ('Külünden', 'From the Ashes'),
      ('Dört lokma', 'Four Mouthfuls'),
      ('Kırk lokma', 'Forty Mouthfuls'),
    ],
  ),
  SideStory(
    'tepegoz',
    UiAsset.sideTepegoz,
    [Offset(0.20, 0.26), Offset(0.90, 0.05), Offset(0.36, 0.08)],
    titles: [
      ('İlk ok', 'The First Arrow'),
      ('Haraç', 'Tribute'),
      ('Mağaranın ağzı', 'The Mouth of the Cave'),
    ],
  ),
  SideStory(
    'sahmeran',
    UiAsset.sideSahmeran,
    [Offset(0.86, 0.58), Offset(0.15, 0.88), Offset(0.06, 0.96)],
    titles: [
      ('En ağır olan', 'The Heaviest First'),
      ('İlk su', 'The First Water'),
      ('İkinci su', 'The Second Water'),
    ],
  ),
  SideStory(
    'bayanay',
    UiAsset.sideBayanay,
    [Offset(0.50, 0.24), Offset(0.60, 0.05), Offset(0.33, 0.28)],
    titles: [
      ('Avın payı', "The Hunt's Share"),
      ('Yarım av', 'The Unfinished Hunt'),
      ('Son ok', 'The Last Arrow'),
    ],
  ),
  SideStory(
    'merkut',
    UiAsset.sideMerkut,
    [Offset(0.15, 0.03), Offset(0.90, 0.50), Offset(0.15, 0.35)],
    titles: [
      ('Sekizinci vuruş', 'The Eighth Beat'),
      ('Konacak yer', 'A Place to Land'),
      ('Düşen', 'The One Who Fell'),
    ],
  ),
  SideStory(
    'talayHan',
    UiAsset.sideTalayHan,
    [Offset(0.85, 0.97), Offset(0.78, 0.86), Offset(0.95, 0.90)],
    titles: [
      ('İnen dalga', 'The Falling Wave'),
      ('Med', 'High Tide'),
      ('Kırbaç', 'The Whip'),
    ],
  ),
  SideStory(
    'alKarisi',
    UiAsset.sideAlKarisi,
    [Offset(0.57, 0.97), Offset(0.74, 0.12), Offset(0.62, 0.88)],
    titles: [
      ('İğne', 'The Needle'),
      ('Suya varmadan', 'Before the Water'),
      ('Binebilir miyim', 'May I Ride'),
    ],
  ),
  SideStory(
    'yalcuk',
    UiAsset.sideYalcuk,
    [Offset(0.93, 0.62), Offset(0.08, 0.60), Offset(0.65, 0.70)],
    titles: [
      ('Dolunay', 'Full Moon'),
      ('Hilal', 'The Crescent'),
      ('Bir soluk', 'One Breath'),
    ],
  ),
  SideStory(
    'yutpa',
    UiAsset.sideYutpa,
    [Offset(0.88, 0.72), Offset(0.25, 0.15), Offset(0.86, 0.78)],
    titles: [
      ('Boğazda kalan', 'Stuck in the Throat'),
      ('Muska', 'The Charm'),
      ('Ağızda tutmak', 'Holding It'),
    ],
  ),
  SideStory(
    'yelbegen',
    UiAsset.sideYelbegen,
    [Offset(0.38, 0.72), Offset(0.95, 0.48), Offset(0.50, 0.04)],
    titles: [
      ('Uyanık baş', 'The Wakeful Head'),
      ('Nöbet', 'The Watch'),
      ('Başlık', 'The Bride Price'),
    ],
  ),
];

/// Haritadaki önemli yer (Murat 21 Ara): zeminde yalnız arazi var; yer
/// simgesi ayrı görsel, oyuncu [from] bölümüne varınca (sıradaki ya da
/// geçilmiş) belirir, [until] verilirse o bölüm geçilince kaybolur.
class MapLandmark {
  const MapLandmark(
    this.asset,
    this.from,
    this.x,
    this.bottom,
    this.width, {
    this.until,
  });

  final UiAsset asset;
  final String from;
  final String? until;

  /// Görselin alt ortası (oran) ve genişliği (harita genişliğine oran).
  final double x;
  final double bottom;
  final double width;

  static int _index(String id) => storyChapters.indexWhere((c) => c.id == id);

  /// [done]: geçilen bölüm sayısı.
  bool visible(int done) =>
      _index(from) <= done && (until == null || _index(until!) >= done);
}

const List<MapLandmark> mapLandmarks = [
  MapLandmark(UiAsset.mapOba, 'p1', 0.70, 0.081, 0.110),
  MapLandmark(UiAsset.mapTepegoz, 'b1_4', 0.32, 0.121, 0.098),
  MapLandmark(UiAsset.mapSemruk, 'b1_6', 0.11, 0.111, 0.116),
  MapLandmark(UiAsset.mapTamagKapi, 'b1_6', 0.21, 0.411, 0.098),
  MapLandmark(UiAsset.mapHuma, 'b2_5', 0.78, 0.351, 0.104),
  MapLandmark(UiAsset.mapSahmeran, 'b2_7', 0.82, 0.571, 0.116),
  // Kaya 2.8'de ateş ve sirkeyle kırılır.
  MapLandmark(UiAsset.mapKutluTas, 'b2_8', 0.58, 0.861, 0.116, until: 'b2_8'),
  MapLandmark(UiAsset.mapKutluTasKirik, 'b2_9', 0.58, 0.861, 0.116),
  MapLandmark(UiAsset.mapUlgenBahce, 'b2_10', 0.45, 0.911, 0.127),
  MapLandmark(UiAsset.mapErgenekon, 'b3_9', 0.49, 0.456, 0.110),
  MapLandmark(UiAsset.mapHayatAgaci, 'b3_10', 0.61, 0.411, 0.145),
];

/// Hayat ağacının dokunma noktası (hikaye bitince araştırma ekranı).
const Offset lifeTreePos = Offset(0.61, 0.36);
