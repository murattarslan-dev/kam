/// Erlik'in Kapısı: bütün oyuncuların birlikte aşındırdığı ortak boss
/// etkinliği (Murat 29 Ara). Kurallar kam_core/boss_event.dart'ta ve
/// sunucuda; burası gösterir.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:kam_core/kam_core.dart';

import '../../sandbox/battle_screen.dart';
import '../../sandbox/setup_screen.dart';
import '../analytics/play_log.dart';
import '../audio/music.dart';
import '../heroes/hero_progress.dart';
import '../l10n/tx.dart';
import '../profile/looks.dart';
import '../profile/player_avatar.dart';
import '../pvp/pvp_service.dart';
import '../screens/chest_open.dart';
import '../screens/profile_screen.dart' show PlayerProfileScreen;
import '../screens/settings_screen.dart' show KamPage;
import '../server/battle_room.dart';
import '../server/game_server.dart';
import '../theme.dart';
import '../ui_assets.dart';
import '../widgets/kam_tabs.dart';
import '../widgets/kam_widgets.dart';
import '../widgets/parchment.dart';
import '../worlds/worlds_screen.dart' show HeroChips;
import 'event_service.dart';
import 'events_screen.dart' show EventArt, eventTimeText, eventTitle;

/// Etkinlik listesindeki kartı; takvimi kam_core'da.
KamEvent get bossGateEvent => KamEvent(
  id: erlikGate.id,
  kind: 'boss',
  startsAt: DateTime.fromMillisecondsSinceEpoch(erlikGate.startsMs),
  endsAt: DateTime.fromMillisecondsSinceEpoch(erlikGate.endsMs),
);

/// Sıralama satırı.
class BossRank {
  const BossRank(this.id, this.name, this.points, this.rank);

  final String id;
  final String name;
  final int points;
  final int rank;

  static BossRank? of(Object? j) => j is Map
      ? BossRank(
          '${j['id']}',
          '${j['name'] ?? '?'}',
          (j['points'] as num?)?.toInt() ?? 0,
          (j['rank'] as num?)?.toInt() ?? 0,
        )
      : null;
}

/// Kapının ortak durumu (sunucunun event_board cevabı).
class BossBoard {
  const BossBoard({
    this.gate = 0,
    this.players = 0,
    this.top = const [],
    this.me,
  });

  factory BossBoard.fromJson(Map<String, Object?> j) => BossBoard(
    gate: (j['gate'] as num?)?.toInt() ?? 0,
    players: (j['players'] as num?)?.toInt() ?? 0,
    top: [for (final r in j['top'] as List? ?? const []) ?BossRank.of(r)],
    me: BossRank.of(j['me']),
  );

  /// Açılan pay, binde.
  final int gate;
  final int players;
  final List<BossRank> top;
  final BossRank? me;
}

const _teamKey = 'boss';

enum _Tab {
  gate('kapi'),
  tasks('gorev'),
  shop('dukkan'),
  ranking('siralama');

  const _Tab(this.seen);

  final String seen;
}

class BossGateScreen extends StatefulWidget {
  const BossGateScreen({super.key, this.demo});

  /// Testte sunucusuz çizim için hazır durum.
  @visibleForTesting
  final BossBoard? demo;

  @override
  State<BossGateScreen> createState() => _BossGateScreenState();
}

class _BossGateScreenState extends State<BossGateScreen> {
  _Tab _tab = _Tab.gate;
  BossLevel _level = BossLevel.one;
  late BossBoard? _board = widget.demo;
  bool _busy = false;
  Timer? _tick;

  PlayerData get _d => GameServer.instance.data;
  int get _now => GameServer.instance.now();
  bool get _active => erlikGate.active(_now);

  @override
  void initState() {
    super.initState();
    GameServer.instance.addListener(_changed);
    HeroProgress.loadAll();
    unawaited(_load());
    _tick = Timer.periodic(const Duration(seconds: 30), (_) => _load());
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

  Future<void> _load() async {
    if (widget.demo != null || !erlikGate.started(_now)) return _changed();
    final r = await GameServer.instance.call('event_board', const {});
    if (r.ok) _board = BossBoard.fromJson(r.result);
    _changed();
  }

  void _snack(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(parchmentSnack(text, warn: true));

  String _why(String? code) => switch (code) {
    'no_ticket' => tx(
      'Bugünkü savaşların bitti. Yarın yine gel.',
      'You have no fights left today. Come back tomorrow.',
    ),
    'not_started' => tx('Kapı henüz aralanmadı.', 'The gate is still shut.'),
    'ended' => tx('Etkinlik bitti.', 'The event is over.'),
    'not_enough' => tx('Nişanın yetmiyor.', 'You do not have enough seals.'),
    'bad_team' => tx(
      'Bu takımla girilemez, takımını yeniden kur.',
      'This team cannot enter, build it again.',
    ),
    _ => tx('Bağlantı kurulamadı.', 'Could not connect.'),
  };

  Future<void> _guard(Future<void> Function() run) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await run();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ----------------------------------------------------------------- savaş

  List<String> get _team => [
    for (final id in _d.teams[_teamKey] ?? const <String>[])
      if (coreHeroById.containsKey(id) && _d.owns(id)) id,
  ];

  Future<List<String>> _pickTeam() async {
    final ids = await Navigator.of(context).push<List<String>>(
      MaterialPageRoute(
        settings: const Seen('takim_secimi'),
        builder: (_) => const SetupScreen(pvp: PvpPick.boss),
      ),
    );
    if (ids == null || ids.isEmpty) return const [];
    await GameServer.instance.call('set_team', {
      'kind': _teamKey,
      'heroes': ids,
    });
    return ids;
  }

  Future<void> _fight() => _guard(() async {
    var ids = _team;
    if (ids.isEmpty) ids = await _pickTeam();
    if (ids.isEmpty || !mounted) return;
    final args = {'kind': 'boss', 'level': _level.name, 'team': ids};
    final reply = await GameServer.instance.call('battle_start', args);
    final room = await BattleRoom.fromReply(reply, args);
    if (!mounted) return;
    if (room == null) return _snack(_why(reply.error));
    final music = Music.instance;
    final before = music.state;
    try {
      await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          settings: const Seen('savas'),
          builder: (_) => BattleScreen(
            setup: room.setup,
            room: room,
            vsBot: true,
            practice: true,
            story: true,
            music: MusicTrack.erlik,
            bot: room.record.bot,
            botName: tx('Erlik Han', 'Erlik Khan'),
          ),
        ),
      );
    } finally {
      unawaited(music.restore(before));
    }
    if (!mounted) return;
    unawaited(_load());
    await showParchmentDialog<void>(
      context,
      title: tx('Kapı sarsıldı', 'The gate shook'),
      message: tx(
        'Erlik Han\'a ${kamNum(_d.event.run)} hasar puanı vurdun.\n'
            'Toplamın ${kamNum(_d.event.points)}.',
        'You dealt ${kamNum(_d.event.run)} damage points to Erlik Khan.\n'
            'Your total is ${kamNum(_d.event.points)}.',
      ),
      actions: [ParchmentAction(tx('Tamam', 'OK'), null, primary: true)],
    );
  });

  // ----------------------------------------------------------- ödül, dükkân

  Future<void> _claimQuarter(int q) => _guard(() async {
    final r = await GameServer.instance.call('event_quarter', {'quarter': q});
    if (!mounted) return;
    final prize = r.result['prize'];
    if (!r.ok || prize is! Map) return _snack(_why(r.error));
    await showPrizeFlow(
      context,
      title: tx('Kapının $q. çeyreği', 'Gate, quarter $q'),
      prize: TourPrize.fromJson(prize.cast<String, Object?>()),
    );
  });

  Future<void> _claimTask(EventTask t) => _guard(() async {
    final r = await GameServer.instance.call('event_task', {'task': t.name});
    if (mounted && !r.ok) _snack(_why(r.error));
  });

  Future<void> _buy(EventGood g) => _guard(() async {
    final r = await GameServer.instance.call('event_buy', {'good': g.name});
    if (!mounted) return;
    if (!r.ok) return _snack(_why(r.error));
    if (g == EventGood.shards) {
      await showPrizeFlow(
        context,
        title: tx('Seçmeli parça', 'Shards of your choice'),
        prize: const TourPrize(shards: BossRules.goodShards),
      );
      return;
    }
    if (g == EventGood.chest) return openChestFlow(context, ChestKind.event);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(parchmentSnack(tx('Senin oldu.', 'It is yours.')));
  });

  // ----------------------------------------------------------------- çizim

  @override
  Widget build(BuildContext context) => KamPage(
    title: eventTitle(bossGateEvent),
    maxWidth: 640,
    children: [
      _header(),
      const SizedBox(height: 14),
      KamTabs<_Tab>(
        selected: _tab,
        onChanged: (t) {
          PlayLog.instance.tab(context, t.seen);
          setState(() => _tab = t);
        },
        tabs: [
          (_Tab.gate, tx('Savaş', 'Fight'), UiAsset.iconBattle, null),
          (_Tab.tasks, tx('Görev', 'Tasks'), UiAsset.iconReady, null),
          (_Tab.shop, tx('Dükkân', 'Shop'), UiAsset.iconMarket, null),
          (_Tab.ranking, tx('Sıra', 'Rank'), UiAsset.iconLeaderboard, null),
        ],
      ),
      const SizedBox(height: 12),
      ...switch (_tab) {
        _Tab.gate => [_fightPanel()],
        _Tab.tasks => [_tasksPanel()],
        _Tab.shop => [_shopPanel()],
        _Tab.ranking => [
          _rankingPanel(),
          const SizedBox(height: 14),
          _prizes(),
        ],
      },
    ],
  );

  static const _dim = TextStyle(fontSize: 13, color: KamColors.boneDim);
  static const _strong = TextStyle(
    fontFamily: KamFonts.title,
    fontWeight: FontWeight.w700,
    fontSize: 14,
    color: KamColors.bone,
  );

  Widget _header() {
    final board = _board ?? const BossBoard();
    final open = (board.gate / 1000).clamp(0.0, 1.0);
    return KamPanel(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: AspectRatio(
              aspectRatio: 1600 / 686,
              child: EventArt(bossGateEvent),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            eventTimeText(bossGateEvent),
            textAlign: TextAlign.center,
            style: _strong.copyWith(color: KamColors.ember),
          ),
          const SizedBox(height: 6),
          Text(
            tx(
              'Her savaşın Tamag\'ın kapısını biraz daha yıkar. Kapı bütün '
                  'oyuncuların ortak hedefi: her çeyrekte katılan herkes ödül alır.',
              'Every fight breaks the gate of Tamag a little more. The gate is a '
                  'shared goal: at every quarter everyone who joined is rewarded.',
            ),
            textAlign: TextAlign.center,
            style: _dim,
          ),
          const SizedBox(height: 12),
          _GateBar(open),
          const SizedBox(height: 6),
          Text(
            tx(
              'Kapı %${(open * 100).floor()} yıkıldı · ${board.players} oyuncu',
              '${(open * 100).floor()}% of the gate is down · ${board.players} players',
            ),
            textAlign: TextAlign.center,
            style: _strong,
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var q = 1; q <= BossRules.quarters; q++)
                Expanded(child: _quarter(q, board.gate)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _quarter(int q, int gate) {
    final reached = gate * BossRules.quarters >= q * 1000;
    final claimed = _d.event.quarters.contains(q);
    final can =
        reached &&
        !claimed &&
        _d.event.id == erlikGate.id &&
        _d.event.points > 0;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Column(
        children: [
          Opacity(
            opacity: claimed ? 0.45 : 1,
            child: const SlotIcon(
              UiAsset.chestEvent,
              Icons.card_giftcard,
              size: 40,
            ),
          ),
          Text(tx('%${q * 25}', '${q * 25}%'), style: _strong),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: claimed
                ? Text(tx('Alındı', 'Claimed'), style: _dim)
                : can
                ? KamSmallButton(
                    label: tx('Al', 'Claim'),
                    onTap: _busy ? null : () => _claimQuarter(q),
                  )
                : _prizeText(BossRules.quarterPrizes[q - 1]),
          ),
        ],
      ),
    );
  }

  Widget _prizeText(TourPrize p) => Column(
    children: [
      for (final (item, n) in _items(p))
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SlotIcon(item, Icons.redeem, size: 16),
            const SizedBox(width: 3),
            Text(kamNum(n), style: _dim),
          ],
        ),
    ],
  );

  List<(UiAsset, int)> _items(TourPrize p) => [
    if (p.crystals > 0) (UiAsset.iconCrystal, p.crystals),
    if (p.akce > 0) (UiAsset.iconAkce, p.akce),
    if (p.shards > 0) (UiAsset.iconShard, p.shards),
  ];

  Widget _fightPanel() {
    final team = _team;
    final left = _d.bossFightsLeft(_now);
    return KamPanel(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(tx('ERLİK\'İN GÜCÜ', 'ERLIK\'S STRENGTH')),
          KamTabs<BossLevel>(
            selected: _level,
            onChanged: (l) => setState(() => _level = l),
            tabs: [
              for (final l in BossLevel.values) (l, '×${l.factor}', null, null),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            _level == BossLevel.one
                ? tx(
                    'Erlik takımına göre güçlenir. Üstün gelmek zor; amaç, düşmeden önce en çok hasarı vermek.',
                    'Erlik grows with your team. He is hard to beat; deal as much damage as you can before you fall.',
                  )
                : tx(
                    'Daha dayanıklı ve daha sert vurur, ama verdiğin hasar ×${_level.factor} puan eder.',
                    'He is tougher and hits harder, but your damage is worth ×${_level.factor} points.',
                  ),
            textAlign: TextAlign.center,
            style: _dim,
          ),
          const SizedBox(height: 14),
          SectionTitle(tx('TAKIMIN', 'YOUR TEAM')),
          if (team.isEmpty)
            Text(
              tx('Henüz takım kurmadın.', 'You have not set a team yet.'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: KamColors.bone),
            )
          else
            HeroChips([for (final id in team) (id, _d.ownedTier(id))]),
          const SizedBox(height: 14),
          Text(
            tx(
              'Bugün kalan savaş: $left/${BossRules.fightsPerDay}',
              'Fights left today: $left/${BossRules.fightsPerDay}',
            ),
            textAlign: TextAlign.center,
            style: _strong,
          ),
          const SizedBox(height: 10),
          KamButton(
            label: tx('Savaş', 'Fight'),
            asset: UiAsset.iconBattle,
            icon: Icons.flash_on,
            busy: _busy,
            onPressed: _busy || !_active || left <= 0 ? null : _fight,
          ),
          const SizedBox(height: 10),
          KamButton(
            label: tx('Takımı değiştir', 'Change team'),
            kind: KamButtonKind.secondary,
            onPressed: _busy ? null : _pickTeam,
          ),
          if (_d.event.best > 0) ...[
            const SizedBox(height: 10),
            Text(
              tx(
                'En iyi savaşın ${kamNum(_d.event.best)} · toplam ${kamNum(_d.event.points)} puan',
                'Best fight ${kamNum(_d.event.best)} · total ${kamNum(_d.event.points)} points',
              ),
              textAlign: TextAlign.center,
              style: _dim,
            ),
          ],
        ],
      ),
    );
  }

  Widget _badges() => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      const SlotIcon(UiAsset.mailSeal, Icons.verified, size: 26),
      const SizedBox(width: 6),
      Text(
        tx('${_d.event.badges} nişan', '${_d.event.badges} seals'),
        style: _strong.copyWith(color: KamColors.gold, fontSize: 16),
      ),
    ],
  );

  String _taskName(EventTask t) => switch (t) {
    EventTask.boss => tx(
      'Erlik\'le ${t.goal} kez savaş',
      'Fight Erlik ${t.goal} times',
    ),
    EventTask.battle => tx(
      'Başka ${t.goal} savaş bitir',
      'Finish ${t.goal} other battles',
    ),
    EventTask.chest => tx('Bir sandık aç', 'Open a chest'),
    EventTask.market => tx(
      'Pazardan al ya da takas yap',
      'Buy or trade in the Market',
    ),
  };

  Widget _row({
    required Widget icon,
    required String title,
    required String note,
    required Widget action,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      children: [
        SizedBox(width: 46, child: Center(child: icon)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: _strong),
              const SizedBox(height: 2),
              Text(note, style: _dim),
            ],
          ),
        ),
        const SizedBox(width: 8),
        action,
      ],
    ),
  );

  Widget _tasksPanel() => KamPanel(
    padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(tx('BUGÜNÜN GÖREVLERİ', 'TODAY\'S TASKS')),
        _badges(),
        const SizedBox(height: 6),
        for (final t in BossRules.tasksOf(_now))
          () {
            final done = _d.taskDone(t, _now);
            return _row(
              icon: SlotIcon(
                switch (t) {
                  EventTask.boss => UiAsset.iconChallenge,
                  EventTask.battle => UiAsset.iconBattle,
                  EventTask.chest => UiAsset.chestDaily,
                  EventTask.market => UiAsset.iconMarket,
                },
                Icons.task_alt,
                size: 38,
              ),
              title: _taskName(t),
              note: tx(
                '$done/${t.goal} · ${BossRules.taskBadges} nişan',
                '$done/${t.goal} · ${BossRules.taskBadges} seals',
              ),
              action: _d.taskClaimed(t, _now)
                  ? Text(tx('Alındı', 'Claimed'), style: _dim)
                  : KamSmallButton(
                      label: tx('Al', 'Claim'),
                      onTap: _busy || !_active || done < t.goal
                          ? null
                          : () => _claimTask(t),
                    ),
            );
          }(),
        const SizedBox(height: 6),
        Text(
          tx(
            'Üçünü de bitirince ${BossRules.dayCrystals} kristal daha gelir. Görevler gece yarısı yenilenir.',
            'Finish all three for ${BossRules.dayCrystals} more crystals. Tasks renew at midnight (UTC+3).',
          ),
          textAlign: TextAlign.center,
          style: _dim,
        ),
      ],
    ),
  );

  Widget _goodIcon(EventGood g) {
    if (g == EventGood.frame) {
      final path = lookPath(BossRules.goodFrame, LookKind.frame);
      return path == null
          ? const SizedBox(width: 44, height: 44)
          : Image.asset(path, width: 46, height: 46);
    }
    return SlotIcon(
      switch (g) {
        EventGood.chest => UiAsset.chestEvent,
        EventGood.akce => UiAsset.iconAkce,
        _ => UiAsset.iconShard,
      },
      Icons.redeem,
      size: 40,
    );
  }

  Widget _shopPanel() => KamPanel(
    padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(tx('NİŞAN DÜKKÂNI', 'SEAL SHOP')),
        _badges(),
        const SizedBox(height: 6),
        for (final g in EventGood.values)
          () {
            final left = _d.goodLeft(g);
            return _row(
              icon: _goodIcon(g),
              title: switch (g) {
                EventGood.frame => tx('Tamag çerçevesi', 'Tamag frame'),
                EventGood.shards => tx(
                  '${BossRules.goodShards} seçmeli parça',
                  '${BossRules.goodShards} shards of your choice',
                ),
                EventGood.chest => tx('Etkinlik sandığı', 'Event chest'),
                EventGood.akce => '${kamNum(BossRules.goodAkce)} akçe',
              },
              note: left <= 0
                  ? tx('Hepsini aldın', 'Sold out')
                  : g == EventGood.frame
                  ? tx('Yalnız bu etkinlikte', 'Only in this event')
                  : tx('$left tane kaldı', '$left left'),
              action: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SlotIcon(UiAsset.mailSeal, Icons.verified, size: 20),
                  const SizedBox(width: 4),
                  KamSmallButton(
                    label: '${g.price}',
                    onTap:
                        _busy ||
                            !_active ||
                            left <= 0 ||
                            _d.event.badges < g.price
                        ? null
                        : () => _buy(g),
                  ),
                ],
              ),
            );
          }(),
        const SizedBox(height: 6),
        Text(
          tx(
            'Harcamadığın her nişan etkinlik bitince ${BossRules.badgeAkce} akçeye döner.',
            'Every unspent seal turns into ${BossRules.badgeAkce} akçe when the event ends.',
          ),
          textAlign: TextAlign.center,
          style: _dim,
        ),
      ],
    ),
  );

  Widget _rankRow(BossRank r) {
    final mine = r.id == (_board?.me?.id ?? PvpService.myId);
    final color = mine ? KamColors.gold : KamColors.bone;
    return InkWell(
      onTap: () =>
          PlayerProfileScreen.open(context, playerId: r.id, name: r.name),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            SizedBox(
              width: 34,
              child: Text(
                '${r.rank}.',
                textAlign: TextAlign.center,
                style: _strong.copyWith(color: color),
              ),
            ),
            const SizedBox(width: 8),
            PlayerAvatar(playerId: r.id, name: r.name, size: 34),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                r.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: color),
              ),
            ),
            const SizedBox(width: 8),
            Text(kamNum(r.points), style: _strong.copyWith(color: color)),
          ],
        ),
      ),
    );
  }

  Widget _rankingPanel() {
    final b = _board;
    final me = b?.me;
    return KamPanel(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(tx('HASAR SIRALAMASI', 'DAMAGE RANKING')),
          if (b == null || b.top.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Text(
                tx(
                  'Kapıya henüz kimse vurmadı.',
                  'No one has struck the gate yet.',
                ),
                textAlign: TextAlign.center,
                style: _dim,
              ),
            )
          else ...[
            for (final r in b.top) _rankRow(r),
            if (me != null && !b.top.any((r) => r.id == me.id)) ...[
              const Divider(color: KamColors.bronze),
              _rankRow(me),
            ],
          ],
        ],
      ),
    );
  }

  Widget _prizes() => KamPanel(
    padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(tx('SIRALAMA ÖDÜLÜ', 'RANKING REWARDS')),
        for (final (label, rank) in const [('1', 1), ('2-3', 2), ('4-10', 4)])
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                Expanded(child: Text('$label.', style: _strong)),
                for (final (item, n) in _items(BossRules.rankPrize(rank)!)) ...[
                  SlotIcon(item, Icons.redeem, size: 22),
                  const SizedBox(width: 4),
                  Text('$n', style: _strong),
                  const SizedBox(width: 14),
                ],
              ],
            ),
          ),
        const SizedBox(height: 4),
        Text(
          tx(
            'Etkinlik bitince posta kutuna gelir.',
            'Sent to your mailbox when the event ends.',
          ),
          textAlign: TextAlign.center,
          style: _dim,
        ),
      ],
    ),
  );
}

/// Kapının yıkılan payı; çeyreklerde çentik.
class _GateBar extends StatelessWidget {
  const _GateBar(this.open);

  final double open;

  @override
  Widget build(BuildContext context) => Container(
    height: 20,
    decoration: BoxDecoration(
      color: const Color(0xFF120B08),
      border: Border.all(color: KamColors.bronze, width: 1.5),
      borderRadius: BorderRadius.circular(4),
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(3),
      child: Stack(
        fit: StackFit.expand,
        children: [
          FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: open,
            child: const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF5E130C), Color(0xFFC4391B)],
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (var q = 1; q <= BossRules.quarters; q++)
                Expanded(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: q == BossRules.quarters
                          ? null
                          : const Border(
                              right: BorderSide(
                                color: KamColors.bronze,
                                width: 1.5,
                              ),
                            ),
                    ),
                    child: const SizedBox.expand(),
                  ),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}
