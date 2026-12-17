import 'dart:math';

import 'package:flutter/material.dart';
import 'package:kam_engine/kam_engine.dart';

import '../app/audio/sfx.dart';
import 'battle_screen.dart';
import 'editor.dart';
import 'heroes.dart';
import 'texts.dart';

enum Opponent { bot, hotseat }

enum FirstMove { me, rival, random }

class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  final _picks = <Side, List<String>>{Side.a: [], Side.b: []};
  Side _editing = Side.a;
  Opponent _opponent = Opponent.bot;
  FirstMove _first = FirstMove.me;
  int _tier = 3;
  final _rnd = Random();

  List<String> get _current => _picks[_editing]!;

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

  void _randomize(Side side) {
    final ids = sandboxHeroes.map((h) => h.def.id).toList()..shuffle(_rnd);
    setState(() => _picks[side] = ids.take(5).toList());
  }

  void _start() {
    if (_picks[Side.b]!.isEmpty) _randomize(Side.b);
    SideSetup build(List<String> ids) => SideSetup(
      field: [
        for (final id in ids.take(3))
          UnitSetup(def: currentDef(id), ownedTier: _tier),
      ],
      bench: [
        for (final id in ids.skip(3))
          UnitSetup(def: currentDef(id), ownedTier: _tier),
      ],
      miracles: MiracleId.values.toSet(),
    );
    final first = switch (_first) {
      FirstMove.me => Side.a,
      FirstMove.rival => Side.b,
      FirstMove.random => _rnd.nextBool() ? Side.a : Side.b,
    };
    final setup = BattleSetup(
      mode: BattleMode.friendly,
      seed: _rnd.nextInt(1 << 31),
      firstSide: first,
      a: build(_picks[Side.a]!),
      b: build(_picks[Side.b]!),
    );
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            BattleScreen(setup: setup, vsBot: _opponent == Opponent.bot),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canStart =
        _picks[Side.a]!.isNotEmpty &&
        (_opponent == Opponent.bot || _picks[Side.b]!.isNotEmpty);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Motor Testi · Takım Seç'),
        actions: [
          IconButton(
            tooltip: 'Rastgele takım',
            icon: const Icon(Icons.casino),
            onPressed: () => _randomize(_editing),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: SegmentedButton<Side>(
              segments: [
                ButtonSegment(
                  value: Side.a,
                  label: Text('Senin takımın (${_picks[Side.a]!.length}/5)'),
                ),
                ButtonSegment(
                  value: Side.b,
                  label: Text('Rakip (${_picks[Side.b]!.length}/5)'),
                ),
              ],
              selected: {_editing},
              onSelectionChanged: (s) => setState(() => _editing = s.first),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Text(
              'İlk 3 seçilen sahaya, sonraki 2 yedeğe girer. Uzun bas: kahramanı düzenle. '
              '${_editing == Side.b && _opponent == Opponent.bot ? 'Boş bırakırsan rakip rastgele seçilir.' : ''}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.all(8),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 130,
                mainAxisExtent: 118,
                crossAxisSpacing: 6,
                mainAxisSpacing: 6,
              ),
              itemCount: sandboxHeroes.length,
              itemBuilder: (context, i) {
                final h = sandboxHeroes[i];
                final order = _current.indexOf(h.def.id);
                return _HeroPickCard(
                  hero: h,
                  def: currentDef(h.def.id),
                  edited: heroDefOverrides.containsKey(h.def.id),
                  order: order,
                  onTap: () => _toggle(h.def.id),
                  onLongPress: () async {
                    await editTemplate(context, h.def.id);
                    if (mounted) setState(() {});
                  },
                );
              },
            ),
          ),
          _options(context),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
              child: SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton.icon(
                  onPressed: canStart ? _start : null,
                  icon: const Icon(Icons.flash_on),
                  label: const Text('Savaşa başla'),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _options(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          DropdownButton<Opponent>(
            value: _opponent,
            items: const [
              DropdownMenuItem(value: Opponent.bot, child: Text('Rakip: Bot')),
              DropdownMenuItem(
                value: Opponent.hotseat,
                child: Text('Rakip: Aynı telefonda'),
              ),
            ],
            onChanged: (v) => setState(() => _opponent = v!),
          ),
          DropdownButton<FirstMove>(
            value: _first,
            items: const [
              DropdownMenuItem(value: FirstMove.me, child: Text('İlk: Sen')),
              DropdownMenuItem(
                value: FirstMove.rival,
                child: Text('İlk: Rakip'),
              ),
              DropdownMenuItem(
                value: FirstMove.random,
                child: Text('İlk: Rastgele'),
              ),
            ],
            onChanged: (v) => setState(() => _first = v!),
          ),
          DropdownButton<int>(
            value: _tier,
            items: const [
              DropdownMenuItem(value: 1, child: Text('Sahip kademe: I')),
              DropdownMenuItem(value: 2, child: Text('Sahip kademe: II')),
              DropdownMenuItem(value: 3, child: Text('Sahip kademe: III')),
            ],
            onChanged: (v) => setState(() => _tier = v!),
          ),
        ],
      ),
    );
  }
}

class _HeroPickCard extends StatelessWidget {
  const _HeroPickCard({
    required this.hero,
    required this.def,
    required this.edited,
    required this.order,
    required this.onTap,
    required this.onLongPress,
  });

  final SandboxHero hero;
  final HeroDef def;
  final bool edited;
  final int order;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final d = def;
    final selected = order >= 0;
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        decoration: BoxDecoration(
          color: selected
              ? teamColor(d.team).withValues(alpha: 0.35)
              : const Color(0xFF2A2018),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: teamColor(d.team),
            width: selected ? 3 : 1.5,
          ),
        ),
        padding: const EdgeInsets.all(6),
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hero.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  '${teamName(d.team)} · ${roleName(d.role)}',
                  style: TextStyle(fontSize: 11, color: teamColor(d.team)),
                ),
                const SizedBox(height: 4),
                ElementChip(d.element),
                const Spacer(),
                Text(
                  'Can ${d.baseStats.hp}\nSld ${d.baseStats.attack} · Sv ${d.baseStats.defense}',
                  style: const TextStyle(fontSize: 10, color: Colors.white70),
                ),
              ],
            ),
            if (selected)
              Positioned(
                right: 0,
                top: 0,
                child: CircleAvatar(
                  radius: 11,
                  backgroundColor: order < 3 ? Colors.amber : Colors.white54,
                  child: Text(
                    order < 3 ? '${order + 1}' : 'Y',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.black,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            if (edited)
              const Positioned(
                left: 0,
                bottom: 0,
                child: Icon(Icons.edit, size: 13, color: Colors.amber),
              ),
            if (hero.placeholder)
              const Positioned(
                right: 0,
                bottom: 0,
                child: Tooltip(
                  message: 'Rol, stat ve Töz geçici',
                  child: Icon(
                    Icons.construction,
                    size: 13,
                    color: Colors.white38,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class ElementChip extends StatelessWidget {
  const ElementChip(this.element, {super.key, this.small = false});

  final HeroElement element;
  final bool small;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: small ? 4 : 6, vertical: 1),
      decoration: BoxDecoration(
        color: elementColor(element).withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: elementColor(element)),
      ),
      child: Text(
        elementName(element),
        style: TextStyle(
          fontSize: small ? 9 : 11,
          color: elementColor(element),
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
