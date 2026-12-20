import 'dart:ui' show Offset;

import 'package:kam_engine/kam_engine.dart';

import '../../sandbox/battle_screen.dart';
import '../../sandbox/battle_tutorial.dart';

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
const _ulumaLine =
    'Kurdun uluması dostunun kanını kızdırır. Başının üstündeki işareti '
    'gördün mü? Sönene dek dişi daha derin girer.';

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
const _p1Tutorial = <TutStep>[
  TutStep(
    'Bağı tutmayı savaşta öğreneceksin. Her şeyi sırayla göstereceğim; '
    'sözüm bitince DEVAM\'a dokun.',
  ),
  TutStep(
    'En üstte düşman: adı, sahadaki toplam canı ve sağda Kut\'u. Bu can '
    'bitince savaşı kazanırsın.',
    anchor: TutAnchor.opponentBar,
  ),
  TutStep(
    'Burası savaş alanı. Sol altta bizimkiler, sağ üstte itbaraklar. Her birinin '
    'başında can çubuğu var; canı biten düşer.',
    anchor: TutAnchor.arena,
  ),
  TutStep(
    'Her canlının bir özü var: od, sub, ağaç, temür, toprak, yel. Su ateşi '
    'söndürür, ateş demiri eritir. Kimi kime sürdüğüne bak.',
  ),
  TutStep(
    'Kurt dişler, dağ iyesi göğsünü siper eder. Herkes kendi işini yaparsa '
    'kimse yorulmaz.',
  ),
  TutStep('Önce kurdu seç: üstüne dokun.', unitId: 'a0', wait: TutSelect('a0')),
  TutStep(
    'Seçtiğin kahraman burada görünür: adı, özü, canı ve gücü.',
    anchor: TutAnchor.selectedCard,
  ),
  TutStep(
    'Bu yuvarlak senin Kut\'un. Her sıra bir Kut gelir, düşman düşürünce '
    'iki. Töz\'ler ve evrim Kut harcar.',
    anchor: TutAnchor.kut,
  ),
  TutStep(
    'Töz, kahramanın kendine has gücüdür ve saldırı hakkını yemez. Kurdun '
    'ilk Töz\'ü Uluma; üstünde Kut bedeli yazar. Dokun.',
    anchor: TutAnchor.toz1,
    wait: TutAction(_isUluma),
    skipIf: _wolfGone,
  ),
  TutStep(_ulumaLine, unitId: 'a0', skipIf: _wolfGone),
  TutStep(
    'Şimdi şu itbaraka dokun; hedefin o olur.',
    unitId: 'b0',
    wait: TutTarget(),
    skipIf: _wolfGone,
  ),
  TutStep(
    'Alttaki şerit kimi vuracağını, tahmini hasarı ve öz üstünlüğünü '
    'gösterir. Kurt od, itbarak temür: ateş demiri eritir. SALDIR\'a dokun.',
    anchor: TutAnchor.targetStrip,
    wait: TutAction(_wolfAttacks),
    skipIf: _wolfGone,
  ),
  TutStep(
    'Her kahraman sırasında bir kez saldırır. Şimdi dağ iyesini seç.',
    unitId: 'a1',
    wait: TutSelect('a1'),
    skipIf: _iyeGone,
  ),
  TutStep(
    'Öbür itbaraka dokun.',
    unitId: 'b1',
    wait: TutTarget(),
    skipIf: _iyeGone,
  ),
  TutStep(
    'Dağ iyesi toprak, itbarak temür: üstünlük yok ama ağır vurur. SALDIR.',
    anchor: TutAnchor.targetStrip,
    wait: TutAction(_iyeAttacks),
    skipIf: _iyeGone,
  ),
  TutStep(
    'Bu sıra yapacağın kalmadı. SIRAYI BİTİR\'e dokun; sıra itbaraklara '
    'geçer, onlar da vurur.',
    anchor: TutAnchor.endTurn,
    wait: TutAction(_isPass),
  ),
  TutStep(
    'Sıra yine bizde. Kurdu seç.',
    unitId: 'a0',
    wait: TutSelect('a0'),
    skipIf: _noRound2Wolf,
  ),
  TutStep(
    'Evrim: kahraman savaşta bir üst kademesine büyür, canı ve gücü artar. '
    'Üç Kut ister. Kurdu Bozkurt\'a büyüt.',
    anchor: TutAnchor.evolve,
    wait: TutAction(_isEvolve),
    skipIf: _noEvolve,
  ),
  TutStep(
    'Töz\'ler kahramanın sahip olduğun kademesiyle açılır, sahada kaçıncı '
    'kademede olduğuyla değil. Yaşlı kurdun üç kademesi de bizde, ikinci '
    'Töz\'ü Börü Yüreği açık. Dokun.',
    anchor: TutAnchor.toz2,
    wait: TutAction(_isBoruYuregi),
    skipIf: _noToz2,
  ),
  TutStep(
    'Takas: sahadaki kahramanı yedektekiyle değiştirir. Yedekler sahanın '
    'altında durur. Bu gece yedeğimiz yok.',
    anchor: TutAnchor.swap,
  ),
  TutStep(
    'Çek: yorgun kahramanı dinlenmeye yollar. Birkaç sıra sonra biraz '
    'iyileşip geri gelir; o arada yeri boş kalır.',
    anchor: TutAnchor.withdraw,
  ),
  TutStep(
    'Mucizeler tengrilerden gelir. Savaşın beşinci, onuncu ve on beşinci '
    'turlarından sonra sırayla açılır, Kut\'la buradan çağrılır; her biri '
    'savaşta bir kez. Bu gece mucize yok, iş bağda.',
    anchor: TutAnchor.miracle,
  ),
  TutStep(
    'Günlük: savaşta olan her şey burada yazar. İşaretlerin anlamı da '
    'orada.',
    anchor: TutAnchor.log,
  ),
  TutStep(
    'Bununla savaşı kartlar hâlinde görürsün; canlar ve işaretler daha açık '
    'okunur. Bir daha dokununca arenaya dönersin.',
    anchor: TutAnchor.viewToggle,
  ),
  TutStep(
    'Bayrak savaştan çekilmektir. Çekilen yenilmiş sayılır; bu gece '
    'çekilmek yok.',
    anchor: TutAnchor.retreat,
  ),
  TutStep(
    'Ne yapacağını unutursan en alttaki yazıya bak; sıradaki adımı söyler.',
    anchor: TutAnchor.hint,
  ),
  TutStep(
    'Bir kahramana uzun basarsan bütün bilgisini görürsün. Gerisi sende: '
    'sürüyü dağıt.',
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

const _babaCoach = BattleCoach(
  name: 'Baba',
  portrait: 'assets/story/portrait_baba_2.png',
  faceCenter: Offset(0.555, 0.145),
  faceSize: 0.38,
  tutorial: _p1Tutorial,
  statusLines: {
    StatusKind.attackBuff: _ulumaLine,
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
    botName: 'Şahmeran',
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
  'p4_agil': StoryBattle(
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

/// Ö2'de baba: öğretici yok, yalnız savaşın başında konuşur (zehir sözü
/// sonraki bölümün habercisi).
const _babaP2Coach = BattleCoach(
  name: 'Baba',
  portrait: 'assets/story/portrait_baba_3.png',
  faceCenter: Offset(0.555, 0.145),
  faceSize: 0.38,
  opening: [
    'Arkamda dur, evlat! Bu yaşlı bir ruh; Gökbörü bile ona dişini zor '
        'geçirir.',
    'Onu yenemeyiz. Dağ iyesi göğsünü siper etsin, kurt fırsat kollasın; '
        'dayanabildiğin kadar dayan.',
    'Zehrine dikkat et. Değdiği yeri yavaş yavaş eritir; uzatmadan '
        'bitirelim.',
  ],
);
