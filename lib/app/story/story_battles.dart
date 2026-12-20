import 'dart:ui' show Offset;

import 'package:kam_engine/kam_engine.dart';

import '../../sandbox/battle_screen.dart';
import '../../sandbox/battle_tutorial.dart';
import '../l10n/tx.dart';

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
    this.scriptedLoss = false,
  });

  final BattleSetup Function() setup;
  final String botName;
  final BotDifficulty difficulty;
  final BattleCoach? coach;

  /// Senaryo gereği yenilgi: sonuç ne olursa olsun hikaye devam eder.
  final bool scriptedLoss;
}

/// Babanın öğretici sözleri (Murat onayı, 18 Ara): elementler, roller,
/// Uluma ve zehir. Zehir sözü, düşman ilk kez zehirlendiği Önsöz savaşında
/// çıkar.
String get _ulumaLine => tx(
  'Kurdun uluması dostunun kanını kızdırır. Başının üstündeki işareti '
      'gördün mü? Sönene dek dişi daha derin girer.',
  'The wolf\'s howl heats its friends\' blood. See the sign above its head? '
      'Until it fades, its fangs bite deeper.',
);

/// Kurt (a0) bu sıra evrimleşemiyorsa evrim adımları atlanır.
bool _noEvolve(BattleState s) {
  final u = s.unitById('a0');
  return u == null ||
      !u.onField ||
      u.tier >= u.ownedTier ||
      s.sideOf(Side.a).kut < Rules.evolveCostTier2;
}

bool _noRound2Wolf(BattleState s) => _noEvolve(s) && _noToz2(s);

bool _wolfGone(BattleState s) => !(s.unitById('a0')?.onField ?? false);

bool _iyeGone(BattleState s) => !(s.unitById('a1')?.onField ?? false);

/// Ö1 adım adım öğreticisi (Murat 18 Ara): telefonu ilk kez eline alan
/// birine bile savaşın her düğmesini sırayla gösterir. Metinler bizim
/// (Murat Ö1 metnini bize bıraktı).
List<TutStep> get _p1Tutorial => [
  TutStep(
    tx(
      'Bağı tutmayı savaşta öğreneceksin. Her şeyi sırayla göstereceğim; '
          'sözüm bitince DEVAM\'a dokun.',
      'You will learn to hold the bond in battle. I will show you everything in turn; '
          'when I finish speaking, tap NEXT.',
    ),
  ),
  TutStep(
    tx(
      'En üstte düşman: adı, sahadaki toplam canı ve sağda Kut\'u. Bu can '
          'bitince savaşı kazanırsın.',
      'At the top is the enemy: its name, its total health on the field, and its Kut on the right. '
          'When that health runs out, you win.',
    ),
    anchor: TutAnchor.opponentBar,
  ),
  TutStep(
    tx(
      'Burası savaş alanı. Sol altta bizimkiler, sağ üstte itbaraklar. Her birinin '
          'başında can çubuğu var; canı biten düşer.',
      'This is the battlefield. Ours are at the bottom left, the itbaraks at the top right. Each has '
          'a health bar over its head; whoever runs out of health falls.',
    ),
    anchor: TutAnchor.arena,
  ),
  TutStep(
    tx(
      'Her canlının bir özü var: od, sub, ağaç, temür, toprak, yel. Su ateşi '
          'söndürür, ateş demiri eritir. Kimi kime sürdüğüne bak.',
      'Every living thing has an essence: fire, water, wood, iron, soil, wind. Water quenches '
          'fire, fire melts iron. Watch whom you send against whom.',
    ),
  ),
  TutStep(
    tx(
      'Kurt dişler, dağ iyesi göğsünü siper eder. Herkes kendi işini yaparsa '
          'kimse yorulmaz.',
      'The wolf bites, the mountain spirit shields with its chest. If everyone does their own work, '
          'nobody tires.',
    ),
  ),
  TutStep(
    tx('Önce kurdu seç: üstüne dokun.', 'First pick the wolf: tap it.'),
    unitId: 'a0',
    wait: TutSelect('a0'),
  ),
  TutStep(
    tx(
      'Seçtiğin kahraman burada görünür: adı, özü, canı ve gücü.',
      'The hero you pick shows here: its name, essence, health and strength.',
    ),
    anchor: TutAnchor.selectedCard,
  ),
  TutStep(
    tx(
      'Bu yuvarlak senin Kut\'un. Her sıra bir Kut gelir, düşman düşürünce '
          'iki. Töz\'ler ve evrim Kut harcar.',
      'This circle is your Kut. You gain one Kut each turn, two when you fell '
          'an enemy. Töz and evolution spend Kut.',
    ),
    anchor: TutAnchor.kut,
  ),
  TutStep(
    tx(
      'Töz, kahramanın kendine has gücüdür ve saldırı hakkını yemez. Kurdun '
          'ilk Töz\'ü Uluma; üstünde Kut bedeli yazar. Dokun.',
      'Töz is a hero\'s own power and does not use up its attack. The wolf\'s '
          'first Töz is Howl; its Kut cost is written on it. Tap it.',
    ),
    anchor: TutAnchor.toz1,
    wait: TutAction(_isUluma),
    skipIf: _wolfGone,
  ),
  TutStep(_ulumaLine, unitId: 'a0', skipIf: _wolfGone),
  TutStep(
    tx(
      'Şimdi şu itbaraka dokun; hedefin o olur.',
      'Now tap that itbarak; it becomes your target.',
    ),
    unitId: 'b0',
    wait: TutTarget(),
    skipIf: _wolfGone,
  ),
  TutStep(
    tx(
      'Alttaki şerit kimi vuracağını, tahmini hasarı ve öz üstünlüğünü '
          'gösterir. Kurt od, itbarak temür: ateş demiri eritir. SALDIR\'a dokun.',
      'The strip below shows whom you will hit, the expected damage and essence advantage. '
          'The wolf is fire, the itbarak is iron: fire melts iron. Tap ATTACK.',
    ),
    anchor: TutAnchor.targetStrip,
    wait: TutAction(_wolfAttacks),
    skipIf: _wolfGone,
  ),
  TutStep(
    tx(
      'Her kahraman sırasında bir kez saldırır. Şimdi dağ iyesini seç.',
      'Each hero attacks once per turn. Now pick the mountain spirit.',
    ),
    unitId: 'a1',
    wait: TutSelect('a1'),
    skipIf: _iyeGone,
  ),
  TutStep(
    tx('Öbür itbaraka dokun.', 'Tap the other itbarak.'),
    unitId: 'b1',
    wait: TutTarget(),
    skipIf: _iyeGone,
  ),
  TutStep(
    tx(
      'Dağ iyesi toprak, itbarak temür: üstünlük yok ama ağır vurur. SALDIR.',
      'The mountain spirit is soil, the itbarak is iron: no advantage, but it hits hard. ATTACK.',
    ),
    anchor: TutAnchor.targetStrip,
    wait: TutAction(_iyeAttacks),
    skipIf: _iyeGone,
  ),
  TutStep(
    tx(
      'Bu sıra yapacağın kalmadı. SIRAYI BİTİR\'e dokun; sıra itbaraklara '
          'geçer, onlar da vurur.',
      'There is nothing left to do this turn. Tap END TURN; the turn passes to the itbaraks '
          'and they strike too.',
    ),
    anchor: TutAnchor.endTurn,
    wait: TutAction(_isPass),
  ),
  TutStep(
    tx('Sıra yine bizde. Kurdu seç.', 'Our turn again. Pick the wolf.'),
    unitId: 'a0',
    wait: TutSelect('a0'),
    skipIf: _noRound2Wolf,
  ),
  TutStep(
    tx(
      'Evrim: kahraman savaşta bir üst kademesine büyür, canı ve gücü artar. '
          'Üç Kut ister. Kurdu Bozkurt\'a büyüt.',
      'Evolution: in battle a hero grows into its next tier, and its health and strength rise. '
          'It costs three Kut. Grow the wolf into the Grey Wolf.',
    ),
    anchor: TutAnchor.evolve,
    wait: TutAction(_isEvolve),
    skipIf: _noEvolve,
  ),
  TutStep(
    tx(
      'Töz\'ler kahramanın sahip olduğun kademesiyle açılır, sahada kaçıncı '
          'kademede olduğuyla değil. Yaşlı kurdun üç kademesi de bizde, ikinci '
          'Töz\'ü Börü Yüreği açık. Dokun.',
      'Töz unlock with the tiers of the hero you own, not the tier it is at '
          'on the field. We own all three tiers of the old wolf, so its second '
          'Töz, Wolf Heart, is open. Tap it.',
    ),
    anchor: TutAnchor.toz2,
    wait: TutAction(_isBoruYuregi),
    skipIf: _noToz2,
  ),
  TutStep(
    tx(
      'Takas: sahadaki kahramanı yedektekiyle değiştirir. Yedekler sahanın '
          'altında durur. Bu gece yedeğimiz yok.',
      'Swap: trades a hero on the field for one on the bench. The bench waits below '
          'the field. Tonight we have no reserves.',
    ),
    anchor: TutAnchor.swap,
  ),
  TutStep(
    tx(
      'Çek: yorgun kahramanı dinlenmeye yollar. Birkaç sıra sonra biraz '
          'iyileşip geri gelir; o arada yeri boş kalır.',
      'Withdraw: sends a tired hero to rest. After a few turns it comes back a little '
          'healed; meanwhile its place stays empty.',
    ),
    anchor: TutAnchor.withdraw,
  ),
  TutStep(
    tx(
      'Günlük: savaşta olan her şey burada yazar. İşaretlerin anlamı da '
          'orada.',
      'Log: everything that happens in battle is written here. The meaning of the signs is '
          'there too.',
    ),
    anchor: TutAnchor.log,
  ),
  TutStep(
    tx(
      'Bununla savaşı kartlar hâlinde görürsün; canlar ve işaretler daha açık '
          'okunur. Bir daha dokununca arenaya dönersin.',
      'With this you see the battle as cards; health and signs are easier '
          'to read. Tap again to return to the arena.',
    ),
    anchor: TutAnchor.viewToggle,
  ),
  TutStep(
    tx(
      'Bayrak savaştan çekilmektir. Çekilen yenilmiş sayılır; bu gece '
          'çekilmek yok.',
      'The flag is retreat. Whoever retreats is counted as defeated; tonight '
          'there is no retreat.',
    ),
    anchor: TutAnchor.retreat,
  ),
  TutStep(
    tx(
      'Ne yapacağını unutursan en alttaki yazıya bak; sıradaki adımı söyler.',
      'If you forget what to do, look at the text at the very bottom; it tells you the next step.',
    ),
    anchor: TutAnchor.hint,
  ),
  TutStep(
    tx(
      'Bir kahramana uzun basarsan bütün bilgisini görürsün. Gerisi sende: '
          'sürüyü dağıt.',
      'Long-press a hero to see all its details. The rest is yours: '
          'scatter the pack.',
    ),
  ),
];

bool _isUluma(BattleAction a) =>
    a is UseToz && a.unitId == 'a0' && a.index == 1;

bool _wolfAttacks(BattleAction a) => a is Attack && a.attackerId == 'a0';

bool _iyeAttacks(BattleAction a) => a is Attack && a.attackerId == 'a1';

bool _isPass(BattleAction a) => a is Pass;

bool _isEvolve(BattleAction a) => a is Evolve && a.unitId == 'a0';

bool _isBoruYuregi(BattleAction a) =>
    a is UseToz && a.unitId == 'a0' && a.index == 2;

bool _noToz2(BattleState s) =>
    _wolfGone(s) || s.sideOf(Side.a).kut < Roster.bozkurt.toz2!.kutCost;

BattleCoach get _babaCoach => BattleCoach(
  name: tx('Baba', 'Father'),
  portrait: 'assets/story/portrait_baba_2.png',
  faceCenter: Offset(0.555, 0.145),
  faceSize: 0.38,
  tutorial: _p1Tutorial,
  statusLines: {
    StatusKind.attackBuff: _ulumaLine,
    StatusKind.poison: tx(
      'Düşmanın başına da bak. Yeşil olan zehirdir, her soluğunda biraz '
          'daha eritir. Sabret, zehir senin yerine vurur.',
      'Look above the enemy\'s head too. The green one is poison; with every breath it melts it a little '
          'more. Be patient, the poison strikes for you.',
    ),
  },
);

Map<String, StoryBattle> get storyBattles => {
  // Ö1 tanıtım savaşı: yılkıya dadanan itbarak sürüsü. Babanın bozkurdu
  // (Od, Önder) ve dağ iyesi (Toprak, Kalkan), ilk kademeleriyle. Itbarak
  // Temür: ateş demiri eritir, kurt üstün gelir.
  'p1_yilki': StoryBattle(
    botName: tx('Itbarak sürüsü', 'Itbarak pack'),
    coach: _babaCoach,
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
  'p2_sahmeran': StoryBattle(
    botName: tx('Şahmeran', 'Shahmaran'),
    scriptedLoss: true,
    coach: _babaP2Coach,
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
      scenario: [
        ScenarioEvent(
          id: 'sahmeranCekilir',
          when: RoundReached(11),
          then: [
            ShowDialogue(
              tx(
                'Şahmeran kuyruğunu savurdu; kimse onun karşısında ayakta '
                    'duramadı',
                'Shahmaran swung her tail; nobody could stay standing '
                    'before her',
              ),
            ),
            EndBattle(winner: Side.b),
          ],
        ),
      ],
    ),
  ),
  // Ö4: çocuğun ilk tek başına savaşı, Ö1'in aynası (aynı ağıl, baba yok).
  // Kendi bağladığı üç yaratık, ilk kademeleriyle.
  'p4_agil': StoryBattle(
    botName: tx('Itbarak sürüsü', 'Itbarak pack'),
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

/// Ö2'de baba: öğretici yok, yalnız savaşın başında konuşur (zehir sözü
/// sonraki bölümün habercisi).
BattleCoach get _babaP2Coach => BattleCoach(
  name: tx('Baba', 'Father'),
  portrait: 'assets/story/portrait_baba_3.png',
  faceCenter: Offset(0.555, 0.145),
  faceSize: 0.38,
  opening: [
    tx(
      'Arkamda dur, evlat! Bu yaşlı bir ruh; Gökbörü bile ona dişini zor '
          'geçirir.',
      'Stay behind me, my son! This is an old spirit; even Gökbörü could barely '
          'sink his teeth into her.',
    ),
    tx(
      'Onu yenemeyiz. Dağ iyesi göğsünü siper etsin, kurt fırsat kollasın; '
          'dayanabildiğin kadar dayan.',
      'We cannot beat her. Let the mountain spirit shield us with its chest and the wolf watch for an opening; '
          'hold on as long as you can.',
    ),
    tx(
      'Zehrine dikkat et. Değdiği yeri yavaş yavaş eritir; uzatmadan '
          'bitirelim.',
      'Beware her poison. It slowly melts whatever it touches; let us end this '
          'quickly.',
    ),
  ],
);
