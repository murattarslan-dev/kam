import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:kam_engine/kam_engine.dart';

import '../app/audio/sfx.dart';
import '../app/heroes/hero_catalog.dart';
import '../app/heroes/hero_bond.dart';
import '../app/heroes/hero_health.dart';
import '../app/heroes/hero_progress.dart';
import '../app/heroes/hero_xp.dart';
import '../app/session.dart';
import '../app/story/story_progress.dart' show kamDebugTools;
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
import 'heroes.dart';
import 'texts.dart';

enum Opponent { bot, hotseat }

enum FirstMove { me, rival, random }

/// PvP takım seçimi: dostluk ganimetsizdir (tam can), meydan okuma
/// ganimetli (kalan canla).
enum PvpPick { none, friendly, challenge }

class SetupScreen extends StatefulWidget {
  const SetupScreen({
    super.key,
    this.practice = false,
    this.pvp = PvpPick.none,
  });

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

  /// Sahip olunan kademe: 0 = kendi gelişimi (kahraman + kam seviyesi),
  /// 1-3 = test için hepsini o kademeye zorla.
  int _tier = 0;

  /// Hazırlık maçında rakibin kişiliği, sahip kademesi (0 = senin en
  /// yükseğin) ve seviyesi.
  BotChoice _bot = BotChoice.fallback;
  int _rivalTierSetting = 0;
  int _rivalLevel = 1;
  static const _levelSteps = [1, 10, 20, 30, 40, 50];

  bool get _practice => widget.practice;
  bool get _pvpPick => widget.pvp != PvpPick.none;

  /// Izgaradaki kahramanlar: PvP'de yalnız sahip olunanlar.
  List<SandboxHero> get _grid => _pvpPick
      ? [
          for (final h in sandboxHeroes)
            if (HeroProgress.owns(h.def.id)) h,
        ]
      : sandboxHeroes;

  /// PvP: seçilen kahraman kimliklerini döndürür (ilk 3 saha, sonraki 2
  /// yedek); kurulumu PvP tarafı kurar.
  void _pickDone() =>
      Navigator.of(context).pop(List<String>.of(_picks[Side.a]!));
  Timer? _hpTimer;
  final _rnd = Random();

  List<String> get _current => _picks[_editing]!;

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
      final u = HeroProgress.unitSetup(
        def,
        tierOverride: _tier == 0 ? null : _tier,
      );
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
    if (_tier != 0) return _tier;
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
      } else if (_current.length < 5) {
        _current.add(id);
      }
    });
  }

  /// Sahip olunan kahramanları kristalle tam cana doldurmanın bedeli:
  /// dolacak can kadar (Murat 19 Ara).
  int _healCost() => HeroHealth.instance.healCost({
    for (final h in sandboxHeroes)
      if (HeroProgress.owns(h.def.id))
        h.def.id: HeroProgress.maxHp(currentDef(h.def.id)),
  });

  void _healAll() {
    final cost = _healCost();
    if (cost == 0) return;
    final messenger = ScaffoldMessenger.of(context);
    String msg;
    if (kamDebugTools) {
      // Test derlemesi: kristal satışı yok, doldurma ücretsiz.
      msg = 'Canlar doldu (test: $cost kristal ücretsiz)';
    } else {
      final session = context
          .getInheritedWidgetOfExactType<AppScope>()
          ?.notifier;
      if (session == null || !session.spendCrystals(cost)) {
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(parchmentSnack('Yetersiz kristal ($cost gerekli)'));
        return;
      }
      msg = 'Canlar doldu (−$cost kristal)';
    }
    HeroHealth.instance.fillAll();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(parchmentSnack(msg));
  }

  void _remove(String id) {
    Sfx.instance.play(SfxSound.kartSec);
    setState(() => _current.remove(id));
  }

  void _randomize(Side side) {
    final ids = sandboxHeroes.map((h) => h.def.id).toList()..shuffle(_rnd);
    setState(() => _picks[side] = ids.take(5).toList());
  }

  void _start() {
    if (_picks[Side.b]!.isEmpty) _randomize(Side.b);
    SideSetup build(Side side, List<String> ids) => SideSetup(
      field: [for (final id in ids.take(3)) _unit(side, id)],
      bench: [for (final id in ids.skip(3)) _unit(side, id)],
      miracles: MiracleId.values.toSet(),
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
        builder: (_) => BattleScreen(
          setup: setup,
          vsBot: _opponent == Opponent.bot,
          bot: _bot.personality,
          botDifficulty: _bot.difficulty,
          botName: _practice ? _bot.name : 'Kara Atlı',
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
    final canStart =
        _picks[Side.a]!.isNotEmpty &&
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
                        if (!_pvpPick) _sideTabs(),
                        _lineup(),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 2, 16, 4),
                          child: Text(
                            'Dokun: özellikler · çift dokun: takıma al · '
                            'ilk 3 sahaya, sonraki 2 yedeğe'
                            '${_editing == Side.b && _opponent == Opponent.bot ? ' · boş bırakırsan rakip rastgele seçilir' : ''}',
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
                  child: GridView.builder(
                    padding: const EdgeInsets.fromLTRB(10, 6, 10, 12),
                    gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 128,
                      childAspectRatio: 1 / HeroFrameCard.ratio,
                      crossAxisSpacing: 8,
                      mainAxisSpacing: 10,
                    ),
                    itemCount: _grid.length,
                    itemBuilder: (context, i) {
                      final h = _grid[i];
                      final order = _current.indexOf(h.def.id);
                      return _HeroPickCard(
                        hero: h,
                        def: currentDef(h.def.id),
                        edited: heroDefOverrides.containsKey(h.def.id),
                        order: order,
                        mine: _editing == Side.a,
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
          KamIconButton(
            asset: UiAsset.iconBack,
            icon: Icons.arrow_back,
            tooltip: 'Geri',
            size: 38,
            onPressed: () => Navigator.of(context).maybePop(),
          )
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
                      PvpPick.friendly => 'DOSTLUK MAÇI',
                      PvpPick.challenge => 'MEYDAN OKUMA',
                      PvpPick.none =>
                        widget.practice ? 'HAZIRLIK MAÇI' : 'SAVAŞ HAZIRLIĞI',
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
                    PvpPick.friendly =>
                      'Takımını kur · ganimet yok, herkes tam canla',
                    PvpPick.challenge =>
                      'Takımını kur · kalan canla girersin, ganimet ×1,5',
                    PvpPick.none =>
                      widget.practice
                          ? 'Rakibini kur · XP, uyum ve can etkilenmez'
                          : 'Test savaşı · takımını kur',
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
          tooltip: 'Rastgele takım',
          height: 38,
          onTap: () {
            Sfx.instance.play(SfxSound.kartSec);
            _randomize(_editing);
          },
          child: const Icon(Icons.casino, size: 20, color: Hud.gold),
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

  /// "Senin takımın / Rakip" seçimi: savaşın Töz butonu çerçeveleri;
  /// seçili olan parlar.
  Widget _sideTabs() {
    Widget tab(Side side, String label) {
      final on = _editing == side;
      final text = Text(
        '$label  ${_picks[side]!.length}/5',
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
          onTap: () => setState(() => _editing = side),
          child: SizedBox(
            height: 42,
            child: UiAssets.instance.has(asset)
                ? NineSlice(
                    asset,
                    child: Center(
                      child: FittedBox(fit: BoxFit.scaleDown, child: text),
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
          tab(Side.a, 'SENİN TAKIMIN'),
          const SizedBox(width: 8),
          tab(Side.b, 'RAKİP'),
        ],
      ),
    );
  }

  /// Seçilen dizilim: 3 saha + 2 yedek yuvası (savaşın yedek yuvası
  /// çerçeveleri). Dolu yuvaya dokununca kahraman çıkar.
  Widget _lineup() {
    Widget slot(int i) {
      final id = i < _current.length ? _current[i] : null;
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
        onTap: id == null ? null : () => _remove(id),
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
                    _nameOf(id).characters.first,
                    style: const TextStyle(
                      fontFamily: KamFonts.title,
                      fontWeight: FontWeight.w900,
                      fontSize: 20,
                      color: Hud.bone,
                    ),
                  ),
                ),
              Opacity(opacity: id == null ? 0.55 : 1, child: frame),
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
            group('SAHA', const [0, 1, 2]),
            Container(
              width: 1.5,
              height: 46,
              margin: const EdgeInsets.symmetric(horizontal: 10),
              color: KamColors.bronze.withValues(alpha: 0.6),
            ),
            group('YEDEK', const [3, 4]),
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
        tooltip: '$label (değiştirmek için dokun)',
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
                if (widget.pvp == PvpPick.challenge)
                  () {
                    final cost = _healCost();
                    return option(
                      'CANLAR',
                      cost == 0 ? 'DOLU' : '$cost KRİSTAL',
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
                            'KİŞİLİK',
                            kamUpper(context, _bot.name),
                            _pickBot,
                          ),
                          option(
                            'ZORLUK',
                            kamUpper(context, difficultyName(_bot.difficulty)),
                            () {
                              _bot = _bot.withDifficulty(
                                cycle(BotDifficulty.values, _bot.difficulty),
                              );
                              unawaited(_bot.save());
                            },
                          ),
                          option(
                            'RAKİP KADEME',
                            _rivalTierSetting == 0
                                ? 'SENİNKİ'
                                : tierRoman[_rivalTierSetting - 1],
                            () => _rivalTierSetting = cycle(const [
                              0,
                              1,
                              2,
                              3,
                            ], _rivalTierSetting),
                          ),
                          option(
                            'RAKİP SEVİYE',
                            '$_rivalLevel',
                            () => _rivalLevel = cycle(_levelSteps, _rivalLevel),
                          ),
                        ] else
                          option(
                            'RAKİP',
                            _opponent == Opponent.bot ? 'BOT' : 'AYNI TELEFON',
                            () => _opponent = cycle(Opponent.values, _opponent),
                          ),
                        option('İLK HAMLE', switch (_first) {
                          FirstMove.me => 'SEN',
                          FirstMove.rival => 'RAKİP',
                          FirstMove.random => 'RASTGELE',
                        }, () => _first = cycle(FirstMove.values, _first)),
                        if (!_practice) ...[
                          option(
                            'SAHİP KADEME',
                            _tier == 0 ? 'KENDİ' : tierRoman[_tier - 1],
                            () => _tier = cycle(const [0, 1, 2, 3], _tier),
                          ),
                          () {
                            final cost = _healCost();
                            return option(
                              'CANLAR',
                              cost == 0 ? 'DOLU' : '$cost KRİSTAL',
                              _healAll,
                            );
                          }(),
                        ],
                      ],
                    ),
                  ),
                const SizedBox(height: 8),
                KamButton(
                  label: _pvpPick ? 'Hazırım' : 'Savaşa başla',
                  icon: Icons.flash_on,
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

String _nameOf(String id) {
  for (final h in sandboxHeroes) {
    if (h.def.id == id) return h.name;
  }
  return id;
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
    this.mine = false,
    this.flipped = false,
  });

  final SandboxHero hero;
  final HeroDef def;
  final bool edited;
  final int order;

  /// Oyuncunun tarafı: seviye, kademe, uyum ve can gösterilir.
  final bool mine;
  final VoidCallback onTap;
  final VoidCallback onDoubleTap;

  /// Arkası dönük: kahramanın özellikleri görünür.
  final bool flipped;

  @override
  Widget build(BuildContext context) {
    final d = def;
    final selected = order >= 0;
    return GestureDetector(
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
                      selected: selected,
                    ),
                  )
                : _front(context, d, selected),
          );
        },
      ),
    );
  }

  Widget _front(BuildContext context, HeroDef d, bool selected) {
    final art = _artOf(d.id, tier: mine ? HeroProgress.ownedTier(d.id) : 1);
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
              name: hero.name,
              art: art,
              focus: art == _artOf(d.id) ? _focusOf(d.id) : null,
              subtitle: () {
                if (!mine) {
                  final st = d.baseStats;
                  return 'Can ${kamNum(st.hp)} · Sld ${kamNum(st.attack)}';
                }
                final tier = tierRoman[HeroProgress.ownedTier(d.id) - 1];
                return 'Sv ${HeroProgress.level(d.id)} · $tier · '
                    'Uyum ${HeroBond.instance.displayOf(d.id)}';
              }(),
              compact: true,
              glowColor: selected ? Hud.gold : null,
              strongGlow: selected,
              placeholder: Center(
                child: Text(
                  hero.name.characters.first,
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
                order < 3 ? '${order + 1}' : 'Y',
                field: order < 3,
              ),
            ),
          ),
        if (mine)
          Positioned(left: 10, right: 10, bottom: 4, child: _HpBar(def: d)),
        if (edited)
          const Positioned(
            right: 8,
            bottom: 52,
            child: HudMark(Icons.edit, tooltip: 'Düzenlendi'),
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
  });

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
    final tier = mine ? HeroProgress.ownedTier(d.id) : 1;
    final level = mine ? HeroProgress.level(d.id) : 1;
    final bond = mine ? HeroBond.instance.statFactorOf(d.id) : 1.0;
    final stars = mine ? HeroProgress.bonusStars(d.id) : 0;
    final edited = heroDefOverrides.containsKey(d.id);
    final st = entry == null || edited
        ? d.baseStats
        : entry.stats(1, level: level, bond: bond);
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
                        hero.name.toUpperCase(),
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
                      stat('Can', st.hp),
                      stat('Saldırı', st.attack),
                      stat('Savunma', st.defense),
                      if (power != null) stat('Güç', power),
                      // Murat 19 Ara: pasif/Töz yerine takım, element, rol.
                      const _BackRule(),
                      info('Takım', teamName(d.team)),
                      info('Element', elementName(d.element)),
                      info('Rol', roleName(d.role)),
                      const SizedBox(height: 4),
                      Text(
                        selected ? 'Çift dokun: çıkar' : 'Çift dokun: al',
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
          ? 'Can $hp/$max'
          : 'Can $hp/$max · dolmasına '
                '${HeroHealth.instance.timeToFull(def.id, max).inSeconds} sn',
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
