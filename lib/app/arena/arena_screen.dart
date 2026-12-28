import 'dart:async';

import 'package:flutter/material.dart';
import 'package:kam_core/kam_core.dart';

import '../../sandbox/battle_screen.dart';
import '../../sandbox/setup_screen.dart';
import '../../sandbox/texts.dart' show heroDisplayName;
import '../audio/music.dart';
import '../events/event_service.dart' show offerTierLabel;
import '../heroes/hero_progress.dart';
import '../l10n/tx.dart';
import '../profile/player_avatar.dart';
import '../pvp/pvp_service.dart';
import '../ranking/ranking_screen.dart' show groupThousands;
import '../screens/profile_screen.dart' show PlayerProfileScreen;
import '../screens/settings_screen.dart' show KamPage;
import '../server/battle_room.dart';
import '../server/game_server.dart';
import '../theme.dart';
import '../widgets/kam_tabs.dart';
import '../widgets/kam_widgets.dart';
import '../widgets/parchment.dart';
import '../analytics/play_log.dart';

/// Arena sıralama savaşı (Murat 22 Ara): turnuva ligindeki gibi gücüne
/// yakın 5 rakip önerilir; seçtiğine saldırırsın, takımını bot oynar.
/// Ganimet ve Şan kazandırır. Günde 10 hak, akçeyle 10 hak daha. Bütün
/// kurallar sunucuda (kam_core arena.dart); ekran oyuncu verisindeki
/// [ArenaState]'i gösterir.
class ArenaScreen extends StatefulWidget {
  const ArenaScreen({super.key, this.demoSan});

  /// Testte sunucusuz çizim için Şan (liste [GameServer] verisinden gelir).
  @visibleForTesting
  final int? demoSan;

  @override
  State<ArenaScreen> createState() => _ArenaScreenState();
}

class _ArenaScreenState extends State<ArenaScreen> {
  GameServer get _server => GameServer.instance;
  ArenaState get _arena => _server.data.arena;

  late int? _san = widget.demoSan;
  bool _busy = false;
  bool _noHero = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _server.addListener(_onData);
    unawaited(_load());
  }

  @override
  void dispose() {
    _server.removeListener(_onData);
    super.dispose();
  }

  void _onData() {
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    final r = await _server.call('arena_offers');
    final id = PvpService.myId;
    final san = widget.demoSan == null && id != null
        ? await PvpService.sanOf(id)
        : null;
    if (!mounted) return;
    setState(() {
      _noHero = r.error == 'no_hero';
      _failed = !r.ok && !_noHero;
      _san = san ?? _san;
    });
  }

  void _snack(String text, {bool warn = false}) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(parchmentSnack(text, warn: warn));

  void _error(String? code) => _snack(switch (code) {
    'not_enough' => tx('Yeterli akçen yok.', 'Not enough akçe.'),
    'no_ticket' => tx(
      'Bugünkü savaş hakkın bitti.',
      'You are out of battles for today.',
    ),
    'sold_out' => tx(
      'Bugün alabileceğin ek hak kalmadı.',
      'No more extra battles today.',
    ),
    'bad_opponent' => tx('Rakip listesi yenilendi.', 'The list has changed.'),
    'no_health' => tx(
      'Takımında ayakta kahraman yok. Canların dolmasını bekle.',
      'No hero on your team can stand. Wait for their health to refill.',
    ),
    _ => tx('Bağlantı kurulamadı.', 'Could not connect.'),
  }, warn: true);

  Future<void> _act(String action) async {
    if (_busy) return;
    setState(() => _busy = true);
    final r = await _server.call(action);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!r.ok) _error(r.error);
  }

  Future<void> _fight(int index) async {
    if (_busy) return;
    final offer = _arena.offers[index];
    setState(() => _busy = true);
    final music = Music.instance;
    final before = music.state;
    unawaited(music.play(MusicTrack.prep));
    try {
      await HeroProgress.loadAll();
      if (!mounted) return;
      final ids = await Navigator.of(context).push<List<String>>(
        MaterialPageRoute(
          settings: const Seen('takim_secimi'),
          builder: (_) => SetupScreen(
            pvp: PvpPick.ranked,
            initial: _server.data.teams['arena'] ?? const [],
          ),
        ),
      );
      if (ids == null || ids.isEmpty || !mounted) return;
      final args = {'kind': 'arena', 'offer': index, 'team': ids};
      final reply = await _server.call('battle_start', args);
      final room = await BattleRoom.fromReply(reply, args);
      if (!mounted) return;
      if (room == null) return _error(reply.error);
      await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          settings: const Seen('savas'),
          builder: (_) => BattleScreen(
            setup: room.setup,
            room: room,
            vsBot: true,
            bot: room.record.bot,
            botName: offer.name,
          ),
        ),
      );
      if (mounted && !room.finished) {
        final loss = (room.record.meta['arena'] as Map?)?['taken'];
        _snack(
          tx(
            'Savaşı bıraktın: −$loss Şan.',
            'You left the battle: −$loss Glory.',
          ),
          warn: true,
        );
      }
    } finally {
      unawaited(music.restore(before));
      if (mounted) {
        setState(() => _busy = false);
        await _load();
      }
    }
  }

  @override
  Widget build(BuildContext context) => KamPage(
    title: tx('Sıralama savaşı', 'Ranked battle'),
    maxWidth: 640,
    children: [
      _status(),
      const SizedBox(height: 14),
      _offers(),
      const SizedBox(height: 14),
      _rules(),
    ],
  );

  Widget _status() {
    final now = _server.now();
    final left = _arena.fightsLeft(now);
    final cost = _arena.extraCostOn(now);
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
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 11, color: KamColors.boneDim),
          ),
        ],
      ),
    );
    return KamPanel(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
      child: Column(
        children: [
          Row(
            children: [
              stat(
                tx('ŞAN', 'GLORY'),
                _san == null ? '—' : groupThousands(_san!),
              ),
              stat(tx('SAVAŞ HAKKI', 'BATTLES LEFT'), '$left'),
              stat(
                tx('TAKIM GÜCÜN', 'TEAM POWER'),
                groupThousands(_server.data.arenaPower(now)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (cost != null)
            _fit(
              KamSmallButton(
                label: tx(
                  'Ek hak al · ${groupThousands(cost)} akçe',
                  'Extra battle · ${groupThousands(cost)} akçe',
                ),
                icon: Icons.add,
                primary: left == 0,
                onTap: _busy ? null : () => _act('arena_buy'),
              ),
            )
          else
            Text(
              tx(
                'Bugünkü ek hakların hepsini aldın.',
                'You bought every extra battle for today.',
              ),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: KamColors.boneDim),
            ),
        ],
      ),
    );
  }

  Widget _offers() {
    final now = _server.now();
    final offers = _arena.offers;
    final Widget body;
    if (_noHero || (_failed && offers.isEmpty)) {
      body = Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Text(
          _noHero
              ? tx(
                  'Önce bir kahramanın olmalı. Hikayede ilerle, ekibine '
                      'kahramanlar katılsın.',
                  'You need a hero first. Play the story and heroes will '
                      'join your team.',
                )
              : tx('Bağlantı kurulamadı.', 'Could not connect.'),
          textAlign: TextAlign.center,
          style: const TextStyle(color: KamColors.bone),
        ),
      );
    } else if (offers.isEmpty) {
      body = const Padding(
        padding: EdgeInsets.symmetric(vertical: 18),
        child: Center(child: CircularProgressIndicator(color: KamColors.gold)),
      );
    } else {
      final canFight = !_busy && _arena.fightsLeft(now) > 0;
      body = Column(
        children: [
          for (final (i, o) in offers.indexed)
            _RivalRow(offer: o, onFight: canFight ? () => _fight(i) : null),
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerRight,
            child: _fit(
              KamSmallButton(
                label: tx(
                  'Yenile · ${groupThousands(_arena.refreshCostOn(now))}',
                  'Reroll · ${groupThousands(_arena.refreshCostOn(now))}',
                ),
                primary: false,
                icon: Icons.refresh,
                onTap: _busy ? null : () => _act('arena_refresh'),
              ),
            ),
          ),
        ],
      );
    }
    return KamPanel(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [SectionTitle(tx('RAKİBİNİ SEÇ', 'PICK YOUR RIVAL')), body],
      ),
    );
  }

  Widget _rules() => KamPanel(
    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
    child: Text(
      tx(
        'Rakibinin takımını onun yerine bot oynar. Kahramanların kalan '
            'canlarıyla girer. Savaş akçe, parça ve cevher kazandırır; Şan '
            'rakibin gücüne göre değişir. Savaştan çıkmak yenilgi sayılır. '
            'Haklar gece yarısı (Türkiye saati) yenilenir.',
        'A bot plays your rival\'s team for them. Your heroes enter with '
            'their remaining health. Battles give akçe, shards and ore; Glory '
            'depends on the rival\'s strength. Leaving a battle counts as a '
            'loss. Battles renew at midnight (Turkey time).',
      ),
      style: const TextStyle(fontSize: 12, color: KamColors.boneDim),
    ),
  );
}

/// Dar ekranda ve büyük yazıda taşmasın.
Widget _fit(Widget child) => FittedBox(fit: BoxFit.scaleDown, child: child);

/// Önerilen rakip: ad, güç, takımı, olası Şan ve "Savaş" düğmesi.
class _RivalRow extends StatelessWidget {
  const _RivalRow({required this.offer, required this.onFight});

  final ArenaOffer offer;
  final VoidCallback? onFight;

  @override
  Widget build(BuildContext context) {
    final o = offer;
    final (win, loss) = ArenaRules.san(o.tier);
    final color = switch (o.tier) {
      OfferTier.strong => KamColors.ember,
      OfferTier.above => KamColors.gold,
      OfferTier.even => KamColors.bone,
      OfferTier.weak => KamColors.jade,
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.fromLTRB(8, 7, 6, 7),
      decoration: BoxDecoration(
        color: const Color(0x22000000),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: o.npc
                  ? null
                  : () => PlayerProfileScreen.open(
                      context,
                      playerId: o.id!,
                      name: o.name,
                    ),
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
                    [
                      offerTierLabel(o.tier),
                      groupThousands(o.power),
                      // Gerçek oyuncu sanılmasın.
                      if (o.npc) tx('gezgin kam', 'wandering kam'),
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                  const SizedBox(height: 4),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Row(
                      children: [
                        for (final id in o.heroes)
                          Padding(
                            padding: const EdgeInsets.only(right: 3),
                            child: KamAvatar(
                              name: heroDisplayName(id),
                              size: 28,
                              portrait: PlayerAvatars.path('${id}_1'),
                              crop: PlayerAvatars.crop('${id}_1'),
                              portraitAspect: PlayerAvatars.aspect('${id}_1'),
                              background: PlayerAvatars.background('${id}_1'),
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
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 104),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                children: [
                  KamSmallButton(label: tx('Savaş', 'Fight'), onTap: onFight),
                  const SizedBox(height: 4),
                  Text(
                    tx('+$win / −$loss Şan', '+$win / −$loss Glory'),
                    style: const TextStyle(
                      fontFamily: KamFonts.title,
                      fontWeight: FontWeight.w700,
                      fontSize: 11,
                      color: KamColors.gold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
