import 'dart:ui' show Offset;

import '../l10n/gen/app_localizations.dart';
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

/// Ana hikaye, oynanış sırasıyla. Konumlar 1500×2000 ölçeğinde ölçülüp
/// orana çevrildi.
const List<StoryChapter> storyChapters = [
  // Önsöz (bölüm planı 19 Ara): bağ dersi, Şahmeran, zehir, yıllar
  // (güneybatı). Harita en sonda yeniden planlanacak.
  StoryChapter('p1', 0, 1, 200 / 1500, 1730 / 2000),
  StoryChapter('p2', 0, 2, 180 / 1500, 1100 / 2000),
  StoryChapter('p3', 0, 3, 115 / 1500, 1420 / 2000),
  StoryChapter('p4', 0, 4, 380 / 1500, 1390 / 2000),
  // 1. kitap: obalardan kuzeye, yarığa ve Tamag'a.
  StoryChapter('b1_1', 1, 1, 880 / 1500, 1590 / 2000),
  StoryChapter('b1_2', 1, 2, 960 / 1500, 1395 / 2000),
  StoryChapter('b1_3', 1, 3, 790 / 1500, 1300 / 2000),
  StoryChapter('b1_4', 1, 4, 720 / 1500, 1150 / 2000),
  StoryChapter('b1_5', 1, 5, 940 / 1500, 1170 / 2000),
  StoryChapter('b1_6', 1, 6, 920 / 1500, 905 / 2000),
  StoryChapter('b1_7', 1, 7, 700 / 1500, 800 / 2000),
  StoryChapter('b1_8', 1, 8, 765 / 1500, 505 / 2000),
  StoryChapter('b1_9', 1, 9, 800 / 1500, 395 / 2000),
  // Geçici konum (S1 10 bölüm, 20 Ara); harita en sonda yeniden planlanacak.
  StoryChapter('b1_10', 1, 10, 720 / 1500, 330 / 2000),
  // 2. kitap: yarıktan batıdaki ruh avına, kuzeyden doğuya, yarığa dönüş.
  StoryChapter('b2_1', 2, 1, 650 / 1500, 320 / 2000),
  StoryChapter('b2_2', 2, 2, 235 / 1500, 520 / 2000),
  StoryChapter('b2_3', 2, 3, 280 / 1500, 725 / 2000),
  StoryChapter('b2_4', 2, 4, 115 / 1500, 880 / 2000),
  StoryChapter(
    'b2_5',
    2,
    5,
    340 / 1500,
    300 / 2000,
    waypoints: [Offset(800 / 1500, 140 / 2000)],
  ),
  StoryChapter('b2_6', 2, 6, 1330 / 1500, 265 / 2000),
  StoryChapter('b2_7', 2, 7, 1270 / 1500, 545 / 2000),
  StoryChapter('b2_8', 2, 8, 945 / 1500, 300 / 2000),
  StoryChapter('b2_9', 2, 9, 835 / 1500, 600 / 2000),
  // Geçici konum (S2 10 bölüm, 21 Ara); harita en sonda yeniden planlanacak.
  StoryChapter('b2_10', 2, 10, 1000 / 1500, 720 / 2000),
  // 3. kitap: göç yolu doğudan güneye, Ergenekon güneydoğuda. 6-10 geçici
  // konum (S3 10 bölüm, 21 Ara); harita en sonda yeniden planlanacak.
  StoryChapter('b3_1', 3, 1, 1250 / 1500, 850 / 2000),
  StoryChapter('b3_2', 3, 2, 1110 / 1500, 975 / 2000),
  StoryChapter('b3_3', 3, 3, 1385 / 1500, 1110 / 2000),
  StoryChapter('b3_4', 3, 4, 1210 / 1500, 1290 / 2000),
  StoryChapter('b3_5', 3, 5, 1350 / 1500, 1420 / 2000),
  StoryChapter('b3_6', 3, 6, 1210 / 1500, 1470 / 2000),
  StoryChapter('b3_7', 3, 7, 1100 / 1500, 1560 / 2000),
  StoryChapter('b3_8', 3, 8, 1300 / 1500, 1600 / 2000),
  StoryChapter('b3_9', 3, 9, 1260 / 1500, 1730 / 2000),
  StoryChapter('b3_10', 3, 10, 1050 / 1500, 1760 / 2000),
];

/// Yan hikaye: çıpa bölümü geçilince açılır.
///
/// Murat (16 Ara): yan hikaye haritada tek pin; her bölümü haritanın başka
/// bir yerinde çıkar, aralarında yol çizilmez, geçilen bölümler de
/// gösterilmez. Haritada yalnız sıradaki bölümün pini durur.
class SideStory {
  const SideStory(this.id, this.anchor, this.portrait, this.episodes);

  final String id;

  /// Çıpa bölümünün kimliği.
  final String anchor;
  final UiAsset portrait;

  /// Bölümlerin konumları (oran), oynanış sırasıyla.
  final List<Offset> episodes;

  String hero(L l) => switch (id) {
    'bozkurt' => l.heroBozkurt,
    _ => id,
  };

  int get anchorIndex => storyChapters.indexWhere((c) => c.id == anchor);
}

/// Şimdilik çıpası belli olan tek yan hikaye Bozkurt (1.8 Ayna dünya;
/// S1 senaryosunda bozkurt dönmediği için çıpa geçici), üç anı: Itbarak sürüsü (boğaz yakını), Arçura'lar (orman),
/// göçebe ailenin hasta çocuğu (dere boyu).
const List<SideStory> sideStories = [
  SideStory('bozkurt', 'b1_8', UiAsset.portraitBozkurt, [
    Offset(585 / 1500, 840 / 2000),
    Offset(260 / 1500, 1000 / 2000),
    Offset(560 / 1500, 1250 / 2000),
  ]),
];
