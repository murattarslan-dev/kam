import 'dart:async';

import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../screens/settings_screen.dart' show KamPage;
import '../theme.dart';
import '../ui_assets.dart';
import '../widgets/kam_tabs.dart';
import '../widgets/kam_widgets.dart';
import 'event_service.dart';
import 'tournament_screen.dart';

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
    if (mounted) setState(() => _events = list);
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
                child: AssetOr(
                  UiAsset.eventNewYear,
                  width: double.infinity,
                  height: double.infinity,
                  fallback: const Center(
                    child: SlotIcon(
                      UiAsset.chestEvent,
                      Icons.emoji_events,
                      size: 72,
                    ),
                  ),
                ),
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
                  KamSmallButton(label: 'Gir', onTap: onTap),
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
