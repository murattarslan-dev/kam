/// Hikaye bölümlerinin ganimeti (Murat 22 Ara): her bölüm ilk bitişte akçe
/// ve bölüme göre kahraman parçası ve/veya cevher verir. İçerik sabittir
/// (rastgele değil), bu yüzden bölüm kartında önceden gösterilir.
///
/// - Ekibe katılan kahraman ([chapterJoins]): 10 parça, yani kahraman
///   açılabilir; oyuncu ekibini hikayeden kurar.
/// - Karşılaşılan ama o bölümde katılmayan her kahraman ([chapterMeets]),
///   rakip ya da misafir: 1 parça (Murat 25 Ara: her bölümde geçerli).
/// - Kimsenin katılmadığı bölümde ayrıca cevher: Önsöz 15, 1. sezon 20,
///   2. sezon 25, 3. sezon 30. Sezonun büyük savaşı her cevherden verir.
library;

import 'package:kam_engine/kam_engine.dart';

import 'economy_rules.dart';
import 'loot.dart';
import 'story.dart';

/// Bölüm → o bölümde ekibe katılan kahramanlar. Gökbörü (bozkurt) yok:
/// ekibe hiç katılmaz, yalnız misafirdir (Murat 22 Ara).
const Map<String, List<String>> chapterJoins = {
  'p4': ['dagHani', 'tulpar'],
  'b1_1': ['arcura'],
  'b1_4': ['kambar'],
  'b2_5': ['huma'],
  'b3_2': ['abra'],
};

/// Bu bölümde katılanlar kendiliğinden açılır (Murat 25 Ara): yeni oyuncu ilk
/// savaşına takımsız kalmasın.
const String autoJoinChapter = 'p4';

/// Kahramanın ana hikayede ekibe katıldığı bölüm; katılmıyorsa null.
String? joinChapterOf(String heroId) => chapterJoins.entries
    .where((e) => e.value.contains(heroId))
    .firstOrNull
    ?.key;

/// Bölüm → karşılaşılan ama o bölümde ekibe katılmayan kahramanlar: savaşın
/// rakipleri ve misafirleri ile sahnede görünenler (story_loot_test denetler).
const Map<String, List<String>> chapterMeets = {
  'p1': ['bozkurt', 'dagHani', 'itbarak'],
  'p2': ['bozkurt', 'dagHani', 'sahmeran'],
  'p3': ['bozkurt'],
  'p4': ['itbarak'],
  'b1_2': ['bayanay'],
  'b1_3': ['kambar'],
  'b1_4': ['tepegoz'],
  'b1_5': ['yutpa', 'semruk'],
  'b1_6': ['semruk'],
  'b1_7': ['itbarak'],
  'b1_8': ['alKarisi', 'semruk'],
  'b1_9': ['merkut'],
  'b1_10': ['semruk'],
  'b2_1': ['itbarak'],
  'b2_2': ['itbarak'],
  'b2_3': ['yelbegen', 'itbarak'],
  'b2_4': ['bayanay'],
  'b2_5': ['itbarak'],
  'b2_6': ['yelbegen', 'itbarak'],
  'b2_7': ['sahmeran'],
  'b2_8': ['yelbegen', 'itbarak'],
  'b2_9': ['alKarisi', 'sahmeran'],
  'b3_3': ['yalcuk', 'itbarak'],
  'b3_4': ['itbarak'],
  // Tulpar burada ve b3_10'da Tarkan'ın atıdır, ekipteki değil.
  'b3_6': ['bayanay', 'tulpar', 'itbarak', 'yelbegen', 'yalcuk'],
  'b3_8': ['bozkurt', 'yelbegen', 'itbarak'],
  'b3_9': ['bozkurt'],
  'b3_10': ['bozkurt', 'tulpar'],
};

/// Ganimet tablosunun sürümü. Tablo büyüyünce artar; eski sürümle ödül almış
/// oyuncu farkı bir kez alır ([PlayerData.normalize]).
const int storyLootVersion = 2;

/// 1. sürümde olmayan karşılaşma parçaları (Murat 25 Ara).
const Map<String, List<String>> chapterMeetsAdded2 = {
  'p1': ['dagHani'],
  'p2': ['dagHani'],
  'b1_3': ['kambar'],
  'b2_3': ['itbarak'],
  'b2_6': ['itbarak'],
  'b2_8': ['itbarak'],
  'b3_3': ['itbarak'],
  'b3_6': ['tulpar'],
  'b3_8': ['itbarak'],
  'b3_10': ['tulpar'],
};

/// 1. sürümde yan hikaye bölümü 2 parça veriyordu.
const int sideStoryShards1 = 2;

Map<HeroElement, int> _all(int each) => {
  for (final e in HeroElement.values) e: each,
};

/// Bölümün geçtiği yerin cevheri.
final Map<String, Map<HeroElement, int>> _chapterOre = {
  'p1': {HeroElement.toprak: 15},
  'p2': {HeroElement.sub: 15},
  'p3': {HeroElement.agac: 15},
  'b1_2': {HeroElement.agac: 20},
  'b1_3': {HeroElement.temur: 20},
  'b1_5': {HeroElement.od: 20},
  'b1_6': {HeroElement.yel: 20},
  'b1_7': {HeroElement.toprak: 20},
  'b1_8': {HeroElement.sub: 20},
  'b1_9': _all(4),
  'b1_10': {HeroElement.yel: 20},
  'b2_1': {HeroElement.temur: 25},
  'b2_2': {HeroElement.od: 25},
  'b2_3': {HeroElement.yel: 25},
  'b2_4': {HeroElement.agac: 25},
  'b2_6': {HeroElement.od: 25},
  'b2_7': {HeroElement.sub: 25},
  'b2_8': {HeroElement.toprak: 25},
  'b2_9': _all(5),
  'b2_10': {HeroElement.agac: 25},
  'b3_1': {HeroElement.toprak: 30},
  'b3_3': {HeroElement.sub: 30},
  'b3_4': {HeroElement.temur: 30},
  'b3_5': {HeroElement.od: 30},
  'b3_6': {HeroElement.yel: 30},
  'b3_7': {HeroElement.agac: 30},
  'b3_8': {HeroElement.temur: 30},
  'b3_9': _all(6),
  'b3_10': {HeroElement.agac: 30},
};

/// Bölüm kimliği → ganimet.
final Map<String, Loot> chapterLoot = {
  for (final id in storyChapterIds)
    id: Loot(
      akce: EconomyRules.chapterAkce,
      shards: {
        for (final h in chapterJoins[id] ?? const <String>[])
          h: EconomyRules.unlockShards,
        for (final h in chapterMeets[id] ?? const <String>[]) h: 1,
      },
      ore: _chapterOre[id] ?? const {},
    ),
};

/// Yan hikayenin [episode]. bölümünün (0'dan) ganimeti: her bölüm kendi
/// kahramanından parça, son bölüm ayrıca akçe (Murat 24 Ara).
Loot sideLoot(SideStoryDef s, int episode) => Loot(
  akce: episode + 1 >= s.episodes ? EconomyRules.sideStoryAkce : 0,
  shards: {s.id: EconomyRules.sideStoryShards},
  ore: const {},
);

/// Bitirilen bölümün verdiği ganimet.
class ChapterReward {
  const ChapterReward({required this.loot, this.opened = const {}});

  final Loot loot;

  /// Bu ganimetle kendiliğinden açılan kahramanlar.
  final Set<String> opened;

  Map<String, Object?> toJson() => {
    'loot': loot.toJson(),
    'opened': opened.toList(),
  };

  /// `chapter_done` yanıtından; ilk bitiriş değilse null.
  static ChapterReward? fromJson(Map<String, Object?> j) {
    final l = j['loot'];
    if (l is! Map) return null;
    return ChapterReward(
      loot: Loot.fromJson(Map<String, Object?>.from(l)),
      opened: {for (final s in j['opened'] as List? ?? const []) '$s'},
    );
  }
}
