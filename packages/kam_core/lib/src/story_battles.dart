/// Hikaye savaşlarının kadroları (sunucu ve istemci aynı kurulumu kurar).
///
/// Kadroyu sahne belirler (oyuncunun sahip olduğu kahramanlar değil);
/// savaş gelişime (XP, uyum, can) dokunmaz. Öğretici ve koç sözleri
/// istemcide (lib/app/story/story_battles.dart).
library;

import 'package:kam_engine/kam_engine.dart';

class StoryBattleDef {
  const StoryBattleDef({
    required this.setup,
    required this.botName,
    this.difficulty = BotDifficulty.acemi,
    this.scriptedLoss = false,
  });

  final BattleSetup Function() setup;
  final String botName;
  final BotDifficulty difficulty;

  /// Senaryo gereği yenilgi: sonuç ne olursa olsun hikaye devam eder.
  final bool scriptedLoss;
}

final Map<String, StoryBattleDef> storyBattleDefs = {
  // Ö1 tanıtım savaşı: yılkıya dadanan itbarak sürüsü. Babanın bozkurdu
  // (Od, Önder) ve dağ iyesi (Toprak, Kalkan), ilk kademeleriyle. Itbarak
  // Temür: ateş demiri eritir, kurt üstün gelir.
  'p1_yilki': StoryBattleDef(
    botName: 'Itbarak sürüsü',
    setup: () => BattleSetup(
      mode: BattleMode.practice,
      seed: 1801,
      firstSide: Side.a,
      a: const SideSetup(
        field: [
          // Yaşlı kurt: üç kademesi de babanın (Töz 2 açık), savaşa Börü
          // olarak girer ve evrimleşir; Dağ İyesi ilk kademesinde.
          UnitSetup(def: Roster.bozkurt, ownedTier: 3),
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
  // Ö2: Şahmeran. Babanın kurdu ve dağ iyesi, yaşlı ve güçlü bir yılan
  // kadına karşı. Şahmeran Sub: su ateşi söndürür, kurt zorlanır; dağ
  // iyesi göğsünü siper eder. Murat 20 Ara: Şahmeran doğrudan 3.
  // kademeyle girer (bütün Töz'leri açık) ve savaşı ŞAHMERAN kazanır:
  // 10. turdan sonra senaryo onu kazanmış sayar, ondan önce de çoğunlukla
  // kendisi bitirir. Hikaye yenilgiyle devam eder (baba araya girer).
  'p2_sahmeran': StoryBattleDef(
    botName: 'Şahmeran',
    scriptedLoss: true,
    setup: () => BattleSetup(
      mode: BattleMode.practice,
      seed: 1902,
      firstSide: Side.a,
      a: const SideSetup(
        field: [
          UnitSetup(def: Roster.bozkurt, ownedTier: 3),
          UnitSetup(def: Roster.dagHani, ownedTier: 2),
        ],
        bench: [],
        miracles: {},
      ),
      b: SideSetup(
        field: [
          UnitSetup(
            def: Roster.sahmeran,
            ownedTier: 3,
            startTier: 3,
            baseStats: Roster.sahmeran.baseStats.scaled(_sahmeranScale),
          ),
        ],
        bench: const [],
        miracles: const {},
      ),
      scenario: const [
        ScenarioEvent(
          id: 'sahmeranCekilir',
          when: RoundReached(11),
          then: [
            ShowDialogue(
              'Şahmeran kuyruğunu savurdu; kimse onun karşısında ayakta '
              'duramadı',
            ),
            EndBattle(winner: Side.b),
          ],
        ),
      ],
    ),
  ),
  // Ö4: çocuğun ilk tek başına savaşı, Ö1'in aynası (aynı ağıl, baba yok).
  // Kendi bağladığı üç yaratık, ilk kademeleriyle.
  'p4_agil': StoryBattleDef(
    botName: 'Itbarak sürüsü',
    setup: () => BattleSetup(
      mode: BattleMode.practice,
      seed: 1904,
      firstSide: Side.a,
      a: const SideSetup(
        field: [
          UnitSetup(def: Roster.dagHani),
          UnitSetup(def: Roster.tulpar),
          UnitSetup(def: Roster.abra),
        ],
        bench: [],
        miracles: {},
      ),
      b: SideSetup(
        field: [
          for (var i = 0; i < 3; i++)
            UnitSetup(
              def: Roster.itbarak,
              baseStats: Roster.itbarak.baseStats.scaled(_p4ItbarakScale),
            ),
        ],
        bench: const [],
        miracles: const {},
      ),
    ),
  ),
};

/// Denge (bot-bot benzetimiyle ayarlandı, test/app/story_battles_test.dart).
const double _sahmeranScale = 2.9;
const double _p4ItbarakScale = 0.9;
