import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show RealtimeChannel;

import '../l10n/gen/app_localizations.dart';
import '../screens/settings_screen.dart' show KamPage;
import '../session.dart';
import '../theme.dart';
import '../ui_assets.dart';
import '../widgets/kam_widgets.dart';
import '../pvp/pvp_lobby.dart';
import '../pvp/pvp_service.dart';
import '../widgets/parchment.dart';
import 'power_ranking.dart';

/// Ana sayfadaki Sıralama düğmesinin ekranı: oyundaki tüm oyuncuların genel
/// savaş gücü sıralaması. En üstte oyuncunun kendi sırası, altında ilk 100.
/// Ekran açıkken sunucudaki her güç değişikliği (Realtime) listeyi yeniler.
class RankingScreen extends StatefulWidget {
  const RankingScreen({super.key});

  @override
  State<RankingScreen> createState() => _RankingScreenState();
}

class _RankingScreenState extends State<RankingScreen> {
  RankingData? _data;
  RealtimeChannel? _channel;
  Timer? _debounce;
  bool _loading = false;
  bool _again = false;
  RankBy _by = RankBy.power;

  @override
  void initState() {
    super.initState();
    // Başka bir oyuncunun gücü değişince liste ekran açıkken yenilenir.
    _channel = PowerRanking.watch(_onRemoteChange);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_data == null && !_loading) _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    unawaited(PowerRanking.unwatch(_channel));
    super.dispose();
  }

  void _onRemoteChange() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), _load);
  }

  Future<void> _load() async {
    if (!mounted) return;
    if (_loading) {
      _again = true;
      return;
    }
    _loading = true;
    final data = await PowerRanking.fetch(
      myName: AppScope.of(context).displayName,
      by: _by,
    );
    _loading = false;
    if (!mounted) return;
    setState(() => _data = data);
    if (_again) {
      _again = false;
      unawaited(_load());
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final data = _data;
    return KamPage(
      title: l.rankingTitle,
      maxWidth: 600,
      actions: [
        KamIconButton(
          asset: UiAsset.iconRefresh,
          icon: Icons.refresh,
          tooltip: l.rankingRefresh,
          onPressed: _load,
        ),
      ],
      children: [
        if (data == null)
          const Padding(
            padding: EdgeInsets.only(top: 80),
            child: Center(
              child: CircularProgressIndicator(color: KamColors.gold),
            ),
          )
        else ...[
          // Güç / Şan sekmeleri (Murat 19 Ara).
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: SegmentedButton<RankBy>(
              segments: const [
                ButtonSegment(
                  value: RankBy.power,
                  label: Text('GÜÇ'),
                  icon: Icon(Icons.shield_moon),
                ),
                ButtonSegment(
                  value: RankBy.san,
                  label: Text('ŞAN'),
                  icon: Icon(Icons.military_tech),
                ),
              ],
              selected: {_by},
              onSelectionChanged: (v) {
                setState(() => _by = v.first);
                _load();
              },
            ),
          ),
          RankingBody(
            data: data,
            onTap: (e) => showPlayerCard(context, e, mine: e.id == data.me?.id),
          ),
        ],
      ],
    );
  }
}

/// Sıralama içeriği (kendi sıran + ilk 100); testte örnek veriyle çizilir.
class RankingBody extends StatelessWidget {
  const RankingBody({super.key, required this.data, this.onTap});

  final RankingData data;

  /// Satıra dokununca (oyuncu kartı: Şan, çevrimiçi, Meydan oku).
  final void Function(RankEntry entry)? onTap;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final me = data.me;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (me != null)
          KamPanel(
            padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SectionTitle(l.rankingYou),
                _RankRow(entry: me, by: data.by, mine: true, large: true),
              ],
            ),
          ),
        const SizedBox(height: 16),
        KamPanel(
          padding: const EdgeInsets.fromLTRB(12, 14, 12, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionTitle(l.rankingHeader),
              if (!data.available)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  child: Text(
                    l.rankingUnavailable,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: KamColors.boneDim),
                  ),
                )
              else
                for (final e in data.top)
                  _RankRow(
                    entry: e,
                    by: data.by,
                    mine: e.id == me?.id,
                    onTap: onTap == null ? null : () => onTap!(e),
                  ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RankRow extends StatelessWidget {
  const _RankRow({
    required this.entry,
    this.by = RankBy.power,
    this.mine = false,
    this.large = false,
    this.onTap,
  });

  final RankEntry entry;
  final RankBy by;
  final VoidCallback? onTap;
  final bool mine;
  final bool large;

  static const _medals = [
    Color(0xFFE2B84A),
    Color(0xFFC9CED6),
    Color(0xFFB87333),
  ];

  @override
  Widget build(BuildContext context) {
    final r = entry.rank;
    final medal = r >= 1 && r <= 3 ? _medals[r - 1] : null;
    final row = Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: EdgeInsets.symmetric(horizontal: 6, vertical: large ? 8 : 5),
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
                ? Icon(Icons.emoji_events, color: medal, size: large ? 30 : 26)
                : Text(
                    r > 0 ? '$r' : '—',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: KamFonts.title,
                      fontWeight: FontWeight.w700,
                      fontSize: large ? 18 : 15,
                      color: KamColors.bone,
                    ),
                  ),
          ),
          const SizedBox(width: 4),
          KamAvatar(name: entry.name, size: large ? 40 : 32),
          const SizedBox(width: 8),
          Expanded(
            flex: 3,
            child: Text(
              entry.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: KamFonts.title,
                fontWeight: FontWeight.w700,
                fontSize: large ? 16 : 14,
                color: mine ? KamColors.gold : KamColors.bone,
              ),
            ),
          ),
          const SizedBox(width: 6),
          // Dar ekranda büyük sayılar küçülerek sığar.
          Flexible(
            flex: 2,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (by == RankBy.san)
                    Icon(
                      Icons.military_tech,
                      color: KamColors.gold,
                      size: large ? 22 : 18,
                    )
                  else
                    SlotIcon(
                      UiAsset.iconPower,
                      Icons.shield_moon,
                      size: large ? 22 : 18,
                    ),
                  const SizedBox(width: 4),
                  Text(
                    groupThousands(by == RankBy.san ? entry.san : entry.power),
                    style: TextStyle(
                      fontFamily: KamFonts.title,
                      fontWeight: FontWeight.w700,
                      fontSize: large ? 16 : 14,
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
    if (onTap == null) return row;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: row,
    );
  }
}

/// Oyuncu kartı (sıralamadan): Şan, güç, çevrimiçi durumu ve Meydan oku.
Future<void> showPlayerCard(
  BuildContext context,
  RankEntry e, {
  required bool mine,
}) => showParchmentSheet<void>(
  context,
  title: e.name,
  builder: (ctx) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ValueListenableBuilder<Set<String>>(
        valueListenable: PvpService.online,
        builder: (_, online, _) {
          final on = mine || online.contains(e.id);
          return Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.circle,
                size: 12,
                color: on ? const Color(0xFF5BC26A) : const Color(0xFF7A6F62),
              ),
              const SizedBox(width: 6),
              Text(on ? 'Çevrimiçi' : 'Çevrimdışı'),
            ],
          );
        },
      ),
      const SizedBox(height: 12),
      Text(
        'Güç: ${groupThousands(e.power)}    Şan: ${groupThousands(e.san)}',
        textAlign: TextAlign.center,
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 16),
      if (!mine)
        FilledButton.icon(
          icon: const Icon(Icons.sports_kabaddi),
          label: const Text('Meydan oku'),
          onPressed: () {
            Navigator.of(ctx).pop();
            PvpLobby.challenge(context, targetId: e.id, targetName: e.name);
          },
        ),
      if (!mine)
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text(
            'Çevrimiçiyse canlı savaşırsınız: kalan canla girersin, ganimet '
            've Şan kazanılır. Değilse ya da reddederse dijital kopyasıyla '
            'ganimetsiz savaşabilirsin.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12),
          ),
        ),
    ],
  ),
);

/// 1234567 → "1.234.567".
String groupThousands(int n) {
  final s = n.abs().toString();
  final b = StringBuffer(n < 0 ? '-' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
    b.write(s[i]);
  }
  return b.toString();
}
