import 'dart:async';

import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../screens/settings_screen.dart' show KamPage;
import '../theme.dart';
import '../ui_assets.dart';
import '../widgets/kam_tabs.dart';
import '../widgets/kam_widgets.dart';
import 'boss_screen.dart';
import 'event_service.dart';
import 'tournament_screen.dart';
import '../l10n/tx.dart';
import '../analytics/play_log.dart';

/// Ana sayfadaki Etkinlikler ekranı: süren ve yaklaşan etkinlikler.
class EventsScreen extends StatefulWidget {
  const EventsScreen({super.key, this.demo});

  /// Testte sunucusuz çizim için hazır liste.
  @visibleForTesting
  final List<KamEvent>? demo;

  @override
  State<EventsScreen> createState() => _EventsScreenState();
}

class _EventsScreenState extends State<EventsScreen> {
  List<KamEvent>? _events;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    if (widget.demo != null) {
      _events = widget.demo;
      return;
    }
    _load();
    // Geri sayımlar.
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final list = await EventService.fetchEvents();
    final all = [...list, if (!bossGateEvent.ended) bossGateEvent]
      ..sort((a, b) => a.endsAt.compareTo(b.endsAt));
    if (mounted) setState(() => _events = all);
  }

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final events = _events;
    return KamPage(
      title: l.navEvents,
      maxWidth: 640,
      children: [
        if (events == null)
          const Padding(
            padding: EdgeInsets.only(top: 80),
            child: Center(
              child: CircularProgressIndicator(color: KamColors.gold),
            ),
          )
        else if (events.isEmpty)
          KamPanel(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 18),
              child: Text(
                tx(
                  'Şu an süren bir etkinlik yok. Yakında yenileri gelecek.',
                  'No events are running right now. New ones are coming soon.',
                ),
                textAlign: TextAlign.center,
                style: TextStyle(color: KamColors.boneDim),
              ),
            ),
          )
        else
          for (final e in events)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: EventCard(
                event: e,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    settings: Seen(
                      e.kind == 'boss' ? 'erlik_kapisi' : 'turnuva',
                    ),
                    builder: (_) => e.kind == 'boss'
                        ? const BossGateScreen()
                        : TournamentScreen(event: e),
                  ),
                ),
              ),
            ),
      ],
    );
  }
}

/// Etkinlik adı (sunucudaki kimlikten).
String eventTitle(KamEvent e) => switch (e.id) {
  'yeni_yil_2027' => tx('Yeni Yıl Turnuvası', 'New Year Tournament'),
  'erlik_2027' => tx('Erlik\'in Kapısı', 'Erlik\'s Gate'),
  _ =>
    e.kind == 'turnuva' ? tx('Turnuva', 'Tournament') : tx('Etkinlik', 'Event'),
};

String eventBlurb(KamEvent e) => switch (e.id) {
  'yeni_yil_2027' => tx(
    'Nardugan geldi: en uzun gecenin ardından güneş yeniden doğuyor. '
        'Kamlar yılın son şöleninde güçlerini sınıyor. Takımını kur, '
        'rakiplerin kopyalarını yen, sıralamada yüksel.',
    'Nardugan is here: after the longest night the sun is born again. '
        'Kams test their strength at the last feast of the year. Build your team, '
        'beat your rivals\' copies, climb the rankings.',
  ),
  'erlik_2027' => tx(
    'Kışın en karanlık günlerinde Tamag\'ın kapısı aralandı. Her gün üç kez '
        'Erlik Han\'ın karşısına çık, kapıyı bütün oyuncularla birlikte yık.',
    'In the darkest days of winter the gate of Tamag has opened. Face Erlik '
        'Khan three times a day and bring the gate down with every player.',
  ),
  _ => '',
};

/// "3g 4sa" / "5sa 12dk" / "8dk".
String countdownText(Duration d) {
  if (d.isNegative) return tx('0dk', '0m');
  if (d.inDays > 0)
    return tx(
      '${d.inDays}g ${d.inHours % 24}sa',
      '${d.inDays}d ${d.inHours % 24}h',
    );
  if (d.inHours > 0)
    return tx(
      '${d.inHours}sa ${d.inMinutes % 60}dk',
      '${d.inHours}h ${d.inMinutes % 60}m',
    );
  return tx('${d.inMinutes.clamp(1, 59)}dk', '${d.inMinutes.clamp(1, 59)}m');
}

String eventTimeText(KamEvent e) {
  final now = DateTime.now();
  if (!e.started) {
    return tx(
      'Başlamasına ${countdownText(e.startsAt.difference(now))}',
      'Starts in ${countdownText(e.startsAt.difference(now))}',
    );
  }
  if (e.ended) return tx('Bitti', 'Ended');
  if (e.hasFinal && e.leagueOpen) {
    return tx(
      'Lig bitimine ${countdownText(e.leagueEnds!.difference(now))}',
      'League ends in ${countdownText(e.leagueEnds!.difference(now))}',
    );
  }
  if (e.hasFinal) return tx('Eleme sürüyor', 'Knockouts underway');
  return tx(
    'Bitmesine ${countdownText(e.endsAt.difference(now))}',
    'Ends in ${countdownText(e.endsAt.difference(now))}',
  );
}

/// Etkinliğin afişi (2,33:1).
class EventArt extends StatelessWidget {
  const EventArt(this.event, {super.key});

  final KamEvent event;

  @override
  Widget build(BuildContext context) => event.kind == 'boss'
      ? Image.asset(
          'assets/story/bg_b1_tamag_yarik.jpg',
          fit: BoxFit.cover,
          alignment: const Alignment(0, 0.3),
        )
      : const AssetOr(
          UiAsset.eventNewYear,
          width: double.infinity,
          height: double.infinity,
          fallback: Center(
            child: SlotIcon(UiAsset.chestEvent, Icons.emoji_events, size: 72),
          ),
        );
}

/// Etkinlik kartı: üstte afişin tamamı, altında ad, süre, kısa anlatı ve
/// temalı GİR düğmesi. Her genişlikte aynı düzen; afiş genişliğe uyar.
class EventCard extends StatelessWidget {
  const EventCard({super.key, required this.event, this.onTap});

  final KamEvent event;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: KamPanel(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: AspectRatio(
                aspectRatio: 1600 / 686,
                child: EventArt(event),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        kamUpper(context, eventTitle(event)),
                        maxLines: 2,
                        style: const TextStyle(
                          fontFamily: KamFonts.title,
                          fontWeight: FontWeight.w700,
                          fontSize: 17,
                          letterSpacing: 1.3,
                          color: KamColors.gold,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        eventTimeText(event),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: KamFonts.title,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                          color: event.active
                              ? KamColors.ember
                              : KamColors.boneDim,
                        ),
                      ),
                    ],
                  ),
                ),
                if (onTap != null) ...[
                  const SizedBox(width: 10),
                  KamSmallButton(label: tx('Gir', 'Enter'), onTap: onTap),
                ],
              ],
            ),
            const SizedBox(height: 8),
            Text(
              eventBlurb(event),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, color: KamColors.boneDim),
            ),
          ],
        ),
      ),
    );
  }
}
