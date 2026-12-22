/// Hikaye bölümlerinin ganimeti (Murat 22 Ara): her bölüm ilk bitişte akçe
/// ve bölüme göre ya kahraman parçası ya da cevher verir. İçerik sabittir
/// (rastgele değil), bu yüzden bölüm kartında önceden gösterilir.
///
/// - Parça: bölümde karşılaşılan kahramanın 5 parçası (Önder 3). On sekiz
///   kahramanın her biri bir kez çıkar; tek başına kahramanı açmaz (10
///   parça), onu yan hikaye ve savaş ganimeti tamamlar.
/// - Cevher: bölümün geçtiği yerin elementinden; Önsöz 15, 1. sezon 20,
///   2. sezon 25, 3. sezon 30. Sezonun büyük savaşı her cevherden verir.
library;

import 'package:kam_engine/kam_engine.dart';

import 'economy_rules.dart';
import 'loot.dart';

Loot _shards(String hero, [int n = 5]) =>
    Loot(akce: EconomyRules.chapterAkce, shards: {hero: n});

Loot _ore(HeroElement e, int n) =>
    Loot(akce: EconomyRules.chapterAkce, ore: {e: n});

Loot _allOres(int each) => Loot(
  akce: EconomyRules.chapterAkce,
  ore: {for (final e in HeroElement.values) e: each},
);

/// Bölüm kimliği → ganimet ([storyChapterIds] ile aynı kimlikler).
final Map<String, Loot> chapterLoot = {
  'p1': _shards('dagHani'),
  'p2': _shards('sahmeran'),
  'p3': _ore(HeroElement.agac, 15),
  'p4': _shards('tulpar'),

  'b1_1': _shards('arcura'),
  'b1_2': _shards('bayanay'),
  'b1_3': _shards('kambar'),
  'b1_4': _shards('tepegoz'),
  'b1_5': _shards('yutpa'),
  'b1_6': _shards('semruk'),
  'b1_7': _ore(HeroElement.toprak, 20),
  'b1_8': _shards('alKarisi'),
  'b1_9': _allOres(4),
  'b1_10': _ore(HeroElement.yel, 20),

  'b2_1': _ore(HeroElement.temur, 25),
  'b2_2': _shards('itbarak'),
  'b2_3': _shards('yelbegen', 3),
  'b2_4': _ore(HeroElement.agac, 25),
  'b2_5': _shards('huma'),
  'b2_6': _ore(HeroElement.od, 25),
  'b2_7': _ore(HeroElement.sub, 25),
  'b2_8': _ore(HeroElement.toprak, 25),
  'b2_9': _allOres(5),
  'b2_10': _shards('merkut', 3),

  'b3_1': _ore(HeroElement.toprak, 30),
  'b3_2': _shards('abra'),
  'b3_3': _shards('yalcuk'),
  'b3_4': _ore(HeroElement.temur, 30),
  'b3_5': _ore(HeroElement.od, 30),
  'b3_6': _ore(HeroElement.yel, 30),
  'b3_7': _ore(HeroElement.agac, 30),
  'b3_8': _shards('bozkurt', 3),
  'b3_9': _allOres(6),
  'b3_10': _shards('talayHan'),
};

/// Bitirilen bölümün verdiği ganimet.
class ChapterReward {
  const ChapterReward({required this.loot, this.opened = const {}});

  final Loot loot;

  /// Bu ganimetle 10 parçaya ulaşıp açılan kahramanlar.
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
