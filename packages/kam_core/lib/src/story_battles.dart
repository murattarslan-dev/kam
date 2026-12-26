/// Hikaye savaşlarının kadroları (sunucu ve istemci aynı kurulumu kurar).
///
/// Senaryonun gerektirdiği kahramanlar kilitlidir ([StoryBattleDef.guests]
/// ve [StoryBattleDef.locked]), kalan yerlere oyuncu kendi kahramanlarını
/// seçer (Murat 26 Ara; bkz. [StoryTeam]). Oyuncunun kahramanları onun
/// geliştirdiği seviye, yıldız ve kademeyle girer (Murat 22 Ara); misafirler
/// ve sahip olunmayanlar buradaki kurulumla savaşır. Seçim bildirmeyen eski
/// uygulamalar sahnenin kendi kadrosuyla oynar. Rakipler
/// [StoryBattleDef.target] gelişimine göre güçlenir. Öğretici ve koç
/// sözleri istemcide (lib/app/story/story_battles.dart).
library;

import 'package:kam_engine/kam_engine.dart';

/// Hikaye savaşlarının kural sürümü. Uygulama savaşı kendi kurallarıyla
/// yeniden kurduğu için bildiği sürümü savaşı açarken söyler; söylemeyen
/// (Play'deki eski paketler) 1 sayılır ve eski savaşı oynar. Hikaye savaşının
/// kuralı ya da dengesi değişirse bu sayı artar, eskisi de çalışmaya devam
/// eder.
///
/// 1: 24 Ara 2026 öncesi. 2: kısa savaşlar, Kut hamleleri, ağır darbe.
const storyRules = 2;

class StoryBattleDef {
  const StoryBattleDef({
    required this.scene,
    required this.botName,
    this.difficulty = BotDifficulty.acemi,
    this.scriptedLoss = false,
    this.bot = const BotPersonality(),
    this.guests = const {},
    this.locked = const {},
    this.absent = const {},
    this.openTeam = true,
    this.target = const StoryTarget(1, 0),
    this.tankFirst = true,
    this.tactics = true,
    this.heavy = true,
    this.pace = const StoryPace(),
    this.legacySeed,
  });

  /// Sahnenin savaşı: kim var, hangi olaylar olur. Ortak kurallar ve tempo
  /// [setup]'ta eklenir.
  final BattleSetup Function() scene;

  /// Güçlü vuruş ve Siper açık mı (Murat 24 Ara; ilk iki öğretici savaşta
  /// kapalı).
  final bool tactics;

  /// Rakip ağır darbe hazırlar mı.
  final bool heavy;

  /// Savaşın uzunluğu ve sertliği.
  final StoryPace pace;

  /// Eski kurallarda ([storyRules] 1) sahnenin başka bir zarı varsa.
  final int? legacySeed;

  /// Sahnenin kurduğu savaş (ekip gelişimsiz). [rules]: savaşı açan
  /// uygulamanın bildiği kurallar; 1 ise tempo, Kut hamleleri ve ağır darbe
  /// yoktur.
  BattleSetup setup({int rules = storyRules}) {
    final st = scene();
    if (rules < 2) {
      return BattleSetup(
        mode: st.mode,
        seed: legacySeed ?? st.seed,
        firstSide: st.firstSide,
        gentleman: st.gentleman,
        a: st.a,
        b: st.b,
        scenario: st.scenario,
      );
    }
    UnitSetup foe(UnitSetup u) {
      final b = u.baseStats ?? u.def.baseStats;
      return UnitSetup(
        def: u.def,
        id: u.id,
        hpRatio: u.hpRatio,
        ownedTier: u.ownedTier,
        startTier: u.startTier,
        bonusStars: u.bonusStars,
        baseStats: Stats(
          hp: (b.hp * pace.hp).round(),
          attack: (b.attack * pace.attack).round(),
          defense: b.defense,
        ),
        disobeyChance: u.disobeyChance,
        gear: u.gear,
      );
    }

    return BattleSetup(
      mode: st.mode,
      seed: st.seed,
      firstSide: st.firstSide,
      gentleman: st.gentleman,
      a: st.a,
      b: SideSetup(
        field: [for (final u in st.b.field) foe(u)],
        bench: [for (final u in st.b.bench) foe(u)],
        miracles: st.b.miracles,
      ),
      scenario: st.scenario,
      tactics: tactics,
      heavySide: heavy ? Side.b : null,
    );
  }

  /// Ekipte misafir olan kahramanlar: oyuncu onlara sahip olsa bile
  /// buradaki kurulumla savaşırlar.
  final Set<String> guests;

  /// Metinde savaş anında adı geçen, bu yüzden takımdan çıkarılamayan
  /// kahramanlar; oyuncunun kendi gelişimiyle savaşırlar (Murat 26 Ara).
  final Set<String> locked;

  /// Bu savaşta seçilemeyenler: karşıdaki kahramanın kendisi ya da metnin
  /// o anda başka yerde gösterdiği kahraman.
  final Set<String> absent;

  /// Oyuncu takım kurabilir mi (babanın iki öğretici savaşında ve
  /// delikanlının orada olmadığı y_iz'de hayır).
  final bool openTeam;

  /// Rakibin ayarlandığı ekip gelişimi (yenilince oyuncuya önerilir).
  final StoryTarget target;

  /// Rakip hep önce Kalkana vurur (Murat 20 Ara). Yalnız pasifi ötekileri
  /// koruyan kahramanın yan hikayesinde kapalı: koruma görünsün.
  final bool tankFirst;

  /// Ekipteki kahramanlar (misafirler hariç, sonradan inenler dahil).
  Set<String> get teamIds {
    final st = setup();
    return {
      for (final u in [...st.a.field, ...st.a.bench, ..._spawns(st)])
        if (!guests.contains(u.def.id)) u.def.id,
    };
  }

  /// Savaş içinde oyuncunun yanına gelenler.
  Set<String> get spawnIds => {for (final u in _spawns(scene())) u.def.id};

  static Iterable<UnitSetup> _spawns(BattleSetup st) => [
    for (final e in st.scenario)
      for (final o in e.then)
        if (o is SpawnUnit && o.side == Side.a) o.unit,
  ];

  /// [own]: oyuncunun kahramanları (kimlik → gelişimiyle kurulumu).
  /// Listede olmayan kahraman sahnenin kurulumuyla girer. [lineup]:
  /// oyuncunun kurduğu diziliş; yoksa sahnenin kendi kadrosu.
  BattleSetup setupWith(
    Map<String, UnitSetup> own, {
    int rules = storyRules,
    StoryLineup? lineup,
  }) {
    final st = setup(rules: rules);
    if (own.isEmpty && lineup == null) return st;
    UnitSetup pick(UnitSetup u) {
      final o = guests.contains(u.def.id) ? null : own[u.def.id];
      if (o == null) return u;
      // Töz'ü anlatılan kahraman o Töz'ün kademesiyle girer ([_awake]).
      final lent = u.startTier > o.ownedTier;
      return UnitSetup(
        def: u.def,
        id: u.id,
        hpRatio: u.hpRatio,
        ownedTier: lent ? u.startTier : o.ownedTier,
        startTier: u.startTier,
        bonusStars: lent ? 0 : o.bonusStars,
        baseStats: o.baseStats,
        disobeyChance: o.disobeyChance,
        gear: o.gear,
      );
    }

    final cast = {
      for (final u in [...st.a.field, ...st.a.bench]) u.def.id: u,
    };
    List<UnitSetup> side(List<String>? ids, List<UnitSetup> scene) => [
      if (ids == null)
        for (final u in scene) pick(u)
      else
        for (final id in ids)
          if (cast[id] case final u?) pick(u) else own[id]!,
    ];

    return BattleSetup(
      mode: st.mode,
      seed: st.seed,
      firstSide: st.firstSide,
      gentleman: st.gentleman,
      a: SideSetup(
        field: side(lineup?.field, st.a.field),
        bench: side(lineup?.bench, st.a.bench),
        miracles: st.a.miracles,
      ),
      b: st.b,
      tactics: st.tactics,
      heavySide: st.heavySide,
      scenario: [
        for (final e in st.scenario)
          ScenarioEvent(
            id: e.id,
            when: e.when,
            then: [
              for (final o in e.then)
                if (o is SpawnUnit && o.side == Side.a)
                  SpawnUnit(o.side, pick(o.unit), slot: o.slot, force: o.force)
                else
                  o,
            ],
          ),
      ],
    );
  }

  final String botName;
  final BotDifficulty difficulty;

  /// Senaryo gereği yenilgi: sonuç ne olursa olsun hikaye devam eder.
  final bool scriptedLoss;

  /// Rakip botun kişiliği.
  final BotPersonality bot;
}

/// Oyuncunun kurduğu takımın dizilişi (kahraman kimlikleri).
class StoryLineup {
  const StoryLineup(this.field, this.bench);

  final List<String> field;
  final List<String> bench;

  Map<String, Object?> toJson() => {'field': field, 'bench': bench};

  static StoryLineup? fromJson(Object? j) => j is! Map
      ? null
      : StoryLineup(
          [for (final id in j['field'] as List? ?? const []) '$id'],
          [for (final id in j['bench'] as List? ?? const []) '$id'],
        );
}

/// Bir hikaye savaşında kimin kilitli, kimin seçilebilir olduğu (Murat
/// 26 Ara: senaryonun gerektirdiği kahraman kilitli, gerisini oyuncu seçer).
///
/// Oyuncunun seçebileceği kahramanlar sahnenin kadrosunu dolduramıyorsa eksik
/// yerlere sahnenin sahip olunmayan kahramanları kendiliğinden girer; ekibe
/// yeni katılan ama henüz açılmamış kahraman yüzünden savaş zorlaşmasın.
class StoryTeam {
  factory StoryTeam(
    StoryBattleDef def, {
    required Iterable<String> heroes,
    required bool Function(String id) owns,
  }) {
    final st = def.scene();
    final field = [for (final u in st.a.field) u.def.id];
    final cast = [...field, for (final u in st.a.bench) u.def.id];
    final spawns = {for (final u in StoryBattleDef._spawns(st)) u.def.id};
    final fixed = {
      for (final id in cast)
        if (!def.openTeam || def.guests.contains(id) || def.locked.contains(id))
          id,
    };
    final choices = [
      if (def.openTeam)
        for (final id in heroes)
          if (owns(id) &&
              !fixed.contains(id) &&
              !def.guests.contains(id) &&
              !def.absent.contains(id) &&
              !spawns.contains(id))
            id,
    ];
    final missing = cast.length - fixed.length - choices.length;
    if (missing > 0) {
      fixed.addAll(
        cast
            .where((id) => !fixed.contains(id) && !owns(id))
            .take(missing)
            .toList(),
      );
    }
    return StoryTeam._(
      field,
      cast,
      fixed,
      choices,
      def.openTeam
          ? Rules.fieldSlots + Rules.benchSize - fixed.length - spawns.length
          : 0,
    );
  }

  const StoryTeam._(
    this._field,
    this._cast,
    this.fixed,
    this.choices,
    this.places,
  );

  final List<String> _field;
  final List<String> _cast;

  /// Takımdan çıkarılamayanlar.
  final Set<String> fixed;

  /// Oyuncunun seçebileceği kendi kahramanları.
  final List<String> choices;

  /// Oyuncunun doldurabileceği en çok yer (savaş içinde gelecek kahramana
  /// yer ayrılır).
  final int places;

  /// Seçecek bir şey var mı: seçilebilenlerin hepsi zaten sahnenin
  /// sahasındaysa takım ekranı açılmaz.
  bool get hasChoice => choices.any((id) => !_field.contains(id));

  /// Önerilen seçim: son hikaye takımı, sahnenin kadrosu, sonra ötekiler.
  List<String> suggest(Iterable<String> last) => {
    for (final id in [...last, ..._cast, ...choices])
      if (choices.contains(id)) id,
  }.take(places).toList();

  /// Savaş alanındaki beş yer (ilk üçü saha): kilitliler sahnedeki yerinde,
  /// [picks] sırayla boş kalan yerlerde.
  List<String?> slots(List<String> picks) {
    final out = List<String?>.filled(Rules.fieldSlots + Rules.benchSize, null);
    var bench = out.length;
    for (final id in _cast.where(fixed.contains)) {
      final i = _field.indexOf(id);
      out[i >= 0 ? i : --bench] = id;
    }
    final rest = picks.iterator;
    for (var i = 0; i < out.length; i++) {
      if (out[i] == null && rest.moveNext()) out[i] = rest.current;
    }
    return out;
  }

  /// Geçersiz seçimde null.
  StoryLineup? lineup(List<String> picks) {
    if (picks.length > places ||
        picks.toSet().length != picks.length ||
        !picks.every(choices.contains)) {
      return null;
    }
    final s = slots(picks);
    final field = s.take(Rules.fieldSlots).nonNulls.toList();
    if (field.isEmpty) return null;
    return StoryLineup(field, s.skip(Rules.fieldSlots).nonNulls.toList());
  }
}

/// Savaşın temposu (Murat 24 Ara: savaşlar kısa ve sert olsun): rakibin canı
/// ve saldırısı bu katlarla çarpılır. Can kısaldıkça verilen toplam hasar da
/// azalır; gelişim yavaşlamasın diye XP havuzu aynı oranda büyür ([xp]).
class StoryPace {
  const StoryPace([this.hp = 1, this.attack = 1]);

  final double hp;
  final double attack;

  double get xp => 1 / hp;
}

/// Rakibin ayarlandığı ekip gelişimi: seviye ve kahraman başına yıldız.
class StoryTarget {
  const StoryTarget(this.level, this.stars);

  final int level;
  final int stars;
}

/// Savaş → geçtiği bölüm. Gelişim (XP, uyum) bölüm geçilene dek
/// kazanılır; yenilen de alır, geçilmiş bölüm bir şey vermez.
const Map<String, String> storyBattleChapter = {
  'p1_yilki': 'p1',
  'p2_sahmeran': 'p2',
  'p4_agil': 'p4',
  'b1_arcura': 'b1_1',
  'b1_bayanay': 'b1_2',
  'b1_kambar': 'b1_3',
  'b1_tepegoz': 'b1_4',
  'b1_yutpa': 'b1_5',
  'b1_esik': 'b1_7',
  'b1_alkarisi': 'b1_8',
  'b1_erlik': 'b1_9',
  'b2_kapi': 'b2_1',
  'b2_oba': 'b2_2',
  'b2_yelbegen_kapi': 'b2_3',
  'b2_huma': 'b2_5',
  'b2_yelbegen_oba': 'b2_6',
  'b2_sahmeran': 'b2_7',
  'b2_yol': 'b2_8',
  'b2_albasti': 'b2_9',
  'b3_abra': 'b3_2',
  'b3_gecit': 'b3_3',
  'b3_yagmaci': 'b3_4',
  'b3_vadi': 'b3_6',
  'b3_demir': 'b3_8',
  'b3_erlik': 'b3_9',
  'y_bayanay': 'y_dagHani_1',
  'y_tulpar': 'y_tulpar_1',
  'y_yanki': 'y_arcura_1',
  'y_yutpa': 'y_abra_1',
  'y_kardes': 'y_itbarak_1',
  'y_talay': 'y_kambar_1',
  'y_bey': 'y_huma_1',
  'y_merkut': 'y_semruk_1',
  'y_oguz': 'y_tepegoz_1',
  'y_iz': 'y_sahmeran_1',
  'y_pay': 'y_bayanay_1',
  'y_cig': 'y_dagHani_2',
  'y_ev': 'y_arcura_2',
  'y_davul': 'y_merkut_1',
  'y_lokma': 'y_semruk_2',
  'y_orgu': 'y_tulpar_2',
  'y_kemend': 'y_kambar_2',
  'y_kisrak': 'y_talayHan_1',
  'y_igne': 'y_alKarisi_1',
  'y_kirk': 'y_huma_2',
  'y_dolunay': 'y_yalcuk_1',
  'y_bogaz': 'y_yutpa_1',
  'y_zincir': 'y_itbarak_2',
  'y_harac': 'y_tepegoz_2',
  'y_bas': 'y_yelbegen_1',
  'y_kaf': 'y_bozkurt_1',
  'y_isik': 'y_merkut_2',
  'y_ilksu': 'y_sahmeran_2',
  'y_yarim': 'y_bayanay_2',
  'y_hilal': 'y_yalcuk_2',
  'y_gomlek': 'y_abra_2',
  'y_med': 'y_talayHan_2',
  'y_muska': 'y_yutpa_2',
  'y_ciger': 'y_alKarisi_2',
  'y_nobet': 'y_yelbegen_2',
  'y_uluma': 'y_bozkurt_2',
  'y_cati': 'y_dagHani_3',
  'y_agiz': 'y_tepegoz_3',
  'y_kurultay': 'y_huma_3',
  'y_dalis': 'y_merkut_3',
  'y_ikincisu': 'y_sahmeran_3',
  'y_sonok': 'y_bayanay_3',
  'y_binici': 'y_tulpar_3',
  'y_dip': 'y_abra_3',
  'y_tasima': 'y_semruk_3',
  'y_kirbac': 'y_talayHan_3',
  'y_tutulma': 'y_yutpa_3',
  'y_ayisigi': 'y_yalcuk_3',
  'y_binis': 'y_alKarisi_3',
  'y_baslik': 'y_yelbegen_3',
  'y_yilki': 'y_kambar_3',
  'y_gidik': 'y_arcura_3',
  'y_suru': 'y_itbarak_3',
  'y_boru': 'y_bozkurt_3',
};

/// Ö1 itbarakları (üç tane; savaş biri ölüp biri ~%10'a inince biter).
const double _p1ItbarakScale = 0.6;

final Map<String, StoryBattleDef> storyBattleDefs = {
  // Ö1 tanıtım savaşı: ağıla dadanan üç itbarak. Babanın bozkurdu
  // (Od, Önder) ve dağ iyesi (Toprak, Kalkan), ilk kademeleriyle. Itbarak
  // Temür: ateş demiri eritir, kurt üstün gelir. Murat 21 Ara: biri ölüp
  // bir diğerinin canı ~%10'a inince sağlam olan korkup kaçar, yaralı pes
  // eder (Itbarak yan hikayesi o yaralı itbarakla açılır). İlk ölümden
  // sonra kalanlar ölümcül vuruşu 1 canla atlatır; böylece yaralı hep
  // sağ kalır.
  'p1_yilki': StoryBattleDef(
    openTeam: false,
    tactics: false,
    heavy: false,
    guests: const {'bozkurt', 'dagHani'},
    botName: 'Itbarak sürüsü',
    // Sürü yaralısını kenara çekmez; senaryo yaralıyı sahada ister.
    bot: BotPersonality(endureVsRest: -1),
    scene: () => BattleSetup(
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
          for (var i = 0; i < 3; i++)
            UnitSetup(
              def: Roster.itbarak,
              baseStats: Roster.itbarak.baseStats.scaled(_p1ItbarakScale),
            ),
        ],
        bench: const [],
        miracles: const {},
      ),
      scenario: const [
        ScenarioEvent(
          id: 'sonDirenis',
          when: SideDeaths(Side.b, 1),
          then: [
            AddStatus('b0', StatusKind.deathWard, 0, 99),
            AddStatus('b1', StatusKind.deathWard, 0, 99),
            AddStatus('b2', StatusKind.deathWard, 0, 99),
          ],
        ),
        ScenarioEvent(
          id: 'suruDagilir',
          when: AnyOf([
            AllOf([SideDeaths(Side.b, 1), SideUnitHpBelow(Side.b, 0.12)]),
            SideDeaths(Side.b, 2),
          ]),
          then: [
            ShowDialogue(
              'Sürüdeki itbarak kuyruğunu kıstırıp karanlığa kaçtı; yaralı '
              'olan yere yattı, boynunu uzattı',
            ),
            EndBattle(winner: Side.a),
          ],
        ),
      ],
    ),
  ),
  // Ö2: Şahmeran. Babanın kurdu ve dağ iyesi, yaşlı ve güçlü bir yılan
  // kadına karşı. Şahmeran Sub: su ateşi söndürür, kurt zorlanır; dağ
  // iyesi göğsünü siper eder. Murat 20 Ara: Şahmeran doğrudan 3.
  // kademeyle girer (bütün Töz'leri açık) ve savaşı ŞAHMERAN kazanır:
  // 5 tur dolunca senaryo onu kazanmış sayar (Murat 22 Ara: verilen hasarı
  // hep iyileştiriyor, savaş uzamasın). Hikaye yenilgiyle devam eder (baba
  // araya girer).
  'p2_sahmeran': StoryBattleDef(
    openTeam: false,
    tactics: false,
    heavy: false,
    guests: const {'bozkurt', 'dagHani'},
    botName: 'Şahmeran',
    scriptedLoss: true,
    scene: () => BattleSetup(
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
          when: RoundReached(6),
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
  // Kendi bağladığı iki yaratık (dağ iyesi, yel ruhu), ilk kademeleriyle.
  // Murat 20 Ara: kara su gölgesi (Abra) çıktı.
  'p4_agil': StoryBattleDef(
    locked: const {'dagHani', 'tulpar'},
    pace: const StoryPace(0.6, 2.2),
    botName: 'Itbarak sürüsü',
    scene: () => BattleSetup(
      mode: BattleMode.practice,
      seed: 1904,
      firstSide: Side.a,
      a: const SideSetup(
        field: [
          UnitSetup(def: Roster.dagHani),
          UnitSetup(def: Roster.tulpar),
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
  // --- Birinci Sezon (S1 senaryosu, Murat onayı 20 Ara) ---
  // B1: Şaşırtan ormanın iyesi Arçura; yenilince ekibe katılır,
  // o yüzden savaşta da ilk kademesindedir (Murat 22 Ara).
  'b1_arcura': _boss(
    'Arçura',
    pace: const StoryPace(0.7, 1.25),
    target: const StoryTarget(1, 0),
    seed: 2101,
    boss: UnitSetup(
      def: Roster.arcura,
      baseStats: Roster.arcura.baseStats.scaled(_b1ArcuraScale),
    ),
    field: const [
      UnitSetup(def: Roster.dagHani),
      UnitSetup(def: Roster.tulpar),
    ],
  ),
  // B2: göçebelerin avına el koyan Bayanay; payını alınca barışır.
  // Sahnede yayıyla göründüğü gibi ilk kademesinde (Murat 22 Ara).
  'b1_bayanay': _boss(
    'Bayanay',
    pace: const StoryPace(0.6, 1.8),
    target: const StoryTarget(1, 0),
    seed: 2102,
    boss: UnitSetup(
      def: Roster.bayanay,
      baseStats: Roster.bayanay.baseStats.scaled(_b1BayanayScale),
    ),
    field: const [
      UnitSetup(def: Roster.dagHani),
      UnitSetup(def: Roster.tulpar),
      UnitSetup(def: Roster.arcura),
    ],
  ),
  // B3: kara kamın zincirli Kambar'ı; savaştan sonra özgür kalır. Ekibe
  // katıldığı gibi ilk kademesindedir (Murat 22 Ara).
  'b1_kambar': _boss(
    'Kara kamın Kambar\'ı',
    locked: const {'dagHani', 'tulpar', 'arcura'},
    pace: const StoryPace(0.38, 1.8),
    target: const StoryTarget(2, 0),
    seed: 2103,
    boss: UnitSetup(
      def: Roster.kambar,
      baseStats: Roster.kambar.baseStats.scaled(_b1KambarScale),
    ),
    field: const [
      UnitSetup(def: Roster.dagHani),
      UnitSetup(def: Roster.tulpar),
      UnitSetup(def: Roster.arcura),
    ],
  ),
  // B4: Tepegöz. Yarı canına inince Kambar kendiliğinden döner, yedeğe
  // iner (yedekten sahaya çağırmak burada öğretilir). Tepegöz ölmez: canı
  // %30'un altına inince dev yaralı düşer, savaşı biz kazanırız.
  'b1_tepegoz': _boss(
    'Tepegöz',
    pace: const StoryPace(0.35, 2),
    target: const StoryTarget(2, 0),
    seed: 2104,
    boss: UnitSetup(
      def: Roster.tepegoz,
      ownedTier: 2,
      startTier: 2,
      baseStats: Roster.tepegoz.baseStats.scaled(_b1TepegozScale),
    ),
    field: const [
      UnitSetup(def: Roster.dagHani),
      UnitSetup(def: Roster.tulpar),
      UnitSetup(def: Roster.arcura),
    ],
    scenario: const [
      ScenarioEvent(
        id: 'kambarGelir',
        when: UnitHpBelow('b0', 0.5),
        then: [
          ShowDialogue('Bozkırdan dörtnala bir yılkı iyesi gelir'),
          SpawnUnit(Side.a, UnitSetup(def: Roster.kambar)),
        ],
      ),
      ScenarioEvent(
        id: 'tepegozDuser',
        when: UnitHpBelow('b0', 0.3),
        then: [
          ShowDialogue('Dev yaralı düşer, mağarasının ağzına yığılır'),
          EndBattle(winner: Side.a),
        ],
      ),
    ],
  ),
  // B5: Semruk'un yuvasını saran Yutpa.
  'b1_yutpa': _boss(
    'Yutpa',
    pace: const StoryPace(0.5, 1.8),
    target: const StoryTarget(3, 0),
    seed: 2105,
    boss: UnitSetup(
      def: Roster.yutpa,
      ownedTier: 2,
      startTier: 2,
      baseStats: Roster.yutpa.baseStats.scaled(_b1YutpaScale),
    ),
    field: const [
      UnitSetup(def: Roster.dagHani),
      UnitSetup(def: Roster.tulpar),
      UnitSetup(def: Roster.kambar),
    ],
    bench: const [UnitSetup(def: Roster.arcura)],
  ),
  // B7: Tamag eşiğinin köpek başlı bekçileri (Ö4'tekilerden güçlü).
  'b1_esik': StoryBattleDef(
    locked: const {'dagHani'},
    pace: const StoryPace(0.4, 2.6),
    target: const StoryTarget(3, 0),
    botName: 'Eşik bekçileri',
    scene: () => BattleSetup(
      mode: BattleMode.practice,
      seed: 2107,
      firstSide: Side.a,
      a: const SideSetup(
        field: [
          UnitSetup(def: Roster.kambar),
          UnitSetup(def: Roster.dagHani),
          UnitSetup(def: Roster.arcura),
        ],
        bench: [UnitSetup(def: Roster.tulpar)],
        miracles: {},
      ),
      b: SideSetup(
        field: [
          for (var i = 0; i < 3; i++)
            UnitSetup(
              def: Roster.itbarak,
              ownedTier: 2,
              startTier: i == 0 ? 2 : 1,
              baseStats: Roster.itbarak.baseStats.scaled(_b1EsikScale),
            ),
        ],
        bench: const [],
        miracles: const {},
      ),
    ),
  ),
  // B8: soluk ırmakta Al Karısı.
  'b1_alkarisi': _boss(
    'Al Karısı',
    pace: const StoryPace(0.35, 3.2),
    target: const StoryTarget(4, 1),
    seed: 2108,
    boss: UnitSetup(
      def: Roster.alKarisi,
      ownedTier: 2,
      startTier: 2,
      baseStats: Roster.alKarisi.baseStats.scaled(_b1AlKarisiScale),
    ),
    field: const [
      UnitSetup(def: Roster.dagHani),
      UnitSetup(def: Roster.kambar),
      UnitSetup(def: Roster.arcura),
    ],
    bench: const [UnitSetup(def: Roster.tulpar)],
  ),
  // B9: Erlik (S1 finali, Murat 20 Ara). Erlik tek başına boss: rakip
  // tarafını kaplar, sırada tek hedefe tek vuruş, Kut'suz ritimli
  // yetenekler. Bizden iki kahraman düşünce ya da 7. turda Mergen'in oku
  // iner: Erlik maks canının %30'unu kaybeder, sonraki sırası sersem geçer,
  // savunması savaş sonuna dek yarıya iner; Merküt sahaya iner, düşenler
  // yarı canla kalkar, dostlar 3 sıra +%50 saldırı. Erlik'in canı %35'e
  // inince geri çekilir (kazanırız). Mergen gelmeden kazanmak neredeyse
  // imkânsız olmalı.
  'b1_erlik': StoryBattleDef(
    pace: const StoryPace(0.7, 1.3),
    target: const StoryTarget(4, 1),
    guests: const {'merkut'},
    botName: 'Erlik',
    difficulty: BotDifficulty.usta,
    scene: () => BattleSetup(
      mode: BattleMode.practice,
      seed: 2109,
      firstSide: Side.a,
      a: const SideSetup(
        field: [
          UnitSetup(def: Roster.dagHani),
          UnitSetup(def: Roster.tulpar),
          UnitSetup(def: Roster.kambar),
        ],
        bench: [UnitSetup(def: Roster.arcura)],
        miracles: {},
      ),
      b: SideSetup(
        field: [
          UnitSetup(
            def: Roster.erlik,
            id: 'b0',
            baseStats: Roster.erlik.baseStats.scaled(_b1ErlikScale),
          ),
        ],
        bench: const [],
        miracles: const {},
      ),
      scenario: const [
        ScenarioEvent(
          id: 'mergenOku',
          when: AnyOf([SideDeaths(Side.a, 2), RoundReached(7)]),
          then: [
            ShowDialogue('Gökten bir ok indi'),
            StrikeUnit('b0', 0.30, cause: 'mergenOku'),
            AddStatus('b0', StatusKind.rooted, 0, 1, source: 'mergenOku'),
            AddStatus(
              'b0',
              StatusKind.defenseDown,
              0.5,
              99,
              source: 'okYarasi',
            ),
            SpawnUnit(
              Side.a,
              UnitSetup(
                def: Roster.merkut,
                ownedTier: 3,
                startTier: 3,
                id: 'a_merkut',
              ),
              force: true,
            ),
            ReviveFallen(Side.a, 0.5),
            BuffSide(
              Side.a,
              StatusKind.attackBuff,
              0.5,
              3,
              source: 'mergenOku',
            ),
          ],
        ),
        ScenarioEvent(
          id: 'erlikCekilir',
          when: UnitHpBelow('b0', 0.35),
          then: [
            ShowDialogue('Erlik geri çekildi'),
            EndBattle(winner: Side.a),
          ],
        ),
      ],
    ),
  ),
  // --- İkinci Sezon (S2 senaryosu, Murat onayı 21 Ara) ---
  // Ekip Birinci Sezon sonundaki gibi: Dağ Hanı, Tulpar, Kambar, Arçura;
  // Hüma 5. bölümde katılır.
  // B1: aralık kalan Tamag kapısından sızan itbaraklar.
  'b2_kapi': _pack(
    'Itbarak sürüsü',
    locked: const {'kambar'},
    pace: const StoryPace(0.55, 2),
    target: const StoryTarget(5, 1),
    // 2201 yeni tempoda dengesizdi; eski uygulamalar onunla açar.
    seed: 2211,
    legacySeed: 2201,
    field: const [
      UnitSetup(def: Roster.dagHani),
      UnitSetup(def: Roster.tulpar),
      UnitSetup(def: Roster.kambar),
    ],
    bench: const [UnitSetup(def: Roster.arcura)],
    enemies: [
      for (var i = 0; i < 3; i++) _itbarak(_b2KapiScale, tier: i == 0 ? 2 : 1),
    ],
  ),
  // B2: obaya musallat olan sürü, bu kez daha kalabalık.
  'b2_oba': _pack(
    'Itbarak sürüsü',
    pace: const StoryPace(0.45, 2.3),
    target: const StoryTarget(5, 1),
    seed: 2202,
    field: const [
      UnitSetup(def: Roster.dagHani),
      UnitSetup(def: Roster.arcura),
      UnitSetup(def: Roster.kambar),
    ],
    bench: const [UnitSetup(def: Roster.tulpar)],
    enemies: [
      for (var i = 0; i < 3; i++) _itbarak(_b2ObaScale, tier: i == 0 ? 2 : 1),
    ],
    enemyBench: [_itbarak(_b2ObaScale)],
  ),
  // B3: kapının önünde Yelbeğen ve iki itbarak.
  'b2_yelbegen_kapi': _pack(
    'Yelbeğen',
    pace: const StoryPace(0.6, 2.3),
    target: const StoryTarget(6, 1),
    seed: 2203,
    field: const [
      UnitSetup(def: Roster.dagHani),
      UnitSetup(def: Roster.tulpar),
      UnitSetup(def: Roster.arcura),
    ],
    bench: const [UnitSetup(def: Roster.kambar)],
    enemies: [
      _yelbegen(_b2YelbegenKapiScale),
      _itbarak(_b2YelbegenKapiItbarakScale),
      _itbarak(_b2YelbegenKapiItbarakScale),
    ],
  ),
  // B5: yaralı Hüma'yı kovalayan itbaraklar. Hüma bizim sahamızda, yaralı
  // girer; düşerse savaş kaybedilir (yedeğe çekip korumak serbest).
  'b2_huma': _pack(
    'Itbarak sürüsü',
    pace: const StoryPace(0.5, 2.2),
    target: const StoryTarget(7, 2),
    guests: const {'huma'},
    seed: 2205,
    field: const [
      UnitSetup(def: Roster.dagHani),
      UnitSetup(def: Roster.tulpar),
      UnitSetup(def: Roster.huma, hpRatio: 0.6, id: 'a_huma'),
    ],
    bench: const [
      UnitSetup(def: Roster.kambar),
      UnitSetup(def: Roster.arcura),
    ],
    enemies: [
      for (var i = 0; i < 3; i++) _itbarak(_b2HumaScale, tier: i == 0 ? 2 : 1),
    ],
    enemyBench: [_itbarak(_b2HumaScale)],
    scenario: const [
      ScenarioEvent(
        id: 'humaDuser',
        when: UnitIsDead('a_huma'),
        then: [
          ShowDialogue('Hüma düştü'),
          EndBattle(winner: Side.b),
        ],
      ),
    ],
  ),
  // B6: obayı yakan ikinci Yelbeğen. Hüma ilk kez ekipte savaşır.
  'b2_yelbegen_oba': _pack(
    'Yelbeğen',
    pace: const StoryPace(0.6, 2.5),
    target: const StoryTarget(7, 2),
    seed: 2206,
    field: const [
      UnitSetup(def: Roster.dagHani),
      UnitSetup(def: Roster.arcura),
      UnitSetup(def: Roster.huma),
    ],
    bench: const [UnitSetup(def: Roster.tulpar)],
    enemies: [
      _yelbegen(_b2YelbegenObaScale),
      _itbarak(_b2YelbegenObaItbarakScale, tier: 2),
      _itbarak(_b2YelbegenObaItbarakScale),
    ],
  ),
  // B7: Şahmeran, Önsöz'ün intikamı. 3. kademe, büyütülmüş; bütün ekip
  // (sahada üç, yedekte iki). Şahmeran ölmez: canı %20'nin altına inince
  // yere yığılır, savaşı biz kazanırız.
  'b2_sahmeran': _boss(
    'Şahmeran',
    // Şahmeran 1. bölümünde yaralı Dağ iyesi bu mağarada kalır.
    locked: const {'dagHani'},
    pace: const StoryPace(0.95, 1.8),
    target: const StoryTarget(8, 2),
    seed: 2207,
    boss: UnitSetup(
      def: Roster.sahmeran,
      ownedTier: 3,
      startTier: 3,
      baseStats: Roster.sahmeran.baseStats.scaled(_b2SahmeranScale),
    ),
    field: const [
      UnitSetup(def: Roster.dagHani),
      UnitSetup(def: Roster.tulpar),
      UnitSetup(def: Roster.kambar),
    ],
    bench: const [
      UnitSetup(def: Roster.arcura),
      UnitSetup(def: Roster.huma),
    ],
    scenario: const [
      ScenarioEvent(
        id: 'sahmeranDuser',
        when: UnitHpBelow('b0', 0.2),
        then: [
          ShowDialogue('Şahmeran yere yığıldı'),
          EndBattle(winner: Side.a),
        ],
      ),
    ],
  ),
  // B8: Kutlu Dağ yolunu kesen Yelbeğen ve üç itbarak (Dağ Hanı yok).
  'b2_yol': _pack(
    'Yelbeğen',
    locked: const {'tulpar'},
    absent: const {'dagHani'},
    pace: const StoryPace(0.7, 2),
    target: const StoryTarget(9, 2),
    seed: 2208,
    field: const [
      UnitSetup(def: Roster.tulpar),
      UnitSetup(def: Roster.kambar),
      UnitSetup(def: Roster.arcura),
    ],
    bench: const [UnitSetup(def: Roster.huma)],
    enemies: [
      _yelbegen(_b2YolScale),
      _itbarak(_b2YolItbarakScale, tier: 2),
      _itbarak(_b2YolItbarakScale),
    ],
    enemyBench: [_itbarak(_b2YolItbarakScale)],
  ),
  // B9: S2 finali. Birinci Sezon'daki Al Karısı, Aybüke'nin bedeninde,
  // boss olarak (tarafın ortasında tek başına). Canı azaldıkça Aybüke
  // içeriden direnir: Al Karısı birer sıra sersem kalır. Murat 21 Ara:
  // B7'de bağışlanan Şahmeran borcunu ödemek için ekibe katılır. Dağ
  // Hanı bu savaşta yok (Murat 21 Ara: "taşların efendisi kayayı onarsa
  // ya" sorusu doğmasın).
  'b2_albasti': StoryBattleDef(
    absent: const {'dagHani', 'alKarisi'},
    pace: const StoryPace(0.35, 1.6),
    target: const StoryTarget(10, 3),
    guests: const {'sahmeran'},
    botName: 'Al Karısı',
    difficulty: BotDifficulty.usta,
    scene: () => BattleSetup(
      mode: BattleMode.practice,
      seed: 2209,
      firstSide: Side.a,
      a: const SideSetup(
        field: [
          UnitSetup(def: Roster.sahmeran, ownedTier: 3, startTier: 3),
          UnitSetup(def: Roster.kambar),
          UnitSetup(def: Roster.arcura),
        ],
        bench: [
          UnitSetup(def: Roster.tulpar),
          UnitSetup(def: Roster.huma),
        ],
        miracles: {},
      ),
      b: SideSetup(
        field: [
          UnitSetup(
            def: Roster.alKarisiBoss,
            id: 'b0',
            baseStats: Roster.alKarisiBoss.baseStats.scaled(_b2AlbastiScale),
          ),
        ],
        bench: const [],
        miracles: const {},
      ),
      scenario: const [
        ScenarioEvent(
          id: 'aybukeYaniyor',
          when: UnitHpBelow('b0', 0.6),
          then: [
            ShowDialogue('Aybüke: Yanıyorum!'),
            AddStatus('b0', StatusKind.rooted, 0, 1, source: 'aybukeDirenir'),
          ],
        ),
        ScenarioEvent(
          id: 'aybukeBirak',
          when: UnitHpBelow('b0', 0.3),
          then: [
            ShowDialogue('Aybüke: Bırak beni!'),
            AddStatus('b0', StatusKind.rooted, 0, 1, source: 'aybukeDirenir'),
          ],
        ),
      ],
    ),
  ),
  // --- Üçüncü Sezon (S3 senaryosu, Murat onayı 21 Ara) ---
  // Ekip S2 sonundaki gibi: Dağ Hanı, Tulpar, Kambar, Arçura, Hüma; Abra
  // 2. bölümde katılır; Gökbörü 8. ve 9. bölümde misafir (babanın kurdu).
  // B2: kuruyan son pınarın suyunu dibe çeken Abra (tek başına, büyütülmüş;
  // ekibe katıldığı gibi ilk kademesinde, Murat 22 Ara).
  // Ölmez: canı yarıya inince dibe çekilir.
  'b3_abra': _boss(
    'Abra',
    pace: const StoryPace(0.38, 2.6),
    target: const StoryTarget(11, 3),
    seed: 2302,
    boss: UnitSetup(
      def: Roster.abra,
      baseStats: Roster.abra.baseStats.scaled(_b3AbraScale),
    ),
    field: const [
      UnitSetup(def: Roster.dagHani),
      UnitSetup(def: Roster.tulpar),
      UnitSetup(def: Roster.kambar),
    ],
    bench: const [
      UnitSetup(def: Roster.arcura),
      UnitSetup(def: Roster.huma),
    ],
    scenario: const [
      ScenarioEvent(
        id: 'abraCekilir',
        when: UnitHpBelow('b0', 0.5),
        then: [
          ShowDialogue('Abra pınarın dibine çekilir'),
          EndBattle(winner: Side.a),
        ],
      ),
    ],
  ),
  // B3: güneş girmeyen geçitte Yalçuk ve itbaraklar.
  'b3_gecit': _pack(
    'Yalçuk',
    pace: const StoryPace(0.4, 2.1),
    target: const StoryTarget(12, 3),
    seed: 2303,
    field: const [
      UnitSetup(def: Roster.huma),
      UnitSetup(def: Roster.arcura),
      UnitSetup(def: Roster.abra),
    ],
    bench: const [
      UnitSetup(def: Roster.dagHani),
      UnitSetup(def: Roster.kambar),
    ],
    enemies: [
      UnitSetup(
        def: Roster.yalcuk,
        ownedTier: 3,
        startTier: 3,
        baseStats: Roster.yalcuk.baseStats.scaled(_b3GecitScale),
      ),
      _itbarak(_b3GecitItbarakScale, tier: 2),
      _itbarak(_b3GecitItbarakScale, tier: 2),
    ],
    enemyBench: [_itbarak(_b3GecitItbarakScale, tier: 2)],
  ),
  // B4: hain beyin yağmacıları; zincirle zorla bağlanmış itbaraklar.
  'b3_yagmaci': _pack(
    'Yağmacılar',
    locked: const {'dagHani'},
    pace: const StoryPace(0.4, 2.4),
    target: const StoryTarget(12, 4),
    seed: 2304,
    field: const [
      UnitSetup(def: Roster.dagHani),
      UnitSetup(def: Roster.kambar),
      UnitSetup(def: Roster.tulpar),
    ],
    bench: const [
      UnitSetup(def: Roster.abra),
      UnitSetup(def: Roster.huma),
    ],
    enemies: [for (var i = 0; i < 3; i++) _itbarak(_b3YagmaciScale, tier: 3)],
    enemyBench: [_itbarak(_b3YagmaciScale, tier: 3)],
  ),
  // B6: vadinin ağzında Erlik'in ele geçirdiği Tarkan, kendi (sıradan)
  // kahramanlarıyla. Murat 21 Ara: savunma savaşı ama oyuncu geri durmaz
  // (saldırabilir); kazanılamaz. 6 tur dayanınca ya da Tarkan'ın bir
  // kahramanı düşünce dağ çöker; ekip düşerse de hikaye devam eder.
  'b3_vadi': StoryBattleDef(
    heavy: false,
    target: const StoryTarget(13, 4),
    botName: 'Tarkan',
    difficulty: BotDifficulty.usta,
    scriptedLoss: true,
    scene: () => BattleSetup(
      mode: BattleMode.practice,
      seed: 2306,
      firstSide: Side.b,
      a: const SideSetup(
        field: [
          UnitSetup(def: Roster.dagHani),
          UnitSetup(def: Roster.tulpar),
          UnitSetup(def: Roster.kambar),
        ],
        bench: [
          UnitSetup(def: Roster.arcura),
          UnitSetup(def: Roster.huma),
        ],
        miracles: {},
      ),
      b: SideSetup(
        field: [
          _tarkans(Roster.bayanay),
          _tarkans(Roster.tulpar),
          _tarkans(Roster.itbarak),
        ],
        bench: [_tarkans(Roster.yelbegen), _tarkans(Roster.yalcuk)],
        miracles: const {},
      ),
      scenario: const [
        ScenarioEvent(
          id: 'dagCoker',
          when: AnyOf([RoundReached(7), SideDeaths(Side.b, 1)]),
          then: [
            ShowDialogue('Tarkan\'ın son darbesi ıskaladı; dağ çöktü'),
            EndBattle(winner: Side.b),
          ],
        ),
      ],
    ),
  ),
  // B8: dağı eritecek ateşi söndürmeye gelen Yelbeğen ve itbaraklar.
  // Gökbörü (babanın kurdu) ilk kez bizim yanımızda.
  'b3_demir': _pack(
    'Yelbeğen',
    pace: const StoryPace(0.35, 2.2),
    target: const StoryTarget(14, 4),
    guests: const {'bozkurt'},
    seed: 2308,
    field: const [
      UnitSetup(def: Roster.bozkurt, ownedTier: 3),
      UnitSetup(def: Roster.dagHani),
      UnitSetup(def: Roster.abra),
    ],
    bench: const [
      UnitSetup(def: Roster.kambar),
      UnitSetup(def: Roster.tulpar),
    ],
    enemies: [
      _yelbegen(_b3DemirScale),
      _itbarak(_b3DemirItbarakScale, tier: 3),
      _itbarak(_b3DemirItbarakScale, tier: 3),
    ],
  ),
  // B9: S3 finali, S1'deki gibi tek başına Erlik (Tarkan'ın bedeninden
  // çıkan gölge), Birinci Sezon'dakinden güçlü. Erlik'in canı %30'a inince
  // ya da bizden iki kahraman düşünce delikanlının Kut'u tam uyanır:
  // düşenler yarı canla kalkar, dostlar 3 sıra +%50 saldırı (S1'deki
  // Mergen anının karşılığı, güç bu kez içeriden). Erlik ölünce sökülür.
  'b3_erlik': StoryBattleDef(
    pace: const StoryPace(0.35, 1.4),
    target: const StoryTarget(15, 4),
    guests: const {'bozkurt'},
    botName: 'Erlik',
    difficulty: BotDifficulty.usta,
    scene: () => BattleSetup(
      mode: BattleMode.practice,
      seed: 2309,
      firstSide: Side.a,
      a: const SideSetup(
        field: [
          UnitSetup(def: Roster.bozkurt, ownedTier: 3),
          UnitSetup(def: Roster.dagHani),
          UnitSetup(def: Roster.tulpar),
        ],
        bench: [
          UnitSetup(def: Roster.kambar),
          UnitSetup(def: Roster.huma),
        ],
        miracles: {},
      ),
      b: SideSetup(
        field: [
          UnitSetup(
            def: Roster.erlik,
            id: 'b0',
            baseStats: Roster.erlik.baseStats.scaled(_b3ErlikScale),
          ),
        ],
        bench: const [],
        miracles: const {},
      ),
      scenario: const [
        ScenarioEvent(
          id: 'kutUyanir',
          when: AnyOf([UnitHpBelow('b0', 0.3), SideDeaths(Side.a, 2)]),
          then: [
            ShowDialogue('Delikanlının Kut\'u tam uyandı'),
            ReviveFallen(Side.a, 0.5),
            BuffSide(
              Side.a,
              StatusKind.attackBuff,
              0.5,
              3,
              source: 'kutUyanir',
            ),
          ],
        ),
      ],
    ),
  ),
  // --- Yan hikayeler (Murat onayı 24 Ara) ---
  // Dağ iyesi 1: Bayanay sınırı tanımaz. Dağ iyesi 8 tur yerinden
  // sökülmezse sadağı boşalır, yayını indirir.
  'y_bayanay': _boss(
    'Bayanay',
    locked: const {'dagHani'},
    // Arçura saklanır: "Ona el kaldıramam. Dağa da kaldıramam."
    absent: const {'arcura'},
    // Dağ iyesi zaten sekiz tur dayanmaya çalışır.
    heavy: false,
    target: const StoryTarget(2, 0),
    tankFirst: false,
    seed: 2401,
    boss: UnitSetup(
      def: Roster.bayanay,
      baseStats: Roster.bayanay.baseStats.scaled(_yBayanayScale),
    ),
    field: const [
      UnitSetup(def: Roster.dagHani),
      UnitSetup(def: Roster.tulpar),
    ],
    scenario: const [
      ScenarioEvent(
        id: 'dagDuser',
        when: UnitIsDead('a0'),
        then: [
          ShowDialogue('Dağ iyesi düştü, sınır kalmadı'),
          EndBattle(winner: Side.b),
        ],
      ),
      ScenarioEvent(
        id: 'sadakBosalir',
        when: RoundReached(9),
        then: [
          ShowDialogue('Bayanay yayını indirir'),
          EndBattle(winner: Side.a),
        ],
      ),
    ],
  ),
  // Tulpar 1: oyuncu kendi tayını yarın kıyısında durdurur.
  'y_tulpar': _boss(
    'Tulpar',
    locked: const {'kambar'},
    pace: const StoryPace(0.62, 1.25),
    target: const StoryTarget(3, 0),
    seed: 2402,
    boss: UnitSetup(
      def: Roster.tulpar,
      baseStats: Roster.tulpar.baseStats.scaled(_yTulparScale),
    ),
    field: const [
      UnitSetup(def: Roster.kambar),
      UnitSetup(def: Roster.dagHani),
      UnitSetup(def: Roster.arcura),
    ],
    scenario: const [
      ScenarioEvent(
        id: 'tulparDurur',
        when: UnitHpBelow('b0', 0.5),
        then: [
          ShowDialogue('Tulpar yarın kıyısında durur'),
          EndBattle(winner: Side.a),
        ],
      ),
    ],
  ),
  // Arçura 1: Küçük Arçura (b0) ile yankısı; o yenilince yankı dağılır.
  'y_yanki': _pack(
    'Küçük Arçura',
    locked: const {'arcura'},
    pace: const StoryPace(0.6, 2),
    target: const StoryTarget(3, 0),
    seed: 2403,
    field: const [
      UnitSetup(def: Roster.arcura),
      UnitSetup(def: Roster.dagHani),
      UnitSetup(def: Roster.kambar),
    ],
    enemies: [
      UnitSetup(
        def: Roster.arcura,
        baseStats: Roster.arcura.baseStats.scaled(_yYankiScale),
      ),
      UnitSetup(
        def: Roster.arcura,
        baseStats: Roster.arcura.baseStats.scaled(_yYankiScale * 0.7),
      ),
    ],
    scenario: const [
      ScenarioEvent(
        id: 'yankiDagilir',
        when: UnitIsDead('b0'),
        then: [
          ShowDialogue('Yankı ormanda dağılır'),
          EndBattle(winner: Side.a),
        ],
      ),
    ],
  ),
  // Abra 1: kuyunun dibinde Yutpa; yuttuğu suyu tutamayınca biter.
  'y_yutpa': _boss(
    'Yutpa',
    locked: const {'abra'},
    pace: const StoryPace(0.5, 2.2),
    target: const StoryTarget(12, 3),
    seed: 2404,
    boss: UnitSetup(
      def: Roster.yutpa,
      ownedTier: 2,
      startTier: 2,
      baseStats: Roster.yutpa.baseStats.scaled(_yYutpaScale),
    ),
    field: const [
      UnitSetup(def: Roster.abra),
      UnitSetup(def: Roster.dagHani),
      UnitSetup(def: Roster.kambar),
    ],
    scenario: const [
      ScenarioEvent(
        id: 'suBosalir',
        when: UnitHpBelow('b0', 0.3),
        then: [
          ShowDialogue('Yutpa yuttuğu suyu tutamaz'),
          EndBattle(winner: Side.a),
        ],
      ),
    ],
  ),
  // Itbarak 1: Ö1'de ağıldan kaçan kardeş (b0) sürüsüyle gelir. Ölmez;
  // canı ~%10'a inince yine kaçar. Topal itbarak misafirdir.
  'y_kardes': _pack(
    'Kardeş',
    pace: const StoryPace(0.8, 2),
    target: const StoryTarget(1, 0),
    guests: const {'itbarak'},
    seed: 2405,
    field: [
      const UnitSetup(def: Roster.dagHani),
      const UnitSetup(def: Roster.tulpar),
      _itbarak(_yItbarakScale),
    ],
    enemies: [
      _itbarak(_yKardesScale, tier: 2),
      _itbarak(_yKardesScale * 0.6),
      _itbarak(_yKardesScale * 0.6),
    ],
    scenario: const [
      ScenarioEvent(
        id: 'kardesOlmez',
        when: RoundReached(1),
        then: [AddStatus('b0', StatusKind.deathWard, 0, 99)],
      ),
      ScenarioEvent(
        id: 'kardesKacar',
        when: UnitHpBelow('b0', 0.1),
        then: [
          ShowDialogue('Kardeş kuyruğunu kıstırıp karanlığa kaçtı'),
          EndBattle(winner: Side.a),
        ],
      ),
    ],
  ),
  // Kambar 1: Talay Han tayını geri ister; canı yarıya inince dalga çekilir.
  // Arçura yaralı başlar: Yılkı Piri onu kollar.
  'y_talay': _boss(
    'Talay Han',
    locked: const {'kambar', 'dagHani', 'arcura'},
    pace: const StoryPace(0.5, 2.2),
    target: const StoryTarget(3, 0),
    tankFirst: false,
    seed: 2406,
    boss: UnitSetup(
      def: Roster.talayHan,
      baseStats: Roster.talayHan.baseStats.scaled(_yTalayScale),
    ),
    field: const [
      UnitSetup(def: Roster.kambar),
      UnitSetup(def: Roster.dagHani),
      UnitSetup(def: Roster.arcura, hpRatio: 0.5),
    ],
    scenario: const [
      ScenarioEvent(
        id: 'dalgaCekilir',
        when: UnitHpBelow('b0', 0.5),
        then: [
          ShowDialogue('Talay Han elini indirir, dalga çekilir'),
          EndBattle(winner: Side.a),
        ],
      ),
    ],
  ),
  // Hüma 1: beyin zincirli üç itbarakı; Hüma düşerse savaş kaybedilir.
  'y_bey': _pack(
    'Beyin itbarakları',
    locked: const {'huma', 'kambar'},
    pace: const StoryPace(0.65, 2),
    target: const StoryTarget(7, 2),
    seed: 2407,
    field: const [
      UnitSetup(def: Roster.huma, id: 'a_huma'),
      UnitSetup(def: Roster.dagHani),
      UnitSetup(def: Roster.kambar),
    ],
    enemies: [
      for (var i = 0; i < 3; i++) _itbarak(_yBeyScale, tier: i == 0 ? 2 : 1),
    ],
    scenario: const [
      ScenarioEvent(
        id: 'humaDustu',
        when: UnitIsDead('a_huma'),
        then: [
          ShowDialogue('Hüma düştü'),
          EndBattle(winner: Side.b),
        ],
      ),
    ],
  ),
  // Semruk 1: Merküt yaralı Semruk'un peşinde. Semruk düşüp küllerinden
  // doğmadan savaş bitmez (Merküt o ana dek ölümcül vuruşu 1 canla atlatır);
  // sonra Merküt'ün canı yarıya inince ateşin yargısını kabul eder. Köz bir
  // kez yanar: Semruk ikinci kez düşerse savaş kaybedilir.
  'y_merkut': _boss(
    'Merküt',
    pace: const StoryPace(0.7, 0.7),
    target: const StoryTarget(5, 0),
    tankFirst: false,
    guests: const {'semruk'},
    seed: 2408,
    boss: UnitSetup(
      def: Roster.merkut,
      ownedTier: 3,
      startTier: 3,
      baseStats: Roster.merkut.baseStats.scaled(_yMerkutScale),
    ),
    field: const [
      UnitSetup(def: Roster.semruk, id: 'a_semruk', hpRatio: 0.2),
      UnitSetup(def: Roster.dagHani),
      UnitSetup(def: Roster.tulpar),
    ],
    scenario: const [
      ScenarioEvent(
        id: 'merkutDayanir',
        when: RoundReached(1),
        then: [AddStatus('b0', StatusKind.deathWard, 0, 99)],
      ),
      ScenarioEvent(
        id: 'kozSicak',
        when: UnitReborn('a_semruk'),
        then: [
          ShowDialogue('Köz hâlâ sıcak: Merküt Semruk\'a yaklaşamıyor'),
          AddStatus(
            'a_semruk',
            StatusKind.damageReduction,
            0.6,
            3,
            source: 'kozSicak',
          ),
        ],
      ),
      ScenarioEvent(
        id: 'semrukDustu',
        when: AllOf([UnitReborn('a_semruk'), UnitIsDead('a_semruk')]),
        then: [
          ShowDialogue('Semruk\'un közü söndü'),
          EndBattle(winner: Side.b),
        ],
      ),
      ScenarioEvent(
        id: 'merkutDurur',
        when: AllOf([UnitReborn('a_semruk'), UnitHpBelow('b0', 0.5)]),
        then: [
          ShowDialogue('Merküt dala geri çekilir'),
          EndBattle(winner: Side.a),
        ],
      ),
    ],
  ),
  // Tepegöz 1: oğlana gelen üç itbarak; misafir Tepegöz düşerse kaybedilir.
  'y_oguz': _pack(
    'Itbaraklar',
    pace: const StoryPace(0.65, 2),
    target: const StoryTarget(3, 0),
    guests: const {'tepegoz'},
    seed: 2409,
    field: const [
      UnitSetup(def: Roster.tepegoz, id: 'a_tepegoz'),
      UnitSetup(def: Roster.arcura),
      UnitSetup(def: Roster.tulpar),
    ],
    enemies: [for (var i = 0; i < 3; i++) _itbarak(_yOguzScale)],
    scenario: const [
      ScenarioEvent(
        id: 'tepegozDustu',
        when: UnitIsDead('a_tepegoz'),
        then: [
          ShowDialogue('Tepegöz düştü'),
          EndBattle(winner: Side.b),
        ],
      ),
    ],
  ),
  // Şahmeran 1: kan izini süren Bayanay'a karşı yalnız Şahmeran ile yaralı
  // Dağ iyesi (Murat 26 Ara: delikanlı orada olmadığı için oyuncunun öteki
  // kahramanları da olmaz). Dağ iyesi düşerse kaybedilir; Bayanay'ın canı
  // yarıya inince yayını indirir.
  'y_iz': _boss(
    'Bayanay',
    openTeam: false,
    guests: const {'sahmeran'},
    locked: const {'dagHani'},
    pace: const StoryPace(0.7, 1.5),
    target: const StoryTarget(8, 2),
    seed: 2410,
    boss: UnitSetup(
      def: Roster.bayanay,
      baseStats: Roster.bayanay.baseStats.scaled(_yIzScale),
    ),
    field: const [
      UnitSetup(def: Roster.dagHani, id: 'a_dagHani', hpRatio: 0.4),
      UnitSetup(def: Roster.sahmeran, ownedTier: 3, startTier: 3, hpRatio: 0.7),
    ],
    scenario: const [
      ScenarioEvent(
        id: 'dagDuser',
        when: UnitIsDead('a_dagHani'),
        then: [
          ShowDialogue('Dağ iyesi düştü'),
          EndBattle(winner: Side.b),
        ],
      ),
      ScenarioEvent(
        id: 'avciDurur',
        when: UnitHpBelow('b0', 0.5),
        then: [
          ShowDialogue('Bayanay yayını indirir'),
          EndBattle(winner: Side.a),
        ],
      ),
    ],
  ),
  // --- Yan hikayelerin zinciri (Murat 26 Ara) ---
  // Bayanay 1: dört itbaraka karşı tek başına (delikanlı orada değil).
  // İkisi düşünce ötekiler kaçar.
  'y_pay': _pack(
    'Itbaraklar',
    openTeam: false,
    guests: const {'bayanay'},
    pace: const StoryPace(0.6, 1),
    target: const StoryTarget(8, 2),
    seed: 2411,
    field: const [UnitSetup(def: Roster.bayanay, id: 'a_bayanay')],
    enemies: [for (var i = 0; i < 3; i++) _itbarak(_yPayScale)],
    enemyBench: [_itbarak(_yPayScale)],
    scenario: const [
      ScenarioEvent(
        id: 'suruKacar',
        when: SideDeaths(Side.b, 2),
        then: [
          ShowDialogue('Kalan itbaraklar ormana kaçar'),
          EndBattle(winner: Side.a),
        ],
      ),
    ],
  ),
  // Dağ iyesi 2: obasız kalanların önünde tek başına. Töz: Çığ.
  'y_cig': _pack(
    'Yelbeğen',
    openTeam: false,
    locked: const {'dagHani'},
    pace: const StoryPace(0.6, 1),
    target: const StoryTarget(8, 2),
    seed: 2412,
    field: [_awake(Roster.dagHani)],
    enemies: [
      _yelbegen(_yCigScale),
      _itbarak(_yCigItbarakScale),
      _itbarak(_yCigItbarakScale),
    ],
    scenario: const [
      ScenarioEvent(
        id: 'yelbegenDevrilir',
        when: UnitHpBelow('b0', 0.5),
        then: [
          ShowDialogue('Yelbeğen karın altında kaldı'),
          EndBattle(winner: Side.a),
        ],
      ),
    ],
  ),
  // Arçura 2: oduncunun kapısındaki iki itbarak. Töz: Yol Şaşırtma (yanında
  // dostu olan düşmanda işler).
  'y_ev': _pack(
    'Itbaraklar',
    locked: const {'arcura'},
    pace: const StoryPace(0.8, 2),
    target: const StoryTarget(9, 2),
    seed: 2413,
    field: [
      _awake(Roster.arcura),
      const UnitSetup(def: Roster.kambar),
      const UnitSetup(def: Roster.tulpar),
    ],
    enemies: [for (var i = 0; i < 2; i++) _itbarak(_yEvScale, tier: 2)],
  ),
  // Merküt 1: davulun sesine tırmanan üç itbarak; misafir Merküt düşerse
  // kaybedilir.
  'y_davul': _pack(
    'Itbaraklar',
    guests: const {'merkut'},
    pace: const StoryPace(0.65, 2),
    target: const StoryTarget(5, 0),
    seed: 2414,
    field: const [
      UnitSetup(def: Roster.merkut, id: 'a_merkut', ownedTier: 3, startTier: 3),
      UnitSetup(def: Roster.kambar),
      UnitSetup(def: Roster.tulpar),
    ],
    enemies: [for (var i = 0; i < 3; i++) _itbarak(_yDavulScale)],
    scenario: const [
      ScenarioEvent(
        id: 'merkutDustu',
        when: UnitIsDead('a_merkut'),
        then: [
          ShowDialogue('Merküt düştü'),
          EndBattle(winner: Side.b),
        ],
      ),
    ],
  ),
  // Semruk 2: Yutpa yuvada. Köz bir kez yanar: Semruk ikinci kez düşerse
  // kaybedilir. Töz: Alev Kanat.
  'y_lokma': _boss(
    'Yutpa',
    locked: const {'semruk'},
    pace: const StoryPace(0.6, 1.8),
    target: const StoryTarget(5, 0),
    seed: 2415,
    boss: UnitSetup(
      def: Roster.yutpa,
      ownedTier: 2,
      startTier: 2,
      baseStats: Roster.yutpa.baseStats.scaled(_yLokmaScale),
    ),
    field: [
      _awake(Roster.semruk),
      const UnitSetup(def: Roster.dagHani),
      const UnitSetup(def: Roster.kambar),
    ],
    scenario: const [
      ScenarioEvent(
        id: 'semrukDustu',
        when: AllOf([UnitReborn('a_semruk'), UnitIsDead('a_semruk')]),
        then: [
          ShowDialogue('Semruk\'un közü söndü'),
          EndBattle(winner: Side.b),
        ],
      ),
      ScenarioEvent(
        id: 'icindeYanar',
        when: UnitHpBelow('b0', 0.25),
        then: [
          ShowDialogue('Yutpa\'nın içindeki ateş sönmüyor'),
          EndBattle(winner: Side.a),
        ],
      ),
    ],
  ),
  // Tulpar 2: gece binenin iki örgülü atı. Ölmezler: canı yarıya inenin
  // örgüsü çözülür, savaşı bırakır; ikisi de çözülünce biter. Töz:
  // Karanlıkta Kanat.
  'y_orgu': _pack(
    'Örgülü atlar',
    locked: const {'tulpar', 'kambar'},
    pace: const StoryPace(0.7, 1.6),
    target: const StoryTarget(6, 1),
    seed: 2416,
    field: [
      _awake(Roster.tulpar),
      const UnitSetup(def: Roster.kambar),
      const UnitSetup(def: Roster.arcura),
    ],
    enemies: [
      for (var i = 0; i < 2; i++)
        UnitSetup(
          def: Roster.tulpar,
          baseStats: Roster.tulpar.baseStats.scaled(_yOrguScale),
        ),
    ],
    scenario: [
      const ScenarioEvent(
        id: 'atlarOlmez',
        when: RoundReached(1),
        then: [
          AddStatus('b0', StatusKind.deathWard, 0, 99),
          AddStatus('b1', StatusKind.deathWard, 0, 99),
        ],
      ),
      const ScenarioEvent(
        id: 'orgulerCozuldu',
        when: AllOf([UnitHpBelow('b0', 0.5), UnitHpBelow('b1', 0.5)]),
        then: [
          ShowDialogue('İki atın da örgüsü çözüldü'),
          EndBattle(winner: Side.a),
        ],
      ),
      for (final b in const ['b0', 'b1'])
        ScenarioEvent(
          id: 'orguCozulur_$b',
          when: UnitHpBelow(b, 0.5),
          then: [
            const ShowDialogue('Bir atın örgüsü çözüldü, savaşı bıraktı'),
            AddStatus(b, StatusKind.rooted, 0, 99, source: 'orguCozuldu'),
            AddStatus(b, StatusKind.untargetable, 0, 99, source: 'orguCozuldu'),
          ],
        ),
    ],
  ),
  // Kambar 2: Yelbeğen'in gözü tayda; Kambar düşerse kaybedilir. Töz:
  // Kuruk.
  'y_kemend': _boss(
    'Yelbeğen',
    locked: const {'kambar'},
    pace: const StoryPace(0.5, 1.8),
    target: const StoryTarget(6, 1),
    tankFirst: false,
    seed: 2417,
    boss: _yelbegen(_yKemendScale),
    field: [
      _awake(Roster.kambar),
      const UnitSetup(def: Roster.tulpar),
      const UnitSetup(def: Roster.arcura),
    ],
    scenario: const [
      ScenarioEvent(
        id: 'kambarDustu',
        when: UnitIsDead('a_kambar'),
        then: [
          ShowDialogue('Kambar düştü, kemend çözüldü'),
          EndBattle(winner: Side.b),
        ],
      ),
      ScenarioEvent(
        id: 'yelbegenGeriler',
        when: UnitHpBelow('b0', 0.25),
        then: [
          ShowDialogue('Yelbeğen göle doğru geriler'),
          EndBattle(winner: Side.a),
        ],
      ),
    ],
  ),
  // Talay Han 1: zincire dolanmış göl kısrağı (su tulparı); vuruşlarının
  // çoğu kritiktir, Talay Han onları yatıştırır. O düşerse kaybedilir.
  'y_kisrak': _pack(
    'Göl kısrağı',
    guests: const {'talayHan'},
    locked: const {'kambar'},
    pace: const StoryPace(0.6, 1.2),
    target: const StoryTarget(6, 1),
    tankFirst: false,
    seed: 2418,
    field: const [
      UnitSetup(
        def: Roster.talayHan,
        id: 'a_talayHan',
        ownedTier: 2,
        startTier: 2,
      ),
      UnitSetup(def: Roster.kambar),
      UnitSetup(def: Roster.dagHani),
    ],
    enemies: [
      UnitSetup(
        def: Roster.tulpar,
        ownedTier: 2,
        startTier: 2,
        baseStats: Roster.tulpar.baseStats.scaled(_yKisrakScale),
        gear: const TozGear(critBonus: 0.6),
      ),
    ],
    scenario: const [
      ScenarioEvent(
        id: 'talayDustu',
        when: UnitIsDead('a_talayHan'),
        then: [
          ShowDialogue('Talay Han düştü'),
          EndBattle(winner: Side.b),
        ],
      ),
      ScenarioEvent(
        id: 'kisrakYorulur',
        when: UnitHpBelow('b0', 0.25),
        then: [
          ShowDialogue('Kısrak yorulur, kıyıya yığılır'),
          EndBattle(winner: Side.a),
        ],
      ),
    ],
  ),
  // Al Karısı 1: Yelbeğen'in kesilen yerleri her sıra kabarır (yenilenme),
  // onun eli kapatır. Misafir Al Karısı düşerse kaybedilir.
  'y_igne': _boss(
    'Yelbeğen',
    guests: const {'alKarisi'},
    pace: const StoryPace(0.5, 1.6),
    target: const StoryTarget(10, 3),
    seed: 2419,
    boss: _yelbegen(_yIgneScale),
    field: const [
      UnitSetup(
        def: Roster.alKarisi,
        id: 'a_alKarisi',
        ownedTier: 2,
        startTier: 2,
      ),
      UnitSetup(def: Roster.dagHani),
      UnitSetup(def: Roster.kambar),
    ],
    scenario: const [
      ScenarioEvent(
        id: 'baslarKabarir',
        when: RoundReached(1),
        then: [
          AddStatus('b0', StatusKind.regen, 0.08, 99, source: 'baslarKabarir'),
        ],
      ),
      ScenarioEvent(
        id: 'alKarisiDustu',
        when: UnitIsDead('a_alKarisi'),
        then: [
          ShowDialogue('Al Karısı düştü, kesilen başlar yeniden bitiyor'),
          EndBattle(winner: Side.b),
        ],
      ),
      ScenarioEvent(
        id: 'yelbegenGider',
        when: UnitHpBelow('b0', 0.25),
        then: [
          ShowDialogue('Yelbeğen obadan uzaklaşır'),
          EndBattle(winner: Side.a),
        ],
      ),
    ],
  ),
  // Hüma 2: okçunun geri çağırmadığı iki kartal. Hüma düşerse kaybedilir.
  // Töz: Kırk Gün.
  'y_kirk': _pack(
    'Avcı kartallar',
    locked: const {'huma'},
    pace: const StoryPace(0.55, 1.6),
    target: const StoryTarget(10, 3),
    tankFirst: false,
    seed: 2420,
    field: [
      _awake(Roster.huma),
      const UnitSetup(def: Roster.dagHani),
      const UnitSetup(def: Roster.tulpar),
    ],
    enemies: [
      for (var i = 0; i < 2; i++)
        UnitSetup(
          def: Roster.merkut,
          baseStats: Roster.merkut.baseStats.scaled(_yKirkScale),
        ),
    ],
    scenario: const [
      ScenarioEvent(
        id: 'humaDustu',
        when: UnitIsDead('a_huma'),
        then: [
          ShowDialogue('Hüma düştü'),
          EndBattle(winner: Side.b),
        ],
      ),
    ],
  ),
  // Yalçuk 1: Yutpa yarım kalan ayı almaya gelir. Dördüncü turda ay dolar,
  // beşincinin başında Yutpa vazgeçer; Yalçuk düşerse kaybedilir.
  'y_dolunay': _boss(
    'Yutpa',
    guests: const {'yalcuk'},
    pace: const StoryPace(1, 1.4),
    target: const StoryTarget(11, 3),
    tankFirst: false,
    seed: 2421,
    boss: UnitSetup(
      def: Roster.yutpa,
      ownedTier: 2,
      startTier: 2,
      baseStats: Roster.yutpa.baseStats.scaled(_yDolunayScale),
    ),
    field: const [
      UnitSetup(def: Roster.yalcuk, id: 'a_yalcuk', hpRatio: 0.6),
      UnitSetup(def: Roster.dagHani),
      UnitSetup(def: Roster.kambar),
    ],
    scenario: const [
      ScenarioEvent(
        id: 'yutpaDayanir',
        when: RoundReached(1),
        then: [AddStatus('b0', StatusKind.deathWard, 0, 99)],
      ),
      ScenarioEvent(
        id: 'yalcukDustu',
        when: UnitIsDead('a_yalcuk'),
        then: [
          ShowDialogue('Yalçuk düştü, ay karardı'),
          EndBattle(winner: Side.b),
        ],
      ),
      ScenarioEvent(
        id: 'ayDoldu',
        when: RoundReached(5),
        then: [
          ShowDialogue('Ay doldu, Yutpa ışıktan kaçınır'),
          EndBattle(winner: Side.a),
        ],
      ),
    ],
  ),
  // Yutpa 1: ışığın ardındaki aç sürü; misafir Yutpa düşerse kaybedilir.
  'y_bogaz': _pack(
    'Itbaraklar',
    guests: const {'yutpa'},
    pace: const StoryPace(0.5, 1.8),
    target: const StoryTarget(11, 3),
    seed: 2422,
    field: const [
      UnitSetup(def: Roster.yutpa, id: 'a_yutpa', ownedTier: 2, startTier: 2),
      UnitSetup(def: Roster.abra),
      UnitSetup(def: Roster.kambar),
    ],
    enemies: [for (var i = 0; i < 3; i++) _itbarak(_yBogazScale)],
    enemyBench: [_itbarak(_yBogazScale)],
    scenario: const [
      ScenarioEvent(
        id: 'yutpaDustu',
        when: UnitIsDead('a_yutpa'),
        then: [
          ShowDialogue('Yutpa düştü, ışık boğazında kaldı'),
          EndBattle(winner: Side.b),
        ],
      ),
    ],
  ),
  // Itbarak 2: sürüyü satan kardeş ve iki adamı. Kardeş yıkılınca biter.
  // Töz: Diş Geçirme.
  'y_zincir': _pack(
    'Kardeş',
    locked: const {'itbarak'},
    pace: const StoryPace(0.6, 1.6),
    target: const StoryTarget(11, 3),
    seed: 2423,
    field: [
      _awake(Roster.itbarak),
      const UnitSetup(def: Roster.dagHani),
      const UnitSetup(def: Roster.kambar),
    ],
    enemies: [
      _itbarak(_yZincirScale, tier: 3),
      _itbarak(_yZincirSuruScale),
      _itbarak(_yZincirSuruScale),
    ],
    scenario: const [
      ScenarioEvent(
        id: 'kardesYikilir',
        when: UnitHpBelow('b0', 0.2),
        then: [
          ShowDialogue('Kardeş sırtüstü yıkıldı'),
          EndBattle(winner: Side.a),
        ],
      ),
    ],
  ),
  // Tepegöz 2: onun adıyla haraç toplayan, ağaç boyu arçura. Töz: Haraç.
  'y_harac': _boss(
    'Boyalı göz',
    locked: const {'tepegoz'},
    pace: const StoryPace(0.45, 1.6),
    target: const StoryTarget(8, 2),
    seed: 2424,
    boss: UnitSetup(
      def: Roster.arcura,
      ownedTier: 2,
      startTier: 2,
      baseStats: Roster.arcura.baseStats.scaled(_yHaracScale),
    ),
    field: [
      _awake(Roster.tepegoz),
      const UnitSetup(def: Roster.tulpar),
      const UnitSetup(def: Roster.kambar),
    ],
    scenario: const [
      ScenarioEvent(
        id: 'boyaAkar',
        when: UnitHpBelow('b0', 0.2),
        then: [
          ShowDialogue('Boyalı göz aktı, sahte dev küçülüyor'),
          EndBattle(winner: Side.a),
        ],
      ),
    ],
  ),
  // Yelbeğen 1: dağın içinden çıkan dev. Yelbeğen'in kaybettiği her baş
  // yanındakileri öfkelendirir; kendisi düşerse kaybedilir.
  'y_bas': _boss(
    'Dağın devi',
    guests: const {'yelbegen'},
    absent: const {'bozkurt'},
    pace: const StoryPace(0.35, 2),
    target: const StoryTarget(14, 4),
    tankFirst: false,
    seed: 2425,
    boss: UnitSetup(
      def: Roster.tepegoz,
      ownedTier: 3,
      startTier: 3,
      baseStats: Roster.tepegoz.baseStats.scaled(_yBasScale),
    ),
    field: const [
      UnitSetup(
        def: Roster.yelbegen,
        id: 'a_yelbegen',
        ownedTier: 3,
        startTier: 3,
        hpRatio: 0.85,
      ),
      UnitSetup(def: Roster.dagHani),
      UnitSetup(def: Roster.kambar),
    ],
    scenario: const [
      ScenarioEvent(
        id: 'yelbegenDustu',
        when: UnitIsDead('a_yelbegen'),
        then: [
          ShowDialogue('Yelbeğen\'in son başı da düştü'),
          EndBattle(winner: Side.b),
        ],
      ),
    ],
  ),
  // Bozkurt 1: yıllar önce Kaf Dağı'nda, adsız kurt ile babanın bağ kurduğu
  // Hüma (delikanlı daha doğmamıştır).
  'y_kaf': _pack(
    'Itbaraklar',
    openTeam: false,
    guests: const {'bozkurt', 'huma'},
    pace: const StoryPace(0.5, 1),
    target: const StoryTarget(14, 4),
    seed: 2426,
    field: const [
      UnitSetup(def: Roster.bozkurt, id: 'a_bozkurt'),
      UnitSetup(def: Roster.huma, id: 'a_huma'),
    ],
    enemies: [for (var i = 0; i < 3; i++) _itbarak(_yKafScale)],
    enemyBench: [_itbarak(_yKafScale)],
    scenario: const [
      ScenarioEvent(
        id: 'kurtDustu',
        when: UnitIsDead('a_bozkurt'),
        then: [
          ShowDialogue('Kurt düştü'),
          EndBattle(winner: Side.b),
        ],
      ),
    ],
  ),
  // Merküt 2: düşen kutu fener edinen iki yanık arçura. Töz: Kut Taşıyan.
  'y_isik': _pack(
    'Yanık arçuralar',
    locked: const {'merkut', 'kambar'},
    pace: const StoryPace(0.6, 1.6),
    target: const StoryTarget(8, 2),
    seed: 2427,
    field: [
      _awake(Roster.merkut),
      const UnitSetup(def: Roster.kambar),
      const UnitSetup(def: Roster.tulpar),
    ],
    enemies: [
      for (var i = 0; i < 2; i++)
        UnitSetup(
          def: Roster.arcura,
          baseStats: Roster.arcura.baseStats.scaled(_yIsikScale),
        ),
    ],
  ),
  // Şahmeran 2: vezirin iki yılan kartalı; Şahmeran düşerse kaybedilir.
  // Töz: İlk Su.
  'y_ilksu': _pack(
    'Yılan kartalları',
    locked: const {'sahmeran'},
    pace: const StoryPace(0.45, 1.8),
    target: const StoryTarget(10, 3),
    seed: 2428,
    field: [
      _awake(Roster.sahmeran),
      const UnitSetup(def: Roster.dagHani),
      const UnitSetup(def: Roster.kambar),
    ],
    enemies: [
      for (var i = 0; i < 2; i++)
        UnitSetup(
          def: Roster.merkut,
          baseStats: Roster.merkut.baseStats.scaled(_yIlkSuScale),
        ),
    ],
    scenario: [
      const ScenarioEvent(
        id: 'sahmeranDustu',
        when: UnitIsDead('a_sahmeran'),
        then: [
          ShowDialogue('Şahmeran düştü'),
          EndBattle(winner: Side.b),
        ],
      ),
    ],
  ),
  // Bayanay 2: gözünden vurulmuş, acıdan kör arçura; yarısına inince
  // demir düşer. Delikanlı orada değil. Töz: Av İzi.
  'y_yarim': _pack(
    'Kör arçura',
    openTeam: false,
    locked: const {'bayanay', 'arcura'},
    pace: const StoryPace(0.7, 1),
    target: const StoryTarget(10, 3),
    seed: 2429,
    field: [
      _awake(Roster.bayanay),
      const UnitSetup(def: Roster.arcura),
    ],
    enemies: [
      UnitSetup(
        def: Roster.arcura,
        ownedTier: 3,
        startTier: 3,
        baseStats: Roster.arcura.baseStats.scaled(_yYarimScale),
      ),
    ],
    scenario: [
      const ScenarioEvent(
        id: 'demirDuser',
        when: UnitHpBelow('b0', 0.4),
        then: [
          ShowDialogue('Demir yerinden çıktı, dev duruldu'),
          EndBattle(winner: Side.a),
        ],
      ),
    ],
  ),
  // Yalçuk 2: saçısı unutulmuş, savunması kalın dağ. Töz: Hilal Boynuz.
  'y_hilal': _pack(
    'Küsen dağ',
    locked: const {'yalcuk'},
    absent: const {'dagHani'},
    pace: const StoryPace(0.35, 1.9),
    target: const StoryTarget(11, 3),
    seed: 2430,
    field: [
      _awake(Roster.yalcuk),
      const UnitSetup(def: Roster.kambar),
      const UnitSetup(def: Roster.tulpar),
    ],
    enemies: [
      UnitSetup(
        def: Roster.dagHani,
        ownedTier: 2,
        startTier: 2,
        baseStats: Roster.dagHani.baseStats.scaled(_yHilalScale),
      ),
    ],
    scenario: [
      const ScenarioEvent(
        id: 'kabukYarilir',
        when: UnitHpBelow('b0', 0.25),
        then: [
          ShowDialogue('Dağın kabuğu yarıldı'),
          EndBattle(winner: Side.a),
        ],
      ),
    ],
  ),
  // Abra 2: kapıda bıraktığı kendi derisi. Töz: Girdap.
  'y_gomlek': _pack(
    'Boş gömlek',
    locked: const {'abra'},
    pace: const StoryPace(0.4, 1.8),
    target: const StoryTarget(11, 3),
    seed: 2431,
    field: [
      _awake(Roster.abra),
      const UnitSetup(def: Roster.kambar),
      const UnitSetup(def: Roster.tulpar),
    ],
    enemies: [
      UnitSetup(
        def: Roster.abra,
        ownedTier: 2,
        startTier: 2,
        baseStats: Roster.abra.baseStats.scaled(_yGomlekScale),
      ),
    ],
    scenario: [
      const ScenarioEvent(
        id: 'gomlekBosalir',
        when: UnitHpBelow('b0', 0.2),
        then: [
          ShowDialogue('Gömleğin içindeki deniz boşaldı'),
          EndBattle(winner: Side.a),
        ],
      ),
    ],
  ),
  // Talay Han 2: kayıkları ateşle çağıran dev; Kambar yaralı başlar.
  // Talay Han düşerse kaybedilir. Töz: Gelgit.
  'y_med': _pack(
    'Fener devi',
    locked: const {'talayHan', 'kambar'},
    absent: const {'tepegoz'},
    pace: const StoryPace(0.4, 1.8),
    target: const StoryTarget(11, 3),
    seed: 2432,
    field: [
      _awake(Roster.talayHan),
      const UnitSetup(def: Roster.kambar, hpRatio: 0.6),
      const UnitSetup(def: Roster.tulpar),
    ],
    enemies: [
      UnitSetup(
        def: Roster.tepegoz,
        ownedTier: 2,
        startTier: 2,
        baseStats: Roster.tepegoz.baseStats.scaled(_yMedScale),
      ),
    ],
    scenario: [
      const ScenarioEvent(
        id: 'talayHanDustu',
        when: UnitIsDead('a_talayHan'),
        then: [
          ShowDialogue('Talay Han düştü'),
          EndBattle(winner: Side.b),
        ],
      ),
      const ScenarioEvent(
        id: 'fenerDuser',
        when: UnitHpBelow('b0', 0.2),
        then: [
          ShowDialogue('Devin feneri kuma düştü'),
          EndBattle(winner: Side.a),
        ],
      ),
    ],
  ),
  // Yutpa 2: kara kamın muskalı aygırı. Muskalar 1., 3., 5. turda
  // parlar; Bir Lokma hepsini siler. Töz: Bir Lokma.
  'y_muska': _pack(
    'Muskalı aygır',
    locked: const {'yutpa', 'kambar'},
    pace: const StoryPace(0.42, 1.4),
    target: const StoryTarget(11, 3),
    seed: 2433,
    field: [
      _awake(Roster.yutpa),
      const UnitSetup(def: Roster.kambar),
      const UnitSetup(def: Roster.abra),
    ],
    enemies: [
      UnitSetup(
        def: Roster.kambar,
        ownedTier: 2,
        startTier: 2,
        baseStats: Roster.kambar.baseStats.scaled(_yMuskaScale),
      ),
    ],
    scenario: [
      const ScenarioEvent(
        id: 'muska1',
        when: RoundReached(1),
        then: [
          ShowDialogue('Muskalar parlıyor: aygır sert vuruyor, az yaralanıyor'),
          AddStatus('b0', StatusKind.attackBuff, 0.3, 99, source: 'muska'),
          AddStatus('b0', StatusKind.damageReduction, 0.3, 99, source: 'muska'),
        ],
      ),
      const ScenarioEvent(
        id: 'muska3',
        when: RoundReached(3),
        then: [
          ShowDialogue('Muskalar parlıyor: aygır sert vuruyor, az yaralanıyor'),
          AddStatus('b0', StatusKind.attackBuff, 0.3, 99, source: 'muska'),
          AddStatus('b0', StatusKind.damageReduction, 0.3, 99, source: 'muska'),
        ],
      ),
      const ScenarioEvent(
        id: 'muska5',
        when: RoundReached(5),
        then: [
          ShowDialogue('Muskalar parlıyor: aygır sert vuruyor, az yaralanıyor'),
          AddStatus('b0', StatusKind.attackBuff, 0.3, 99, source: 'muska'),
          AddStatus('b0', StatusKind.damageReduction, 0.3, 99, source: 'muska'),
        ],
      ),
      const ScenarioEvent(
        id: 'sonKese',
        when: UnitHpBelow('b0', 0.2),
        then: [
          ShowDialogue('Son muska da koptu'),
          EndBattle(winner: Side.a),
        ],
      ),
    ],
  ),
  // Al Karısı 2: ciğeri dereye götüren kara albastı. Al Karısı düşerse
  // kaybedilir. Töz: Ciğer Çalma.
  'y_ciger': _pack(
    'Kara albastı',
    locked: const {'alKarisi'},
    pace: const StoryPace(0.55, 1.8),
    target: const StoryTarget(11, 3),
    seed: 2434,
    field: [
      _awake(Roster.alKarisi),
      const UnitSetup(def: Roster.dagHani),
      const UnitSetup(def: Roster.kambar),
    ],
    enemies: [
      UnitSetup(
        def: Roster.alKarisi,
        ownedTier: 3,
        startTier: 3,
        baseStats: Roster.alKarisi.baseStats.scaled(_yCigerScale),
      ),
    ],
    scenario: [
      const ScenarioEvent(
        id: 'alKarisiDustu',
        when: UnitIsDead('a_alKarisi'),
        then: [
          ShowDialogue('Al Karısı düştü, ciğer suya değdi'),
          EndBattle(winner: Side.b),
        ],
      ),
    ],
  ),
  // Yelbeğen 2: uyuyan başlara inen kuzgunlar. Yelbeğen düşerse
  // kaybedilir. Töz: Yedi Ağız.
  'y_nobet': _pack(
    'Kuzgunlar',
    locked: const {'yelbegen'},
    pace: const StoryPace(0.5, 1.6),
    target: const StoryTarget(14, 4),
    tankFirst: false,
    seed: 2435,
    field: [
      _awake(Roster.yelbegen, tier: 3),
      const UnitSetup(def: Roster.dagHani),
      const UnitSetup(def: Roster.kambar),
    ],
    enemies: [
      for (var i = 0; i < 3; i++)
        UnitSetup(
          def: Roster.merkut,
          baseStats: Roster.merkut.baseStats.scaled(_yNobetScale),
        ),
    ],
    scenario: [
      const ScenarioEvent(
        id: 'yelbegenDustu',
        when: UnitIsDead('a_yelbegen'),
        then: [
          ShowDialogue('Son baş da kapandı'),
          EndBattle(winner: Side.b),
        ],
      ),
    ],
  ),
  // Bozkurt 2: çukuru saran üç arçura, yaralı kurt ile babanın Hüma'sı.
  // Töz: Uluma.
  'y_uluma': _pack(
    'Arçuralar',
    openTeam: false,
    guests: const {'bozkurt', 'huma'},
    pace: const StoryPace(0.5, 1),
    target: const StoryTarget(14, 4),
    seed: 2436,
    field: [
      _awake(Roster.bozkurt, hpRatio: 0.6),
      const UnitSetup(def: Roster.huma, id: 'a_huma'),
    ],
    enemies: [
      for (var i = 0; i < 3; i++)
        UnitSetup(
          def: Roster.arcura,
          baseStats: Roster.arcura.baseStats.scaled(_yUlumaScale),
        ),
    ],
    scenario: [
      const ScenarioEvent(
        id: 'bozkurtDustu',
        when: UnitIsDead('a_bozkurt'),
        then: [
          ShowDialogue('Kurt düştü'),
          EndBattle(winner: Side.b),
        ],
      ),
    ],
  ),
  // Dağ Hanı 3: taş yağdıran boran devi. Dağ Hanı çökerse altındakiler
  // kalır. Töz: Dağın Sığınağı.
  'y_cati': _pack(
    'Boran devi',
    locked: const {'dagHani'},
    absent: const {'tepegoz'},
    pace: const StoryPace(0.45, 1.9),
    target: const StoryTarget(12, 4),
    seed: 2437,
    field: [
      _awake(Roster.dagHani, tier: 3),
      const UnitSetup(def: Roster.kambar),
      const UnitSetup(def: Roster.tulpar),
    ],
    enemies: [
      UnitSetup(
        def: Roster.tepegoz,
        ownedTier: 3,
        startTier: 3,
        baseStats: Roster.tepegoz.baseStats.scaled(_yCatiScale),
      ),
    ],
    scenario: [
      const ScenarioEvent(
        id: 'dagHaniDustu',
        when: UnitIsDead('a_dagHani'),
        then: [
          ShowDialogue('Dağ Hanı çöktü'),
          EndBattle(winner: Side.b),
        ],
      ),
      const ScenarioEvent(
        id: 'devDagilir',
        when: UnitHpBelow('b0', 0.2),
        then: [
          ShowDialogue('Boran devi kara dağıldı'),
          EndBattle(winner: Side.a),
        ],
      ),
    ],
  ),
  // Tepegöz 3: mağaranın ağzına gelen üç atlı. Tepegöz düşerse mağara
  // açılır. Töz: Mağara Ağzı.
  'y_agiz': _pack(
    'Kuğu avcıları',
    locked: const {'tepegoz'},
    pace: const StoryPace(0.26, 2.2),
    target: const StoryTarget(12, 4),
    tankFirst: false,
    seed: 2438,
    field: [
      _awake(Roster.tepegoz, tier: 3),
      const UnitSetup(def: Roster.tulpar),
      const UnitSetup(def: Roster.arcura),
    ],
    enemies: [
      for (var i = 0; i < 3; i++)
        UnitSetup(
          def: Roster.kambar,
          baseStats: Roster.kambar.baseStats.scaled(_yAgizScale),
        ),
    ],
    scenario: [
      const ScenarioEvent(
        id: 'tepegozDustu',
        when: UnitIsDead('a_tepegoz'),
        then: [
          ShowDialogue('Tepegöz düştü, mağaranın ağzı açıldı'),
          EndBattle(winner: Side.b),
        ],
      ),
    ],
  ),
  // Hüma 3: keçeyi bırakmayan iki kardeş. Töz: Başa Konan Gölge.
  'y_kurultay': _pack(
    'İki kardeş',
    locked: const {'huma'},
    absent: const {'tepegoz'},
    pace: const StoryPace(0.5, 1.7),
    target: const StoryTarget(12, 4),
    seed: 2439,
    field: [
      _awake(Roster.huma, tier: 3),
      const UnitSetup(def: Roster.dagHani),
      const UnitSetup(def: Roster.tulpar),
    ],
    enemies: [
      UnitSetup(
        def: Roster.tepegoz,
        baseStats: Roster.tepegoz.baseStats.scaled(_yKurultayScale),
      ),
      UnitSetup(
        def: Roster.kambar,
        baseStats: Roster.kambar.baseStats.scaled(_yKurultayScale),
      ),
    ],
  ),
  // Merküt 3: yağmuru yutmuş, pulları kalın bulut ejderi. Töz: Gökten
  // Dalış (savunma tanımaz).
  'y_dalis': _pack(
    'Bulut ejderi',
    locked: const {'merkut'},
    absent: const {'yutpa'},
    pace: const StoryPace(0.45, 1.6),
    target: const StoryTarget(12, 4),
    seed: 2440,
    field: [
      _awake(Roster.merkut, tier: 3),
      const UnitSetup(def: Roster.dagHani),
      const UnitSetup(def: Roster.kambar),
    ],
    enemies: [
      UnitSetup(
        def: Roster.yutpa,
        ownedTier: 3,
        startTier: 3,
        baseStats: Roster.yutpa.baseStats.scaled(_yDalisScale),
      ),
    ],
    scenario: [
      const ScenarioEvent(
        id: 'pullarKalin',
        when: RoundReached(1),
        then: [
          AddStatus('b0', StatusKind.defenseBuff, 1, 99, source: 'pullarKalin'),
        ],
      ),
      const ScenarioEvent(
        id: 'ejderYarilir',
        when: UnitHpBelow('b0', 0.2),
        then: [
          ShowDialogue('Ejder yarıldı, yağmur boşaldı'),
          EndBattle(winner: Side.a),
        ],
      ),
    ],
  ),
  // Şahmeran 3: kâseyi isteyen pehlivan; Şahmeran düşerse kaybedilir.
  // Töz: İkinci Su.
  'y_ikincisu': _pack(
    'Beyin pehlivanı',
    locked: const {'sahmeran'},
    absent: const {'tepegoz'},
    pace: const StoryPace(0.45, 2.7),
    target: const StoryTarget(12, 4),
    seed: 2441,
    field: [
      _awake(Roster.sahmeran, tier: 3),
      const UnitSetup(def: Roster.kambar, hpRatio: 0.7),
      const UnitSetup(def: Roster.dagHani),
    ],
    enemies: [
      UnitSetup(
        def: Roster.tepegoz,
        baseStats: Roster.tepegoz.baseStats.scaled(_yIkinciSuScale),
      ),
    ],
    scenario: [
      const ScenarioEvent(
        id: 'sahmeranDustu',
        when: UnitIsDead('a_sahmeran'),
        then: [
          ShowDialogue('Şahmeran düştü'),
          EndBattle(winner: Side.b),
        ],
      ),
      const ScenarioEvent(
        id: 'pehlivanOturur',
        when: UnitHpBelow('b0', 0.2),
        then: [
          ShowDialogue('Pehlivan soluk soluğa yere oturdu'),
          EndBattle(winner: Side.a),
        ],
      ),
    ],
  ),
  // Bayanay 3: son avını isteyen kocamış kurt; Bayanay tek başına.
  // Töz: Son Ok.
  'y_sonok': _pack(
    'Kocamış kurt',
    openTeam: false,
    locked: const {'bayanay'},
    pace: const StoryPace(0.6, 1),
    target: const StoryTarget(12, 4),
    seed: 2442,
    field: [_awake(Roster.bayanay, tier: 3)],
    enemies: [
      UnitSetup(
        def: Roster.bozkurt,
        ownedTier: 2,
        startTier: 2,
        baseStats: Roster.bozkurt.baseStats.scaled(_ySonOkScale),
      ),
    ],
  ),
  // Tulpar 3: başı ve gagası olan yangın. Tulpar düşerse kız düşer.
  // Töz: Binicisini Kurtarır.
  'y_binici': _pack(
    'Bozkır yangını',
    locked: const {'tulpar'},
    absent: const {'semruk'},
    pace: const StoryPace(0.45, 1.8),
    target: const StoryTarget(15, 5),
    tankFirst: false,
    seed: 2443,
    field: [
      _awake(Roster.tulpar, tier: 3, hpRatio: 0.7),
      const UnitSetup(def: Roster.dagHani),
      const UnitSetup(def: Roster.kambar),
    ],
    enemies: [
      UnitSetup(
        def: Roster.semruk,
        ownedTier: 2,
        startTier: 2,
        baseStats: Roster.semruk.baseStats.scaled(_yBiniciScale),
      ),
    ],
    scenario: [
      const ScenarioEvent(
        id: 'tulparDustu',
        when: UnitIsDead('a_tulpar'),
        then: [
          ShowDialogue('Tulpar düştü'),
          EndBattle(winner: Side.b),
        ],
      ),
      const ScenarioEvent(
        id: 'yanginCekilir',
        when: UnitHpBelow('b0', 0.2),
        then: [
          ShowDialogue('Yangın geri çekilir'),
          EndBattle(winner: Side.a),
        ],
      ),
    ],
  ),
  // Abra 3: oğlanı karanlığa çeken eşik itleri; geridekileri dip
  // akıntısı öne getirir. Töz: Dip Akıntısı.
  'y_dip': _pack(
    'Eşik itleri',
    locked: const {'abra'},
    pace: const StoryPace(0.5, 1.6),
    target: const StoryTarget(14, 4),
    seed: 2444,
    field: [
      _awake(Roster.abra, tier: 3),
      const UnitSetup(def: Roster.kambar),
      const UnitSetup(def: Roster.tulpar),
    ],
    enemies: [for (var i = 0; i < 3; i++) _itbarak(_yDipScale)],
    enemyBench: [_itbarak(_yDipScale), _itbarak(_yDipScale)],
  ),
  // Semruk 3: yarığın dibindeki kör ejder. Köz bir kez yanar. Töz:
  // Yeraltından Taşıma.
  'y_tasima': _pack(
    'Kör ejder',
    locked: const {'semruk'},
    absent: const {'abra'},
    pace: const StoryPace(0.4, 1.8),
    target: const StoryTarget(14, 4),
    seed: 2445,
    field: [
      _awake(Roster.semruk, tier: 3),
      const UnitSetup(def: Roster.dagHani),
      const UnitSetup(def: Roster.kambar),
    ],
    enemies: [
      UnitSetup(
        def: Roster.abra,
        ownedTier: 3,
        startTier: 3,
        baseStats: Roster.abra.baseStats.scaled(_yTasimaScale),
      ),
    ],
    scenario: [
      const ScenarioEvent(
        id: 'semrukDustu',
        when: AllOf([UnitReborn('a_semruk'), UnitIsDead('a_semruk')]),
        then: [
          ShowDialogue('Semruk\'un közü söndü'),
          EndBattle(winner: Side.b),
        ],
      ),
      const ScenarioEvent(
        id: 'ejderCekilir',
        when: UnitHpBelow('b0', 0.2),
        then: [
          ShowDialogue('Kör ejder karanlığa çekildi'),
          EndBattle(winner: Side.a),
        ],
      ),
    ],
  ),
  // Talay Han 3: gölü döven iki kırbaççı. Talay Han düşerse sırtının
  // ardındaki çocuk açıkta kalır. Töz: Kabaran Deniz.
  'y_kirbac': _pack(
    'Kırbaççılar',
    locked: const {'talayHan'},
    absent: const {'tepegoz'},
    pace: const StoryPace(0.4, 1.9),
    target: const StoryTarget(12, 4),
    seed: 2446,
    field: [
      _awake(Roster.talayHan, tier: 3),
      const UnitSetup(def: Roster.dagHani),
      const UnitSetup(def: Roster.tulpar),
    ],
    enemies: [
      for (var i = 0; i < 2; i++)
        UnitSetup(
          def: Roster.tepegoz,
          baseStats: Roster.tepegoz.baseStats.scaled(_yKirbacScale),
        ),
    ],
    scenario: [
      const ScenarioEvent(
        id: 'talayHanDustu',
        when: UnitIsDead('a_talayHan'),
        then: [
          ShowDialogue('Talay Han düştü'),
          EndBattle(winner: Side.b),
        ],
      ),
    ],
  ),
  // Yutpa 3: güneşi arkasına alan okçular. Töz: Gün Tutulması.
  'y_tutulma': _pack(
    'Akıncı okçular',
    locked: const {'yutpa'},
    absent: const {'bayanay'},
    pace: const StoryPace(0.45, 1.8),
    target: const StoryTarget(12, 4),
    seed: 2447,
    field: [
      _awake(Roster.yutpa, tier: 3),
      const UnitSetup(def: Roster.dagHani),
      const UnitSetup(def: Roster.tulpar),
    ],
    enemies: [
      for (var i = 0; i < 3; i++)
        UnitSetup(
          def: Roster.bayanay,
          baseStats: Roster.bayanay.baseStats.scaled(_yTutulmaScale),
        ),
    ],
  ),
  // Yalçuk 3: yataktan yatağa geçen iki humma; dostlar yaralı girer.
  // Töz: Ay Işığı.
  'y_ayisigi': _pack(
    'Kara humma',
    locked: const {'yalcuk'},
    absent: const {'alKarisi'},
    pace: const StoryPace(0.45, 1.8),
    target: const StoryTarget(12, 4),
    seed: 2448,
    field: [
      _awake(Roster.yalcuk, tier: 3),
      const UnitSetup(def: Roster.dagHani, hpRatio: 0.7),
      const UnitSetup(def: Roster.kambar, hpRatio: 0.7),
    ],
    enemies: [
      for (var i = 0; i < 2; i++)
        UnitSetup(
          def: Roster.alKarisi,
          baseStats: Roster.alKarisi.baseStats.scaled(_yAyIsigiScale),
        ),
    ],
  ),
  // Al Karısı 3: ordugâhın üç gece nöbetçisi; yalnız Al Karısı ile
  // Tulpar. Töz: Gece Binişi.
  'y_binis': _pack(
    'Gece nöbetçileri',
    openTeam: false,
    locked: const {'alKarisi', 'tulpar'},
    pace: const StoryPace(0.35, 1.2),
    target: const StoryTarget(12, 4),
    seed: 2449,
    field: [
      _awake(Roster.alKarisi, tier: 3),
      const UnitSetup(def: Roster.tulpar),
    ],
    enemies: [
      for (var i = 0; i < 3; i++)
        UnitSetup(
          def: Roster.kambar,
          baseStats: Roster.kambar.baseStats.scaled(_yBinisScale),
        ),
    ],
  ),
  // Yelbeğen 3: kayınbabanın boynuzlu bekçisi. Töz: Yeniden Biten Baş.
  'y_baslik': _pack(
    'Boynuzlu bekçi',
    locked: const {'yelbegen'},
    absent: const {'kambar'},
    pace: const StoryPace(0.45, 1.8),
    target: const StoryTarget(12, 4),
    seed: 2450,
    field: [
      _awake(Roster.yelbegen, tier: 3, hpRatio: 0.7),
      const UnitSetup(def: Roster.dagHani),
      const UnitSetup(def: Roster.tulpar),
    ],
    enemies: [
      UnitSetup(
        def: Roster.kambar,
        ownedTier: 3,
        startTier: 3,
        baseStats: Roster.kambar.baseStats.scaled(_yBaslikScale),
      ),
    ],
    scenario: [
      const ScenarioEvent(
        id: 'bekciKacar',
        when: UnitHpBelow('b0', 0.2),
        then: [
          ShowDialogue('Bekçi kalkanını bırakıp kaçtı'),
          EndBattle(winner: Side.a),
        ],
      ),
    ],
  ),
  // Kambar 3: zincirden doğan üç demir gölge. Töz: Yılkı Akını.
  'y_yilki': _pack(
    'Demir gölgeler',
    locked: const {'kambar', 'tulpar'},
    absent: const {'arcura'},
    pace: const StoryPace(0.45, 1.8),
    target: const StoryTarget(12, 4),
    seed: 2451,
    field: [
      _awake(Roster.kambar, tier: 3),
      const UnitSetup(def: Roster.tulpar),
      const UnitSetup(def: Roster.dagHani),
    ],
    enemies: [
      for (var i = 0; i < 3; i++)
        UnitSetup(
          def: Roster.arcura,
          ownedTier: 2,
          startTier: 2,
          baseStats: Roster.arcura.baseStats.scaled(_yYilkiScale),
        ),
    ],
  ),
  // Arçura 3: Gökbörü'yü tanıyan yaşlı arçura. Töz: Gıdıklama.
  'y_gidik': _pack(
    'Yaşlı arçura',
    guests: const {'bozkurt'},
    locked: const {'arcura'},
    pace: const StoryPace(0.75, 1.3),
    target: const StoryTarget(12, 4),
    seed: 2452,
    field: [
      _awake(Roster.arcura, tier: 3),
      const UnitSetup(
        def: Roster.bozkurt,
        id: 'a_bozkurt',
        ownedTier: 3,
        startTier: 3,
        hpRatio: 0.7,
      ),
      const UnitSetup(def: Roster.kambar),
    ],
    enemies: [
      UnitSetup(
        def: Roster.arcura,
        ownedTier: 3,
        startTier: 3,
        baseStats: Roster.arcura.baseStats.scaled(_yGidikScale),
      ),
    ],
    scenario: [
      const ScenarioEvent(
        id: 'yasliGuler',
        when: UnitHpBelow('b0', 0.2),
        then: [
          ShowDialogue('Yaşlı arçura gülmekten yere oturdu'),
          EndBattle(winner: Side.a),
        ],
      ),
    ],
  ),
  // Itbarak 3: kardeşi zincire vuran yağmacılar. Töz: Sürü Saldırısı.
  'y_suru': _pack(
    'Yağmacılar',
    guests: const {'bozkurt'},
    locked: const {'itbarak'},
    absent: const {'kambar'},
    pace: const StoryPace(0.45, 1.8),
    target: const StoryTarget(12, 4),
    seed: 2453,
    field: [
      _awake(Roster.itbarak, tier: 3),
      const UnitSetup(
        def: Roster.bozkurt,
        id: 'a_bozkurt',
        ownedTier: 3,
        startTier: 3,
      ),
      const UnitSetup(def: Roster.dagHani),
    ],
    enemies: [
      for (var i = 0; i < 3; i++)
        UnitSetup(
          def: Roster.kambar,
          baseStats: Roster.kambar.baseStats.scaled(_ySuruScale),
        ),
    ],
  ),
  // Bozkurt 3: çocuğun göğsündeki yek ile iki gölge; yalnız kurt ile
  // babanın Hüma'sı. Töz: Börü Yüreği.
  'y_boru': _pack(
    'Yek',
    openTeam: false,
    guests: const {'bozkurt', 'huma'},
    pace: const StoryPace(0.5, 1.2),
    target: const StoryTarget(14, 4),
    seed: 2454,
    field: [
      _awake(Roster.bozkurt, tier: 3),
      const UnitSetup(def: Roster.huma, id: 'a_huma'),
    ],
    enemies: [
      UnitSetup(
        def: Roster.alKarisi,
        ownedTier: 2,
        startTier: 2,
        baseStats: Roster.alKarisi.baseStats.scaled(_yBoruScale),
      ),
      for (var i = 0; i < 2; i++)
        UnitSetup(
          def: Roster.alKarisi,
          baseStats: Roster.alKarisi.baseStats.scaled(_yBoruScale),
        ),
    ],
    scenario: [
      const ScenarioEvent(
        id: 'bozkurtDustu',
        when: UnitIsDead('a_bozkurt'),
        then: [
          ShowDialogue('Kurt düştü'),
          EndBattle(winner: Side.b),
        ],
      ),
    ],
  ),
};

/// Tek düşmanlı hikaye savaşı: oyuncu kadrosu [field] + [bench], rakipte
/// yalnız [boss].
StoryBattleDef _boss(
  String botName, {
  StoryPace pace = const StoryPace(),
  bool heavy = true,
  bool openTeam = true,
  required StoryTarget target,
  Set<String> guests = const {},
  Set<String> locked = const {},
  Set<String> absent = const {},
  required int seed,
  required UnitSetup boss,
  required List<UnitSetup> field,
  List<UnitSetup> bench = const [],
  List<ScenarioEvent> scenario = const [],
  BotDifficulty difficulty = BotDifficulty.acemi,
  bool tankFirst = true,
}) => StoryBattleDef(
  pace: pace,
  heavy: heavy,
  openTeam: openTeam,
  tankFirst: tankFirst,
  botName: botName,
  target: target,
  guests: guests,
  locked: locked,
  absent: {...absent, boss.def.id},
  difficulty: difficulty,
  scene: () => BattleSetup(
    mode: BattleMode.practice,
    seed: seed,
    firstSide: Side.a,
    a: SideSetup(field: field, bench: bench, miracles: const {}),
    b: SideSetup(field: [boss], bench: const [], miracles: const {}),
    scenario: scenario,
  ),
);

/// Sürü savaşı: oyuncu kadrosu [field] + [bench], rakipte [enemies] +
/// [enemyBench].
StoryBattleDef _pack(
  String botName, {
  StoryPace pace = const StoryPace(),
  int? legacySeed,
  bool heavy = true,
  bool openTeam = true,
  bool tankFirst = true,
  required StoryTarget target,
  Set<String> guests = const {},
  Set<String> locked = const {},
  Set<String> absent = const {},
  required int seed,
  required List<UnitSetup> field,
  List<UnitSetup> bench = const [],
  required List<UnitSetup> enemies,
  List<UnitSetup> enemyBench = const [],
  List<ScenarioEvent> scenario = const [],
}) => StoryBattleDef(
  pace: pace,
  legacySeed: legacySeed,
  heavy: heavy,
  openTeam: openTeam,
  tankFirst: tankFirst,
  botName: botName,
  target: target,
  guests: guests,
  locked: locked,
  absent: absent,
  scene: () => BattleSetup(
    mode: BattleMode.practice,
    seed: seed,
    firstSide: Side.a,
    a: SideSetup(field: field, bench: bench, miracles: const {}),
    b: SideSetup(field: enemies, bench: enemyBench, miracles: const {}),
    scenario: scenario,
  ),
);

/// Töz'ü anlatılan kahraman: savaşa o Töz'ün kademesiyle girer. Kademeyi
/// oyuncuya bölümün bitişi açar; daha yüksek kademesi varsa o geçerlidir.
UnitSetup _awake(HeroDef h, {int tier = 2, double hpRatio = 1}) => UnitSetup(
  def: h,
  id: 'a_${h.id}',
  ownedTier: tier,
  startTier: tier,
  hpRatio: hpRatio,
);

UnitSetup _itbarak(double scale, {int tier = 1}) => UnitSetup(
  def: Roster.itbarak,
  ownedTier: tier,
  startTier: tier,
  baseStats: Roster.itbarak.baseStats.scaled(scale),
);

/// Vadinin ağzında Tarkan'ın kahramanları (S3 B6): 3. kademe, büyütülmüş.
UnitSetup _tarkans(HeroDef h) => UnitSetup(
  def: h,
  ownedTier: 3,
  startTier: 3,
  baseStats: h.baseStats.scaled(_b3VadiScale),
);

/// Metin yedi başlı der; yedi baş yalnız 3. kademededir.
UnitSetup _yelbegen(double scale) => UnitSetup(
  def: Roster.yelbegen,
  ownedTier: 3,
  startTier: 3,
  baseStats: Roster.yelbegen.baseStats.scaled(scale),
);

/// Sahne ölçekleri; asıl uzunluk ve sertlik [StoryBattleDef.pace] iledir.
/// Denge (bot-bot benzetimiyle, ekip savaşın [StoryBattleDef.target]
/// gelişimindeyken; test/story_battles_test.dart).
const double _sahmeranScale = 2.9;
const double _p4ItbarakScale = 0.82;
const double _b1ArcuraScale = 1.37;
const double _b1BayanayScale = 2.22;
const double _b1KambarScale = 2.55;
const double _b1TepegozScale = 1.96;
const double _b1YutpaScale = 2.41;
const double _b1EsikScale = 1.02;
const double _b1AlKarisiScale = 2.71;
const double _b2KapiScale = 1.18;
const double _b2ObaScale = 0.97;
const double _b2YelbegenKapiScale = 0.98;
const double _b2YelbegenKapiItbarakScale = 1.14;
const double _b2HumaScale = 1.34;
const double _b2YelbegenObaScale = 1.05;
const double _b2YelbegenObaItbarakScale = 1.11;
const double _b2SahmeranScale = 0.87;
const double _b2YolScale = 0.84;
const double _b2YolItbarakScale = 0.91;
const double _b1ErlikScale = 1.21;
const double _b2AlbastiScale = 1.99;
const double _b3AbraScale = 6.0;
const double _b3GecitScale = 1.47;
const double _b3GecitItbarakScale = 1.12;
const double _b3YagmaciScale = 1.25;
const double _b3VadiScale = 1.6;
const double _b3DemirScale = 2.08;
const double _b3DemirItbarakScale = 1.386;
const double _b3ErlikScale = 1.32;
const double _yBayanayScale = 2.86;
const double _yTulparScale = 4.05;
const double _yYankiScale = 1.52;
const double _yYutpaScale = 3.0;
const double _yKardesScale = 1.2;
const double _yItbarakScale = 0.8;
const double _yTalayScale = 2.9;
const double _yBeyScale = 1.02;
const double _yMerkutScale = 2.4;
const double _yOguzScale = 0.95;
const double _yIzScale = 2.4;
const double _yPayScale = 0.36;
const double _yCigScale = 1.4;
const double _yCigItbarakScale = 0.5;
const double _yEvScale = 1.0;
const double _yDavulScale = 1.12;
const double _yLokmaScale = 3.0;
const double _yOrguScale = 2.5;
const double _yKemendScale = 1.6;
const double _yKisrakScale = 1.4;
const double _yIgneScale = 1.42;
const double _yKirkScale = 2.1;
const double _yDolunayScale = 1.4;
const double _yBogazScale = 1.4;
const double _yZincirScale = 1.85;
const double _yZincirSuruScale = 0.95;
const double _yHaracScale = 3.6;
const double _yBasScale = 1.4;
const double _yKafScale = 1.3;
const double _yIsikScale = 1.6;
const double _yIlkSuScale = 2.0;
const double _yYarimScale = 1.6;
const double _yHilalScale = 2.6;
const double _yGomlekScale = 3.3;
const double _yMedScale = 1.9;
const double _yMuskaScale = 2.8;
const double _yCigerScale = 2.3;
const double _yNobetScale = 1.85;
const double _yUlumaScale = 0.95;
const double _yCatiScale = 1.75;
const double _yAgizScale = 2.3;
const double _yKurultayScale = 1.8;
const double _yDalisScale = 2.4;
const double _yIkinciSuScale = 3.6;
const double _ySonOkScale = 1.4;
const double _yBiniciScale = 2.2;
const double _yDipScale = 1.2;
const double _yTasimaScale = 2.6;
const double _yKirbacScale = 1.55;
const double _yTutulmaScale = 1.9;
const double _yAyIsigiScale = 2.3;
const double _yBinisScale = 1.3;
const double _yBaslikScale = 2.1;
const double _yYilkiScale = 1.15;
const double _yGidikScale = 1.9;
const double _ySuruScale = 1.85;
const double _yBoruScale = 0.62;
