/// Test aracı: savaş içinde kahraman ve taraf düzenleme, savaş öncesi
/// kahraman şablonu düzenleme. Yalnız denge denemeleri içindir; düzenlemeler
/// motor kurallarının dışından yapılır ve PvP'de olmaz.
library;

import 'package:flutter/material.dart';
import 'package:kam_engine/kam_engine.dart';

import 'heroes.dart';
import 'texts.dart';

// -------------------------------------------------------------------------
// Ortak alanlar

/// Sayı alanı: −/+ düğmeli, elle yazılabilir.
class NumField extends StatefulWidget {
  const NumField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.step = 1,
    this.min,
    this.max,
    this.decimals = 0,
  });

  final String label;
  final num value;
  final ValueChanged<num> onChanged;
  final num step;
  final num? min;
  final num? max;
  final int decimals;

  @override
  State<NumField> createState() => _NumFieldState();
}

class _NumFieldState extends State<NumField> {
  late final TextEditingController _c = TextEditingController(
    text: _fmt(widget.value),
  );

  String _fmt(num v) => widget.decimals == 0
      ? v.round().toString()
      : v.toStringAsFixed(widget.decimals);

  num _clamp(num v) {
    if (widget.min != null && v < widget.min!) v = widget.min!;
    if (widget.max != null && v > widget.max!) v = widget.max!;
    return v;
  }

  void _set(num v) {
    v = _clamp(v);
    _c.text = _fmt(v);
    widget.onChanged(widget.decimals == 0 ? v.round() : v);
  }

  @override
  void didUpdateWidget(NumField old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value &&
        num.tryParse(_c.text.replaceAll(',', '.')) != widget.value) {
      _c.text = _fmt(widget.value);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(widget.label, style: const TextStyle(fontSize: 13)),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.remove, size: 18),
            onPressed: () => _set(
              (num.tryParse(_c.text.replaceAll(',', '.')) ?? widget.value) -
                  widget.step,
            ),
          ),
          SizedBox(
            width: 70,
            child: TextField(
              controller: _c,
              textAlign: TextAlign.center,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
                signed: true,
              ),
              decoration: const InputDecoration(
                isDense: true,
                contentPadding: EdgeInsets.symmetric(vertical: 6),
              ),
              onChanged: (t) {
                final v = num.tryParse(t.replaceAll(',', '.'));
                if (v != null) widget.onChanged(_clamp(v));
              },
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.add, size: 18),
            onPressed: () => _set(
              (num.tryParse(_c.text.replaceAll(',', '.')) ?? widget.value) +
                  widget.step,
            ),
          ),
        ],
      ),
    );
  }
}

Widget _section(String title) => Padding(
  padding: const EdgeInsets.only(top: 12, bottom: 4),
  child: Text(
    title,
    style: const TextStyle(
      fontWeight: FontWeight.bold,
      color: Color(0xFFF0C674),
    ),
  ),
);

Future<T?> _sheet<T>(
  BuildContext context,
  String title,
  Widget Function(StateSetter) body, {
  required List<Widget> Function(BuildContext) actions,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(ctx).size.height * 0.88,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                  child: Text(title, style: Theme.of(ctx).textTheme.titleLarge),
                ),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: body(setLocal),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: actions(ctx),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

// -------------------------------------------------------------------------
// Savaş içi: kahraman

/// [unit]'i düzenler. Temel stat ya da sahip kademe değişirse kahraman yeni
/// bir nesneyle değiştirilir. Değişiklik yapıldıysa açıklama döner.
Future<String?> editUnit(BuildContext context, BattleState state, Unit unit) {
  final name = heroById[unit.def.id]?.name ?? unit.def.id;
  var hp = unit.hp;
  var tier = unit.tier;
  var owned = unit.ownedTier;
  var baseHp = unit.baseStats.hp;
  var baseAtk = unit.baseStats.attack;
  var baseDef = unit.baseStats.defense;
  var flat = unit.flatAttackBonus;
  var cd1 = unit.tozCooldowns[0];
  var cd2 = unit.tozCooldowns[1];
  var attacked = unit.attackedThisSira;
  final statuses = unit.statuses.map((s) => s.copy()).toList();
  var location = unit.location;
  var newKind = StatusKind.attackBuff;
  var newValue = 20;
  var newTicks = 2;

  int maxHpFor(int t) => Stats(
    hp: baseHp,
    attack: baseAtk,
    defense: baseDef,
  ).scaled(_pow(Rules.tierStatGrowth, t - 1)).hp;

  return _sheet<String>(
    context,
    'Düzenle: $name',
    (setLocal) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _section('Durum'),
        NumField(
          label: 'Can (en çok ${maxHpFor(tier)})',
          value: hp,
          step: 5000,
          min: 0,
          max: maxHpFor(tier),
          onChanged: (v) => setLocal(() => hp = v.toInt()),
        ),
        Wrap(
          spacing: 6,
          children: [
            for (final p in [0.1, 0.25, 0.5, 1.0])
              ActionChip(
                label: Text('%${(p * 100).round()}'),
                onPressed: () =>
                    setLocal(() => hp = (maxHpFor(tier) * p).round()),
              ),
          ],
        ),
        Row(
          children: [
            const Expanded(
              child: Text('Kademe', style: TextStyle(fontSize: 13)),
            ),
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 1, label: Text('I')),
                ButtonSegment(value: 2, label: Text('II')),
                ButtonSegment(value: 3, label: Text('III')),
              ],
              selected: {tier},
              onSelectionChanged: (s) => setLocal(() {
                final ratio = hp / maxHpFor(tier);
                tier = s.first;
                if (owned < tier) owned = tier;
                hp = (maxHpFor(tier) * ratio).round();
              }),
            ),
          ],
        ),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Sahip kademe (evrim tavanı)',
                style: TextStyle(fontSize: 13),
              ),
            ),
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 1, label: Text('I')),
                ButtonSegment(value: 2, label: Text('II')),
                ButtonSegment(value: 3, label: Text('III')),
              ],
              selected: {owned},
              onSelectionChanged: (s) => setLocal(() {
                owned = s.first;
                if (tier > owned) tier = owned;
              }),
            ),
          ],
        ),
        Wrap(
          spacing: 6,
          children: [
            ChoiceChip(
              label: const Text('Saldırı hakkı var'),
              selected: !attacked,
              onSelected: (v) => setLocal(() => attacked = !v),
            ),
            if (location == UnitLocation.dead ||
                location == UnitLocation.withdrawn)
              ActionChip(
                avatar: const Icon(Icons.favorite, size: 16),
                label: const Text('Dirilt (yedeğe)'),
                onPressed: () => setLocal(() {
                  location = UnitLocation.bench;
                  if (hp <= 0) hp = maxHpFor(tier);
                }),
              ),
            if (location == UnitLocation.field)
              ActionChip(
                avatar: const Icon(Icons.close, size: 16),
                label: const Text('Öldür'),
                onPressed: () => setLocal(() {
                  location = UnitLocation.dead;
                  hp = 0;
                }),
              ),
          ],
        ),
        _section(
          'Temel statlar (1. kademe; her kademe ×${Rules.tierStatGrowth})',
        ),
        NumField(
          label: 'Can',
          value: baseHp,
          step: 5000,
          min: 1,
          onChanged: (v) => setLocal(() => baseHp = v.toInt()),
        ),
        NumField(
          label: 'Saldırı',
          value: baseAtk,
          step: 500,
          min: 0,
          onChanged: (v) => setLocal(() => baseAtk = v.toInt()),
        ),
        NumField(
          label: 'Savunma',
          value: baseDef,
          step: 5,
          min: 0,
          onChanged: (v) => setLocal(() => baseDef = v.toInt()),
        ),
        NumField(
          label: 'Ek saldırı (Kan Bedeli gibi)',
          value: flat,
          step: 10,
          onChanged: (v) => setLocal(() => flat = v.toInt()),
        ),
        _section('Töz beklemeleri'),
        NumField(
          label:
              'Töz 1 (${unit.def.toz1 == null ? '—' : tozName(unit.def.toz1!.id)})',
          value: cd1,
          min: 0,
          onChanged: (v) => setLocal(() => cd1 = v.toInt()),
        ),
        NumField(
          label:
              'Töz 2 (${unit.def.toz2 == null ? '—' : tozName(unit.def.toz2!.id)})',
          value: cd2,
          min: 0,
          onChanged: (v) => setLocal(() => cd2 = v.toInt()),
        ),
        _section('Etkiler'),
        for (final (i, st) in statuses.indexed)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(_statusText(st)),
            subtitle: Text('kaynak: ${sourceName(st.source)}'),
            trailing: IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: () => setLocal(() => statuses.removeAt(i)),
            ),
          ),
        Row(
          children: [
            DropdownButton<StatusKind>(
              value: newKind,
              items: const [
                DropdownMenuItem(
                  value: StatusKind.attackBuff,
                  child: Text('Saldırı +%'),
                ),
                DropdownMenuItem(
                  value: StatusKind.damageReduction,
                  child: Text('Hasar −%'),
                ),
                DropdownMenuItem(
                  value: StatusKind.rooted,
                  child: Text('Kök bağı'),
                ),
              ],
              onChanged: (v) => setLocal(() => newKind = v!),
            ),
          ],
        ),
        if (newKind != StatusKind.rooted)
          NumField(
            label: 'Yüzde',
            value: newValue,
            step: 5,
            onChanged: (v) => setLocal(() => newValue = v.toInt()),
          ),
        NumField(
          label: 'Süre (sıra)',
          value: newTicks,
          min: 1,
          onChanged: (v) => setLocal(() => newTicks = v.toInt()),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            icon: const Icon(Icons.add),
            label: const Text('Etki ekle'),
            onPressed: () => setLocal(() {
              final rooted = newKind == StatusKind.rooted;
              statuses.add(
                Status(
                  kind: newKind,
                  value: rooted ? 1 : newValue / 100,
                  ticksLeft: newTicks,
                  // Olumlu etkiler sahibinin, kök bağı kendi sırasında azalır.
                  tickOn: unit.side,
                  source: 'duzenleme',
                  sourceSide: rooted ? unit.side.other : unit.side,
                ),
              );
            }),
          ),
        ),
      ],
    ),
    actions: (ctx) => [
      TextButton(
        onPressed: () => Navigator.of(ctx).pop(),
        child: const Text('Vazgeç'),
      ),
      FilledButton(
        onPressed: () {
          final side = state.sideOf(unit.side);
          var u = unit;
          final statsChanged =
              baseHp != unit.baseStats.hp ||
              baseAtk != unit.baseStats.attack ||
              baseDef != unit.baseStats.defense ||
              owned != unit.ownedTier;
          if (statsChanged) {
            u =
                Unit(
                    id: unit.id,
                    def: unit.def,
                    side: unit.side,
                    ownedTier: owned,
                    tier: tier,
                    baseStats: Stats(
                      hp: baseHp,
                      attack: baseAtk,
                      defense: baseDef,
                    ),
                    hp: hp,
                    location: unit.location,
                    slot: unit.slot,
                  )
                  ..deployedOnSira = unit.deployedOnSira
                  ..sacrificed = unit.sacrificed;
            side.units[side.units.indexOf(unit)] = u;
          }
          u.tier = tier;
          u.hp = hp.clamp(0, u.maxHp);
          u.flatAttackBonus = flat;
          u.tozCooldowns
            ..[0] = cd1
            ..[1] = cd2;
          u.attackedThisSira = attacked;
          u.statuses
            ..clear()
            ..addAll(statuses);
          if (location != unit.location) {
            u.location = location;
            u.slot = null;
            if (location == UnitLocation.dead) u.hp = 0;
            if (location == UnitLocation.bench && u.hp <= 0) u.hp = u.maxHp;
          } else if (u.hp <= 0 && u.location == UnitLocation.field) {
            u.location = UnitLocation.dead;
            u.slot = null;
          }
          Navigator.of(ctx).pop(
            '[düzenleme] $name: can ${u.hp}/${u.maxHp}, '
            '${tierRoman[u.tier - 1]}. kademe, '
            'sld ${u.stats.attack} sv ${u.stats.defense}',
          );
        },
        child: const Text('Uygula'),
      ),
    ],
  );
}

String _statusText(Status st) => switch (st.kind) {
  StatusKind.attackBuff =>
    'Saldırı +%${(st.value * 100).round()} · ${st.ticksLeft} sıra',
  StatusKind.damageReduction =>
    'Hasar −%${(st.value * 100).round()} · ${st.ticksLeft} sıra',
  StatusKind.rooted => 'Kök bağı · ${st.ticksLeft} sıra',
  StatusKind.taunt => 'Üstüne çekme · ${st.ticksLeft} sıra',
  StatusKind.reflect =>
    'Yansıtma %${(st.value * 100).round()} · ${st.ticksLeft} sıra',
  StatusKind.cover =>
    'Hasar üstlenme %${(st.value * 100).round()} · ${st.ticksLeft} sıra',
  StatusKind.defenseBuff =>
    'Savunma +%${(st.value * 100).round()} · ${st.ticksLeft} sıra',
  StatusKind.untargetable => 'Hedef alınamaz · ${st.ticksLeft} sıra',
  StatusKind.empowered =>
    'İlk saldırı +%${(st.value * 100).round()} · ${st.ticksLeft} sıra',
  StatusKind.deathWard => 'Ölümü atlatır · ${st.ticksLeft} sıra',
  StatusKind.curseAura => 'Kırk Gün halesi · ${st.ticksLeft} sıra',
  StatusKind.cursed =>
    'Lanetli: saldırı −%${(st.value * 100).round()} · ${st.ticksLeft} sıra',
  StatusKind.shadowed => 'Kritik +%${(st.value * 100).round()} · bu sıra',
  StatusKind.sureCrit => 'Kesin kritik ×${st.value.round()}',
  StatusKind.defenseDown =>
    'Savunma −%${(st.value * 100).round()} · ${st.ticksLeft} sıra',
  StatusKind.regen =>
    'Şifa %${(st.value * 100).round()} · ${st.ticksLeft} sıra',
  StatusKind.held => 'Tutuldu · ${st.ticksLeft} sıra',
  StatusKind.lassoed => 'Kuruklandı · ${st.ticksLeft} sıra',
  StatusKind.counter => 'Karşı vuruş ×${st.value} · ${st.ticksLeft} sıra',
  StatusKind.blinded =>
    'Tutulma: ıska %${(st.value * 100).round()} · ${st.ticksLeft} sıra',
  StatusKind.marked =>
    'Av izi +%${(st.value * 100).round()} · ${st.ticksLeft} sıra',
  StatusKind.confused => 'Yol şaşırma · ${st.ticksLeft} sıra',
  StatusKind.poison =>
    'Zehir %${(st.value * 100).round()} · ${st.ticksLeft} sıra',
};

double _pow(double b, int e) {
  var r = 1.0;
  for (var i = 0; i < e; i++) {
    r *= b;
  }
  return r;
}

// -------------------------------------------------------------------------
// Savaş içi: taraf

Future<String?> editSide(BuildContext context, BattleState state, Side side) {
  final st = state.sideOf(side);
  var kut = st.kut;
  final used = Map<MiracleId, int>.from(st.usedMiracles);
  final effects = st.effects.map((e) => e.copy()).toList();
  var suppressed = st.passivesSuppressed;
  var newKind = SideEffectKind.tozLock;
  var newTicks = 3;
  final label = side == Side.a ? 'Sen' : 'Rakip';

  return _sheet<String>(
    context,
    'Taraf: $label',
    (setLocal) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _section('Kut'),
        NumField(
          label: 'Kut (tavan ${Rules.kutCap})',
          value: kut,
          min: 0,
          max: 99,
          onChanged: (v) => setLocal(() => kut = v.toInt()),
        ),
        Wrap(
          spacing: 6,
          children: [
            for (final v in [0, 5, 10, Rules.kutCap])
              ActionChip(
                label: Text('$v'),
                onPressed: () => setLocal(() => kut = v),
              ),
          ],
        ),
        _section('Kullanılmış mucizeler'),
        if (used.isEmpty)
          const Text('Yok', style: TextStyle(color: Colors.white54)),
        for (final m in used.keys.toList())
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text('${miracleName(m)} (tur ${used[m]})'),
            trailing: TextButton(
              onPressed: () => setLocal(() => used.remove(m)),
              child: const Text('Yeniden kullanılabilir yap'),
            ),
          ),
        _section('Taraf etkileri'),
        for (final (i, e) in effects.indexed)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(
              '${e.kind == SideEffectKind.tozLock ? 'Töz kilidi' : 'Mühür'} · '
              '${e.ticksLeft} · ${sourceName(e.source)}',
            ),
            trailing: IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: () => setLocal(() => effects.removeAt(i)),
            ),
          ),
        Row(
          children: [
            DropdownButton<SideEffectKind>(
              value: newKind,
              items: const [
                DropdownMenuItem(
                  value: SideEffectKind.tozLock,
                  child: Text('Töz kilidi'),
                ),
                DropdownMenuItem(
                  value: SideEffectKind.sealed,
                  child: Text('Mühür (ilk mucize boşa)'),
                ),
              ],
              onChanged: (v) => setLocal(() => newKind = v!),
            ),
            const Spacer(),
            TextButton.icon(
              icon: const Icon(Icons.add),
              label: const Text('Ekle'),
              onPressed: () => setLocal(
                () => effects.add(
                  SideEffect(
                    kind: newKind,
                    ticksLeft: newTicks,
                    source: 'duzenleme',
                  ),
                ),
              ),
            ),
          ],
        ),
        NumField(
          label: 'Yeni etkinin süresi (sıra)',
          value: newTicks,
          min: 1,
          onChanged: (v) => setLocal(() => newTicks = v.toInt()),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Pasifler sönük (Kargaşa bedeli)'),
          value: suppressed,
          onChanged: (v) => setLocal(() => suppressed = v),
        ),
      ],
    ),
    actions: (ctx) => [
      TextButton(
        onPressed: () => Navigator.of(ctx).pop(),
        child: const Text('Vazgeç'),
      ),
      FilledButton(
        onPressed: () {
          st.kut = kut;
          st.usedMiracles
            ..clear()
            ..addAll(used);
          st.effects
            ..clear()
            ..addAll(effects);
          st.passivesSuppressed = suppressed;
          Navigator.of(ctx).pop('[düzenleme] $label: Kut $kut');
        },
        child: const Text('Uygula'),
      ),
    ],
  );
}

// -------------------------------------------------------------------------
// Savaş öncesi: şablon

/// Kahraman şablonunu düzenler; sonuç [heroDefOverrides]'a yazılır ve sonraki
/// savaşlarda kullanılır.
Future<bool?> editTemplate(BuildContext context, String id) {
  final hero = heroById[id]!;
  final d = currentDef(id);
  var team = d.team;
  var element = d.element;
  var role = d.role;
  var hp = d.baseStats.hp;
  var atk = d.baseStats.attack;
  var def = d.baseStats.defense;
  final passive = d.passive;
  final pv = passive?.valuesByTier.map((r) => [...r]).toList();
  var threshold = passive?.threshold ?? 0;
  final toz = [d.toz1, d.toz2];
  final tozCost = [for (final t in toz) t?.kutCost ?? 0];
  final tozCd = [for (final t in toz) t?.cooldown ?? 0];
  // Her Töz'ün etkilerinin sayıları: [çarpan/yüzde, sıra].
  final tozNums = [
    for (final t in toz)
      [
        for (final e in t?.effects ?? const <TozEffect>[])
          switch (e) {
            TozDamage x => [x.multiplier, 0.0],
            TozTeamAttackBuff x => [x.percent * 100, x.sira.toDouble()],
            TozTeamHeal x => [x.percent * 100, 0.0],
            TozSelfGuard x => [x.reduction * 100, x.enemySira.toDouble()],
            TozSelfHeal x => [x.percent * 100, 0.0],
            TozStealKut x => [x.fallbackMultiplier, x.amount.toDouble()],
            TozCoverAllies x => [x.share * 100, x.enemySira.toDouble()],
            TozAreaDamage x => [x.multiplier, 0.0],
            TozTeamGuard x => [x.reduction * 100, x.enemySira.toDouble()],
            TozPoison x => [x.percent * 100, x.sira.toDouble()],
            TozConfuse _ => [0.0, 0.0],
            TozHold x => [0.0, x.sira.toDouble()],
            TozLasso x => [0.0, x.sira.toDouble()],
            TozAreaWeaken x => [x.attackDown * 100, x.sira.toDouble()],
            TozPackAttack x => [x.multiplier, 0.0],
            TozDrain x => [x.percent * 100, 0.0],
            TozExhaust x => [x.attackDown * 100, x.sira.toDouble()],
            TozArmorBreak x => [x.percent * 100, x.sira.toDouble()],
            TozRegen x => [x.percent * 100, x.sira.toDouble()],
            TozCarry x => [x.heal * 100, x.enemySira.toDouble()],
            TozCounter x => [x.multiplier, x.enemySira.toDouble()],
            TozDevour x => [x.multiplier, 0.0],
            TozEclipse x => [x.missChance * 100, x.enemySira.toDouble()],
            TozTransfuse x => [x.give * 100, 0.0],
            TozTeamReflect x => [x.percent * 100, x.enemySira.toDouble()],
            TozPullBack _ => [0.0, 0.0],
            TozRoot x => [0.0, x.sira.toDouble()],
            TozResetCooldowns _ => [0.0, 0.0],
            TozTakeFlight x => [
              x.nextAttackBonus * 100,
              x.enemySira.toDouble(),
            ],
            TozDeathWard x => [0.0, x.enemySira.toDouble()],
            TozCurse x => [x.attackDown * 100, x.enemySira.toDouble()],
            TozSureCrit x => [x.hits.toDouble(), 0.0],
            TozMark x => [x.bonus * 100, x.sira.toDouble()],
            TozExecute x => [x.multiplier, x.lowMultiplier],
            TozMultiHit x => [x.multiplier, x.hits.toDouble()],
            TozAllyHeal x => [x.percent * 100, 0.0],
            TozAllyGuard x => [x.reduction * 100, x.enemySira.toDouble()],
          },
      ],
  ];

  TozDef? rebuildToz(int i) {
    final t = toz[i];
    if (t == null) return null;
    return TozDef(
      id: t.id,
      kutCost: tozCost[i],
      cooldown: tozCd[i],
      target: t.target,
      effects: [
        for (final (j, e) in t.effects.indexed)
          switch (e) {
            TozDamage x => TozDamage(
              multiplier: tozNums[i][j][0],
              ignoreDefense: x.ignoreDefense,
            ),
            TozTeamAttackBuff _ => TozTeamAttackBuff(
              percent: tozNums[i][j][0] / 100,
              sira: tozNums[i][j][1].round(),
            ),
            TozTeamHeal _ => TozTeamHeal(percent: tozNums[i][j][0] / 100),
            TozSelfHeal _ => TozSelfHeal(percent: tozNums[i][j][0] / 100),
            TozSelfGuard x => TozSelfGuard(
              reduction: tozNums[i][j][0] / 100,
              reflect: x.reflect,
              enemySira: tozNums[i][j][1].round(),
              taunt: x.taunt,
            ),
            TozStealKut _ => TozStealKut(
              fallbackMultiplier: tozNums[i][j][0],
              amount: tozNums[i][j][1].round(),
            ),
            TozAreaDamage _ => TozAreaDamage(multiplier: tozNums[i][j][0]),
            TozConfuse x => x,
            TozHold _ => TozHold(sira: tozNums[i][j][1].round()),
            TozLasso _ => TozLasso(sira: tozNums[i][j][1].round()),
            TozAreaWeaken _ => TozAreaWeaken(
              attackDown: tozNums[i][j][0] / 100,
              sira: tozNums[i][j][1].round(),
            ),
            TozPackAttack _ => TozPackAttack(multiplier: tozNums[i][j][0]),
            TozDrain _ => TozDrain(percent: tozNums[i][j][0] / 100),
            TozExhaust x => TozExhaust(
              cooldownAdd: x.cooldownAdd,
              attackDown: tozNums[i][j][0] / 100,
              sira: tozNums[i][j][1].round(),
            ),
            TozArmorBreak _ => TozArmorBreak(
              percent: tozNums[i][j][0] / 100,
              sira: tozNums[i][j][1].round(),
            ),
            TozRegen _ => TozRegen(
              percent: tozNums[i][j][0] / 100,
              sira: tozNums[i][j][1].round(),
            ),
            TozCarry _ => TozCarry(
              heal: tozNums[i][j][0] / 100,
              enemySira: tozNums[i][j][1].round(),
            ),
            TozCounter _ => TozCounter(
              multiplier: tozNums[i][j][0],
              enemySira: tozNums[i][j][1].round(),
            ),
            TozDevour _ => TozDevour(multiplier: tozNums[i][j][0]),
            TozEclipse _ => TozEclipse(
              missChance: tozNums[i][j][0] / 100,
              enemySira: tozNums[i][j][1].round(),
            ),
            TozTransfuse x => TozTransfuse(
              give: tozNums[i][j][0] / 100,
              ratio: x.ratio,
              minHp: x.minHp,
            ),
            TozTeamReflect _ => TozTeamReflect(
              percent: tozNums[i][j][0] / 100,
              enemySira: tozNums[i][j][1].round(),
            ),
            TozPullBack x => x,
            TozRoot _ => TozRoot(sira: tozNums[i][j][1].round()),
            TozResetCooldowns x => x,
            TozTakeFlight _ => TozTakeFlight(
              nextAttackBonus: tozNums[i][j][0] / 100,
              enemySira: tozNums[i][j][1].round(),
            ),
            TozDeathWard _ => TozDeathWard(enemySira: tozNums[i][j][1].round()),
            TozCurse x => TozCurse(
              attackDown: tozNums[i][j][0] / 100,
              enemySira: tozNums[i][j][1].round(),
              curseSira: x.curseSira,
            ),
            TozSureCrit _ => TozSureCrit(hits: tozNums[i][j][0].round()),
            TozMark _ => TozMark(
              bonus: tozNums[i][j][0] / 100,
              sira: tozNums[i][j][1].round(),
            ),
            TozExecute x => TozExecute(
              multiplier: tozNums[i][j][0],
              threshold: x.threshold,
              lowMultiplier: tozNums[i][j][1],
            ),
            TozMultiHit _ => TozMultiHit(
              multiplier: tozNums[i][j][0],
              hits: tozNums[i][j][1].round(),
            ),
            TozPoison _ => TozPoison(
              percent: tozNums[i][j][0] / 100,
              sira: tozNums[i][j][1].round(),
            ),
            TozAllyHeal _ => TozAllyHeal(percent: tozNums[i][j][0] / 100),
            TozAllyGuard _ => TozAllyGuard(
              reduction: tozNums[i][j][0] / 100,
              enemySira: tozNums[i][j][1].round(),
            ),
            TozTeamGuard _ => TozTeamGuard(
              reduction: tozNums[i][j][0] / 100,
              enemySira: tozNums[i][j][1].round(),
            ),
            TozCoverAllies x => TozCoverAllies(
              share: tozNums[i][j][0] / 100,
              defenseBonus: x.defenseBonus,
              enemySira: tozNums[i][j][1].round(),
            ),
          },
      ],
    );
  }

  return _sheet<bool>(
    context,
    'Şablon: ${hero.name}',
    (setLocal) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Değişiklikler bu oturumda sonraki savaşlara uygulanır.',
          style: TextStyle(fontSize: 12, color: Colors.white54),
        ),
        _section('Kimlik'),
        Wrap(
          spacing: 8,
          children: [
            DropdownButton<Team>(
              value: team,
              items: [
                for (final t in Team.values)
                  DropdownMenuItem(value: t, child: Text(teamName(t))),
              ],
              onChanged: (v) => setLocal(() => team = v!),
            ),
            DropdownButton<HeroElement>(
              value: element,
              items: [
                for (final e in HeroElement.values)
                  DropdownMenuItem(value: e, child: Text(elementName(e))),
              ],
              onChanged: (v) => setLocal(() => element = v!),
            ),
            DropdownButton<Role>(
              value: role,
              items: [
                for (final r in Role.values)
                  DropdownMenuItem(value: r, child: Text(roleName(r))),
              ],
              onChanged: (v) => setLocal(() => role = v!),
            ),
          ],
        ),
        _section('Temel statlar (1. kademe)'),
        NumField(
          label: 'Can',
          value: hp,
          step: 50,
          min: 1,
          onChanged: (v) => setLocal(() => hp = v.toInt()),
        ),
        NumField(
          label: 'Saldırı',
          value: atk,
          step: 5,
          min: 0,
          onChanged: (v) => setLocal(() => atk = v.toInt()),
        ),
        NumField(
          label: 'Savunma',
          value: def,
          step: 5,
          min: 0,
          onChanged: (v) => setLocal(() => def = v.toInt()),
        ),
        if (passive != null && pv != null) ...[
          _section('Pasif: ${tozName(passive.id)} (%)'),
          for (var t = 0; t < pv.length; t++) ...[
            NumField(
              label: '${tierRoman[t]}. kademe: değer 1',
              value: pv[t][0] * 100,
              onChanged: (v) => setLocal(() => pv[t][0] = v / 100),
            ),
            if (pv[t].length > 1)
              NumField(
                label: '${tierRoman[t]}. kademe: eşik altı dost',
                value: pv[t][1] * 100,
                onChanged: (v) => setLocal(() => pv[t][1] = v / 100),
              ),
          ],
          NumField(
            label: 'Can eşiği %',
            value: threshold * 100,
            onChanged: (v) => setLocal(() => threshold = v / 100),
          ),
        ],
        for (var i = 0; i < 2; i++)
          if (toz[i] != null) ...[
            _section(
              'Töz ${i + 1}: ${tozName(toz[i]!.id)} (${i + 2}. kademeye sahip olunca)',
            ),
            NumField(
              label: 'Kut',
              value: tozCost[i],
              min: 0,
              onChanged: (v) => setLocal(() => tozCost[i] = v.toInt()),
            ),
            NumField(
              label: 'Bekleme (sıra)',
              value: tozCd[i],
              min: 0,
              onChanged: (v) => setLocal(() => tozCd[i] = v.toInt()),
            ),
            for (final (j, e) in toz[i]!.effects.indexed) ...[
              NumField(
                label: switch (e) {
                  TozDamage _ => 'Hasar çarpanı',
                  TozTeamAttackBuff _ => 'Saldırı artışı %',
                  TozTeamHeal _ => 'İyileşme %',
                  TozSelfGuard _ => 'Hasar azaltma %',
                  TozSelfHeal _ => 'Kendini iyileştirme %',
                  TozStealKut _ => 'Kut yoksa hasar çarpanı',
                  TozCoverAllies _ => 'Üstlenilen hasar %',
                  TozAreaDamage _ => 'Tüm düşmanlara hasar çarpanı',
                  TozTeamGuard _ => 'Dostlara hasar azaltma %',
                  TozPoison _ => 'Zehir (sıra başı can %)',
                  TozConfuse _ => 'Yol şaşırtma (ayar yok)',
                  TozHold _ => 'Tutma (ayar yok)',
                  TozLasso _ => 'Kuruk (ayar yok)',
                  TozAreaWeaken _ => 'Saldırı düşüşü %',
                  TozPackAttack _ => 'Vuruş çarpanı',
                  TozDrain _ => 'Sökülen can (maks can %)',
                  TozExhaust _ => 'Saldırı düşüşü %',
                  TozArmorBreak _ => 'Savunma düşüşü %',
                  TozRegen _ => 'Sıra başı şifa %',
                  TozCarry _ => 'Şifa %',
                  TozCounter _ => 'Karşı vuruş çarpanı',
                  TozDevour _ => 'Hasar çarpanı',
                  TozEclipse _ => 'Iska olasılığı %',
                  TozTransfuse _ => 'Verilen can (maks can %)',
                  TozTeamReflect _ => 'Yansıtma %',
                  TozPullBack _ => 'Geri çekme (ayar yok)',
                  TozRoot _ => 'Kilit (ayar yok)',
                  TozResetCooldowns _ => 'Bekleme sıfırlama (ayar yok)',
                  TozTakeFlight _ => 'İnişte ilk saldırı artışı %',
                  TozDeathWard _ => 'Ölümü atlatma (ayar yok)',
                  TozCurse _ => 'Lanetlinin saldırı düşüşü %',
                  TozSureCrit _ => 'Kesin kritik vuruş sayısı',
                  TozMark _ => 'İşaretliye ek hasar %',
                  TozExecute _ => 'Hasar çarpanı',
                  TozMultiHit _ => 'Vuruş başı hasar çarpanı',
                  TozAllyHeal _ => 'Dostu iyileştirme %',
                  TozAllyGuard _ => 'Dosta hasar azaltma %',
                },
                value: tozNums[i][j][0],
                step:
                    e is TozDamage ||
                        e is TozStealKut ||
                        e is TozAreaDamage ||
                        e is TozMultiHit ||
                        e is TozExecute
                    ? 0.1
                    : 5,
                decimals:
                    e is TozDamage ||
                        e is TozStealKut ||
                        e is TozAreaDamage ||
                        e is TozMultiHit ||
                        e is TozExecute
                    ? 1
                    : 0,
                onChanged: (v) =>
                    setLocal(() => tozNums[i][j][0] = v.toDouble()),
              ),
              if (e is TozTeamAttackBuff)
                NumField(
                  label: 'Süre (sıra)',
                  value: tozNums[i][j][1],
                  min: 1,
                  onChanged: (v) =>
                      setLocal(() => tozNums[i][j][1] = v.toDouble()),
                ),
            ],
          ],
      ],
    ),
    actions: (ctx) => [
      TextButton(
        onPressed: () {
          heroDefOverrides.remove(id);
          Navigator.of(ctx).pop(true);
        },
        child: const Text('Varsayılana dön'),
      ),
      const Spacer(),
      TextButton(
        onPressed: () => Navigator.of(ctx).pop(),
        child: const Text('Vazgeç'),
      ),
      FilledButton(
        onPressed: () {
          heroDefOverrides[id] = HeroDef(
            id: d.id,
            team: team,
            element: element,
            role: role,
            baseStats: Stats(hp: hp, attack: atk, defense: def),
            passive: passive == null
                ? null
                : PassiveDef(
                    id: passive.id,
                    kind: passive.kind,
                    valuesByTier: pv!,
                    threshold: threshold,
                  ),
            toz1: rebuildToz(0),
            toz2: rebuildToz(1),
          );
          Navigator.of(ctx).pop(true);
        },
        child: const Text('Kaydet'),
      ),
    ],
  );
}
