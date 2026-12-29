/// Üç Dünya (Murat 22 Ara): hikaye bitince açılan, sonsuz ilerlemeli üç
/// mod. Kurallar kam_core/worlds.dart'ta ve sunucuda; burası gösterir.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:kam_core/kam_core.dart';

import '../../sandbox/battle_screen.dart';
import '../../sandbox/setup_screen.dart';
import '../../sandbox/texts.dart' show heroDisplayName;
import '../audio/music.dart';
import '../heroes/hero_progress.dart';
import '../l10n/gen/app_localizations.dart';
import '../l10n/tx.dart';
import '../profile/player_avatar.dart';
import '../screens/market_panel.dart' show chestAsset, chestName;
import '../screens/settings_screen.dart' show KamPage;
import '../server/battle_room.dart';
import '../server/game_server.dart';
import '../theme.dart';
import '../ui_assets.dart';
import '../widgets/kam_tabs.dart';
import '../widgets/kam_widgets.dart';
import '../widgets/parchment.dart';
import '../widgets/reward_tile.dart';
import '../analytics/play_log.dart';

String worldName(World w) => switch (w) {
  World.tamag => 'Tamag',
  World.ucmag => 'Uçmağ',
  World.bozkir => tx('Bozkır', 'Steppe'),
};

String _worldRule(World w) => switch (w) {
  World.tamag => tx(
    'Yeraltına iniş. Yalnız Yeraltı takımı girebilir, herkes tam canla savaşır.',
    'The descent below. Only Underworld heroes may enter, at full health.',
  ),
  World.ucmag => tx(
    'Göğe yükseliş. Yalnız Gök takımı girebilir, herkes tam canla savaşır.',
    'The ascent to the heavens. Only Sky heroes may enter, at full health.',
  ),
  World.bozkir => tx(
    'Uzun yolculuk. Bütün kahramanlar girebilir, ama o anki canlarıyla savaşır.',
    'The long journey. Every hero may enter, but fights with the health they have.',
  ),
};

const _art = {
  World.tamag: 'assets/story/bg_b1_tamag.jpg',
  World.ucmag: 'assets/story/bg_b2_ulgen_bahce.jpg',
  World.bozkir: 'assets/story/bg_b2_kayali_bozkir.jpg',
};

class WorldsScreen extends StatefulWidget {
  const WorldsScreen({super.key, this.initial = World.tamag});

  final World initial;

  @override
  State<WorldsScreen> createState() => _WorldsScreenState();
}

class _WorldsScreenState extends State<WorldsScreen> {
  late World _w = widget.initial;
  bool _busy = false;
  Timer? _tick;

  PlayerData get _d => GameServer.instance.data;
  int get _now => GameServer.instance.now();
  String get _teamKey => 'world_${_w.name}';

  @override
  void initState() {
    super.initState();
    GameServer.instance.addListener(_changed);
    HeroProgress.loadAll();
    // Hafta sayacı ve Bozkır'da dolan canlar.
    _tick = Timer.periodic(const Duration(seconds: 5), (_) => _changed());
  }

  @override
  void dispose() {
    _tick?.cancel();
    GameServer.instance.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  void _snack(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(parchmentSnack(text, warn: true));

  List<String> get _team => [
    for (final id in _d.teams[_teamKey] ?? const <String>[])
      if (coreHeroById[id] case final h? when _d.owns(id) && _w.allows(h)) id,
  ];

  Future<List<String>?> _pickTeam() async {
    final ids = await Navigator.of(context).push<List<String>>(
      MaterialPageRoute(
        settings: const Seen('takim_secimi'),
        builder: (_) => SetupScreen(
          pvp: _w.remainingHp ? PvpPick.worldTired : PvpPick.world,
          allow: _w.allows,
        ),
      ),
    );
    if (ids == null || ids.isEmpty) return null;
    await GameServer.instance.call('set_team', {
      'kind': _teamKey,
      'heroes': ids,
    });
    return ids;
  }

  Future<void> _guard(Future<void> Function() run) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await run();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _fight() => _guard(() async {
    var ids = _team;
    if (ids.isEmpty) ids = await _pickTeam() ?? const [];
    if (ids.isEmpty || !mounted) return;
    final args = {'kind': 'world', 'world': _w.name, 'team': ids};
    final reply = await GameServer.instance.call('battle_start', args);
    final room = await BattleRoom.fromReply(reply, args);
    if (!mounted) return;
    if (room == null) {
      _snack(switch (reply.error) {
        'hero_down' => tx(
          'Takımında canı bitmiş kahraman var. Dolmasını bekle ya da takımı değiştir.',
          'A hero in your team has no health left. Wait for it to recover or change the team.',
        ),
        'team_rule' || 'bad_team' => tx(
          'Bu takım bu dünyaya giremez.',
          'This team cannot enter this world.',
        ),
        _ => tx('Bağlantı kurulamadı.', 'Could not connect.'),
      });
      return;
    }
    final run = room.record.world!;
    final music = Music.instance;
    final before = music.state;
    bool? won;
    try {
      won = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          settings: const Seen('savas'),
          builder: (_) => BattleScreen(
            setup: room.setup,
            room: room,
            vsBot: true,
            practice: true,
            story: true,
            bot: room.record.bot,
            botName: tx(
              '${worldName(run.world)} ${run.floor}. bölüm',
              '${worldName(run.world)}, stage ${run.floor}',
            ),
          ),
        ),
      );
    } finally {
      unawaited(music.restore(before));
    }
    if (won != true || !mounted) return;
    if (WorldRules.chestOf(run.floor) case final c?) {
      await _chestWon({c: 1});
    }
  });

  Future<void> _chestWon(Map<ChestKind, int> chests) => showParchmentDialog(
    context,
    title: tx('Boss yenildi!', 'Boss defeated!'),
    content: _Chests(chests),
    message: tx('Sandık envanterinde.', 'The chest is in your inventory.'),
    actions: [ParchmentAction(tx('Tamam', 'OK'), null, primary: true)],
  );

  Future<void> _skip() => _guard(() async {
    final r = await GameServer.instance.call('world_skip', {'world': _w.name});
    if (!mounted) return;
    if (!r.ok) return _snack(tx('Bağlantı kurulamadı.', 'Could not connect.'));
    final loot = Loot.fromJson(
      Map<String, Object?>.from(r.result['loot'] as Map),
    );
    final chests = <ChestKind, int>{};
    for (final c in r.result['chests'] as List) {
      final k = ChestKind.values.byName('$c');
      chests[k] = (chests[k] ?? 0) + 1;
    }
    await showParchmentDialog<void>(
      context,
      title: tx(
        '${r.result['from']}-${r.result['to']}. bölümler geçildi',
        'Stages ${r.result['from']}-${r.result['to']} cleared',
      ),
      content: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.5,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final (item, n) in lootItems(loot))
                    RewardTile(item: item, amount: n),
                ],
              ),
              if (chests.isNotEmpty) ...[
                const SizedBox(height: 10),
                _Chests(chests),
              ],
            ],
          ),
        ),
      ),
      actions: [ParchmentAction(tx('Tamam', 'OK'), null, primary: true)],
    );
  });

  String _untilReset() {
    final d = WorldRules.untilReset(_now);
    if (d.inDays > 0) {
      return tx(
        '${d.inDays} gün ${d.inHours % 24} saat',
        '${d.inDays}d ${d.inHours % 24}h',
      );
    }
    return tx(
      '${d.inHours} saat ${d.inMinutes % 60} dk',
      '${d.inHours}h ${d.inMinutes % 60}m',
    );
  }

  @override
  Widget build(BuildContext context) {
    final floor = _d.worldFloor(_w, _now);
    final skip = _d.worldSkipTo(_w, _now);
    final foes = worldFoes(_w, floor, WorldRules.weekOf(_now));
    final team = _team;
    final chest = WorldRules.chestOf(floor);
    return KamPage(
      title: tx('Üç Dünya', 'Three Worlds'),
      children: [
        KamTabs<World>(
          selected: _w,
          onChanged: (w) => setState(() => _w = w),
          tabs: [for (final w in World.values) (w, worldName(w), null, null)],
        ),
        const SizedBox(height: 12),
        KamPanel(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: AspectRatio(
                  aspectRatio: 2.2,
                  child: Image.asset(_art[_w]!, fit: BoxFit.cover),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                _worldRule(_w),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: KamColors.bone),
              ),
              const SizedBox(height: 6),
              Text(
                tx(
                  'Yeni haftaya ${_untilReset()} · Rekorun: ${_d.worldRecord(_w)}. bölüm',
                  'New week in ${_untilReset()} · Your record: stage ${_d.worldRecord(_w)}',
                ),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: KamColors.boneDim),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        KamPanel(
          padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionTitle(tx('$floor. BÖLÜM', 'STAGE $floor')),
              Text(
                chest == null
                    ? tx(
                        'Rakip seviyesi ${WorldRules.levelOf(floor)}',
                        'Rival level ${WorldRules.levelOf(floor)}',
                      )
                    : tx(
                        'Boss bölümü · ödül: ${chestName(L.of(context), chest)}',
                        'Boss stage · reward: ${chestName(L.of(context), chest)}',
                      ),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: KamColors.ember),
              ),
              const SizedBox(height: 10),
              HeroChips([for (final u in foes) (u.def.id, u.ownedTier)]),
              const SizedBox(height: 14),
              SectionTitle(tx('TAKIMIN', 'YOUR TEAM')),
              if (team.isEmpty)
                Text(
                  tx('Henüz takım kurmadın.', 'You have not set a team yet.'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: KamColors.bone),
                )
              else
                HeroChips([
                  for (final id in team) (id, _d.ownedTier(id)),
                ], hp: _w.remainingHp ? _hpOf : null),
              const SizedBox(height: 14),
              KamButton(
                label: tx('Savaş', 'Fight'),
                asset: UiAsset.iconBattle,
                icon: Icons.flash_on,
                busy: _busy,
                onPressed: _busy ? null : _fight,
              ),
              const SizedBox(height: 10),
              KamButton(
                label: tx('Takımı değiştir', 'Change team'),
                kind: KamButtonKind.secondary,
                onPressed: _busy ? null : _pickTeam,
              ),
              if (skip != null) ...[
                const SizedBox(height: 10),
                KamButton(
                  label: tx(
                    'Hızlı git: $skip. bölüm',
                    'Quick travel: stage $skip',
                  ),
                  kind: KamButtonKind.secondary,
                  icon: Icons.fast_forward,
                  onPressed: _busy ? null : _skip,
                ),
                const SizedBox(height: 4),
                Text(
                  tx(
                    'Atlanan bölümlerin ganimeti toplu verilir.',
                    'You receive the spoils of the skipped stages at once.',
                  ),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12,
                    color: KamColors.boneDim,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  double _hpOf(String id) => _d.hpRatio(coreHeroById[id]!, _now);
}

/// Kahraman yüzleri tek sırada; [hp] verilirse altında can çubuğu.
class HeroChips extends StatelessWidget {
  const HeroChips(this.heroes, {this.hp});

  final List<(String, int)> heroes;
  final double Function(String id)? hp;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      for (final (id, tier) in heroes)
        Flexible(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 66),
            child: LayoutBuilder(
              builder: (context, box) {
                // Erlik'in kart portresi yok, hikayedeki yüzü kullanılır.
                final key = id == 'erlik'
                    ? 'hikayeerlik_1'
                    : '${id}_${tier.clamp(1, 3)}';
                final size = (box.maxWidth - 8).clamp(30, 48).toDouble();
                return Column(
                  children: [
                    KamAvatar(
                      name: heroDisplayName(id),
                      size: size,
                      portrait: PlayerAvatars.path(key),
                      crop: PlayerAvatars.crop(key),
                      portraitAspect: PlayerAvatars.aspect(key),
                      background: PlayerAvatars.background(key),
                    ),
                    if (hp != null) ...[
                      const SizedBox(height: 4),
                      SizedBox(
                        width: size,
                        height: 5,
                        child: LinearProgressIndicator(
                          value: hp!(id),
                          color: KamColors.ember,
                          backgroundColor: Colors.black54,
                        ),
                      ),
                    ],
                    const SizedBox(height: 3),
                    Text(
                      heroDisplayName(id),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 11,
                        color: KamColors.bone,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
    ],
  );
}

class _Chests extends StatelessWidget {
  const _Chests(this.chests);

  final Map<ChestKind, int> chests;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      for (final e in chests.entries)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SlotIcon(chestAsset(e.key), Icons.inventory_2, size: 64),
              Text('${chestName(L.of(context), e.key)} ×${e.value}'),
            ],
          ),
        ),
    ],
  );
}
