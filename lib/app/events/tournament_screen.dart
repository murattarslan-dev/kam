import 'dart:async';

import 'package:flutter/material.dart';
import 'package:kam_engine/kam_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show RealtimeChannel;

import '../../sandbox/battle_screen.dart';
import '../../sandbox/heroes.dart';
import '../../sandbox/setup_screen.dart';
import '../audio/music.dart';
import '../heroes/hero_progress.dart';
import '../profile/player_avatar.dart';
import '../pvp/pvp_lobby.dart';
import '../ranking/ranking_screen.dart' show groupThousands;
import '../screens/profile_screen.dart' show PlayerProfileScreen;
import '../screens/settings_screen.dart' show KamPage;
import '../theme.dart';
import '../ui_assets.dart';
import '../widgets/kam_tabs.dart';
import '../widgets/kam_widgets.dart';
import '../widgets/parchment.dart';
import 'event_service.dart';
import 'events_screen.dart';
import 'final_bracket.dart';
import 'tournament_links.dart';
import '../pvp/pvp_link.dart';
import '../pvp/pvp_service.dart';

/// Turnuva sayfası (puan ligi, Murat 20 Ara). Oyuncu bir takımla katılır;
/// her bilet, puanı yakın bir katılımcının dijital kopyasına karşı bir
/// savaş. Ganimetsiz: herkes tam canla, Şan değişmez; ödüller bitişte.
class TournamentScreen extends StatefulWidget {
  const TournamentScreen({super.key, required this.event, this.demo});

  final KamEvent event;

  /// Testte sunucusuz çizim için hazır veri (ben, ilk 100, takım, ağaç).
  @visibleForTesting
  final TournamentDemo? demo;

  @override
  State<TournamentScreen> createState() => _TournamentScreenState();
}

typedef TournamentDemo = ({
  TournamentEntry? me,
  List<TournamentEntry> top,
  List<String> team,
  Bracket? bracket,
  String? myId,
});

enum _Tab { ranking, finals, rewards, rules }

class _TournamentScreenState extends State<TournamentScreen> {
  static const _teamKey = 'tournament_team_ids';

  KamEvent get _e => widget.event;

  TournamentEntry? _me;
  List<TournamentEntry>? _top;
  List<String>? _teamIds;
  bool _busy = false;
  _Tab _tab = _Tab.ranking;
  Timer? _tick;
  Timer? _debounce;
  RealtimeChannel? _channel;
  RealtimeChannel? _finalChannel;
  Bracket? _bracket;

  @override
  void initState() {
    super.initState();
    if (widget.demo case final d?) {
      _me = d.me;
      _top = d.top;
      _teamIds = d.team;
      _bracket = d.bracket;
      if (d.bracket != null) _tab = _Tab.finals;
      return;
    }
    _load();
    _channel = EventService.watch(_e.id, () {
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 500), _load);
    });
    if (_e.hasFinal) {
      _finalChannel = EventService.watchBracket(_e.id, () {
        _debounce?.cancel();
        _debounce = Timer(const Duration(milliseconds: 500), _load);
      });
    }
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    _debounce?.cancel();
    unawaited(EventService.unwatch(_channel));
    unawaited(EventService.unwatch(_finalChannel));
    super.dispose();
  }

  Future<void> _load() async {
    await HeroProgress.loadAll();
    final prefs = await SharedPreferences.getInstance();
    final ids = (prefs.getStringList(_teamKey) ?? const [])
        .where((id) => heroById.containsKey(id) && HeroProgress.owns(id))
        .toList();
    final leagueOver = _e.hasFinal && !_e.leagueOpen && _e.started;
    final results = await Future.wait([
      EventService.myEntry(_e.id),
      EventService.leaderboard(_e.id),
      if (leagueOver) EventService.bracket(_e.id),
    ]);
    if (!mounted) return;
    setState(() {
      _teamIds = ids;
      _me = results[0] as TournamentEntry?;
      _top = results[1] as List<TournamentEntry>;
      if (leagueOver) _bracket = results[2] as Bracket;
    });
    if (leagueOver) unawaited(_settleBotBattles());
  }

  void _snack(String text, {bool warn = false}) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(parchmentSnack(text, warn: warn));

  int get _ticketsLeft => _e.tickets - (_me?.ticketsUsed ?? 0);

  // ------------------------------------------------------------ eylemler

  Future<List<String>?> _pickTeam() async {
    final music = Music.instance;
    final before = music.state;
    unawaited(music.play(MusicTrack.battlePrep));
    try {
      final ids = await Navigator.of(context).push<List<String>>(
        MaterialPageRoute(
          builder: (_) => const SetupScreen(pvp: PvpPick.tournament),
        ),
      );
      if (ids == null || ids.isEmpty) return null;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_teamKey, ids);
      await EventService.enter(_e.id, PvpLobby.buildSide(ids, rewards: false));
      return ids;
    } on TournamentError catch (e) {
      _error(e);
      return null;
    } finally {
      unawaited(music.restore(before));
    }
  }

  Future<void> _editTeam() async {
    if (_busy) return;
    setState(() => _busy = true);
    final ids = await _pickTeam();
    if (ids != null) {
      _snack(
        _me == null ? 'Turnuvaya katıldın.' : 'Turnuva takımın güncellendi.',
      );
      await _load();
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _fight() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      var ids = _teamIds;
      if (ids == null || ids.isEmpty || _me == null) {
        ids = await _pickTeam();
        if (ids == null || !mounted) return;
      } else {
        // Takım her savaştan önce güncel gelişimiyle yeniden yazılır
        // (kopyası en son gücüyle savaşsın).
        await EventService.enter(
          _e.id,
          PvpLobby.buildSide(ids, rewards: false),
        );
      }
      final match = await EventService.start(_e.id);
      if (!mounted) return;
      final mine = PvpLobby.buildSide(ids, rewards: false);
      final rival = match.team ?? mine; // rakip yoksa Ayna Bekçisi
      final name = match.opponentName != null
          ? '${match.opponentName} (kopya)'
          : 'Ayna Bekçisi';
      final won = await _runBotBattle(match.seed, mine, rival, name);
      // Savaştan çıkmak (geri) yenilgi sayılır.
      final delta = await EventService.finish(match.id, won == true);
      if (!mounted) return;
      await _load();
      if (!mounted) return;
      await _showResult(won == true, delta, name);
    } on TournamentError catch (e) {
      _error(e);
    } catch (e) {
      _snack('Bağlantı kurulamadı.', warn: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Kopyaya karşı savaş; sonuç (null: savaştan çıkıldı).
  Future<bool?> _runBotBattle(
    int seed,
    SideSetup mine,
    SideSetup rival,
    String name,
  ) async {
    final music = Music.instance;
    final before = music.state;
    try {
      return await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => BattleScreen(
            setup: BattleSetup(
              mode: BattleMode.practice,
              seed: seed,
              firstSide: Side.a,
              a: mine,
              b: SideSetup(
                field: [for (final u in rival.field) _fullHp(u)],
                bench: [for (final u in rival.bench) _fullHp(u)],
                miracles: rival.miracles,
              ),
            ),
            vsBot: true,
            practice: true,
            bot: BotPreset.bilge.personality,
            botName: name,
          ),
        ),
      );
    } finally {
      unawaited(music.restore(before));
    }
  }

  static UnitSetup _fullHp(UnitSetup u) => UnitSetup(
    def: u.def,
    ownedTier: u.ownedTier,
    bonusStars: u.bonusStars,
    baseStats: u.baseStats,
    disobeyChance: u.disobeyChance,
    gear: u.gear,
  );

  Future<void> _showResult(bool won, int? delta, String rival) {
    final me = _me;
    final pts = delta == null
        ? 'Sonuç sunucuya yazılamadı.'
        : '${delta >= 0 ? '+' : ''}$delta puan';
    return showParchmentDialog<void>(
      context,
      title: won ? 'Zafer!' : 'Yenilgi',
      message: [
        won ? '$rival yenildi.' : '$rival seni yendi.',
        pts,
        if (me != null) 'Puanın ${me.points}, sıran ${me.rank}.',
        if (won && me != null && me.streak >= _e.streakFrom)
          '${me.streak} galibiyet üst üste!',
      ].join('\n'),
      actions: const [ParchmentAction('Tamam', null, primary: true)],
    );
  }

  void _error(TournamentError e) => _snack(switch (e.code) {
    'notStarted' => 'Turnuva henüz başlamadı.',
    'ended' => 'Turnuva bitti.',
    'noTicket' => 'Bugünlük biletin bitti. Yarın yeni biletler gelir.',
    'noEntry' => 'Önce turnuva takımını kur.',
    'noMatch' => 'Şu an oynanacak bir final maçın yok.',
    'copyStarted' => 'Bu maç için kopya savaşı zaten başladı.',
    'version' => 'Rakibin oyunu farklı sürümde. İkiniz de güncelleyin.',
    'tooEarly' => 'Kopyayla savaş için biraz daha bekle.',
    'rivalHere' => 'Rakibin geldi, canlı maça gir.',
    'botPlaying' =>
      'Zamanında gelmediğin için yerine bot oynuyor. FİNAL sekmesinden izleyebilirsin.',
    _ => 'Bağlantı kurulamadı.',
  }, warn: true);

  // ------------------------------------------------------------ final

  /// Oyuncunun sıradaki final maçı (penceresi açık ya da yaklaşan).
  String? get _myId => widget.demo?.myId ?? PvpService.myId;

  BracketLeg? get _myLeg {
    final me = _myId;
    final b = _bracket;
    if (me == null || b == null) return null;
    return b.nextFor(me);
  }

  bool _legOpen(BracketLeg l) {
    final o = _e.legOpens(l.round, l.leg);
    final c = _e.legCloses(l.round, l.leg);
    final now = DateTime.now();
    return o != null && c != null && now.isAfter(o) && now.isBefore(c);
  }

  Widget? _finalPanel() {
    final l = _myLeg;
    if (l == null) return null;
    final b = _bracket!;
    final me = _myId;
    final rival = b.nameOf(l.playerA == me ? l.playerB : l.playerA);
    final open = _legOpen(l);
    final legName = l.round == 3 ? 'maç' : (l.leg == 1 ? '1. maç' : 'rövanş');
    return KamPanel(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(roundName(l.round)),
          Text(
            'Rakibin $rival · $legName',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: KamFonts.title,
              fontWeight: FontWeight.w700,
              fontSize: 16,
              color: KamColors.bone,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            open
                ? 'Maç başladı · kapanış ${legTimeText(_e.legCloses(l.round, l.leg))}'
                : 'Açılış ${legTimeText(_e.legOpens(l.round, l.leg))}',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: open ? KamColors.ember : KamColors.boneDim,
            ),
          ),
          const SizedBox(height: 12),
          KamButton(
            label: open ? 'MAÇA GİR' : 'BEKLENİYOR',
            busy: _busy,
            onPressed: open && !_busy ? () => _joinFinal(l, rival) : null,
          ),
        ],
      ),
    );
  }

  Future<void> _joinFinal(BracketLeg l, String rival) async {
    final ids = _teamIds;
    if (ids == null || ids.isEmpty) {
      _snack('Önce turnuva takımını kur.', warn: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final side = PvpLobby.buildSide(ids, rewards: false);
      final (battleId, phase) = await EventService.finalJoin(_e.id, side);
      if (!mounted) return;
      if (phase == 'savas') {
        final row = await PvpService.fetchBattle(battleId);
        if (row != null && mounted) await PvpLobby.play(context, row);
      } else {
        final copyAt = _e
            .legOpens(l.round, l.leg)!
            .add(Duration(minutes: _e.copyAfterMin));
        final res = await showParchmentDialog<String>(
          context,
          barrierDismissible: false,
          title: 'Rakip bekleniyor',
          content: _FinalWait(battleId: battleId, rival: rival, copyAt: copyAt),
        );
        if (!mounted) return;
        if (res == 'ready') {
          await PvpLobby.ready(context, battleId);
        } else if (res == 'copy') {
          await _fightCopy();
        } else {
          unawaited(PvpService.cancel(battleId));
        }
      }
    } on TournamentError catch (e) {
      _error(e);
    } catch (e) {
      _snack('Bağlantı kurulamadı.', warn: true);
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        await _load();
      }
    }
  }

  /// Rakip gelmedi: rakibin takımıyla oynayan bota karşı.
  Future<void> _fightCopy() async {
    final ids = _teamIds!;
    final row = await EventService.finalVsBot(
      _e.id,
      PvpLobby.buildSide(ids, rewards: false),
    );
    if (!mounted) return;
    final me = row['player_a'] == PvpService.myId ? Side.a : Side.b;
    final rivalId = me == Side.a ? row['player_b'] : row['player_a'];
    final rival = '${_bracket?.nameOf(rivalId as String?) ?? '?'} (bot)';
    final setup = PvpService.decode(
      Map<String, dynamic>.from(row['setup'] as Map),
    );
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BattleScreen(
          setup: setup,
          vsBot: false,
          pvp: BotRivalLink(
            battleId: row['id'] as String,
            setup: setup,
            me: me,
            rivalName: rival,
          ),
        ),
      ),
    );
  }

  final _settled = <String>{};

  /// Kimsenin gelmediği bot-bot maçları: savaş deterministik, bu cihaz
  /// hesaplar ve sonucu yazar (ilk yazan geçerli).
  Future<void> _settleBotBattles() async {
    final b = _bracket;
    if (b == null) return;
    var any = false;
    for (final l in b.legs) {
      final id = l.battleId;
      if (id == null || l.bot != 'ab' || l.battleStatus != 'suruyor') continue;
      if (!_settled.add(id)) continue;
      try {
        final setup = PvpService.decode(
          Map<String, dynamic>.from(l.battle!['setup'] as Map),
        );
        final sim = simulateBotBattle(setup);
        await EventService.reportBot(
          id,
          sim.state.outcome?.winner,
          sim.state.hash,
          sim.actions.length,
        );
        any = true;
      } catch (e) {
        debugPrint('Turnuva: bot-bot hesaplanamadı: $e');
      }
    }
    if (any && mounted) await _load();
  }

  /// Maçı izle: canlıysa anlık, bittiyse baştan tekrar.
  Future<void> _watch(BracketLeg l) async {
    final row = l.battle;
    final b = _bracket;
    if (row == null || b == null || !l.watchable) {
      _snack('Bu maç henüz başlamadı.');
      return;
    }
    try {
      final setup = PvpService.decode(
        Map<String, dynamic>.from(row['setup'] as Map),
      );
      String name(String? id, String side) =>
          b.nameOf(id) +
          (l.bot != null && l.bot!.contains(side) ? ' (bot)' : '');
      final names = {
        Side.a: name(l.playerA, 'a'),
        Side.b: name(l.playerB, 'b'),
      };
      final PvpLink link;
      if (l.bot == 'ab') {
        link = ReplayLink(simulateBotBattle(setup).actions);
      } else if (l.battleStatus == 'bitti') {
        link = ReplayLink(
          await EventService.moves(row['id'] as String),
          gap: const Duration(milliseconds: 1000),
        );
      } else {
        link = await SpectatorLink.open(row['id'] as String);
      }
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => BattleScreen(
            setup: setup,
            vsBot: false,
            pvp: link,
            spectate: true,
            sideNames: names,
          ),
        ),
      );
    } catch (e) {
      _snack('Maç açılamadı.', warn: true);
    }
  }

  // ------------------------------------------------------------ çizim

  @override
  Widget build(BuildContext context) {
    // Tablet yatay ve açık katlanabilir yatayda iki sütun: solda afiş ve
    // oyuncunun paneli, sağda sekmeler.
    final wide = MediaQuery.sizeOf(context).width >= 820;
    final left = <Widget>[
      _header(),
      const SizedBox(height: 14),
      if (_finalPanel() case final w?) ...[w, const SizedBox(height: 14)],
      _myPanel(),
    ];
    final right = <Widget>[
      KamTabs<_Tab>(
        selected: _tab,
        onChanged: (t) => setState(() => _tab = t),
        tabs: [
          (_Tab.ranking, 'Sıra', UiAsset.iconLeaderboard, Icons.leaderboard),
          if (_e.hasFinal)
            (_Tab.finals, 'Final', UiAsset.iconPvp, Icons.account_tree),
          (_Tab.rewards, 'Ödül', UiAsset.chestEvent, Icons.card_giftcard),
          (_Tab.rules, 'Kural', UiAsset.iconAbout, Icons.menu_book),
        ],
      ),
      const SizedBox(height: 12),
      _tabBody(),
    ];
    return KamPage(
      title: eventTitle(_e),
      maxWidth: wide ? 1180 : 640,
      actions: [
        KamIconButton(
          asset: UiAsset.iconRefresh,
          icon: Icons.refresh,
          tooltip: 'Yenile',
          onPressed: _load,
        ),
      ],
      children: wide
          ? [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 5,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: left,
                    ),
                  ),
                  const SizedBox(width: 18),
                  Expanded(
                    flex: 6,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: right,
                    ),
                  ),
                ],
              ),
            ]
          : [...left, const SizedBox(height: 14), ...right],
    );
  }

  Widget _tabBody() {
    final top = _top;
    return switch (_tab) {
      _Tab.ranking =>
        top == null
            ? const Padding(
                padding: EdgeInsets.only(top: 40),
                child: Center(
                  child: CircularProgressIndicator(color: KamColors.gold),
                ),
              )
            : TournamentRanking(
                entries: top,
                myId: _me?.playerId,
                onTap: (e) => PlayerProfileScreen.open(
                  context,
                  playerId: e.playerId,
                  name: e.name,
                ),
              ),
      _Tab.finals => FinalBracketView(
        onWatch: _watch,
        event: _e,
        bracket: _bracket,
        preview: (top ?? const []).take(8).toList(),
        myId: _myId,
      ),
      _Tab.rewards => const TournamentRewards(),
      _Tab.rules => TournamentRules(event: _e),
    };
  }

  Widget _header() {
    return KamPanel(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Column(
        children: [
          // Afiş ~2,33:1 (Murat'ın görseli); tamamı görünsün.
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: AspectRatio(
              aspectRatio: 1600 / 686,
              child: AssetOr(
                UiAsset.eventNewYear,
                width: double.infinity,
                height: double.infinity,
                fallback: const Center(
                  child: SlotIcon(
                    UiAsset.chestEvent,
                    Icons.emoji_events,
                    size: 84,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            kamUpper(context, eventTitle(_e)),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: KamFonts.title,
              fontWeight: FontWeight.w900,
              fontSize: 19,
              letterSpacing: 2,
              color: KamColors.gold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            eventTimeText(_e),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: KamFonts.title,
              fontWeight: FontWeight.w700,
              color: KamColors.ember,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            eventBlurb(_e),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: KamColors.boneDim),
          ),
          const SizedBox(height: 10),
          const OrhunStrip(size: 12, opacity: 0.5),
        ],
      ),
    );
  }

  Widget _myPanel() {
    final me = _me;
    Widget stat(String label, String value) => Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              fontFamily: KamFonts.title,
              fontWeight: FontWeight.w700,
              fontSize: 20,
              color: KamColors.gold,
            ),
          ),
          Text(
            label,
            style: const TextStyle(fontSize: 11, color: KamColors.boneDim),
          ),
        ],
      ),
    );
    final team = _teamIds ?? const <String>[];
    final canFight = _e.leagueOpen && (me == null || _ticketsLeft > 0);
    return KamPanel(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionTitle('SENİN TURNUVAN'),
          if (me == null)
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: Text(
                'Henüz katılmadın. Turnuva takımını kur ve ilk savaşına çık.',
                textAlign: TextAlign.center,
                style: TextStyle(color: KamColors.bone),
              ),
            )
          else ...[
            Row(
              children: [
                stat('PUAN', groupThousands(me.points)),
                stat('SIRA', '${me.rank}'),
                stat('G / M', '${me.wins} / ${me.losses}'),
                stat('BİLET', '$_ticketsLeft/${_e.tickets}'),
              ],
            ),
            if (me.streak >= 2)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  '${me.streak} galibiyet üst üste'
                  '${me.streak + 1 >= _e.streakFrom ? ' · sıradaki zafer +${_e.streakBonus} bonus' : ''}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12, color: KamColors.ember),
                ),
              ),
            const SizedBox(height: 10),
          ],
          if (team.isNotEmpty) ...[
            // Beş kahraman her genişlikte tek sırada; dar ekranda küçülür.
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (final id in team)
                  Flexible(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 66),
                      child: _HeroChip(id: id),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
          ],
          LayoutBuilder(
            builder: (context, box) {
              final teamButton = KamButton(
                label: me == null ? 'TAKIM KUR' : 'TAKIMI DEĞİŞTİR',
                kind: KamButtonKind.secondary,
                onPressed: _busy || _e.ended ? null : _editTeam,
              );
              final fightButton = KamButton(
                label: !_e.started
                    ? 'YAKINDA'
                    : !_e.leagueOpen
                    ? 'LİG BİTTİ'
                    : (me != null && _ticketsLeft <= 0)
                    ? 'YARIN'
                    : 'SAVAŞ',
                busy: _busy,
                onPressed: _busy || !canFight ? null : _fight,
              );
              // Dar ekranda yan yana sığmıyor: savaş üstte, takım altta.
              if (box.maxWidth < 440) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    fightButton,
                    const SizedBox(height: 8),
                    teamButton,
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: teamButton),
                  const SizedBox(width: 10),
                  Expanded(child: fightButton),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Turnuva takımındaki kahraman: sahip olunan kademenin portresi (bronz
/// halkalı) ve altında adı.
class _HeroChip extends StatelessWidget {
  const _HeroChip({required this.id});

  final String id;

  @override
  Widget build(BuildContext context) {
    final name = heroById[id]?.name ?? id;
    final key = '${id}_${HeroProgress.ownedTier(id).clamp(1, 3)}';
    return LayoutBuilder(
      builder: (context, box) => Column(
        children: [
          KamAvatar(
            name: name,
            size: (box.maxWidth - 8).clamp(30, 48).toDouble(),
            portrait: PlayerAvatars.path(key),
            crop: PlayerAvatars.crop(key),
            portraitAspect: PlayerAvatars.aspect(key),
            background: PlayerAvatars.background(key),
          ),
          const SizedBox(height: 3),
          Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 11, color: KamColors.bone),
          ),
        ],
      ),
    );
  }
}

/// Turnuva sıralaması (ilk 100).
class TournamentRanking extends StatelessWidget {
  const TournamentRanking({
    super.key,
    required this.entries,
    this.myId,
    this.onTap,
  });

  final List<TournamentEntry> entries;
  final String? myId;
  final void Function(TournamentEntry e)? onTap;

  static const _medals = [
    Color(0xFFE2B84A),
    Color(0xFFC9CED6),
    Color(0xFFB87333),
  ];

  @override
  Widget build(BuildContext context) {
    return KamPanel(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionTitle('İLK 100'),
          if (entries.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 18),
              child: Text(
                'Henüz kimse savaşmadı. İlk sen ol!',
                textAlign: TextAlign.center,
                style: TextStyle(color: KamColors.boneDim),
              ),
            )
          else
            for (final e in entries) _row(e),
        ],
      ),
    );
  }

  Widget _row(TournamentEntry e) {
    final mine = e.playerId == myId;
    final medal = e.rank >= 1 && e.rank <= 3 ? _medals[e.rank - 1] : null;
    final row = Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      decoration: BoxDecoration(
        color: mine ? const Color(0x33E2B84A) : const Color(0x22000000),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: mine
              ? KamColors.gold.withValues(alpha: 0.7)
              : KamColors.bronze.withValues(alpha: 0.25),
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 36,
            child: medal != null
                ? SlotIcon(
                    trophyFor(e.rank),
                    Icons.emoji_events,
                    color: medal,
                    size: 28,
                  )
                : Text(
                    '${e.rank}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: KamFonts.title,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      color: KamColors.bone,
                    ),
                  ),
          ),
          const SizedBox(width: 4),
          PlayerAvatar(playerId: e.playerId, name: e.name, size: 32),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  e.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: KamFonts.title,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: mine ? KamColors.gold : KamColors.bone,
                  ),
                ),
                Text(
                  '${e.wins} G · ${e.losses} M',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: KamColors.boneDim,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(
            groupThousands(e.points),
            style: const TextStyle(
              fontFamily: KamFonts.title,
              fontWeight: FontWeight.w700,
              fontSize: 14,
              color: KamColors.gold,
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return row;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onTap!(e),
      child: row,
    );
  }
}

/// Sıralama ödülleri (TASLAK, Murat'ın onayını bekliyor). Turnuva bitince
/// posta kutusundan dağıtılacak.
class TournamentRewards extends StatelessWidget {
  const TournamentRewards({super.key});

  static const tiers = <(String, int, int, int, bool)>[
    // (sıra, kristal, akçe, seçmeli parça, Nardugan çıkartma seti)
    ('Şampiyon', 500, 0, 30, true),
    ('Finalist', 300, 0, 20, true),
    ('Yarı finalist', 200, 0, 15, true),
    ('Çeyrek finalist', 100, 0, 10, true),
    ('Lig 9.–50.', 0, 10000, 5, true),
    ('Katılan herkes', 0, 2000, 0, true),
  ];

  @override
  Widget build(BuildContext context) {
    Widget item(UiAsset a, IconData f, String v) => Padding(
      padding: EdgeInsets.zero,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SlotIcon(a, f, size: 18),
          const SizedBox(width: 3),
          Text(
            v,
            style: const TextStyle(
              fontFamily: KamFonts.title,
              fontWeight: FontWeight.w700,
              fontSize: 13,
              color: KamColors.gold,
            ),
          ),
        ],
      ),
    );
    return KamPanel(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionTitle('SIRALAMA ÖDÜLLERİ'),
          for (final (rank, crystal, akce, shards, sticker) in tiers)
            Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
              decoration: BoxDecoration(
                color: const Color(0x22000000),
                borderRadius: BorderRadius.circular(4),
                border: Border.all(
                  color: KamColors.bronze.withValues(alpha: 0.25),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: Text(
                      rank,
                      style: const TextStyle(
                        fontFamily: KamFonts.title,
                        fontWeight: FontWeight.w700,
                        color: KamColors.bone,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 10,
                      runSpacing: 4,
                      children: [
                        if (crystal > 0)
                          item(UiAsset.iconCrystal, Icons.diamond, '$crystal'),
                        if (akce > 0)
                          item(
                            UiAsset.iconAkce,
                            Icons.monetization_on,
                            groupThousands(akce),
                          ),
                        if (shards > 0)
                          item(UiAsset.iconShard, Icons.extension, '$shards'),
                        if (sticker)
                          item(UiAsset.iconChat, Icons.emoji_emotions, 'Set'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 4),
          const Text(
            'Parçalar seçmelidir: istediğin kahramanın parçası olur. "Set": '
            'Nardugan çıkartma seti. Ödüller turnuva bitince posta kutuna gelir. '
            'Ödül almak için en az bir savaş yapmış olmalısın.',
            style: TextStyle(fontSize: 12, color: KamColors.boneDim),
          ),
        ],
      ),
    );
  }
}

class TournamentRules extends StatelessWidget {
  const TournamentRules({super.key, required this.event});

  final KamEvent event;

  @override
  Widget build(BuildContext context) {
    final e = event;
    final lines = [
      'Turnuvaya 5 kahramanlık bir takımla katılırsın. Takımını turnuva '
          'bitene dek değiştirebilirsin.',
      'Her gün ${e.tickets} biletin olur (Türkiye saatiyle gece yarısı '
          'yenilenir). Her bilet bir savaş.',
      'Rakibin, puanı sana yakın bir kamın dijital kopyasıdır; onun turnuva '
          'takımıyla savaşır. Rakip bulunamazsa kendi takımının yansıması '
          'Ayna Bekçisi karşına çıkar.',
      'Galibiyet +${e.win}, yenilgi −${e.loss} puan (puan sıfırın altına '
          'inmez). ${e.streakFrom}. galibiyetten itibaren üst üste her zafere '
          '+${e.streakBonus} bonus.',
      'Turnuva ganimetsizdir: herkes tam canla girer, Şan ve kahraman canı '
          'değişmez.',
      'Savaştan çekilmek ya da yarım bırakmak yenilgi sayılır.',
      'Eşit puanda o puana önce ulaşan üstte yer alır.',
      if (e.hasFinal) ...[
        'Lig ${legTimeText(e.leagueEnds)} saatinde biter. İlk 8 rövanşlı '
            'elemeye çıkar: çeyrek final ve yarı final iki maç, büyük final '
            'tek maç (takvim FİNAL sekmesinde).',
        'Final maçları canlı PvP\'dir. Rakibin ${e.copyAfterMin} dakika '
            'içinde gelmezse onun kopyasıyla savaşırsın, sonuç maçı belirler. '
            'Kimse gelmezse maç berabere sayılır.',
        'Turu daha çok maç kazanan geçer; eşitlikte ligi üstte bitiren.',
      ],
    ];
    return KamPanel(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionTitle('KURALLAR'),
          for (final l in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Altın baklava madde imi.
                  Padding(
                    padding: const EdgeInsets.only(top: 5, right: 9),
                    child: Transform.rotate(
                      angle: 0.785,
                      child: Container(
                        width: 6,
                        height: 6,
                        color: KamColors.gold,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      l,
                      style: const TextStyle(
                        color: KamColors.bone,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Final odasında rakibi bekler. Rakip gelince "ready", kopya seçilirse
/// "copy", vazgeçilirse null döner. Kopya düğmesi [copyAt]'ten sonra açılır.
class _FinalWait extends StatefulWidget {
  const _FinalWait({
    required this.battleId,
    required this.rival,
    required this.copyAt,
  });

  final String battleId;
  final String rival;
  final DateTime copyAt;

  @override
  State<_FinalWait> createState() => _FinalWaitState();
}

class _FinalWaitState extends State<_FinalWait> {
  RealtimeChannel? _ch;
  Timer? _tick;
  bool _done = false;
  int _n = 0;

  @override
  void initState() {
    super.initState();
    _ch = PvpService.watchBattle(widget.battleId, _check);
    _tick = Timer.periodic(const Duration(seconds: 1), (_) async {
      if (!mounted) return;
      setState(() => _n++);
      // Rakip gelmedi: yerine bot oynar (Murat 20 Ara).
      if (DateTime.now().isAfter(widget.copyAt)) return _close('copy');
      if (_n.isEven) {
        final row = await PvpService.fetchBattle(widget.battleId);
        if (row != null) _check(row);
      }
    });
  }

  void _check(Map<String, dynamic> row) {
    if (_done) return;
    if (row['phase'] == 'hazirlik' || row['phase'] == 'savas') {
      _close('ready');
    } else if (row['status'] == 'iptal') {
      _close(null);
    }
  }

  void _close(String? v) {
    if (_done || !mounted) return;
    _done = true;
    Navigator.of(context).pop(v);
  }

  @override
  void dispose() {
    _tick?.cancel();
    unawaited(PvpService.unwatch(_ch));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final left = widget.copyAt.difference(DateTime.now());
    final canCopy = left.isNegative;
    String two(int n) => n.toString().padLeft(2, '0');
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '${widget.rival} bekleniyor. Gelince canlı maç başlar.',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 14),
        const SizedBox.square(
          dimension: 28,
          child: CircularProgressIndicator(
            strokeWidth: 2.5,
            color: KamColors.gold,
          ),
        ),
        const SizedBox(height: 14),
        Text(
          canCopy
              ? 'Rakibin gelmedi, yerine bot oynayacak.'
              : 'Rakip ${left.inMinutes}:${two(left.inSeconds % 60)} içinde '
                    'gelmezse yerine onun takımıyla bot oynar.',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12),
        ),
        const SizedBox(height: 16),
        // Pencere dar: düğmeler alt alta, ana eylem üstte.
        KamButton(
          label: 'BOTA KARŞI',
          onPressed: canCopy ? () => _close('copy') : null,
        ),
        const SizedBox(height: 8),
        KamButton(
          label: 'VAZGEÇ',
          kind: KamButtonKind.secondary,
          onPressed: () => _close(null),
        ),
      ],
    );
  }
}
