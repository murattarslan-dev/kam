import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:kam_core/kam_core.dart' show StoryTeam, maxedUnit;
import 'package:kam_engine/kam_engine.dart';

import '../app/audio/sfx.dart';
import '../app/heroes/hero_catalog.dart';
import '../app/heroes/hero_bond.dart';
import '../app/heroes/hero_health.dart';
import '../app/heroes/hero_progress.dart';
import '../app/heroes/hero_xp.dart';
import '../app/server/battle_room.dart';
import '../app/story/miracle_unlocks.dart';
import '../app/widgets/parchment.dart';
import '../app/theme.dart';
import '../app/ui_assets.dart';
import '../app/widgets/kam_widgets.dart';
import '../app/widgets/nine_slice.dart';
import 'arena/sprites.dart';
import 'badges.dart';
import 'battle_hud.dart';
import 'battle_screen.dart';
import 'bot_profiles.dart';
import 'hero_info_sheet.dart';
import 'heroes.dart';
import 'texts.dart';
import '../app/l10n/tx.dart';
import '../app/analytics/play_log.dart';

enum Opponent { bot, hotseat }

enum FirstMove { me, rival, random }

/// PvP takım seçimi: dostluk ganimetsizdir (tam can), meydan okuma
/// ve sıralama savaşı ganimetli (kalan canla). [world]/[worldTired]: Üç
/// Dünya (tam canla / Bozkır'da kalan canla). [story]: hikaye savaşı.
enum PvpPick {
  none,
  friendly,
  challenge,
  tournament,
  ranked,
  world,
  worldTired,
  story,
  boss,
}

class SetupScreen extends StatefulWidget {
  const SetupScreen({
    super.key,
    this.practice = false,
    this.pvp = PvpPick.none,
    this.allow,
    this.initial = const [],
    this.story,
    this.maxed = false,
    this.onMaxed,
  });

  /// Tam gelişmiş kadro (Murat 23 Ara): bütün kahramanlardan seçilir,
  /// hepsi 3. kademe, 50. seviye, tam yıldız. Açılıştaki hali.
  final bool maxed;

  /// Verilirse oyuncu kadroyu burada seçer (dostluk daveti) ve seçim
  /// bildirilir; hazırlık maçında seçenek her zaman vardır.
  final ValueChanged<bool>? onMaxed;

  /// Önceden seçili takım (son kullanılan).
  final List<String> initial;

  /// Hikaye savaşı: senaryonun kahramanları kilitli, kalan yerler seçimlik.
  final StoryTeam? story;

  /// Turnuva kısıtı (takım/element): yalnız uyan kahramanlar listelenir.
  final bool Function(HeroDef def)? allow;

  /// Çevrimiçi rakibe takım seçimi: yalnız kendi (sahip olunan)
  /// kahramanların seçilir, "Hazırım" seçilen kimlikleri döndürür.
  final PvpPick pvp;

  /// Hazırlık maçı: rakip her zaman bot; oyuncu botun kişiliğini, takımını,
  /// kademesini ve seviyesini ayarlar. Savaş XP, uyum ve cana dokunmaz;
  /// oyuncunun kahramanları tam canla girer.
  final bool practice;

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  final _picks = <Side, List<String>>{Side.a: [], Side.b: []};
  Side _editing = Side.a;
  Opponent _opponent = Opponent.bot;
  FirstMove _first = FirstMove.me;

  /// Hazırlık maçında rakibin kişiliği, sahip kademesi (0 = senin en
  /// yükseğin) ve seviyesi.
  BotChoice _bot = BotChoice.fallback;
  int _rivalTierSetting = 0;
  int _rivalLevel = 1;
  static const _levelSteps = [1, 10, 20, 30, 40, 50];

  bool get _practice => widget.practice;
  bool get _pvpPick => widget.pvp != PvpPick.none;

  /// Senin tarafın tam gelişmiş kahramanlarla mı.
  late bool _maxed = widget.maxed;

  /// Kadro seçimi görünür mü (rakip kurulurken gizli).
  bool get _canChooseRoster =>
      widget.onMaxed != null || (_practice && _editing == Side.a);

  void _setMaxed(bool v) {
    if (_maxed == v) return;
    Sfx.instance.play(SfxSound.kartSec);
    setState(() {
      _maxed = v;
      // Kendi kadrona dönünce sahip olmadıkların takımdan çıkar.
      if (!v) {
        _picks[Side.a]!.removeWhere((id) => !HeroProgress.owns(id));
      }
      // Hazırlıkta rakip de denk başlar; oyuncu sonra değiştirebilir.
      if (_practice) {
        _rivalTierSetting = v ? 3 : 0;
        _rivalLevel = v ? _levelSteps.last : 1;
      }
    });
    widget.onMaxed?.call(v);
  }

  /// Izgaradaki kahramanlar: oyuncunun kendi kadrosunda yalnız sahip
  /// olunanlar (turnuvada kısıta uyanlar), tam gelişmiş kadroda ve rakipte
  /// hepsi. Rastgele de buradan seçer.
  List<SandboxHero> _gridOf(Side side) => side == Side.a && !_maxed
      ? [
          for (final h in sandboxHeroes)
            if (HeroProgress.owns(h.def.id) &&
                (widget.story?.choices.contains(h.def.id) ?? true) &&
                (widget.allow?.call(h.def) ?? true))
              h,
        ]
      : sandboxHeroes;

  List<SandboxHero> get _grid => _gridOf(_editing);

  /// PvP: seçilen kahraman kimliklerini döndürür (ilk 3 saha, sonraki 2
  /// yedek); kurulumu PvP tarafı kurar.
  void _pickDone() =>
      Navigator.of(context).pop(List<String>.of(_picks[Side.a]!));
  Timer? _hpTimer;
  final _rnd = Random();

  List<String> get _current => _picks[_editing]!;

  /// Doldurulabilecek yer sayısı.
  int get _places => widget.story?.places ?? 5;

  /// Dizilimdeki beş yer (ilk üçü saha).
  List<String?> get _slots =>
      widget.story?.slots(_current) ??
      [for (var i = 0; i < 5; i++) i < _current.length ? _current[i] : null];

  /// Arkası dönük (özellikleri görünen) kartlar; oyuncu karşılaştırma
  /// yapabilsin diye birden çok kart açık kalabilir (Murat 19 Ara).
  final Set<String> _flipped = {};

  @override
  void initState() {
    super.initState();
    // Kahraman görsellerinin listesi (kartlar ve dizilim yuvaları için).
    SpriteBank.init().then((_) {
      if (mounted) setState(() {});
    });
    // Oyuncunun kahraman gelişimi: seviye, kam kapısı, uyum, can.
    HeroProgress.loadAll().then((_) {
      HeroBond.instance.ensure(sandboxHeroes.map((h) => h.def.id));
      if (mounted) setState(() {});
    });
    HeroProgress.listenable.addListener(_onProgress);
    if (_pvpPick) {
      final ids = {for (final h in _grid) h.def.id};
      _picks[Side.a]!.addAll(widget.initial.where(ids.contains).take(_places));
    }
    if (_practice) {
      _opponent = Opponent.bot;
      BotChoice.load().then((c) {
        if (mounted) setState(() => _bot = c);
      });
    }
    // Canlar saniyede 25 dolar: kartlardaki can çubuğu canlı görünsün.
    _hpTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _hpTimer?.cancel();
    HeroProgress.listenable.removeListener(_onProgress);
    super.dispose();
  }

  void _onProgress() {
    if (mounted) setState(() {});
  }

  /// Oyuncu tarafı (Side.a) gelişimiyle (seviye, uyum, kalan can) girer;
  /// rakip (bot ya da aynı telefondaki 2. oyuncu) 1. seviye, tam canla.
  UnitSetup _unit(Side side, String id) {
    final def = currentDef(id);
    if (side == Side.a) {
      if (_maxed) return maxedUnit(def);
      final u = HeroProgress.unitSetup(def);
      if (!_practice) return u;
      // Hazırlıkta can harcanmaz: herkes tam canla girer.
      return UnitSetup(
        def: def,
        ownedTier: u.ownedTier,
        baseStats: u.baseStats,
        disobeyChance: u.disobeyChance,
      );
    }
    if (_practice) {
      return UnitSetup(
        def: def,
        ownedTier: _rivalTierSetting == 0 ? _rivalTier() : _rivalTierSetting,
        baseStats: def.baseStats.scaled(levelStatFactor(_rivalLevel)),
      );
    }
    return UnitSetup(def: def, ownedTier: _rivalTier());
  }

  /// "Kendi" modunda rakip, oyuncunun seçtiği kahramanların en yüksek
  /// kademesiyle girer (denk rakip).
  int _rivalTier() {
    var t = 1;
    for (final id in _picks[Side.a]!) {
      final o = HeroProgress.ownedTier(id);
      if (o > t) t = o;
    }
    return t;
  }

  void _toggle(String id) {
    Sfx.instance.play(SfxSound.kartSec);
    setState(() {
      if (_current.contains(id)) {
        _current.remove(id);
      } else if (_current.length < _places) {
        _current.add(id);
      }
    });
  }

  /// Sahip olunan kahramanları kristalle tam cana doldurmanın bedeli:
  /// dolacak can kadar (Murat 19 Ara).
  List<HeroDef> get _ownedDefs => [
    for (final h in sandboxHeroes)
      if (HeroProgress.owns(h.def.id)) h.def,
  ];

  int _healCost() => HeroHealth.instance.healCost(_ownedDefs);

  Future<void> _healAll() async {
    final cost = _healCost();
    if (cost == 0) return;
    final messenger = ScaffoldMessenger.of(context);
    // Bedeli sunucu hesaplar ve düşer (Murat 20 Ara).
    final ok = await HeroHealth.instance.fillWithCrystals(
      _ownedDefs.map((h) => h.id),
    );
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        parchmentSnack(
          ok
              ? tx(
                  'Canlar doldu (−$cost kristal)',
                  'Health refilled (−$cost crystals)',
                )
              : tx(
                  'Yetersiz kristal ($cost gerekli)',
                  'Not enough crystals ($cost needed)',
                ),
        ),
      );
  }

  /// Kahramanın pasifi ve Töz'leri; değerler savaşa gireceği kademeye göre.
  void _showInfo(String id) {
    Sfx.instance.play(SfxSound.kartSec);
    showHeroInfoSheet(
      context,
      currentDef(id),
      tier: _unit(_editing, id).ownedTier,
    );
  }

  void _remove(String id) {
    Sfx.instance.play(SfxSound.kartSec);
    setState(() => _current.remove(id));
  }

  void _randomize(Side side) {
    final ids = [for (final h in _gridOf(side)) h.def.id]..shuffle(_rnd);
    setState(() => _picks[side] = ids.take(_places).toList());
  }

  Future<void> _start() async {
    if (_picks[Side.b]!.isEmpty) _randomize(Side.b);
    if (_practice) {
      // Hazırlık maçı sunucuda kurulur ve oynanır (Murat 20 Ara): kendi
      // tarafın sunucudaki gelişiminle, bot sunucuda oynar.
      final room = await BattleRoom.start({
        'kind': 'practice',
        'team': _picks[Side.a]!,
        'rival': _picks[Side.b]!,
        'rivalTier': _rivalTierSetting,
        'rivalLevel': _rivalLevel,
        'maxed': _maxed,
        'first': switch (_first) {
          FirstMove.me => 'a',
          FirstMove.rival => 'b',
          FirstMove.random => 'random',
        },
        'bot': _bot.personality.toJson(),
        'difficulty': _bot.difficulty.name,
      });
      if (!mounted) return;
      if (room == null) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            parchmentSnack(
              tx(
                'Savaş sunucuda açılamadı',
                'Could not open the battle on the server',
              ),
            ),
          );
        return;
      }
      await Navigator.of(context).push(
        MaterialPageRoute(
          settings: const Seen('savas'),
          builder: (_) => BattleScreen(
            setup: room.setup,
            room: room,
            vsBot: true,
            bot: _bot.personality,
            botDifficulty: _bot.difficulty,
            botName: _bot.name,
            practice: true,
          ),
        ),
      );
      return;
    }
    SideSetup build(Side side, List<String> ids) => SideSetup(
      field: [for (final id in ids.take(3)) _unit(side, id)],
      bench: [for (final id in ids.skip(3)) _unit(side, id)],
      miracles: unlockedMiracles(),
    );
    final first = switch (_first) {
      FirstMove.me => Side.a,
      FirstMove.rival => Side.b,
      FirstMove.random => _rnd.nextBool() ? Side.a : Side.b,
    };
    final setup = BattleSetup(
      mode: _practice ? BattleMode.practice : BattleMode.friendly,
      seed: _rnd.nextInt(1 << 31),
      firstSide: first,
      a: build(Side.a, _picks[Side.a]!),
      b: build(Side.b, _picks[Side.b]!),
    );
    Navigator.of(context).push(
      MaterialPageRoute(
        settings: const Seen('savas'),
        builder: (_) => BattleScreen(
          setup: setup,
          vsBot: _opponent == Opponent.bot,
          bot: _bot.personality,
          botDifficulty: _bot.difficulty,
          botName: _practice ? _bot.name : tx('Kara Atlı', 'Black Rider'),
          practice: _practice,
        ),
      ),
    );
  }

  /// Kişilik penceresi; seçim saklanır (bir sonraki hazırlıkta hatırlanır).
  Future<void> _pickBot() async {
    final c = await showBotPicker(context, _bot);
    if (c == null || !mounted) return;
    setState(() => _bot = c);
    unawaited(c.save());
  }

  @override
  Widget build(BuildContext context) {
    final slots = _slots;
    final canStart =
        (widget.story == null
            ? _picks[Side.a]!.isNotEmpty
            : widget.story!.lineup(_picks[Side.a]!) != null) &&
        (_opponent == Opponent.bot || _picks[Side.b]!.isNotEmpty);
    final canPop = Navigator.of(context).canPop();
    return Scaffold(
      backgroundColor: KamColors.leatherDeep,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Ritüel alanı, koyulaştırılmış: kartlar öne çıksın.
          const Opacity(
            opacity: 0.55,
            child: KamBackdrop(asset: UiAsset.heroDetailBackground),
          ),
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                _header(canPop),
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: Column(
                      children: [
                        // Yatay telefonda yer dar: iki seçim tek satırda.
                        if (_practice &&
                            _canChooseRoster &&
                            MediaQuery.sizeOf(context).height < 480)
                          Row(
                            children: [
                              Expanded(child: _sideTabs()),
                              Expanded(child: _rosterTabs()),
                            ],
                          )
                        else ...[
                          if (!_pvpPick) _sideTabs(),
                          if (_canChooseRoster) _rosterTabs(),
                        ],
                        _lineup(),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 2, 16, 4),
                          child: Text(
                            widget.story != null
                                ? tx(
                                    'Kilitliler hikayenin parçası, kalan yerler '
                                        'senin · çift dokun: takıma al',
                                    'Locked heroes are part of the story, the '
                                        'rest is yours · double tap: add',
                                  )
                                : tx(
                                    'Dokun: özellikler · çift dokun: takıma al · '
                                        'ilk 3 sahaya, sonraki 2 yedeğe'
                                        '${_editing == Side.b && _opponent == Opponent.bot ? ' · boş bırakırsan rakip rastgele seçilir' : ''}',
                                    'Tap: details · double tap: add to team · '
                                        'first 3 to the field, next 2 to the bench'
                                        '${_editing == Side.b && _opponent == Opponent.bot ? ' · leave it empty for a random rival' : ''}',
                                  ),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: KamColors.boneDim,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: _grid.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              tx(
                                'Bu savaşa girebilecek kahramanın yok. Hikayede '
                                    'ilerledikçe ekibine kahramanlar katılır.',
                                'You have no hero for this battle yet. Heroes join '
                                    'your team as you play the story.',
                              ),
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: KamColors.boneDim),
                            ),
                          ),
                        )
                      : GridView.builder(
                          padding: const EdgeInsets.fromLTRB(10, 6, 10, 12),
                          gridDelegate:
                              SliverGridDelegateWithMaxCrossAxisExtent(
                                maxCrossAxisExtent: 128,
                                childAspectRatio: 1 / HeroFrameCard.ratio,
                                crossAxisSpacing: 8,
                                mainAxisSpacing: 10,
                              ),
                          itemCount: _grid.length,
                          itemBuilder: (context, i) {
                            final h = _grid[i];
                            final order = _current.contains(h.def.id)
                                ? slots.indexOf(h.def.id)
                                : -1;
                            return _HeroPickCard(
                              hero: h,
                              def: currentDef(h.def.id),
                              edited: heroDefOverrides.containsKey(h.def.id),
                              order: order,
                              mine: _editing == Side.a,
                              maxed: _maxed && _editing == Side.a,
                              flipped: _flipped.contains(h.def.id),
                              // Tek dokunuş kartı çevirir, çift dokunuş takıma
                              // alır/çıkarır (Murat 19 Ara).
                              onTap: () {
                                Sfx.instance.play(SfxSound.kartSec);
                                setState(
                                  () => _flipped.contains(h.def.id)
                                      ? _flipped.remove(h.def.id)
                                      : _flipped.add(h.def.id),
                                );
                              },
                              onDoubleTap: () => _toggle(h.def.id),
                              onInfo: () => _showInfo(h.def.id),
                            );
                          },
                        ),
                ),
                _bottomPanel(canStart),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Üst şerit: savaşın deri/kilim şeridi, geri ve rastgele butonları.
  Widget _header(bool canPop) {
    final row = Row(
      children: [
        if (canPop)
          const KamBackButton(size: 38)
        else
          const SizedBox(width: 38),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    switch (widget.pvp) {
                      PvpPick.friendly => tx('DOSTLUK MAÇI', 'FRIENDLY MATCH'),
                      PvpPick.challenge => tx('MEYDAN OKUMA', 'CHALLENGE'),
                      PvpPick.tournament => tx(
                        'TURNUVA TAKIMI',
                        'TOURNAMENT TEAM',
                      ),
                      PvpPick.world ||
                      PvpPick.worldTired => tx('ÜÇ DÜNYA', 'THREE WORLDS'),
                      PvpPick.ranked => tx('SIRALAMA SAVAŞI', 'RANKED BATTLE'),
                      PvpPick.story => tx('HİKAYE SAVAŞI', 'STORY BATTLE'),
                      PvpPick.boss => tx('ERLİK\'İN KAPISI', 'ERLIK\'S GATE'),
                      PvpPick.none =>
                        widget.practice
                            ? tx('HAZIRLIK MAÇI', 'PRACTICE MATCH')
                            : tx('SAVAŞ HAZIRLIĞI', 'BATTLE PREP'),
                    },
                    style: const TextStyle(
                      fontFamily: KamFonts.title,
                      fontWeight: FontWeight.w900,
                      fontSize: 18,
                      letterSpacing: 2,
                      color: KamColors.gold,
                      shadows: [Shadow(blurRadius: 6, color: Colors.black)],
                    ),
                  ),
                ),
                Text(
                  switch (widget.pvp) {
                    PvpPick.friendly when _maxed => tx(
                      'Takımını kur · iki taraf da 3. kademe, 50. seviye',
                      'Build your team · both sides at tier 3, level 50',
                    ),
                    PvpPick.friendly => tx(
                      'Takımını kur · ganimet yok, herkes tam canla',
                      'Build your team · no spoils, everyone at full health',
                    ),
                    PvpPick.challenge || PvpPick.ranked => tx(
                      'Takımını kur · kalan canla girersin, ganimet ×1,5',
                      'Build your team · you fight with remaining health, spoils ×1.5',
                    ),
                    PvpPick.tournament => tx(
                      'Turnuva takımın · kopyan da bununla savaşır, herkes tam canla',
                      'Your tournament team · your copy fights with it too, everyone at full health',
                    ),
                    PvpPick.world || PvpPick.story || PvpPick.boss => tx(
                      'Takımını kur · herkes tam canla',
                      'Build your team · everyone at full health',
                    ),
                    PvpPick.worldTired => tx(
                      'Takımını kur · kalan canla girersin',
                      'Build your team · you fight with remaining health',
                    ),
                    PvpPick.none =>
                      widget.practice
                          ? tx(
                              'Rakibini kur · XP, uyum ve can etkilenmez',
                              'Set up your rival · XP, harmony and health are not affected',
                            )
                          : tx(
                              'Test savaşı · takımını kur',
                              'Test battle · build your team',
                            ),
                  },
                  style: const TextStyle(
                    fontFamily: KamFonts.title,
                    fontSize: 11,
                    color: KamColors.boneDim,
                  ),
                ),
              ],
            ),
          ),
        ),
        HudSquare(
          tooltip: tx('Rastgele takım', 'Random team'),
          height: 38,
          onTap: () {
            Sfx.instance.play(SfxSound.kartSec);
            _randomize(_editing);
          },
          child: const SlotIcon(
            UiAsset.iconRandom,
            Icons.casino,
            size: 24,
            color: Hud.gold,
          ),
        ),
      ],
    );
    if (!UiAssets.instance.has(UiAsset.battleTopBar)) {
      return Padding(padding: const EdgeInsets.all(10), child: row);
    }
    return SizedBox(
      height: 76,
      child: NineSlice(
        UiAsset.battleTopBar,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
          child: row,
        ),
      ),
    );
  }

  /// Seçenek sekmesi: savaşın Töz butonu çerçeveleri; seçili olan parlar.
  Widget _tabRow(List<(String, bool, VoidCallback)> tabs) {
    Widget tab(String label, bool on, VoidCallback onTap) {
      final text = Text(
        label,
        maxLines: 1,
        style: TextStyle(
          fontFamily: KamFonts.title,
          fontWeight: FontWeight.w900,
          fontSize: 12.5,
          letterSpacing: 1,
          color: on ? Hud.gold : Hud.boneDim,
          shadows: const [Shadow(blurRadius: 4, color: Colors.black)],
        ),
      );
      final asset = on ? UiAsset.tozButtonGlow : UiAsset.tozButtonNormal;
      return Expanded(
        child: GestureDetector(
          onTap: onTap,
          child: SizedBox(
            height: 42,
            child: UiAssets.instance.has(asset)
                ? NineSlice(
                    asset,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Center(
                        child: FittedBox(fit: BoxFit.scaleDown, child: text),
                      ),
                    ),
                  )
                : DecoratedBox(
                    decoration: BoxDecoration(
                      color: on ? Hud.gold : Hud.leatherMid,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Hud.bronze, width: 2),
                    ),
                    child: Center(child: text),
                  ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Row(
        children: [
          for (final (i, (label, on, onTap)) in tabs.indexed) ...[
            if (i > 0) const SizedBox(width: 8),
            tab(label, on, onTap),
          ],
        ],
      ),
    );
  }

  /// "Senin takımın / Rakip" seçimi.
  Widget _sideTabs() {
    (String, bool, VoidCallback) tab(Side side, String label) => (
      '$label  ${_picks[side]!.length}/5',
      _editing == side,
      () => setState(() => _editing = side),
    );
    return _tabRow([
      tab(Side.a, tx('SENİN TAKIMIN', 'YOUR TEAM')),
      tab(Side.b, tx('RAKİP', 'RIVAL')),
    ]);
  }

  /// Kadro seçimi: kendi gelişimiyle ya da tam gelişmiş kahramanlar.
  Widget _rosterTabs() => _tabRow([
    (tx('KENDİ KADROM', 'MY HEROES'), !_maxed, () => _setMaxed(false)),
    (tx('TAM GELİŞMİŞ', 'FULLY GROWN'), _maxed, () => _setMaxed(true)),
  ]);

  /// Seçilen dizilim: 3 saha + 2 yedek yuvası (savaşın yedek yuvası
  /// çerçeveleri). Dolu yuvaya dokununca kahraman çıkar.
  Widget _lineup() {
    final slots = _slots;
    Widget slot(int i) {
      final id = slots[i];
      final locked = id != null && (widget.story?.fixed.contains(id) ?? false);
      final frame =
          uiImage(
            id == null ? UiAsset.benchSlotResting : UiAsset.benchSlotNormal,
            cacheWidth: 200,
          ) ??
          DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Hud.bronze, width: 2),
            ),
          );
      final art = id == null ? null : _artOf(id);
      return GestureDetector(
        onTap: id == null
            ? null
            : locked
            ? () => _showInfo(id)
            : () => _remove(id),
        child: SizedBox.square(
          dimension: 54,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (art != null)
                Padding(
                  padding: const EdgeInsets.all(7),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: ColoredBox(
                      color: teamColor(
                        currentDef(id!).team,
                      ).withValues(alpha: 0.35),
                      child: FocusedArt(art, focus: _focusOf(id), cache: 200),
                    ),
                  ),
                )
              else if (id != null)
                Center(
                  child: Text(
                    heroDisplayName(id).characters.first,
                    style: const TextStyle(
                      fontFamily: KamFonts.title,
                      fontWeight: FontWeight.w900,
                      fontSize: 20,
                      color: Hud.bone,
                    ),
                  ),
                ),
              Opacity(opacity: id == null ? 0.55 : 1, child: frame),
              if (locked)
                Align(
                  alignment: Alignment.bottomRight,
                  child: HudMark(
                    Icons.lock,
                    tooltip: tx(
                      'Bu savaşın hikayesinde var, çıkarılamaz',
                      'Part of this battle\'s story, cannot be removed',
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    }

    Widget group(String label, List<int> slots) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontFamily: KamFonts.title,
            fontWeight: FontWeight.w700,
            fontSize: 10.5,
            letterSpacing: 1.5,
            color: KamColors.gold,
          ),
        ),
        const SizedBox(height: 3),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final i in slots)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: slot(i),
              ),
          ],
        ),
      ],
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            group(tx('SAHA', 'FIELD'), const [0, 1, 2]),
            Container(
              width: 1.5,
              height: 46,
              margin: const EdgeInsets.symmetric(horizontal: 10),
              color: KamColors.bronze.withValues(alpha: 0.6),
            ),
            group(tx('YEDEK', 'BENCH'), const [3, 4]),
          ],
        ),
      ),
    );
  }

  /// Alt panel: savaşın deri paneli; seçenekler dokununca sırayla değişen
  /// bronz düğmeler, altta Kam'ın ana düğmesi.
  Widget _bottomPanel(bool canStart) {
    Widget option(String label, String value, VoidCallback next) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: HudSquare(
        tooltip: tx(
          '$label (değiştirmek için dokun)',
          '$label (tap to change)',
        ),
        height: 40,
        onTap: () {
          Sfx.instance.play(SfxSound.kartSec);
          setState(next);
        },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontFamily: KamFonts.title,
                fontSize: 9.5,
                color: Hud.boneDim,
              ),
            ),
            Text(
              value,
              style: const TextStyle(
                fontFamily: KamFonts.title,
                fontWeight: FontWeight.w900,
                fontSize: 11.5,
                color: Hud.gold,
              ),
            ),
          ],
        ),
      ),
    );
    T cycle<T>(List<T> values, T v) =>
        values[(values.indexOf(v) + 1) % values.length];
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: HudPanel(
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.pvp == PvpPick.challenge ||
                    widget.pvp == PvpPick.worldTired ||
                    widget.pvp == PvpPick.ranked)
                  () {
                    final cost = _healCost();
                    return option(
                      tx('CANLAR', 'HEALTH'),
                      cost == 0
                          ? tx('DOLU', 'FULL')
                          : tx('$cost KRİSTAL', '$cost CRYSTALS'),
                      _healAll,
                    );
                  }()
                else if (!_pvpPick)
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_practice) ...[
                          option(
                            tx('KİŞİLİK', 'PERSONALITY'),
                            kamUpper(context, _bot.name),
                            _pickBot,
                          ),
                          option(
                            tx('ZORLUK', 'DIFFICULTY'),
                            kamUpper(context, difficultyName(_bot.difficulty)),
                            () {
                              _bot = _bot.withDifficulty(
                                cycle(BotDifficulty.values, _bot.difficulty),
                              );
                              unawaited(_bot.save());
                            },
                          ),
                          option(
                            tx('RAKİP KADEME', 'RIVAL TIER'),
                            _rivalTierSetting == 0
                                ? tx('SENİNKİ', 'YOURS')
                                : tierRoman[_rivalTierSetting - 1],
                            () => _rivalTierSetting = cycle(const [
                              0,
                              1,
                              2,
                              3,
                            ], _rivalTierSetting),
                          ),
                          option(
                            tx('RAKİP SEVİYE', 'RIVAL LEVEL'),
                            '$_rivalLevel',
                            () => _rivalLevel = cycle(_levelSteps, _rivalLevel),
                          ),
                        ],
                        option(tx('İLK HAMLE', 'FIRST MOVE'), switch (_first) {
                          FirstMove.me => tx('SEN', 'YOU'),
                          FirstMove.rival => tx('RAKİP', 'RIVAL'),
                          FirstMove.random => tx('RASTGELE', 'RANDOM'),
                        }, () => _first = cycle(FirstMove.values, _first)),
                      ],
                    ),
                  ),
                const SizedBox(height: 8),
                KamButton(
                  label: _pvpPick && widget.story == null
                      ? tx('Hazırım', 'Ready')
                      : tx('Savaşa başla', 'Start battle'),
                  icon: Icons.flash_on,
                  asset: _pvpPick ? UiAsset.iconReady : UiAsset.iconBattle,
                  onPressed: !canStart
                      ? null
                      : _pvpPick
                      ? _pickDone
                      : _start,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Kartta gösterilecek kademe görseli: oyuncunun kahramanında sahip olunan
/// kademe (portresi kartta), rakipte 1. kademe.
String? _artOf(String id, {int tier = 1}) {
  for (var t = tier; t >= 1; t--) {
    final p = 'assets/ui/heroes/hero_${id}_$t.webp';
    if (SpriteBank.hasAsset(p)) return p;
  }
  return null;
}

CardFocus? _focusOf(String id) {
  for (final h in heroCatalog) {
    if (h.id == id) return h.cardFocus;
  }
  return null;
}

/// Seçim ızgarasındaki kart: savaşın ve Kahramanlar ekranının takım
/// çerçeveli kartı; seçilince altın parıltı ve üstte sıra mührü (1-3 saha,
/// Y yedek).
class _HeroPickCard extends StatelessWidget {
  const _HeroPickCard({
    required this.hero,
    required this.def,
    required this.edited,
    required this.order,
    required this.onTap,
    required this.onDoubleTap,
    required this.onInfo,
    this.mine = false,
    this.maxed = false,
    this.flipped = false,
  });

  /// Tam gelişmiş kadro: 3. kademe, 50. seviye; uyum ve can gösterilmez.
  final bool maxed;

  final SandboxHero hero;
  final HeroDef def;
  final bool edited;
  final int order;

  /// Oyuncunun tarafı: seviye, kademe, uyum ve can gösterilir.
  final bool mine;
  final VoidCallback onTap;
  final VoidCallback onDoubleTap;

  /// Köşedeki bilgi simgesi: pasif ve Töz'ler.
  final VoidCallback onInfo;

  /// Arkası dönük: kahramanın özellikleri görünür.
  final bool flipped;

  @override
  Widget build(BuildContext context) {
    final d = def;
    final selected = order >= 0;
    final card = GestureDetector(
      onTap: onTap,
      onDoubleTap: onDoubleTap,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: flipped ? pi : 0),
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeInOutCubic,
        builder: (context, a, _) {
          final back = a > pi / 2;
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.0015)
              ..rotateY(a),
            child: back
                ? Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.rotationY(pi),
                    child: _CardBack(
                      hero: hero,
                      def: d,
                      mine: mine,
                      maxed: maxed,
                      selected: selected,
                    ),
                  )
                : _front(context, d, selected),
          );
        },
      ),
    );
    // Simge kartın hareket alanının dışında: dokununca kart dönmez, çift
    // dokunuşu da beklemez.
    return LayoutBuilder(
      builder: (context, c) => Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(child: card),
          Positioned(
            // Önde portrenin alt köşesi; arkada statların üstüne binmesin
            // diye üst köşe.
            right: flipped ? -4 : c.maxWidth * 0.08,
            top: flipped ? -6 : null,
            bottom: flipped ? null : c.maxHeight * 0.19,
            child: HeroInfoButton(name: heroDisplayName(d.id), onTap: onInfo),
          ),
        ],
      ),
    );
  }

  Widget _front(BuildContext context, HeroDef d, bool selected) {
    final art = _artOf(
      d.id,
      tier: maxed
          ? 3
          : mine
          ? HeroProgress.ownedTier(d.id)
          : 1,
    );
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: Opacity(
            opacity: selected ? 1 : 0.92,
            child: HeroFrameCard(
              team: d.team,
              element: d.element,
              role: d.role,
              name: heroDisplayName(d.id),
              art: art,
              focus: art == _artOf(d.id) ? _focusOf(d.id) : null,
              subtitle: () {
                if (maxed) {
                  return tx(
                    'Sv ${XpRules.maxLevel} · ${tierRoman[2]}',
                    'Lv ${XpRules.maxLevel} · ${tierRoman[2]}',
                  );
                }
                if (!mine) {
                  final st = d.baseStats;
                  return tx(
                    'Can ${kamNum(st.hp)} · Sld ${kamNum(st.attack)}',
                    'HP ${kamNum(st.hp)} · Atk ${kamNum(st.attack)}',
                  );
                }
                final tier = tierRoman[HeroProgress.ownedTier(d.id) - 1];
                return tx(
                  'Sv ${HeroProgress.level(d.id)} · $tier · '
                      'Uyum ${HeroBond.instance.displayOf(d.id)}',
                  'Lv ${HeroProgress.level(d.id)} · $tier · '
                      'Harmony ${HeroBond.instance.displayOf(d.id)}',
                );
              }(),
              compact: true,
              glowColor: selected ? Hud.gold : null,
              strongGlow: selected,
              placeholder: Center(
                child: Text(
                  heroDisplayName(d.id).characters.first,
                  style: const TextStyle(
                    fontFamily: KamFonts.title,
                    fontWeight: FontWeight.w900,
                    fontSize: 34,
                    color: Hud.bone,
                  ),
                ),
              ),
            ),
          ),
        ),
        if (selected)
          Positioned(
            top: -6,
            left: 0,
            right: 0,
            child: Center(
              child: _OrderSeal(
                order < 3 ? '${order + 1}' : tx('Y', 'R'),
                field: order < 3,
              ),
            ),
          ),
        if (mine && !maxed)
          Positioned(left: 10, right: 10, bottom: 4, child: _HpBar(def: d)),
        if (edited)
          Positioned(
            right: 8,
            bottom: 52,
            child: HudMark(Icons.edit, tooltip: tx('Düzenlendi', 'Edited')),
          ),
      ],
    );
  }
}

/// Kartın arkası: takım çerçevesinde koyu zemin üstünde kahramanın
/// özellikleri (takım/element/rol, statlar, güç, pasif, Töz'ler).
class _CardBack extends StatelessWidget {
  const _CardBack({
    required this.hero,
    required this.def,
    required this.mine,
    required this.selected,
    this.maxed = false,
  });

  final bool maxed;

  final SandboxHero hero;
  final HeroDef def;
  final bool mine;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final d = def;
    HeroEntry? entry;
    for (final h in heroCatalog) {
      if (h.id == d.id) entry = h;
    }
    final own = mine && !maxed;
    final tier = maxed
        ? 3
        : own
        ? HeroProgress.ownedTier(d.id)
        : 1;
    final level = maxed
        ? XpRules.maxLevel
        : own
        ? HeroProgress.level(d.id)
        : 1;
    final bond = own ? HeroBond.instance.statFactorOf(d.id) : 1.0;
    final stars = maxed
        ? Rules.starsPerTier
        : own
        ? HeroProgress.bonusStars(d.id)
        : 0;
    final edited = heroDefOverrides.containsKey(d.id);
    final st = entry == null || edited
        ? d.baseStats
        : entry.stats(
            1,
            level: level,
            bond: bond,
            bonusStars: tier == 1 ? stars : 0,
          );
    final power = entry?.power(
      tier,
      level: level,
      bond: bond,
      bonusStars: stars,
    );
    final frame = uiImage(
      HeroFrameCard.frameAsset(d.team),
      fit: BoxFit.fill,
      cacheWidth: 400,
    );
    const small = TextStyle(
      fontFamily: KamFonts.title,
      fontSize: 10,
      color: KamColors.bone,
      height: 1.25,
    );
    const dim = TextStyle(
      fontFamily: KamFonts.title,
      fontSize: 9,
      color: KamColors.boneDim,
      height: 1.25,
    );
    Widget stat(String k, int v) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(width: 50, child: Text(k, style: dim)),
        SizedBox(
          width: 52,
          child: Text(kamNum(v), textAlign: TextAlign.right, style: small),
        ),
      ],
    );
    Widget info(String k, String v) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(width: 50, child: Text(k, style: dim)),
        SizedBox(
          width: 52,
          child: Text(v, textAlign: TextAlign.right, style: small),
        ),
      ],
    );

    return LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth;
        final h = c.maxHeight;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: w * 0.1,
              right: w * 0.1,
              top: h * 0.06,
              bottom: h * 0.06,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      teamColor(d.team).withValues(alpha: 0.45),
                      const Color(0xF2201209),
                      const Color(0xFF140B06),
                    ],
                  ),
                ),
              ),
            ),
            ?frame,
            Positioned(
              left: w * 0.15,
              right: w * 0.15,
              top: h * 0.1,
              bottom: h * 0.09,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: SizedBox(
                  width: 104,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        kamUpper(context, heroDisplayName(hero.def.id)),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        style: const TextStyle(
                          fontFamily: KamFonts.title,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                          color: KamColors.gold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          ElementBadge(d.element, size: 16),
                          const SizedBox(width: 4),
                          RoleBadge(d.role, size: 16),
                        ],
                      ),
                      const _BackRule(),
                      stat(tx('Can', 'Health'), st.hp),
                      stat(tx('Saldırı', 'Attack'), st.attack),
                      stat(tx('Savunma', 'Defense'), st.defense),
                      if (power != null) stat(tx('Güç', 'Power'), power),
                      // Murat 19 Ara: pasif/Töz yerine takım, element, rol.
                      const _BackRule(),
                      info(tx('Takım', 'Team'), teamName(d.team)),
                      info('Element', elementName(d.element)),
                      info(tx('Rol', 'Role'), roleName(d.role)),
                      const SizedBox(height: 4),
                      Text(
                        selected
                            ? tx('Çift dokun: çıkar', 'Double tap: remove')
                            : tx('Çift dokun: al', 'Double tap: add'),
                        textAlign: TextAlign.center,
                        style: dim.copyWith(color: KamColors.gold),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _BackRule extends StatelessWidget {
  const _BackRule();

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.symmetric(vertical: 4),
    height: 1,
    width: 80,
    color: KamColors.gold.withValues(alpha: 0.35),
  );
}

/// Sıra mührü: saha için köz, yedek için kemik renkli bronz kenarlı daire.
class _OrderSeal extends StatelessWidget {
  const _OrderSeal(this.text, {required this.field});

  final String text;
  final bool field;

  @override
  Widget build(BuildContext context) => Container(
    width: 26,
    height: 26,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: field ? const Color(0xFFB8402A) : const Color(0xFF3A2A1E),
      border: Border.all(color: const Color(0xFFE3B65C), width: 2),
      boxShadow: const [BoxShadow(color: Colors.black87, blurRadius: 6)],
    ),
    child: Text(
      text,
      style: const TextStyle(
        fontFamily: KamFonts.title,
        fontWeight: FontWeight.w900,
        fontSize: 13,
        color: Color(0xFFF3E6C8),
      ),
    ),
  );
}

/// Kartın altında savaş dışı can çubuğu (dolarken canlı).
class _HpBar extends StatelessWidget {
  const _HpBar({required this.def});

  final HeroDef def;

  @override
  Widget build(BuildContext context) {
    final max = HeroProgress.maxHp(def);
    final hp = HeroProgress.hp(def);
    final ratio = max == 0 ? 1.0 : hp / max;
    final full = hp >= max;
    return Tooltip(
      message: full
          ? tx('Can $hp/$max', 'Health $hp/$max')
          : tx(
              'Can $hp/$max · dolmasına '
                  '${HeroHealth.instance.timeToFull(def.id, max).inSeconds} sn',
              'Health $hp/$max · full in '
                  '${HeroHealth.instance.timeToFull(def.id, max).inSeconds} s',
            ),
      child: Container(
        height: 5,
        decoration: BoxDecoration(
          color: const Color(0xCC1A0F0A),
          borderRadius: BorderRadius.circular(3),
        ),
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: ratio.clamp(0.0, 1.0),
          child: Container(
            decoration: BoxDecoration(
              color: full ? const Color(0xFF6E9A3A) : KamColors.kilimRed,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        ),
      ),
    );
  }
}
