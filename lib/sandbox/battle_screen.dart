import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:kam_engine/kam_engine.dart';

import '../app/audio/music.dart';
import '../app/audio/sfx.dart';

import 'arena/arena_fx.dart';
import 'arena/arena_view.dart';
import 'arena/sprites.dart';
import 'bot.dart';
import 'calc.dart';
import 'editor.dart';
import 'heroes.dart';
import 'texts.dart';

enum _Mode { none, attack, toz, miracle, swap }

class BattleScreen extends StatefulWidget {
  const BattleScreen({super.key, required this.setup, required this.vsBot});

  final BattleSetup setup;
  final bool vsBot;

  @override
  State<BattleScreen> createState() => _BattleScreenState();
}

class _BattleScreenState extends State<BattleScreen>
    with SingleTickerProviderStateMixin {
  late Battle _battle;
  final _log = <String>[];
  late final ArenaFx _fx = ArenaFx(() => _battle.state);
  final _clock = ValueNotifier<double>(0);
  late final Ticker _ticker;
  String? _selected;
  _Mode _mode = _Mode.none;
  int _tozIndex = 0;
  MiracleId? _pendingMiracle;
  final _bot = SandboxBot(Side.b);
  bool _botRunning = false;
  bool _endShown = false;

  BattleState get _s => _battle.state;

  bool get _humanTurn => !widget.vsBot || _s.current == Side.a;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((e) => _clock.value = e.inMicroseconds / 1e6)
      ..start();
    Music.instance.play(MusicTrack.epic);
    _fx.onIdle = () {
      if (mounted) setState(() {});
    };
    SpriteBank.onLoaded = () {
      if (mounted) setState(() {});
    };
    _restart();
    SpriteBank.init().then((_) {
      if (!mounted) return;
      setState(() {});
      SpriteBank.preload([
        for (final side in Side.values)
          for (final u in _s.sideOf(side).units) (u.def.id, u.tier, u.side),
      ]);
    });
  }

  @override
  void dispose() {
    _ticker.dispose();
    _clock.dispose();
    SpriteBank.onLoaded = null;
    // Takım seçimine dönülür: hazırlık müziği.
    Music.instance.play(MusicTrack.tense);
    super.dispose();
  }

  void _restart() {
    _battle = Battle.start(widget.setup);
    _log.clear();
    _fx.reset();
    _selected = null;
    _mode = _Mode.none;
    _endShown = false;
    _record(_battle.openingEvents, sound: false);
    _maybeRunBot();
  }

  /// Olayları günlüğe yazar ve savaş alanında oynatır.
  void _record(List<BattleEvent> events, {bool sound = true}) {
    if (sound) _fx.play(events);
    for (final e in events) {
      final t = eventText(_s, e);
      if (t != null) _log.add(t);
    }
  }

  bool _apply(BattleAction action, {bool fromBot = false}) {
    final res = _battle.apply(action);
    if (!res.accepted) {
      if (!fromBot) _showRejection(res.rejection!);
      return false;
    }
    setState(() {
      _record(res.events);
      if (!fromBot) {
        _mode = _Mode.none;
        _pendingMiracle = null;
        final sel = _selected == null ? null : _s.unitById(_selected!);
        if (sel == null || !sel.onField || sel.side != _s.current) {
          _selected = null;
        } else {
          _mode = _Mode.attack;
        }
      }
    });
    _checkEnd();
    _maybeRunBot();
    return true;
  }

  void _showRejection(Rejection r) {
    Sfx.instance.play(SfxSound.uyari);
    if (r.code == RejectionCode.locked) {
      HapticFeedback.heavyImpact();
      HapticFeedback.vibrate();
    } else {
      HapticFeedback.selectionClick();
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(rejectionText(r)),
          duration: const Duration(milliseconds: 1600),
          backgroundColor: r.code == RejectionCode.locked
              ? Colors.deepOrange.shade800
              : null,
        ),
      );
  }

  // ---------------------------------------------------------------------
  // Savaştan çekilme

  /// Çekilme isteği: önce yanlışlıkla çıkmaya karşı uyarı, sonra motorun
  /// kuralı. Hikayede doğrudan yenilgi; insan rakipte rakibe sorulur.
  Future<void> _askRetreat() async {
    if (_s.isOver) {
      Navigator.of(context).pop();
      return;
    }
    if (_s.pendingRetreat != null) return;
    if (!_humanTurn || _fx.busy) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Çekilmek için sıranı bekle.')),
        );
      return;
    }
    final left = Rules.maxRounds - _s.round + 1;
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Korkaklık yapma!'),
        content: Text(
          'Sadece $left tur kaldı. Savaştan çekilirsen yenilmiş sayılırsın.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Yine de çekil'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Savaşa dön'),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    final side = _s.current;
    setState(() {
      _selected = null;
      _mode = _Mode.none;
      _pendingMiracle = null;
    });
    if (!_apply(Retreat(side))) return;
    if (_s.pendingRetreat == null) return;
    if (widget.vsBot) {
      // Bot töreye uyar: çekilmeye izin verir.
      await Future<void>.delayed(const Duration(milliseconds: 600));
      if (mounted)
        _apply(RetreatAnswer(side.other, allow: true), fromBot: true);
    } else {
      await _askRetreatAnswer(side.other);
    }
  }

  /// Tek cihazda iki oyuncu: telefon rakibe verilir, rakip cevaplar.
  Future<void> _askRetreatAnswer(Side answerer) async {
    final allow = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => PopScope(
        canPop: false,
        child: AlertDialog(
          title: const Text('Rakibiniz kılıcını indirdi'),
          content: const Text(
            'Töre saldırmana müsaade etmez.\n\n'
            'İzin verirsen savaşı sen kazanırsın. Yine de saldırırsan '
            'yalnız en canlı kahramanınla, %3 canla kalırsın.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Yine de saldır'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Töreye uy'),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    _apply(RetreatAnswer(answerer, allow: allow ?? true), fromBot: true);
  }

  void _checkEnd() {
    final o = _s.outcome;
    if (o == null || _endShown) return;
    _endShown = true;
    _fx.idle().then((_) {
      if (!mounted) return;
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(outcomeText(o)),
          content: Text('Tur ${_s.round}, toplam ${_s.sira} sıra.'),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                Navigator.of(context).pop();
              },
              child: const Text('Takım seçimine dön'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                setState(_restart);
              },
              child: const Text('Aynı takımlarla tekrar'),
            ),
          ],
        ),
      );
    });
  }

  Future<void> _maybeRunBot() async {
    if (!widget.vsBot || _botRunning) return;
    if (_s.isOver || _s.current != Side.b) return;
    _botRunning = true;
    final tried = <String>{};
    final sira = _s.sira;
    var guard = 0;
    while (mounted && !_s.isOver && _s.current == Side.b && _s.sira == sira) {
      await _fx.idle();
      await Future<void>.delayed(const Duration(milliseconds: 450));
      if (!mounted) break;
      final action = guard++ > 40 ? Pass(Side.b) : _bot.next(_battle, tried);
      final res = _battle.apply(action);
      if (res.accepted) {
        setState(() => _record(res.events));
        _checkEnd();
      } else if (action is Pass) {
        break;
      }
    }
    _botRunning = false;
    if (mounted && !_s.isOver && _s.current == Side.b) _maybeRunBot();
  }

  // ---------------------------------------------------------------------
  // Dokunuşlar

  void _tapUnit(Unit u) {
    if (!_humanTurn || _s.isOver || _fx.busy) return;
    final me = _s.current;
    if (u.side == me) {
      if (_mode == _Mode.miracle &&
          miracleDefs[_pendingMiracle]!.target == MiracleTarget.ownUnit &&
          u.onField) {
        _apply(CastMiracle(me, miracle: _pendingMiracle!, targetId: u.id));
        return;
      }
      if (_mode == _Mode.swap && u.deployable) {
        _apply(Swap(me, fieldUnitId: _selected!, benchUnitId: u.id));
        return;
      }
      if (u.deployable) {
        final slot = _firstEmptySlot(me);
        if (slot == null) {
          _snack('Önce sahadan birini seçip "Takas" de.');
        } else {
          _apply(Deploy(me, benchUnitId: u.id, slot: slot));
        }
        return;
      }
      if (u.onField) {
        setState(() {
          if (_selected == u.id) {
            _selected = null;
            _mode = _Mode.none;
          } else {
            _selected = u.id;
            _mode = _Mode.attack;
            Sfx.instance.play(SfxSound.kartSec);
          }
        });
      }
      return;
    }
    // Düşman
    if (!u.onField) return;
    switch (_mode) {
      case _Mode.attack:
        _apply(Attack(me, attackerId: _selected!, targetId: u.id));
      case _Mode.toz:
        _apply(
          UseToz(me, unitId: _selected!, index: _tozIndex, targetId: u.id),
        );
      case _Mode.miracle
          when miracleDefs[_pendingMiracle]!.target == MiracleTarget.enemyUnit:
        _apply(CastMiracle(me, miracle: _pendingMiracle!, targetId: u.id));
      default:
        Sfx.instance.play(SfxSound.uyari);
        _snack('Önce kendi kahramanını seç.');
    }
  }

  int? _firstEmptySlot(Side side) {
    for (var i = 0; i < Rules.fieldSlots; i++) {
      if (_s.sideOf(side).atSlot(i) == null) return i;
    }
    return null;
  }

  void _snack(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(text),
          duration: const Duration(milliseconds: 1400),
        ),
      );
  }

  void _useToz(Unit u, int index) {
    final toz = index == 1 ? u.def.toz1 : u.def.toz2;
    if (toz == null) return;
    if (toz.target == TozTarget.enemy) {
      setState(() {
        _mode = _Mode.toz;
        _tozIndex = index;
      });
      _snack('${tozName(toz.id)}: hedef düşmanı seç.');
    } else {
      _apply(UseToz(_s.current, unitId: u.id, index: index));
    }
  }

  Future<void> _openMiracles() async {
    final side = _s.sideOf(_s.current);
    final picked = await showModalBottomSheet<MiracleId>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.8,
          ),
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final t in Tengri.values) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: Text(
                    tengriName(t),
                    style: Theme.of(ctx).textTheme.titleMedium,
                  ),
                ),
                for (final m in miracleDefs.values.where((d) => d.tengri == t))
                  ListTile(
                    enabled:
                        side.availableMiracles.contains(m.id) &&
                        !side.usedMiracles.containsKey(m.id),
                    title: Text(
                      '${miracleName(m.id)} · ${m.kutCost} Kut'
                      '${side.usedMiracles.containsKey(m.id) ? ' (kullanıldı)' : ''}',
                    ),
                    subtitle: Text(miracleDesc(m.id)),
                    trailing: side.kut >= m.kutCost
                        ? const Icon(Icons.auto_awesome)
                        : const Icon(Icons.lock_clock, color: Colors.white30),
                    onTap: () => Navigator.of(ctx).pop(m.id),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
    if (picked == null || !mounted) return;
    final def = miracleDefs[picked]!;
    if (def.target == MiracleTarget.none) {
      _apply(CastMiracle(_s.current, miracle: picked));
    } else {
      setState(() {
        _mode = _Mode.miracle;
        _pendingMiracle = picked;
      });
      _snack(
        def.target == MiracleTarget.enemyUnit
            ? '${miracleName(picked)}: düşman seç.'
            : '${miracleName(picked)}: kurban edilecek kendi kahramanını seç.',
      );
    }
  }

  Future<void> _editUnit(Unit u) async {
    final note = await editUnit(context, _s, u);
    if (note == null || !mounted) return;
    setState(() {
      _log.add(note);
      if (_selected == u.id && !(_s.unitById(u.id)?.onField ?? false)) {
        _selected = null;
        _mode = _Mode.none;
      }
    });
  }

  Future<void> _editSide(Side side) async {
    final note = await editSide(context, _s, side);
    if (note == null || !mounted) return;
    setState(() => _log.add(note));
  }

  void _showDetails(Unit u) {
    final h = heroById[u.def.id];
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${h?.name ?? u.def.id} · ${tierRoman[u.tier - 1]}. kademe '
                      '(sahip: ${tierRoman[u.ownedTier - 1]})',
                      style: Theme.of(ctx).textTheme.titleLarge,
                    ),
                  ),
                  FilledButton.tonalIcon(
                    icon: const Icon(Icons.tune, size: 16),
                    label: const Text('Düzenle'),
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      _editUnit(u);
                    },
                  ),
                ],
              ),
              Text(
                '${teamName(u.def.team)} · ${elementName(u.def.element)} · '
                '${roleName(u.def.role)}'
                '${h?.placeholder ?? false ? ' · rol/stat/Töz geçici' : ''}',
              ),
              const SizedBox(height: 8),
              Text(
                'Can ${u.hp}/${u.maxHp} · Saldırı ${_battle.effectiveAttack(u).round()} '
                '(temel ${u.stats.attack}) · Savunma ${u.stats.defense}',
              ),
              if (u.def.passive != null)
                Text(
                  'Pasif: Kurt Yoldaşlığı — dostlar '
                  '+%${(u.def.passive!.valuesFor(u.tier)[0] * 100).round()} saldırı, '
                  'canı %${(u.def.passive!.threshold * 100).round()} altındaki dost '
                  '+%${(u.def.passive!.valuesFor(u.tier)[1] * 100).round()}',
                ),
              for (final (i, t) in [u.def.toz1, u.def.toz2].indexed)
                if (t != null)
                  Text(
                    'Töz ${i + 1} (${i + 2}. kademe): ${tozName(t.id)} — '
                    '${t.kutCost} Kut, ${t.cooldown} sıra bekleme. ${tozDesc(t)}'
                    '${u.tozCooldowns[i] > 0 ? ' · bekliyor: ${u.tozCooldowns[i]}' : ''}',
                  ),
              for (final st in u.statuses)
                Text(
                  'Etki: ${switch (st.kind) {
                    StatusKind.attackBuff => 'saldırı +%${(st.value * 100).round()}',
                    StatusKind.damageReduction => 'hasar −%${(st.value * 100).round()}',
                    StatusKind.rooted => 'köke bağlı',
                    StatusKind.taunt => 'üstüne çekiyor (düşman yalnız onu hedefler)',
                    StatusKind.reflect => 'hasar yansıtma %${(st.value * 100).round()}',
                  }} (${sourceName(st.source)}, ${st.ticksLeft} sıra)',
                ),
              const SizedBox(height: 6),
              Text(
                'Takım: ${switch (u.def.team) {
                  Team.yeralti => 'Gözü kara (can <%50 saldırı +%25) / Öfke körlüğü (can <%50 iken %10 dosta vurur)',
                  Team.yer => 'Tevazu (alınan hasar −%15) / Ağırkanlı (sürüldüğü sıra saldıramaz)',
                  Team.gok => 'Bilgelik (Töz 1 Kut ucuz) / Kibir (canı düşük düşman vurunca savunma −%25)',
                }}',
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------
  // Çizim

  @override
  Widget build(BuildContext context) {
    final sel = _selected == null ? null : _s.unitById(_selected!);
    return PopScope(
      canPop: _s.isOver,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _askRetreat();
      },
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: 44,
          title: const Text(
            'Savaş',
            style: TextStyle(fontFamily: 'Cinzel', fontSize: 17),
          ),
          actions: [
            IconButton(
              tooltip: 'Günlük',
              icon: const Icon(Icons.receipt_long),
              onPressed: _openLog,
            ),
            IconButton(
              tooltip: 'Hesaplar',
              icon: const Icon(Icons.calculate),
              onPressed: () => showCalc(context, _battle),
            ),
            IconButton(
              tooltip: 'Yeniden başlat',
              icon: const Icon(Icons.restart_alt),
              onPressed: () => setState(_restart),
            ),
            IconButton(
              tooltip: 'Savaştan çekil',
              icon: const Icon(Icons.flag_outlined),
              onPressed: _askRetreat,
            ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              _sideBar(Side.b),
              Expanded(child: _arena()),
              _sideBar(Side.a),
              _actionBar(sel),
            ],
          ),
        ),
      ),
    );
  }

  /// Tarafın şeridi: ad ve toplam can, Kut, taraf etkileri, yedekler.
  /// Rakip üstte, biz altta; sırası gelen taraf altın çizgiyle belirir.
  Widget _sideBar(Side side) {
    final st = _s.sideOf(side);
    final active = _s.current == side && !_s.isOver;
    final mine = side == Side.a;
    // Yedektekiler + dinlenmesini bitirip geri dönebilecek olanlar.
    final bench = st.deployable.toList();
    final resting = st.units
        .where((u) => u.location == UnitLocation.withdrawn && !u.deployable)
        .toList();
    final lost = st.units.where((u) => u.location == UnitLocation.dead).length;
    final f = st.field.toList();
    final maxHp = f.fold<int>(0, (a, u) => a + u.maxHp);
    final hp = f.fold<int>(0, (a, u) => a + u.hp);
    final ratio = maxHp == 0 ? 0.0 : hp / maxHp;
    const gold = Color(0xFFF0C674);
    final border = BorderSide(
      color: active ? gold : const Color(0xFF4A3826),
      width: active ? 2 : 1,
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: mine ? Alignment.bottomCenter : Alignment.topCenter,
          end: mine ? Alignment.topCenter : Alignment.bottomCenter,
          colors: const [Color(0xFF2A1E14), Color(0xFF1B140F)],
        ),
        border: mine ? Border(top: border) : Border(bottom: border),
      ),
      child: Row(
        children: [
          // Ad + toplam can
          SizedBox(
            width: 92,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      mine ? 'SEN' : 'RAKİP',
                      style: TextStyle(
                        fontFamily: 'Cinzel',
                        fontWeight: FontWeight.w900,
                        fontSize: 14,
                        letterSpacing: 1,
                        color: active ? gold : Colors.white70,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '%${(ratio * 100).round()}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: Colors.white60,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: ratio,
                    minHeight: 5,
                    color: const Color(0xFF6CC24A),
                    backgroundColor: Colors.black45,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          InkWell(onTap: () => _editSide(side), child: _KutBadge(st.kut)),
          for (final e in st.effects)
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Tooltip(
                message: '${sourceName(e.source)} (${e.ticksLeft})',
                child: Icon(
                  e.kind == SideEffectKind.tozLock ? Icons.lock : Icons.block,
                  size: 16,
                  color: Colors.orangeAccent,
                ),
              ),
            ),
          if (st.passivesSuppressed)
            const Padding(
              padding: EdgeInsets.only(left: 4),
              child: Tooltip(
                message: 'Kargaşa bedeli: pasifler söndü',
                child: Icon(
                  Icons.nightlight,
                  size: 16,
                  color: Colors.purpleAccent,
                ),
              ),
            ),
          const Spacer(),
          if (lost > 0)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Text(
                '✝$lost',
                style: const TextStyle(color: Colors.white38),
              ),
            ),
          for (final u in bench)
            Padding(
              padding: const EdgeInsets.only(left: 6),
              child: _BenchChip(
                unit: u,
                highlight: _mode == _Mode.swap && side == _s.current,
                onTap: () => _tapUnit(u),
                onLongPress: () => _showDetails(u),
              ),
            ),
          for (final u in resting)
            Padding(
              padding: const EdgeInsets.only(left: 6),
              child: Opacity(
                opacity: 0.4,
                child: _BenchChip(
                  unit: u,
                  highlight: false,
                  onTap: () {},
                  onLongPress: () => _showDetails(u),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _arena() {
    final targetable = <Side>{};
    final enemy = _s.current == Side.a ? Side.b : Side.a;
    if (_mode == _Mode.attack ||
        _mode == _Mode.toz ||
        (_mode == _Mode.miracle &&
            miracleDefs[_pendingMiracle]!.target == MiracleTarget.enemyUnit)) {
      targetable.add(enemy);
    }
    if (_mode == _Mode.miracle &&
        miracleDefs[_pendingMiracle]!.target == MiracleTarget.ownUnit) {
      targetable.add(_s.current);
    }
    if (!_fx.busy) _fx.sync();
    final turn = _s.isOver
        ? 'Savaş bitti'
        : (_s.current == Side.a ? 'Senin sıran' : 'Rakibin sırası');
    return Stack(
      fit: StackFit.expand,
      children: [
        _arenaView(targetable),
        Positioned(
          top: 8,
          left: 0,
          right: 0,
          child: IgnorePointer(
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _s.current == Side.a
                        ? const Color(0xFFF0C674)
                        : const Color(0xFFD9442F),
                  ),
                ),
                child: Text(
                  'Tur ${_s.round}/${Rules.maxRounds} · $turn',
                  style: const TextStyle(fontSize: 12, color: Colors.white),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _arenaView(Set<Side> targetable) {
    return ArenaView(
      fx: _fx,
      clock: _clock,
      battle: _battle,
      selectedId: _selected,
      targetable: _humanTurn && !_fx.busy ? targetable : const {},
      ready: {
        if (_humanTurn && !_fx.busy)
          for (final u in _s.sideOf(_s.current).field)
            if (_battle.canAttackVisible(u.id)) u.id,
      },
      onTap: (id) {
        final u = _s.unitById(id);
        if (u != null) _tapUnit(u);
      },
      onLongPress: (id) {
        final u = _s.unitById(id);
        if (u != null) _showDetails(u);
      },
    );
  }

  void _openLog() {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SizedBox(
        height: MediaQuery.of(ctx).size.height * 0.5,
        child: _logView(),
      ),
    );
  }

  Widget _logView() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.black26,
        borderRadius: BorderRadius.circular(8),
      ),
      child: ListView.builder(
        reverse: true,
        padding: const EdgeInsets.all(6),
        itemCount: _log.length,
        itemBuilder: (_, i) {
          final line = _log[_log.length - 1 - i];
          final header = line.startsWith('—');
          return Text(
            line,
            style: TextStyle(
              fontSize: 12,
              color: header ? Colors.amber.shade200 : Colors.white70,
              fontWeight: header ? FontWeight.bold : FontWeight.normal,
            ),
          );
        },
      ),
    );
  }

  Widget _actionBar(Unit? sel) {
    final enabled = _humanTurn && !_s.isOver && !_fx.busy;
    final mine = sel != null && sel.side == _s.current && sel.onField;
    String hint;
    if (!enabled) {
      hint = _s.isOver ? 'Savaş bitti' : (_humanTurn ? '…' : 'Rakip oynuyor…');
    } else if (_mode == _Mode.swap) {
      hint =
          'Yedekten yerine geçecek kahramanı seç (yukarıdaki yedek çipleri).';
    } else if (_mode == _Mode.toz) {
      hint = 'Töz hedefi: düşman kahramana dokun.';
    } else if (_mode == _Mode.miracle) {
      hint = 'Mucize hedefini seç.';
    } else if (_s
        .sideOf(_s.current)
        .field
        .every((u) => !_battle.canAttackVisible(u.id))) {
      hint = 'Saldıracak kimse kalmadı: Töz, evrim, mucize ya da sırayı bitir.';
    } else if (mine) {
      hint = 'Saldırmak için düşmana dokun. Uzun bas: ayrıntı.';
    } else {
      hint = "Kendi kahramanını seç. Yedeğe dokun: boş yuvaya sür. Kut'a dokun: tarafı düzenle. Uzun bas: kahramanı düzenle.";
    }
    Widget btn(String label, VoidCallback? onPressed, {IconData? icon}) =>
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: OutlinedButton(
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              minimumSize: const Size(0, 40),
              visualDensity: VisualDensity.compact,
              side: const BorderSide(color: Color(0xFF7A5A34)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: onPressed,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 15),
                  const SizedBox(width: 3),
                ],
                Text(label, style: const TextStyle(fontSize: 12)),
              ],
            ),
          ),
        );
    final tozButtons = <Widget>[];
    if (mine) {
      for (final i in [1, 2]) {
        final t = i == 1 ? sel.def.toz1 : sel.def.toz2;
        if (t == null) continue;
        final unlocked = sel.tier >= i + 1;
        final cd = sel.tozCooldowns[i - 1];
        tozButtons.add(
          btn(
            '${tozName(t.id)} ${unlocked ? (cd > 0 ? '⏳$cd' : '${t.kutCost}K') : '🔒'}',
            enabled && unlocked ? () => _useToz(sel, i) : null,
          ),
        );
      }
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
      color: const Color(0xFF1B140F),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 2, bottom: 6),
            child: Row(
              children: [
                if (mine) ...[
                  Text(
                    '${heroById[sel.def.id]?.name ?? sel.def.id} '
                    '${tierRoman[sel.tier - 1]}',
                    style: const TextStyle(
                      fontFamily: 'Cinzel',
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      color: Color(0xFFF0C674),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Text(
                    hint,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, color: Colors.white54),
                  ),
                ),
              ],
            ),
          ),
          if (mine)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  ...tozButtons,
                  btn(
                    sel.tier < sel.ownedTier
                        ? 'Evrim ${Rules.evolveCost(sel.tier + 1)}K'
                        : 'Evrim —',
                    enabled && sel.tier < sel.ownedTier
                        ? () => _apply(Evolve(_s.current, unitId: sel.id))
                        : null,
                    icon: Icons.upgrade,
                  ),
                  btn(
                    'Takas',
                    enabled && _s.sideOf(_s.current).deployable.isNotEmpty
                        ? () => setState(() => _mode = _Mode.swap)
                        : null,
                    icon: Icons.swap_vert,
                  ),
                  btn(
                    'Çek',
                    enabled
                        ? () => _apply(Withdraw(_s.current, unitId: sel.id))
                        : null,
                    icon: Icons.logout,
                  ),
                ],
              ),
            ),
          const SizedBox(height: 4),
          Row(
            children: [
              btn(
                'Mucize',
                enabled ? _openMiracles : null,
                icon: Icons.auto_awesome,
              ),
              if (_mode != _Mode.none && _mode != _Mode.attack)
                btn(
                  'Vazgeç',
                  () => setState(() {
                    _mode = _selected == null ? _Mode.none : _Mode.attack;
                    _pendingMiracle = null;
                  }),
                ),
              const Spacer(),
              FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(120, 44),
                  backgroundColor: const Color(0xFFC8963E),
                  foregroundColor: const Color(0xFF1B140F),
                  textStyle: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: enabled
                    ? () {
                        setState(() {
                          _selected = null;
                          _mode = _Mode.none;
                        });
                        _apply(Pass(_s.current));
                      }
                    : null,
                child: const Text('Sırayı bitir'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _KutBadge extends StatelessWidget {
  const _KutBadge(this.kut);

  final int kut;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: const Color(0xFFC8963E).withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFC8963E)),
      ),
      child: Text(
        '✦ Kut $kut/${Rules.kutCap}',
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: Color(0xFFF0C674),
        ),
      ),
    );
  }
}

class _BenchChip extends StatelessWidget {
  const _BenchChip({
    required this.unit,
    required this.highlight,
    required this.onTap,
    required this.onLongPress,
  });

  final Unit unit;
  final bool highlight;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final h = heroById[unit.def.id];
    final art = 'assets/ui/heroes/hero_${unit.def.id}_${unit.tier}.webp';
    final color = highlight ? Colors.amber : teamColor(unit.def.team);
    return Tooltip(
      message: 'Yedek: ${h?.name ?? unit.def.id}',
      child: GestureDetector(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFF2A1E14),
            border: Border.all(color: color, width: highlight ? 2.5 : 1.5),
            boxShadow: highlight
                ? const [BoxShadow(color: Colors.amber, blurRadius: 8)]
                : null,
          ),
          clipBehavior: Clip.antiAlias,
          alignment: Alignment.center,
          child: SpriteBank.hasAsset(art)
              ? Image.asset(
                  art,
                  fit: BoxFit.cover,
                  alignment: Alignment.topCenter,
                  cacheHeight: 120,
                )
              : Text(
                  (h?.name ?? unit.def.id).characters.first,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
        ),
      ),
    );
  }
}
