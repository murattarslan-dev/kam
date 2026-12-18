import 'dart:ui' show Offset;

import 'package:kam_engine/kam_engine.dart';

import '../../sandbox/battle_screen.dart';

/// Hikaye savaşları: bölüm dosyasındaki `battle:` satırı buradan kurulur.
///
/// Kadroyu sahne belirler (oyuncunun sahip olduğu kahramanlar değil);
/// savaş gelişime (XP, uyum, can) dokunmaz.
class StoryBattle {
  const StoryBattle({
    required this.setup,
    required this.botName,
    this.difficulty = BotDifficulty.acemi,
    this.coach,
  });

  final BattleSetup Function() setup;
  final String botName;
  final BotDifficulty difficulty;
  final BattleCoach? coach;
}

/// Babanın öğretici sözleri (Murat onayı, 18 Ara). Önsöz savaşlarında
/// ilgili işaret ilk kez çıkınca genel "Yeni etki" balonu yerine gelir.
/// Zehir sözü, düşman ilk kez zehirlendiği Önsöz savaşında çıkar.
const _babaCoach = BattleCoach(
  name: 'Baba',
  portrait: 'assets/story/portrait_baba_2.png',
  faceCenter: Offset(0.555, 0.145),
  faceSize: 0.38,
  opening: [
    'Her canlının bir özü var: od, sub, ağaç, temür, toprak, yel. Su ateşi '
        'söndürür, ateş demiri eritir. Kimi kime sürdüğüne bak.',
  ],
  round2:
      'Kurt dişler, dağ iyesi göğsünü siper eder. Herkes kendi işini '
      'yaparsa kimse yorulmaz.',
  statusLines: {
    StatusKind.attackBuff:
        'Kurdun uluması dostunun kanını kızdırır. Başının üstündeki işareti '
        'gördün mü? Sönene dek dişi daha derin girer.',
    StatusKind.poison:
        'Düşmanın başına da bak. Yeşil olan zehirdir, her soluğunda biraz '
        'daha eritir. Sabret, zehir senin yerine vurur.',
  },
);

final Map<String, StoryBattle> storyBattles = {
  // Ö1 tanıtım savaşı: yılkıya dadanan itbarak sürüsü. Babanın bozkurdu
  // (Od, Önder) ve dağ iyesi (Toprak, Kalkan), ilk kademeleriyle. Itbarak
  // Temür: ateş demiri eritir, kurt üstün gelir.
  'p1_yilki': StoryBattle(
    botName: 'Itbarak sürüsü',
    coach: _babaCoach,
    setup: () => BattleSetup(
      mode: BattleMode.practice,
      seed: 1801,
      firstSide: Side.a,
      a: const SideSetup(
        field: [
          // Yaşlı kurt: Bozkurt kademesine evrimleşebilir (evrimi de
          // öğretir); Dağ İyesi ilk kademesinde.
          UnitSetup(def: Roster.bozkurt, ownedTier: 2),
          UnitSetup(def: Roster.dagHani),
        ],
        bench: [],
        miracles: {},
      ),
      b: SideSetup(
        field: [
          UnitSetup(
            def: Roster.itbarak,
            baseStats: Roster.itbarak.baseStats.scaled(0.6),
          ),
          UnitSetup(
            def: Roster.itbarak,
            baseStats: Roster.itbarak.baseStats.scaled(0.6),
          ),
        ],
        bench: const [],
        miracles: const {},
      ),
    ),
  ),
};
