import 'dart:async';

import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../screens/settings_screen.dart' show KamPage;
import '../theme.dart';
import '../ui_assets.dart';
import '../widgets/kam_widgets.dart';
import 'event_service.dart';
import 'tournament_screen.dart';

/// Ana sayfadaki Etkinlikler ekranı: süren ve yaklaşan etkinlikler.
class EventsScreen extends StatefulWidget {
  const EventsScreen({super.key});

  @override
  State<EventsScreen> createState() => _EventsScreenState();
}

class _EventsScreenState extends State<EventsScreen> {
  List<KamEvent>? _events;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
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
    if (mounted) setState(() => _events = list);
  }

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final events = _events;
    return KamPage(
      title: l.navEvents,
      maxWidth: 600,
      children: [
        if (events == null)
          const Padding(
            padding: EdgeInsets.only(top: 80),
            child: Center(
              child: CircularProgressIndicator(color: KamColors.gold),
            ),
          )
        else if (events.isEmpty)
          const KamPanel(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 18),
              child: Text(
                'Şu an süren bir etkinlik yok. Yakında yenileri gelecek.',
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
                    builder: (_) => TournamentScreen(event: e),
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
  'yeni_yil_2027' => 'Yeni Yıl Turnuvası',
  _ => e.kind == 'turnuva' ? 'Turnuva' : 'Etkinlik',
};

String eventBlurb(KamEvent e) => switch (e.id) {
  'yeni_yil_2027' =>
    'Nardugan geldi: en uzun gecenin ardından güneş yeniden doğuyor. '
        'Kamlar yılın son şöleninde güçlerini sınıyor. Takımını kur, '
        'rakiplerin kopyalarını yen, sıralamada yüksel.',
  _ => '',
};

/// "3g 4sa" / "5sa 12dk" / "8dk".
String countdownText(Duration d) {
  if (d.isNegative) return '0dk';
  if (d.inDays > 0) return '${d.inDays}g ${d.inHours % 24}sa';
  if (d.inHours > 0) return '${d.inHours}sa ${d.inMinutes % 60}dk';
  return '${d.inMinutes.clamp(1, 59)}dk';
}

String eventTimeText(KamEvent e) {
  final now = DateTime.now();
  if (!e.started) {
    return 'Başlamasına ${countdownText(e.startsAt.difference(now))}';
  }
  if (e.ended) return 'Bitti';
  if (e.hasFinal && e.leagueOpen) {
    return 'Lig bitimine ${countdownText(e.leagueEnds!.difference(now))}';
  }
  if (e.hasFinal) return 'Eleme sürüyor';
  return 'Bitmesine ${countdownText(e.endsAt.difference(now))}';
}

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
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: AssetOr(
                UiAsset.eventNewYear,
                width: 96,
                height: 72,
                fallback: const Center(
                  child: SlotIcon(
                    UiAsset.chestEvent,
                    Icons.emoji_events,
                    size: 72,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    kamUpper(context, eventTitle(event)),
                    style: const TextStyle(
                      fontFamily: KamFonts.title,
                      fontWeight: FontWeight.w700,
                      fontSize: 18,
                      letterSpacing: 1.5,
                      color: KamColors.gold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(
                        event.active ? Icons.timer : Icons.hourglass_top,
                        size: 16,
                        color: event.active
                            ? KamColors.ember
                            : KamColors.boneDim,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          eventTimeText(event),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            color: KamColors.bone,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    eventBlurb(event),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: KamColors.boneDim,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: KamColors.gold),
          ],
        ),
      ),
    );
  }
}
