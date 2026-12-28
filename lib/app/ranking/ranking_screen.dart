import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show RealtimeChannel;

import '../l10n/gen/app_localizations.dart';
import '../screens/settings_screen.dart' show KamPage;
import '../session.dart';
import '../theme.dart';
import '../ui_assets.dart';
import '../widgets/kam_tabs.dart';
import '../widgets/kam_widgets.dart';
import '../widgets/parchment.dart';
import '../widgets/prologue_lock.dart';
import '../story/story_progress.dart';
import '../screens/profile_screen.dart' show PlayerProfileScreen;
import '../oba/oba_screen.dart';
import '../oba/oba_service.dart';
import '../profile/player_avatar.dart';
import 'power_ranking.dart';
import '../l10n/tx.dart';
import '../analytics/play_log.dart';

/// Ana sayfadaki Sıralama düğmesinin ekranı. Üstte kapsam (Murat 23 Ara):
/// bütün kamlar, boylar arası, oyuncunun kendi boyu; altında ölçü (Güç ya da
/// Şan). En üstte oyuncunun (ya da boyunun) sırası, altında liste. Ekran
/// açıkken sunucudaki her değişiklik (Realtime) listeyi yeniler.
class RankingScreen extends StatefulWidget {
  const RankingScreen({super.key, this.scope = RankScope.players});

  /// Açılıştaki kapsam.
  final RankScope scope;

  static Future<void> open(
    BuildContext context, {
    RankScope scope = RankScope.players,
  }) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      settings: const Seen('siralama'),
      builder: (_) => RankingScreen(scope: scope),
    ),
  );

  @override
  State<RankingScreen> createState() => _RankingScreenState();
}

class _RankingScreenState extends State<RankingScreen> {
  /// Kamlar ve Boyum kapsamlarının verisi.
  RankingData? _data;

  /// Boylar kapsamının verisi.
  ClanRankingData? _clans;
  RealtimeChannel? _channel;
  Timer? _debounce;
  bool _loading = false;
  bool _again = false;
  RankBy _by = RankBy.power;
  late RankScope _scope = widget.scope;

  @override
  void initState() {
    super.initState();
    // Başka bir oyuncunun gücü değişince liste ekran açıkken yenilenir.
    _channel = PowerRanking.watch(_onRemoteChange);
    ObaService.state.addListener(_onObaChange);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_data == null && _clans == null && !_loading) _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    ObaService.state.removeListener(_onObaChange);
    unawaited(PowerRanking.unwatch(_channel));
    super.dispose();
  }

  void _onRemoteChange() {
    _debounce?.cancel();
    // Boy toplamları sunucuda her istekte hesaplanır: daha seyrek sorulur.
    _debounce = Timer(
      Duration(milliseconds: _scope == RankScope.clans ? 2000 : 400),
      _load,
    );
  }

  /// Oyuncu boya girdi, çıktı ya da boyu ilk kez okundu.
  void _onObaChange() {
    if (mounted && _scope == RankScope.myClan) _load();
  }

  void _select({RankScope? scope, RankBy? by}) {
    setState(() {
      _scope = scope ?? _scope;
      _by = by ?? _by;
      _data = null;
      _clans = null;
    });
    _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    if (_loading) {
      _again = true;
      return;
    }
    _loading = true;
    final scope = _scope, by = _by;
    RankingData? data;
    ClanRankingData? clans;
    switch (scope) {
      case RankScope.players:
        data = await PowerRanking.fetch(
          myName: AppScope.of(context).displayName,
          by: by,
        );
      case RankScope.clans:
        clans = await PowerRanking.fetchClans(by: by);
      case RankScope.myClan:
        final oba = ObaService.state.value.oba;
        if (oba != null) {
          data = await PowerRanking.fetchClanMembers(oba.id, by: by);
        }
    }
    _loading = false;
    if (!mounted) return;
    // Beklerken sekme değiştiyse eski cevap gösterilmez.
    if (scope == _scope && by == _by) {
      setState(() {
        _data = data;
        _clans = clans;
      });
    }
    if (_again) {
      _again = false;
      unawaited(_load());
    }
  }

  Future<void> _openClan(ClanRankEntry e) async {
    if (e.oba.id == ObaService.state.value.oba?.id) {
      _select(scope: RankScope.myClan);
      return;
    }
    if (!await showObaPreview(context, e.oba)) return;
    final (err, joined) = await ObaService.join(e.oba.id);
    if (!mounted) return;
    showParchmentNote(
      context,
      err ?? obaJoinedText(e.oba, joined: joined),
      warn: err != null,
    );
    unawaited(_load());
  }

  void _openPlayer(RankEntry e) =>
      PlayerProfileScreen.open(context, playerId: e.id, name: e.name);

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    if (!StoryProgress.instance.prologueDone) {
      return PrologueLockPage(title: l.rankingTitle);
    }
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
        KamTabs<RankScope>(
          tabs: [
            (RankScope.players, tx('Kamlar', 'Shamans'), null, Icons.person),
            (RankScope.clans, tx('Boylar', 'Clans'), null, Icons.flag),
            (RankScope.myClan, tx('Boyum', 'My clan'), null, Icons.groups),
          ],
          selected: _scope,
          onChanged: (s) => _select(scope: s),
        ),
        const SizedBox(height: 8),
        // Güç / Şan sekmeleri (Murat 19 Ara).
        KamTabs<RankBy>(
          tabs: [
            (
              RankBy.power,
              tx('Güç', 'Power'),
              UiAsset.iconPower,
              Icons.shield_moon,
            ),
            (
              RankBy.san,
              tx('Şan', 'Glory'),
              UiAsset.iconPvp,
              Icons.military_tech,
            ),
          ],
          selected: _by,
          onChanged: (b) => _select(by: b),
        ),
        const SizedBox(height: 12),
        _body(),
      ],
    );
  }

  Widget _body() {
    if (_scope == RankScope.myClan) {
      return ValueListenableBuilder<ObaState>(
        valueListenable: ObaService.state,
        builder: (context, st, _) {
          if (st.loaded && st.oba == null) return const _NoClan();
          final data = _data;
          if (data == null) return const _Loading();
          return RankingBody(
            data: data,
            header: st.oba?.name,
            onTap: _openPlayer,
          );
        },
      );
    }
    if (_scope == RankScope.clans) {
      final clans = _clans;
      if (clans == null) return const _Loading();
      return ClanRankingBody(data: clans, onTap: _openClan);
    }
    final data = _data;
    if (data == null) return const _Loading();
    return RankingBody(data: data, onTap: _openPlayer);
  }
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.only(top: 80),
    child: Center(child: CircularProgressIndicator(color: KamColors.gold)),
  );
}

/// Boyum sekmesi, oyuncunun boyu yokken.
class _NoClan extends StatelessWidget {
  const _NoClan();

  @override
  Widget build(BuildContext context) => KamPanel(
    padding: const EdgeInsets.fromLTRB(16, 20, 16, 18),
    child: Column(
      children: [
        Text(
          tx(
            'Henüz bir boyun yok. Bir boya katıl ya da kendi boyunu kur.',
            'You have no clan yet. Join one or found your own.',
          ),
          textAlign: TextAlign.center,
          style: const TextStyle(color: KamColors.bone),
        ),
        const SizedBox(height: 14),
        KamSmallButton(
          label: tx('Boy bul', 'Find a clan'),
          icon: Icons.flag,
          onTap: () => ObaScreen.open(context),
        ),
      ],
    ),
  );
}

/// Listeye ulaşılamadığında gösterilen yazı.
class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 18),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: const TextStyle(color: KamColors.boneDim),
    ),
  );
}

/// Boylar arası sıralama: oyuncunun boyu + ilk 100 boy; testte örnek
/// veriyle çizilir.
class ClanRankingBody extends StatelessWidget {
  const ClanRankingBody({super.key, required this.data, this.onTap});

  final ClanRankingData data;
  final void Function(ClanRankEntry entry)? onTap;

  Widget _row(ClanRankEntry e, {bool mine = false, bool large = false}) =>
      _RankRow(
        rank: e.rank,
        leading: ObaBanner(oba: e.oba, size: large ? 44 : 36),
        title: e.oba.tag.isEmpty ? e.oba.name : '[${e.oba.tag}] ${e.oba.name}',
        subtitle: tx(
          '${e.oba.memberCount}/${ObaService.maxMembers} kişi',
          '${e.oba.memberCount}/${ObaService.maxMembers} members',
        ),
        value: data.by == RankBy.san ? e.san : e.power,
        by: data.by,
        mine: mine,
        large: large,
        onTap: onTap == null ? null : () => onTap!(e),
      );

  @override
  Widget build(BuildContext context) {
    final mine = data.mine;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (mine != null) ...[
          KamPanel(
            padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SectionTitle(tx('Boyunun sırası', 'Your clan')),
                _row(mine, mine: true, large: true),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        KamPanel(
          padding: const EdgeInsets.fromLTRB(12, 14, 12, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionTitle(tx('Tüm boylar', 'All clans')),
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  data.by == RankBy.san
                      ? tx(
                          'Boy Şanı: üyelerin 1.000\'in üstünde kazandığı '
                              'Şan\'ların toplamı.',
                          'Clan Glory: the total Glory members have earned '
                              'above 1,000.',
                        )
                      : tx(
                          'Boy Gücü: üyelerin savaş gücü toplamı.',
                          'Clan Power: the total war power of its members.',
                        ),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12,
                    fontStyle: FontStyle.italic,
                    color: KamColors.boneDim,
                  ),
                ),
              ),
              if (!data.available)
                _Note(L.of(context).rankingUnavailable)
              else if (data.top.isEmpty)
                _Note(tx('Henüz boy kurulmadı.', 'No clans yet.'))
              else
                for (final e in data.top)
                  _row(e, mine: e.oba.id == mine?.oba.id),
            ],
          ),
        ),
      ],
    );
  }
}

/// Sıralama içeriği (kendi sıran + ilk 100); testte örnek veriyle çizilir.
class RankingBody extends StatelessWidget {
  const RankingBody({super.key, required this.data, this.header, this.onTap});

  final RankingData data;

  /// Listenin başlığı (boy içinde boyun adı); null: Tüm kamlar.
  final String? header;

  /// Satıra dokununca (oyuncu kartı: Şan, çevrimiçi, Meydan oku).
  final void Function(RankEntry entry)? onTap;

  Widget _row(RankEntry e, {bool mine = false, bool large = false}) => _RankRow(
    rank: e.rank,
    leading: PlayerAvatar(playerId: e.id, name: e.name, size: large ? 40 : 32),
    title: e.name,
    value: data.by == RankBy.san ? e.san : e.power,
    by: data.by,
    mine: mine,
    large: large,
    onTap: onTap == null || large ? null : () => onTap!(e),
  );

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
                _row(me, mine: true, large: true),
              ],
            ),
          ),
        const SizedBox(height: 16),
        KamPanel(
          padding: const EdgeInsets.fromLTRB(12, 14, 12, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionTitle(header ?? l.rankingHeader),
              if (!data.available)
                _Note(l.rankingUnavailable)
              else
                for (final e in data.top) _row(e, mine: e.id == me?.id),
            ],
          ),
        ),
      ],
    );
  }
}

class _RankRow extends StatelessWidget {
  const _RankRow({
    required this.rank,
    required this.leading,
    required this.title,
    required this.value,
    this.subtitle,
    this.by = RankBy.power,
    this.mine = false,
    this.large = false,
    this.onTap,
  });

  final int rank;
  final Widget leading;
  final String title;
  final String? subtitle;
  final int value;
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
    final r = rank;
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
                ? SlotIcon(
                    trophyFor(r),
                    Icons.emoji_events,
                    color: medal,
                    size: large ? 32 : 28,
                  )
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
          leading,
          const SizedBox(width: 8),
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: KamFonts.title,
                    fontWeight: FontWeight.w700,
                    fontSize: large ? 16 : 14,
                    color: mine ? KamColors.gold : KamColors.bone,
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: KamColors.boneDim,
                    ),
                  ),
              ],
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
                    groupThousands(value),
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

/// Oyuncu profilini açar (sıralama ve sohbet). Eski imza korunur; artık
/// küçük kart değil tam profil ekranı (Murat 19 Ara).
Future<void> showPlayerCard(
  BuildContext context,
  RankEntry e, {
  bool mine = false,
}) => PlayerProfileScreen.open(context, playerId: e.id, name: e.name);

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
