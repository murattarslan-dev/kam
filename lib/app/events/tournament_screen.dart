import 'dart:async';

import 'package:flutter/material.dart';
import 'package:kam_core/kam_core.dart' show OfferTier;
import 'package:kam_engine/kam_engine.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show RealtimeChannel;

import '../server/battle_room.dart';
import '../server/game_server.dart';
import '../../sandbox/battle_screen.dart';
import '../../sandbox/heroes.dart';
import '../../sandbox/setup_screen.dart';
import '../../sandbox/texts.dart' show heroDisplayName;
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
import '../l10n/tx.dart';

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
  TourOffers? offers,
});

enum _Tab { ranking, finals, rewards, rules }

class _TournamentScreenState extends State<TournamentScreen> {
  static const _teamKey = 'tournament';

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

  /// Bugünkü rakip listesi ve bilet durumu (katıldıysa, lig sürerken).
  TourOffers? _offers;

  @override
  void initState() {
    super.initState();
    if (widget.demo case final d?) {
      _me = d.me;
      _top = d.top;
      _teamIds = d.team;
      _bracket = d.bracket;
      _offers = d.offers;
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
    final ids = (GameServer.instance.data.teams[_teamKey] ?? const [])
        .where((id) => heroById.containsKey(id) && HeroProgress.owns(id))
        .toList();
    final leagueOver = _e.hasFinal && !_e.leagueOpen && _e.started;
    final results = await Future.wait([
      EventService.myEntry(_e.id),
      EventService.leaderboard(_e.id),
      if (leagueOver) EventService.bracket(_e.id),
    ]);
    final me = results[0] as TournamentEntry?;
    TourOffers? offers;
    if (me != null && _e.leagueOpen) {
      try {
        offers = await EventService.offers(_e.id);
      } on TournamentError catch (e) {
        debugPrint('Turnuva: rakip listesi alınamadı: ${e.code}');
      }
    }
    if (!mounted) return;
    setState(() {
      _teamIds = ids;
      _me = me;
      _offers = offers;
      _top = results[1] as List<TournamentEntry>;
      if (leagueOver) _bracket = results[2] as Bracket;
    });
    if (leagueOver) unawaited(_settleBotBattles());
  }

  void _snack(String text, {bool warn = false}) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(parchmentSnack(text, warn: warn));

  int get _ticketsLeft =>
      _offers?.ticketsLeft ?? (_e.tickets - (_me?.ticketsUsed ?? 0));

  // ------------------------------------------------------------ eylemler

  Future<List<String>?> _pickTeam() async {
    final music = Music.instance;
    final before = music.state;
    unawaited(music.play(MusicTrack.battlePrep));
    try {
      final ids = await Navigator.of(context).push<List<String>>(
        MaterialPageRoute(
          builder: (_) =>
              SetupScreen(pvp: PvpPick.tournament, allow: _e.rules.allows),
        ),
      );
      if (ids == null || ids.isEmpty) return null;
      unawaited(
        GameServer.instance.call('set_team', {'kind': _teamKey, 'heroes': ids}),
      );
      await EventService.enter(_e.id, ids);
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
        _me == null
            ? tx('Turnuvaya katıldın.', 'You joined the tournament.')
            : tx(
                'Turnuva takımın güncellendi.',
                'Your tournament team was updated.',
              ),
      );
      await _load();
    }
    if (mounted) setState(() => _busy = false);
  }

  /// Seçilen rakibe karşı lig maçı ([offer] null: başka katılımcı yok,
  /// Ayna Bekçisi). Takım her savaştan önce güncel gelişimiyle yeniden
  /// yazılır; bilet, puan ve savaş sunucuda (Murat 20 Ara).
  Future<void> _fight(TourOffer? offer) async {
    if (_busy) return;
    final ids = _teamIds;
    if (ids == null || ids.isEmpty || _me == null) return _editTeam();
    setState(() => _busy = true);
    try {
      await EventService.enter(_e.id, ids);
      final room = await EventService.start(_e.id, offer?.id);
      if (!mounted) return;
      final opp = room.info['opponent_name'] as String?;
      final name = opp != null
          ? tx('$opp (kopya)', '$opp (copy)')
          : tx('Ayna Bekçisi', 'Mirror Warden');
      final won = await _runBotBattle(room, name);
      // Savaştan çıkmak (geri) yenilgi sayılır; sunucu yazar.
      final delta = await EventService.matchDelta(
        room.info['match_id'] as String? ?? '',
      );
      if (!mounted) return;
      await _load();
      if (!mounted) return;
      await _showResult(won == true, delta, name);
    } on TournamentError catch (e) {
      _error(e);
      if (e.code == 'opponent') await _load();
    } catch (e) {
      _snack(tx('Bağlantı kurulamadı.', 'Could not connect.'), warn: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Listeyi akçeyle yenile.
  Future<void> _refresh() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final o = await EventService.refresh(_e.id);
      if (mounted) setState(() => _offers = o);
    } on TournamentError catch (e) {
      _error(e);
    } catch (_) {
      _snack(tx('Bağlantı kurulamadı.', 'Could not connect.'), warn: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Ödüllü reklamla ek bilet. Reklam altyapısı henüz yok: bilet
  /// doğrudan verilir (reklam gelince önce reklam oynatılacak).
  Future<void> _adTicket() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final o = await EventService.adTicket(_e.id);
      if (mounted) setState(() => _offers = o);
      _snack(tx('Ek bilet alındı.', 'Extra ticket received.'));
    } on TournamentError catch (e) {
      _error(e);
    } catch (_) {
      _snack(tx('Bağlantı kurulamadı.', 'Could not connect.'), warn: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Kopyaya karşı sunucu savaşı; sonuç (null: savaştan çıkıldı).
  Future<bool?> _runBotBattle(BattleRoom room, String name) async {
    final music = Music.instance;
    final before = music.state;
    try {
      return await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => BattleScreen(
            setup: room.setup,
            room: room,
            vsBot: true,
            practice: true,
            bot: room.record.bot,
            botName: name,
          ),
        ),
      );
    } finally {
      unawaited(music.restore(before));
    }
  }

  Future<void> _showResult(bool won, int? delta, String rival) {
    final me = _me;
    final pts = delta == null
        ? tx(
            'Sonuç sunucuya yazılamadı.',
            'The result could not be saved to the server.',
          )
        : tx(
            '${delta >= 0 ? '+' : ''}$delta puan',
            '${delta >= 0 ? '+' : ''}$delta points',
          );
    return showParchmentDialog<void>(
      context,
      title: won ? tx('Zafer!', 'Victory!') : tx('Yenilgi', 'Defeat'),
      message: [
        won
            ? tx('$rival yenildi.', '$rival was defeated.')
            : tx('$rival seni yendi.', '$rival defeated you.'),
        pts,
        if (me != null)
          tx(
            'Puanın ${me.points}, sıran ${me.rank}.',
            'Your points: ${me.points}, rank: ${me.rank}.',
          ),
        if (won && me != null && me.streak >= 3)
          tx('${me.streak} galibiyet üst üste!', '${me.streak} wins in a row!'),
      ].join('\n'),
      actions: [ParchmentAction(tx('Tamam', 'OK'), null, primary: true)],
    );
  }

  void _error(TournamentError e) => _snack(switch (e.code) {
    'notStarted' => tx(
      'Turnuva henüz başlamadı.',
      'The tournament has not started yet.',
    ),
    'ended' => tx('Turnuva bitti.', 'The tournament is over.'),
    'noTicket' => tx(
      'Bugünlük biletin bitti. Yarın yeni biletler gelir.',
      'You are out of tickets for today. New tickets come tomorrow.',
    ),
    'akce' => tx('Yeterli akçen yok.', 'Not enough akçe.'),
    'opponent' => tx(
      'Bu rakip artık listende değil, liste yenilendi.',
      'That rival is no longer on your list; the list was refreshed.',
    ),
    'teamRule' => tx(
      'Takımında bu turnuvanın kuralına uymayan kahraman var.',
      'Your team has a hero that does not fit this tournament\'s rules.',
    ),
    'entryLevel' => tx(
      'Bu turnuva için kam seviyen yetmiyor.',
      'Your kam level is too low for this tournament.',
    ),
    'entryPower' => tx(
      'Bu turnuva için gücün yetmiyor.',
      'Your power is too low for this tournament.',
    ),
    'noAdTicket' => tx(
      'Bugünkü reklam biletini aldın.',
      'You already got today\'s ad ticket.',
    ),
    'noEntry' => tx(
      'Önce turnuva takımını kur.',
      'Set up your tournament team first.',
    ),
    'noMatch' => tx(
      'Şu an oynanacak bir final maçın yok.',
      'You have no final match to play right now.',
    ),
    'copyStarted' => tx(
      'Bu maç için kopya savaşı zaten başladı.',
      'The copy battle for this match has already started.',
    ),
    'version' => tx(
      'Rakibin oyunu farklı sürümde. İkiniz de güncelleyin.',
      'Your rival is on a different game version. Both of you should update.',
    ),
    'tooEarly' => tx(
      'Kopyayla savaş için biraz daha bekle.',
      'Wait a little longer to fight the copy.',
    ),
    'rivalHere' => tx(
      'Rakibin geldi, canlı maça gir.',
      'Your rival is here, join the live match.',
    ),
    'botPlaying' => tx(
      'Zamanında gelmediğin için yerine bot oynuyor. FİNAL sekmesinden izleyebilirsin.',
      'You did not arrive in time, so a bot is playing for you. You can watch it in the FINAL tab.',
    ),
    _ => tx('Bağlantı kurulamadı.', 'Could not connect.'),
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
    final legName = l.round == 3
        ? tx('maç', 'match')
        : (l.leg == 1 ? tx('1. maç', '1st leg') : tx('rövanş', 'return leg'));
    return KamPanel(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(roundName(l.round)),
          Text(
            tx('Rakibin $rival · $legName', 'Rival: $rival · $legName'),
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
                ? tx(
                    'Maç başladı · kapanış ${legTimeText(_e.legCloses(l.round, l.leg))}',
                    'Match started · closes ${legTimeText(_e.legCloses(l.round, l.leg))}',
                  )
                : tx(
                    'Açılış ${legTimeText(_e.legOpens(l.round, l.leg))}',
                    'Opens ${legTimeText(_e.legOpens(l.round, l.leg))}',
                  ),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: open ? KamColors.ember : KamColors.boneDim,
            ),
          ),
          const SizedBox(height: 12),
          KamButton(
            label: open
                ? tx('MAÇA GİR', 'JOIN MATCH')
                : tx('BEKLENİYOR', 'WAITING'),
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
      _snack(
        tx('Önce turnuva takımını kur.', 'Set up your tournament team first.'),
        warn: true,
      );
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
          title: tx('Rakip bekleniyor', 'Waiting for rival'),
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
      _snack(tx('Bağlantı kurulamadı.', 'Could not connect.'), warn: true);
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
      _snack(tx('Bu maç henüz başlamadı.', 'This match has not started yet.'));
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
      _snack(tx('Maç açılamadı.', 'Could not open the match.'), warn: true);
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
      if (_offersPanel() case final w?) ...[w, const SizedBox(height: 14)],
      _myPanel(),
    ];
    final right = <Widget>[
      KamTabs<_Tab>(
        selected: _tab,
        onChanged: (t) => setState(() => _tab = t),
        tabs: [
          (
            _Tab.ranking,
            tx('Sıra', 'Rank'),
            UiAsset.iconLeaderboard,
            Icons.leaderboard,
          ),
          if (_e.hasFinal)
            (_Tab.finals, 'Final', UiAsset.iconPvp, Icons.account_tree),
          (
            _Tab.rewards,
            tx('Ödül', 'Rewards'),
            UiAsset.chestEvent,
            Icons.card_giftcard,
          ),
          (
            _Tab.rules,
            tx('Kural', 'Rules'),
            UiAsset.iconAbout,
            Icons.menu_book,
          ),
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
          tooltip: tx('Yenile', 'Refresh'),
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
    return KamPanel(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(tx('SENİN TURNUVAN', 'YOUR TOURNAMENT')),
          if (me == null)
            Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: Text(
                tx(
                  'Henüz katılmadın. Turnuva takımını kur ve ilk savaşına çık.',
                  'You have not joined yet. Set up your tournament team and fight your first battle.',
                ),
                textAlign: TextAlign.center,
                style: TextStyle(color: KamColors.bone),
              ),
            )
          else ...[
            Row(
              children: [
                stat(tx('PUAN', 'POINTS'), groupThousands(me.points)),
                stat(tx('SIRA', 'RANK'), '${me.rank}'),
                stat(tx('G / M', 'W / L'), '${me.wins} / ${me.losses}'),
                stat(tx('BİLET', 'TICKETS'), '$_ticketsLeft'),
              ],
            ),
            if (me.streak >= 2)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  tx(
                    '${me.streak} galibiyet üst üste',
                    '${me.streak} wins in a row',
                  ),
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
          KamButton(
            label: me == null
                ? tx('TAKIM KUR VE KATIL', 'SET TEAM AND JOIN')
                : tx('TAKIMI DEĞİŞTİR', 'CHANGE TEAM'),
            kind: me == null ? KamButtonKind.primary : KamButtonKind.secondary,
            busy: _busy && me == null,
            onPressed: _busy || _e.ended ? null : _editTeam,
          ),
        ],
      ),
    );
  }

  /// Lig: bu biletle sunulan 5 rakip (Murat 20 Ara 13:36), yenileme ve
  /// reklam bileti. Katılmadıysa ya da lig bittiyse gösterilmez.
  Widget? _offersPanel() {
    if (_me == null || !_e.leagueOpen) return null;
    final o = _offers;
    final left = _ticketsLeft;
    return KamPanel(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(tx('RAKİBİNİ SEÇ', 'PICK YOUR RIVAL')),
          if (o == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 18),
              child: Center(
                child: CircularProgressIndicator(color: KamColors.gold),
              ),
            )
          else if (left <= 0) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                tx(
                  'Bugünlük biletin bitti. Yeni biletler gece yarısı gelir.',
                  'You are out of tickets for today. New ones come at midnight.',
                ),
                textAlign: TextAlign.center,
                style: const TextStyle(color: KamColors.bone),
              ),
            ),
            if (o.adLeft > 0)
              Center(
                child: KamSmallButton(
                  label: tx('Reklamla ek bilet', 'Extra ticket (ad)'),
                  icon: Icons.ondemand_video,
                  onTap: _busy ? null : _adTicket,
                ),
              ),
          ] else if (o.offers.isEmpty) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                tx(
                  'Henüz başka katılımcı yok. Kendi takımının yansıması '
                      'Ayna Bekçisi ile savaşabilirsin.',
                  'No other entrants yet. You can fight the Mirror Warden, '
                      'a reflection of your own team.',
                ),
                textAlign: TextAlign.center,
                style: const TextStyle(color: KamColors.bone),
              ),
            ),
            KamButton(
              label: tx('AYNA BEKÇİSİ İLE SAVAŞ', 'FIGHT THE MIRROR WARDEN'),
              busy: _busy,
              onPressed: _busy ? null : () => _fight(null),
            ),
          ] else ...[
            for (final x in o.offers)
              _OfferRow(
                offer: x,
                busy: _busy,
                onFight: () => _fight(x),
                onProfile: () => PlayerProfileScreen.open(
                  context,
                  playerId: x.id,
                  name: x.name,
                ),
              ),
            const SizedBox(height: 4),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              runSpacing: 8,
              spacing: 8,
              children: [
                Text(
                  tx('Bilet: $left', 'Tickets: $left'),
                  style: const TextStyle(
                    fontFamily: KamFonts.title,
                    fontWeight: FontWeight.w700,
                    color: KamColors.gold,
                  ),
                ),
                KamSmallButton(
                  label: tx(
                    'Yenile · ${groupThousands(o.refreshCost)}',
                    'Reroll · ${groupThousands(o.refreshCost)}',
                  ),
                  primary: false,
                  icon: Icons.refresh,
                  onTap: _busy ? null : _refresh,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Sunulan bir rakip: ad, gücü, olası puan; dokununca profil, düğmeyle savaş.
class _OfferRow extends StatelessWidget {
  const _OfferRow({
    required this.offer,
    required this.busy,
    required this.onFight,
    required this.onProfile,
  });

  final TourOffer offer;
  final bool busy;
  final VoidCallback onFight;
  final VoidCallback onProfile;

  static Color tierColor(OfferTier t) => switch (t) {
    OfferTier.strong => KamColors.ember,
    OfferTier.above => KamColors.gold,
    OfferTier.even => KamColors.bone,
    OfferTier.weak => KamColors.jade,
  };

  @override
  Widget build(BuildContext context) {
    final o = offer;
    final strong = o.tier == OfferTier.strong;
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.fromLTRB(8, 6, 6, 6),
      decoration: BoxDecoration(
        color: strong ? const Color(0x33C8501E) : const Color(0x22000000),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: strong
              ? KamColors.ember.withValues(alpha: 0.7)
              : KamColors.bronze.withValues(alpha: 0.25),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onProfile,
              child: Row(
                children: [
                  PlayerAvatar(playerId: o.id, name: o.name, size: 34),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          o.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: KamFonts.title,
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            color: KamColors.bone,
                          ),
                        ),
                        Text(
                          '${offerTierLabel(o.tier)} · ${groupThousands(o.points)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: tierColor(o.tier),
                          ),
                        ),
                        Text(
                          '+${o.win} / −${o.loss}',
                          style: const TextStyle(
                            fontFamily: KamFonts.title,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                            color: KamColors.gold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 6),
          KamSmallButton(
            label: tx('Savaş', 'Fight'),
            onTap: busy ? null : onFight,
          ),
        ],
      ),
    );
  }
}

class _HeroChip extends StatelessWidget {
  const _HeroChip({required this.id});

  final String id;

  @override
  Widget build(BuildContext context) {
    final name = heroDisplayName(id);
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
          SectionTitle(tx('İLK 100', 'TOP 100')),
          if (entries.isEmpty)
            Padding(
              padding: EdgeInsets.symmetric(vertical: 18),
              child: Text(
                tx(
                  'Henüz kimse savaşmadı. İlk sen ol!',
                  'Nobody has fought yet. Be the first!',
                ),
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

  static List<(String, int, int, int, bool)> get tiers => [
    // (sıra, kristal, akçe, seçmeli parça, Nardugan çıkartma seti)
    (tx('Şampiyon', 'Champion'), 500, 0, 30, true),
    (tx('Finalist', 'Finalist'), 300, 0, 20, true),
    (tx('Yarı finalist', 'Semifinalist'), 200, 0, 15, true),
    (tx('Çeyrek finalist', 'Quarterfinalist'), 100, 0, 10, true),
    (tx('Lig 9.–50.', 'League 9th–50th'), 0, 10000, 5, true),
    (tx('Katılan herkes', 'Everyone who joined'), 0, 2000, 0, true),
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
          SectionTitle(tx('SIRALAMA ÖDÜLLERİ', 'RANKING REWARDS')),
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
          Text(
            tx(
              'Parçalar seçmelidir: istediğin kahramanın parçası olur. "Set": '
                  'Nardugan çıkartma seti. Ödüller turnuva bitince posta kutuna gelir. '
                  'Ödül almak için en az bir savaş yapmış olmalısın.',
              'Shards are your choice: they become shards of any hero you want. "Set": '
                  'Nardugan sticker set. Rewards arrive in your mailbox when the tournament ends. '
                  'You must fight at least one battle to get rewards.',
            ),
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
    final r = e.rules;
    String pts(OfferTier t) => '+${r.points[t]!.$1} / −${r.points[t]!.$2}';
    final lines = [
      tx(
        'Turnuvaya 5 kahramanlık bir takımla katılırsın. Takımını turnuva '
            'bitene dek değiştirebilirsin.',
        'You join the tournament with a team of 5 heroes. You can change your team '
            'until the tournament ends.',
      ),
      tx(
        'Her gün ${e.tickets} biletin olur (Türkiye saatiyle gece yarısı '
            'yenilenir). Her bilet bir savaş.'
            '${r.adTickets > 0 ? ' Ödüllü reklamla günde ${r.adTickets} ek bilet alabilirsin.' : ''}',
        'You get ${e.tickets} tickets every day (renewed at midnight '
            'Turkey time). Each ticket is one battle.'
            '${r.adTickets > 0 ? ' You can get ${r.adTickets} extra ticket(s) a day with a rewarded ad.' : ''}',
      ),
      tx(
        'Her biletle sana 5 rakip sunulur: 1 çok güçlü, 1 güçlü, 2 denk, '
            '1 zayıf. Birini seçer, onun turnuva takımıyla oynayan dijital '
            'kopyasına karşı savaşırsın. Listeyi akçeyle yenileyebilirsin; '
            'bedel ${r.refreshBase} akçeden başlar, her yenilemede ikiye '
            'katlanır (en çok ${groupThousands(r.refreshMax)}).',
        'Each ticket offers you 5 rivals: 1 much stronger, 1 stronger, 2 '
            'even, 1 weaker. Pick one and fight the digital copy that plays '
            'their tournament team. You can reroll the list for akçe; it '
            'starts at ${r.refreshBase} and doubles each time (up to '
            '${groupThousands(r.refreshMax)}).',
      ),
      tx(
        'Puan rakibe göre: ${pts(OfferTier.strong)} çok güçlü, '
            '${pts(OfferTier.above)} güçlü, ${pts(OfferTier.even)} denk, '
            '${pts(OfferTier.weak)} zayıf rakipte (galibiyet / yenilgi). '
            'Puan sıfırın altına inmez.',
        'Points depend on the rival: ${pts(OfferTier.strong)} much stronger, '
            '${pts(OfferTier.above)} stronger, ${pts(OfferTier.even)} even, '
            '${pts(OfferTier.weak)} weaker (win / loss). Points never go '
            'below zero.',
      ),
      r.remainingHp
          ? tx(
              'Kalan canla turnuva: kahramanların bugünkü canlarıyla girer, '
                  'savaşta kaybettikleri can kalır. Ganimet yoktur.',
              'Remaining-health tournament: your heroes enter with their '
                  'current health and keep the damage they take. No spoils.',
            )
          : tx(
              'Herkes tam canla savaşır, kahraman canı değişmez. Turnuva '
                  'savaşları ganimet vermez; ödüller turnuva sonunda.',
              'Everyone fights at full health and hero health does not '
                  'change. Tournament battles give no spoils; rewards come at '
                  'the end.',
            ),
      if (r.teams.isNotEmpty || r.elements.isNotEmpty)
        tx(
          'Bu turnuvada yalnız şu kahramanlar girebilir: '
              '${[...r.teams.map((t) => t.name), ...r.elements.map((x) => x.name)].join(', ')}.',
          'Only these heroes may enter this tournament: '
              '${[...r.teams.map((t) => t.name), ...r.elements.map((x) => x.name)].join(', ')}.',
        ),
      if (r.minKamLevel > 0 || r.minPower > 0 || r.feeAkce > 0)
        tx(
          'Katılım koşulu:'
              '${r.minKamLevel > 0 ? ' kam seviyesi en az ${r.minKamLevel}' : ''}'
              '${r.minPower > 0 ? ' · güç en az ${groupThousands(r.minPower)}' : ''}'
              '${r.feeAkce > 0 ? ' · giriş ${groupThousands(r.feeAkce)} akçe' : ''}.',
          'Entry:'
              '${r.minKamLevel > 0 ? ' kam level ${r.minKamLevel}+' : ''}'
              '${r.minPower > 0 ? ' · power ${groupThousands(r.minPower)}+' : ''}'
              '${r.feeAkce > 0 ? ' · fee ${groupThousands(r.feeAkce)} akçe' : ''}.',
        ),
      tx(
        'Savaştan çekilmek ya da yarım bırakmak yenilgi sayılır.',
        'Retreating or leaving a battle unfinished counts as a loss.',
      ),
      tx(
        'Eşit puanda o puana önce ulaşan üstte yer alır.',
        'On equal points, whoever reached them first ranks higher.',
      ),
      if (e.hasFinal) ...[
        tx(
          'Lig ${legTimeText(e.leagueEnds)} saatinde biter. İlk 8 rövanşlı '
              'elemeye çıkar: çeyrek final ve yarı final iki maç, büyük final '
              'tek maç (takvim FİNAL sekmesinde).',
          'The league ends at ${legTimeText(e.leagueEnds)}. The top 8 advance to two-legged '
              'knockouts: quarterfinals and semifinals are two matches, the grand final '
              'is one match (schedule in the FINAL tab).',
        ),
        tx(
          'Final maçları canlı PvP\'dir. Rakibin ${e.copyAfterMin} dakika '
              'içinde gelmezse onun kopyasıyla savaşırsın, sonuç maçı belirler. '
              'Kimse gelmezse maç berabere sayılır.',
          'Final matches are live PvP. If your rival does not arrive within ${e.copyAfterMin} minutes, '
              'you fight their copy and that result decides the match. '
              'If nobody arrives, the match is a draw.',
        ),
        tx(
          'Turu daha çok maç kazanan geçer; eşitlikte ligi üstte bitiren.',
          'Whoever wins more matches advances; on a tie, whoever finished higher in the league.',
        ),
      ],
    ];
    return KamPanel(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(tx('KURALLAR', 'RULES')),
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
          tx(
            '${widget.rival} bekleniyor. Gelince canlı maç başlar.',
            'Waiting for ${widget.rival}. The live match starts when they arrive.',
          ),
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
              ? tx(
                  'Rakibin gelmedi, yerine bot oynayacak.',
                  'Your rival did not come; a bot will play for them.',
                )
              : tx(
                  'Rakip ${left.inMinutes}:${two(left.inSeconds % 60)} içinde '
                      'gelmezse yerine onun takımıyla bot oynar.',
                  'If your rival does not come within ${left.inMinutes}:${two(left.inSeconds % 60)}, '
                      'a bot plays their team instead.',
                ),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12),
        ),
        const SizedBox(height: 16),
        // Pencere dar: düğmeler alt alta, ana eylem üstte.
        KamButton(
          label: tx('BOTA KARŞI', 'VS BOT'),
          onPressed: canCopy ? () => _close('copy') : null,
        ),
        const SizedBox(height: 8),
        KamButton(
          label: tx('VAZGEÇ', 'CANCEL'),
          kind: KamButtonKind.secondary,
          onPressed: () => _close(null),
        ),
      ],
    );
  }
}
