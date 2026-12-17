import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kam_engine/kam_engine.dart';

import '../app/audio/hero_sfx.dart';
import '../app/audio/sfx.dart';

import 'bot.dart';
import 'calc.dart';
import 'editor.dart';
import 'heroes.dart';
import 'setup_screen.dart';
import 'texts.dart';

enum _Mode { none, attack, toz, miracle, swap }

class BattleScreen extends StatefulWidget {
  const BattleScreen({super.key, required this.setup, required this.vsBot});

  final BattleSetup setup;
  final bool vsBot;

  @override
  State<BattleScreen> createState() => _BattleScreenState();
}

class _BattleScreenState extends State<BattleScreen> {
  late Battle _battle;
  final _log = <String>[];
  final _flash = <String, String>{};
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
    _restart();
  }

  void _restart() {
    _battle = Battle.start(widget.setup);
    _log.clear();
    _flash.clear();
    _selected = null;
    _mode = _Mode.none;
    _endShown = false;
    _record(_battle.openingEvents, sound: false);
    _maybeRunBot();
  }

  void _record(List<BattleEvent> events, {bool sound = true}) {
    if (sound) _playSounds(events);
    for (final e in events) {
      final t = eventText(_s, e);
      if (t != null) _log.add(t);
      switch (e) {
        case DamageDealt d:
          _flash[d.targetId] = d.miss
              ? 'ISKA'
              : '−${d.amount}${d.crit ? '!' : ''}';
        case UnitHealed h:
          _flash[h.unitId] = '+${h.amount}';
        case HpLost h:
          _flash[h.unitId] = '−${h.amount}';
        default:
      }
    }
  }

  /// Olayların seslerini çalar. Bir hamle çok olay üretebilir (Kargaşa vb.);
  /// aynı ses bir kez, en fazla dört farklı ses sırayla çalar.
  void _playSounds(List<BattleEvent> events) {
    final sounds = <SfxSound>{};
    for (final e in events) {
      switch (e) {
        case DamageDealt d when !d.miss:
          final src = _s.unitById(d.sourceId);
          sounds.add(
            d.cause == null && src != null
                ? HeroSfx.attack(src.def.id)
                : SfxSound.darbe,
          );
        case HpLost _:
          sounds.add(SfxSound.darbe);
        case TozUsed t:
          sounds.add(SfxSound.toz);
          final extra = HeroSfx.toz(t.tozId);
          if (extra != null) sounds.add(extra);
        case MiracleCast _:
          sounds.add(SfxSound.toz);
        case UnitDeployed d:
          final u = _s.unitById(d.unitId);
          final voice = u == null ? null : HeroSfx.deploy(u.def.id);
          if (voice != null) sounds.add(voice);
        default:
      }
    }
    Sfx.instance.playAll(sounds.take(4));
  }

  bool _apply(BattleAction action, {bool fromBot = false}) {
    final res = _battle.apply(action);
    if (!res.accepted) {
      if (!fromBot) _showRejection(res.rejection!);
      return false;
    }
    setState(() {
      _flash.clear();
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

  void _checkEnd() {
    final o = _s.outcome;
    if (o == null || _endShown) return;
    _endShown = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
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
      await Future<void>.delayed(const Duration(milliseconds: 650));
      if (!mounted) break;
      final action = guard++ > 40 ? Pass(Side.b) : _bot.next(_battle, tried);
      final res = _battle.apply(action);
      if (res.accepted) {
        setState(() {
          _flash.clear();
          _record(res.events);
        });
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
    if (!_humanTurn || _s.isOver) return;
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
      _flash.clear();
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
    final turnLabel = _s.isOver
        ? 'Bitti'
        : (_s.current == Side.a ? 'Sıra: Sen' : 'Sıra: Rakip');
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 44,
        title: Text(
          'Tur ${_s.round}/${Rules.maxRounds} · $turnLabel',
          style: const TextStyle(fontSize: 16),
        ),
        actions: [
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
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            _sideBar(Side.b),
            _fieldRow(Side.b),
            Expanded(child: _logView()),
            _fieldRow(Side.a),
            _sideBar(Side.a),
            _actionBar(sel),
          ],
        ),
      ),
    );
  }

  Widget _sideBar(Side side) {
    final st = _s.sideOf(side);
    final active = _s.current == side && !_s.isOver;
    // Yedektekiler + dinlenmesini bitirip geri dönebilecek olanlar.
    final bench = st.deployable.toList();
    final lost = st.units
        .where(
          (u) =>
              u.location == UnitLocation.dead ||
              (u.location == UnitLocation.withdrawn && !u.deployable),
        )
        .length;
    return Container(
      color: active ? const Color(0xFF3A2A18) : Colors.transparent,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          Text(
            side == Side.a ? 'SEN' : 'RAKİP',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: active ? Colors.amber : Colors.white60,
            ),
          ),
          const SizedBox(width: 8),
          InkWell(onTap: () => _editSide(side), child: _KutBadge(st.kut)),
          Padding(
            padding: const EdgeInsets.only(left: 6),
            child: Text(() {
              final f = st.field.toList();
              final max = f.fold<int>(0, (a, u) => a + u.maxHp);
              final hp = f.fold<int>(0, (a, u) => a + u.hp);
              return max == 0
                  ? '%0'
                  : '%${(hp * 100 / max).toStringAsFixed(0)}';
            }(), style: const TextStyle(fontSize: 11, color: Colors.white54)),
          ),
          for (final e in st.effects)
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Tooltip(
                message: '${sourceName(e.source)} (${e.ticksLeft})',
                child: Chip(
                  visualDensity: VisualDensity.compact,
                  label: Text(
                    '${e.kind == SideEffectKind.tozLock ? 'Töz kilidi' : 'Mühür'} ${e.ticksLeft}',
                    style: const TextStyle(fontSize: 10),
                  ),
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
              padding: const EdgeInsets.only(left: 4),
              child: _BenchChip(
                unit: u,
                highlight: _mode == _Mode.swap && side == _s.current,
                onTap: () => _tapUnit(u),
                onLongPress: () => _showDetails(u),
              ),
            ),
        ],
      ),
    );
  }

  Widget _fieldRow(Side side) {
    final st = _s.sideOf(side);
    final targeting =
        side != _s.current &&
        (_mode == _Mode.attack ||
            _mode == _Mode.toz ||
            (_mode == _Mode.miracle &&
                miracleDefs[_pendingMiracle]!.target ==
                    MiracleTarget.enemyUnit));
    final ownTargeting =
        side == _s.current &&
        _mode == _Mode.miracle &&
        miracleDefs[_pendingMiracle]!.target == MiracleTarget.ownUnit;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      child: Row(
        children: [
          for (var slot = 0; slot < Rules.fieldSlots; slot++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(3),
                child: () {
                  final u = st.atSlot(slot);
                  if (u == null) return const _EmptySlot();
                  return _UnitCard(
                    unit: u,
                    battle: _battle,
                    selected: _selected == u.id,
                    targetable: targeting || ownTargeting,
                    flash: _flash[u.id],
                    canAttack:
                        side == _s.current && _battle.canAttackVisible(u.id),
                    onTap: () => _tapUnit(u),
                    onLongPress: () => _showDetails(u),
                  );
                }(),
              ),
            ),
        ],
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
    final enabled = _humanTurn && !_s.isOver;
    final mine = sel != null && sel.side == _s.current && sel.onField;
    String hint;
    if (!enabled) {
      hint = _s.isOver ? 'Savaş bitti' : 'Rakip oynuyor…';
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
      hint =
          "Kendi kahramanını seç. Yedeğe dokun: boş yuvaya sür. Kut'a dokun: tarafı düzenle. Uzun bas: kahramanı düzenle.";
    }
    Widget btn(String label, VoidCallback? onPressed, {IconData? icon}) =>
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: OutlinedButton(
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: const Size(0, 36),
              visualDensity: VisualDensity.compact,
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
      padding: const EdgeInsets.fromLTRB(6, 4, 6, 6),
      color: const Color(0xFF241A12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 4),
            child: Text(
              hint,
              style: const TextStyle(fontSize: 11, color: Colors.white54),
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
                  minimumSize: const Size(0, 36),
                  visualDensity: VisualDensity.compact,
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
        'Kut $kut/${Rules.kutCap}',
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: Color(0xFFF0C674),
        ),
      ),
    );
  }
}

class _EmptySlot extends StatelessWidget {
  const _EmptySlot();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 150,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white12),
      ),
      alignment: Alignment.center,
      child: const Text('boş', style: TextStyle(color: Colors.white24)),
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
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: highlight ? Colors.amber : teamColor(unit.def.team),
            width: highlight ? 2 : 1,
          ),
        ),
        child: Text(
          'Y: ${h?.name ?? unit.def.id}',
          style: const TextStyle(fontSize: 11),
        ),
      ),
    );
  }
}

class _UnitCard extends StatelessWidget {
  const _UnitCard({
    required this.unit,
    required this.battle,
    required this.selected,
    required this.targetable,
    required this.flash,
    required this.canAttack,
    required this.onTap,
    required this.onLongPress,
  });

  final Unit unit;
  final Battle battle;
  final bool selected;
  final bool targetable;
  final String? flash;
  final bool canAttack;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final u = unit;
    final h = heroById[u.def.id];
    final ratio = u.hpRatio.clamp(0.0, 1.0);
    final hpColor = ratio > 0.5
        ? Colors.green
        : (ratio > 0.25 ? Colors.orange : Colors.red);
    final border = selected
        ? Colors.amber
        : (targetable ? Colors.redAccent : teamColor(u.def.team));
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Opacity(
        opacity: canAttack || u.side != battle.state.current ? 1 : 0.6,
        child: Container(
          height: 150,
          decoration: BoxDecoration(
            color: teamColor(u.def.team).withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: border,
              width: selected || targetable ? 3 : 1.5,
            ),
          ),
          padding: const EdgeInsets.all(6),
          child: Stack(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          h?.name ?? u.def.id,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      Text(
                        tierRoman[u.tier - 1],
                        style: const TextStyle(
                          color: Color(0xFFF0C674),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      ElementChip(u.def.element, small: true),
                      const SizedBox(width: 4),
                      Text(
                        teamName(u.def.team),
                        style: TextStyle(
                          fontSize: 10,
                          color: teamColor(u.def.team),
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  Text(
                    'Sld ${battle.effectiveAttack(u).round()} · Sv ${u.stats.defense}',
                    style: const TextStyle(fontSize: 10, color: Colors.white70),
                  ),
                  const SizedBox(height: 2),
                  Wrap(
                    spacing: 2,
                    children: [
                      for (final st in u.statuses)
                        Icon(
                          switch (st.kind) {
                            StatusKind.attackBuff => Icons.arrow_upward,
                            StatusKind.damageReduction => Icons.shield,
                            StatusKind.rooted => Icons.grass,
                            StatusKind.taunt => Icons.campaign,
                            StatusKind.reflect => Icons.flip,
                          },
                          size: 13,
                          color: st.kind == StatusKind.rooted
                              ? Colors.brown.shade300
                              : Colors.lightBlueAccent,
                        ),
                      for (final (i, cd) in u.tozCooldowns.indexed)
                        if (cd > 0)
                          Text(
                            'T${i + 1}⏳$cd',
                            style: const TextStyle(
                              fontSize: 9,
                              color: Colors.white54,
                            ),
                          ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: ratio,
                      minHeight: 7,
                      color: hpColor,
                      backgroundColor: Colors.white12,
                    ),
                  ),
                  Text(
                    '${u.hp}/${u.maxHp}',
                    style: const TextStyle(fontSize: 10),
                  ),
                ],
              ),
              if (flash != null)
                Positioned.fill(
                  child: Align(
                    alignment: Alignment.center,
                    child: Text(
                      flash!,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: flash!.startsWith('+')
                            ? Colors.greenAccent
                            : Colors.redAccent,
                        shadows: const [Shadow(blurRadius: 4)],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
