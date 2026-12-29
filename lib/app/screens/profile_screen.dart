import 'dart:async';

import 'package:flutter/material.dart';
import 'package:kam_account/kam_account.dart';
import 'package:url_launcher/url_launcher.dart';

import '../oba/oba_service.dart';
import '../widgets/kam_tabs.dart';
import '../chat/chat_screen.dart' show ChatScreen;
import '../friends/friend_service.dart';
import '../friends/report_dialog.dart';
import '../heroes/hero_catalog.dart';
import '../heroes/hero_progress.dart';
import '../heroes/kam_level.dart';
import '../l10n/gen/app_localizations.dart';
import '../session.dart';
import '../story/story_progress.dart';
import '../theme.dart';
import '../ui_assets.dart';
import '../widgets/kam_widgets.dart';
import '../widgets/nine_slice.dart';
import '../widgets/parchment.dart';
import '../pvp/pvp_lobby.dart';
import '../pvp/pvp_service.dart';
import '../pvp/watch_battle.dart';
import 'settings_screen.dart';
import 'splash_screen.dart';
import '../profile/gifts.dart';
import '../profile/looks.dart';
import '../profile/player_avatar.dart';
import '../profile/sign_in.dart';
import '../server/game_server.dart';
import '../l10n/tx.dart';
import '../analytics/play_log.dart';

/// Profil: kam kimliği (avatar, ad, mertebe, seviye), mertebe yolu, kayıtlar
/// ve hesap. Ayarlar sağ üstteki çarktan açılır. Geniş ekranda (açık Fold,
/// yatay) iki sütun: solda kimlik, sağda kayıtlar ve hesap.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final giftCodes = giftCodesAvailable;
    final settings = KamIconButton(
      asset: UiAsset.iconSettings,
      icon: Icons.settings,
      tooltip: l.settingsTitle,
      onPressed: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          settings: const Seen('ayarlar'),
          builder: (_) => const SettingsScreen(),
        ),
      ),
    );
    return LayoutBuilder(
      builder: (context, box) {
        // İki sütun yalnız geniş VE kareye yakın/yatay ekranda (açık Fold,
        // yatay tablet/telefon); dikey tablette tek sütun ortada kalır,
        // yoksa alt yarı boş kalıyordu.
        final wide = box.maxWidth >= 640 && box.maxWidth > box.maxHeight * 0.85;
        if (!wide) {
          return KamPage(
            title: l.profileTitle,
            actions: [settings],
            maxWidth: 600,
            children: [
              const _Identity(),
              const SizedBox(height: 18),
              const _MertebePanel(),
              const SizedBox(height: 16),
              const _Records(columns: 2),
              SizedBox(height: 16),
              if (giftCodes) ...[GiftCodePanel(), SizedBox(height: 16)],
              _AccountPanel(),
            ],
          );
        }
        return KamPage(
          title: l.profileTitle,
          actions: [settings],
          maxWidth: 1040,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Expanded(
                  flex: 5,
                  child: Column(
                    children: [
                      _Identity(),
                      SizedBox(height: 18),
                      _MertebePanel(),
                    ],
                  ),
                ),
                const SizedBox(width: 20),
                Expanded(
                  flex: 6,
                  child: Column(
                    children: [
                      _Records(columns: 2),
                      SizedBox(height: 16),
                      if (giftCodes) ...[GiftCodePanel(), SizedBox(height: 16)],
                      _AccountPanel(),
                    ],
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

/// Avatar ve ad şeridi (kırmızı deri).
class _Identity extends StatelessWidget {
  const _Identity();

  @override
  Widget build(BuildContext context) {
    final session = AppScope.of(context);
    final short = MediaQuery.sizeOf(context).height < 600;
    return Column(
      children: [
        // Avatara dokununca profil resmi seçilir (sahip olunan kahraman
        // portreleri; Murat 19 Ara).
        Semantics(
          button: true,
          label: L.of(context).avatarChange,
          child: GestureDetector(
            onTap: () => showAvatarPicker(context, session.displayName),
            child: Stack(
              alignment: Alignment.center,
              children: [
                PlayerAvatar(
                  playerId: session.account?.playerId,
                  name: session.displayName,
                  size: short ? 120 : 156,
                ),
                Positioned(
                  right: 6,
                  bottom: 6,
                  child: Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: KamColors.leatherDeep,
                      shape: BoxShape.circle,
                      border: Border.all(color: KamColors.bronze, width: 1.5),
                    ),
                    child: const Icon(
                      Icons.edit,
                      size: 16,
                      color: KamColors.gold,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        _NamePlate(name: session.displayName),
        PlayerTitle(
          playerId: session.account?.playerId,
          width: 220,
          padding: const EdgeInsets.only(top: 6),
        ),
        const SizedBox(height: 8),
        KamSmallButton(
          label: tx('Çerçeve ve unvan', 'Frame and title'),
          onTap: () => showLookPicker(context, session.displayName),
        ),
      ],
    );
  }
}

/// Mertebe, seviye ve seviye çubuğu (mertebe panelinin üstü).
class _LevelBlock extends StatelessWidget {
  const _LevelBlock({required this.k});

  final KamProgress k;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final stars = k.stars;
    final next = nextMertebe(k.level);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          kamUpper(context, k.mertebe.name) +
              (stars > 0 ? '  ${'★' * stars}' : ''),
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontFamily: KamFonts.title,
            fontWeight: FontWeight.w900,
            fontSize: 24,
            letterSpacing: 4,
            color: KamColors.gold,
            shadows: [Shadow(color: Color(0xCC000000), blurRadius: 6)],
          ),
        ),
        Text(
          l.profileLevel(k.level),
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontFamily: KamFonts.title,
            fontWeight: FontWeight.w700,
            fontSize: 14,
            letterSpacing: 1,
            color: KamColors.bone,
          ),
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: KamBar(
            value: k.xpStep == 0 ? 0 : k.xpIntoLevel / k.xpStep,
            height: 28,
          ),
        ),
        const SizedBox(height: 5),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  next == null
                      ? l.lastMertebe(KamRules.starEvery)
                      : l.nextMertebe(next.name, next.minLevel),
                  style: const TextStyle(
                    fontFamily: KamFonts.title,
                    fontWeight: FontWeight.w700,
                    fontSize: 11.5,
                    color: KamColors.boneDim,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${_grouped(k.xpIntoLevel)} / ${_grouped(k.xpStep)}',
                style: const TextStyle(
                  fontFamily: KamFonts.title,
                  fontWeight: FontWeight.w700,
                  fontSize: 11.5,
                  color: KamColors.gold,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 12840 → "12.840".
String _grouped(int n) {
  final s = n.toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
    b.write(s[i]);
  }
  return b.toString();
}

/// Ad kırmızı deri şeridin üstünde; sağda düzenleme düğmesi.
class _NamePlate extends StatelessWidget {
  const _NamePlate({required this.name, this.editable = true});

  final String name;

  /// Başka oyuncunun profilinde ad düzenlenmez.
  final bool editable;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final text = Text(
      name,
      textAlign: TextAlign.center,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        fontFamily: KamFonts.title,
        fontWeight: FontWeight.w700,
        fontSize: 20,
        color: KamColors.bone,
        shadows: [Shadow(color: Color(0xAA000000), blurRadius: 3)],
      ),
    );
    final hasPlate = UiAssets.instance.has(UiAsset.namePlate);
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 380),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Düzenleme düğmesinin karşısında eşit boşluk: ad ortada kalsın.
          if (editable) const SizedBox(width: 42),
          Flexible(
            child: SizedBox(
              height: 50,
              child: hasPlate
                  ? NineSlice(
                      UiAsset.namePlate,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 34),
                        child: Center(widthFactor: 1, child: text),
                      ),
                    )
                  : DecoratedBox(
                      decoration: BoxDecoration(
                        color: KamColors.kilimRed,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: KamColors.bronze),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Center(widthFactor: 1, child: text),
                      ),
                    ),
            ),
          ),
          if (editable) ...[
            const SizedBox(width: 6),
            KamIconButton(
              asset: UiAsset.iconEdit,
              icon: Icons.edit,
              tooltip: l.rename,
              size: 36,
              onPressed: () => _showRenameDialog(context, name),
            ),
          ],
        ],
      ),
    );
  }
}

/// Mertebe yolu: sekiz mertebe madalyonlarla bir ip üstünde; geçilenler
/// altın, bulunulan köz halkalı ve büyük, gelecektekiler karanlık.
/// Madalyonda mertebenin başladığı seviye yazar.
class _MertebePanel extends StatelessWidget {
  const _MertebePanel();

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    return KamPanel(
      padding: const EdgeInsets.fromLTRB(10, 16, 10, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(l.mertebeHeader),
          ListenableBuilder(
            listenable: KamProgress.instance..load(),
            builder: (context, _) {
              final k = KamProgress.instance;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _LevelBlock(k: k),
                  const SizedBox(height: 14),
                  _MertebePath(current: k.mertebe),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _MertebePath extends StatefulWidget {
  const _MertebePath({required this.current});

  final Mertebe current;

  @override
  State<_MertebePath> createState() => _MertebePathState();
}

class _MertebePathState extends State<_MertebePath> {
  final _scroll = ScrollController();
  static const _minCell = 50.0;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final idx = mertebeler.indexOf(widget.current);
    return LayoutBuilder(
      builder: (context, box) {
        final fits = box.maxWidth / mertebeler.length >= _minCell;
        final cell = fits ? box.maxWidth / mertebeler.length : _minCell;
        if (!fits) {
          // Bulunulan mertebe görünür olsun.
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!_scroll.hasClients) return;
            final target = (cell * idx - box.maxWidth / 2 + cell / 2).clamp(
              0.0,
              _scroll.position.maxScrollExtent,
            );
            _scroll.jumpTo(target);
          });
        }
        final row = SizedBox(
          width: cell * mertebeler.length,
          height: 92,
          child: CustomPaint(
            painter: _RopePainter(cell: cell, reached: idx),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < mertebeler.length; i++)
                  SizedBox(
                    width: cell,
                    child: _MertebeStop(
                      mertebe: mertebeler[i],
                      state: i < idx
                          ? _Stop.passed
                          : i == idx
                          ? _Stop.current
                          : _Stop.locked,
                    ),
                  ),
              ],
            ),
          ),
        );
        if (fits) return row;
        // Kaydırılabildiğini kenarlardaki solma belli etsin.
        return ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (r) => const LinearGradient(
            colors: [
              Color(0x00000000),
              Color(0xFF000000),
              Color(0xFF000000),
              Color(0x00000000),
            ],
            stops: [0, 0.07, 0.93, 1],
          ).createShader(r),
          child: SingleChildScrollView(
            controller: _scroll,
            scrollDirection: Axis.horizontal,
            child: row,
          ),
        );
      },
    );
  }
}

enum _Stop { passed, current, locked }

class _MertebeStop extends StatelessWidget {
  const _MertebeStop({required this.mertebe, required this.state});

  final Mertebe mertebe;
  final _Stop state;

  @override
  Widget build(BuildContext context) {
    final current = state == _Stop.current;
    final size = current ? 50.0 : 38.0;
    // Murat'ın madalyonları: geçilen/gelecek kenar düğmesi madalyonu,
    // bulunulan mertebe ışıyan mucize küresi; gelecekteki gri ve sönük.
    final asset = current ? UiAsset.miracleReady : UiAsset.sideButton;
    final number = Text(
      '${mertebe.minLevel}',
      style: TextStyle(
        fontFamily: KamFonts.title,
        fontWeight: FontWeight.w900,
        fontSize: current ? 15 : 12,
        color: current
            ? KamColors.ink
            : state == _Stop.locked
            ? KamColors.boneDim
            : KamColors.gold,
        shadows: current
            ? const [Shadow(color: Color(0xAAFFE6A8), blurRadius: 4)]
            : const [Shadow(color: Color(0xCC000000), blurRadius: 3)],
      ),
    );
    Widget frame = UiAssets.instance.has(asset)
        ? Image.asset(
            asset.path,
            width: size,
            height: size,
            cacheWidth: 160,
            filterQuality: FilterQuality.medium,
          )
        : KamMedallion(size: size, lit: state != _Stop.locked);
    if (state == _Stop.locked) {
      frame = Opacity(
        opacity: 0.6,
        child: ColorFiltered(
          colorFilter: const ColorFilter.matrix([
            0.33, 0.33, 0.33, 0, 0, //
            0.3, 0.3, 0.3, 0, 0, //
            0.26, 0.26, 0.26, 0, 0, //
            0, 0, 0, 1, 0,
          ]),
          child: frame,
        ),
      );
    }
    final medal = SizedBox.square(
      dimension: size,
      child: Stack(alignment: Alignment.center, children: [frame, number]),
    );
    return Semantics(
      label: '${mertebe.name} ${mertebe.minLevel}',
      selected: current,
      child: Column(
        children: [
          SizedBox(
            height: 52,
            child: Center(
              child: current
                  ? DecoratedBox(
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Color(0x88E0702A),
                            blurRadius: 16,
                            spreadRadius: 1,
                          ),
                        ],
                      ),
                      child: medal,
                    )
                  : medal,
            ),
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Text(
              mertebe.name,
              textAlign: TextAlign.center,
              maxLines: 2,
              style: TextStyle(
                fontFamily: KamFonts.title,
                fontWeight: FontWeight.w700,
                fontSize: current ? 12 : 10.5,
                height: 1.1,
                color: switch (state) {
                  _Stop.current => KamColors.gold,
                  _Stop.passed => KamColors.bone,
                  _Stop.locked => KamColors.boneDim.withValues(alpha: 0.6),
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Madalyonları bağlayan ip: geçilen bölüm altın, kalan bölüm koyu bronz.
class _RopePainter extends CustomPainter {
  _RopePainter({required this.cell, required this.reached});

  final double cell;
  final int reached;

  @override
  void paint(Canvas canvas, Size size) {
    const y = 26.0;
    final x0 = cell / 2;
    final x1 = size.width - cell / 2;
    final xr = cell / 2 + cell * reached;
    final dim = Paint()
      ..color = KamColors.bronzeDark
      ..strokeWidth = 3;
    final lit = Paint()
      ..color = KamColors.gold
      ..strokeWidth = 3;
    canvas.drawLine(Offset(x0, y), Offset(x1, y), dim);
    canvas.drawLine(Offset(x0, y), Offset(xr, y), lit);
  }

  @override
  bool shouldRepaint(_RopePainter old) =>
      old.cell != cell || old.reached != reached;
}

/// Kayıtlar: savaş gücü, kahraman sayısı, hikaye ilerlemesi, arena.
class _Records extends StatelessWidget {
  const _Records({required this.columns});

  final int columns;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    return KamPanel(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(l.statsHeader),
          ListenableBuilder(
            listenable: Listenable.merge([
              StoryProgress.instance..load(),
              HeroProgress.listenable,
            ]),
            builder: (context, _) {
              final story = StoryProgress.instance;
              final tiles = [
                _RecordTile(
                  asset: UiAsset.iconPower,
                  icon: Icons.shield_moon,
                  label: l.warPower,
                  value: _grouped(accountWarPower()),
                ),
                _RecordTile(
                  asset: UiAsset.iconHeroCount,
                  icon: Icons.pets,
                  label: l.heroCount,
                  value:
                      '${heroCatalog.where((h) => HeroProgress.owns(h.id)).length}',
                ),
                _RecordTile(
                  asset: UiAsset.iconStoryProgress,
                  icon: Icons.auto_stories,
                  label: l.statStory,
                  value: '${story.done} / ${story.total}',
                ),
                // Arena: Şan puanı (Murat 19 Ara).
                _SanTile(playerId: PvpService.myId),
              ];
              return Column(
                children: [
                  for (var r = 0; r < tiles.length; r += columns) ...[
                    if (r > 0) const SizedBox(height: 10),
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (var c = 0; c < columns; c++) ...[
                            if (c > 0) const SizedBox(width: 10),
                            Expanded(
                              child: r + c < tiles.length
                                  ? tiles[r + c]
                                  : const SizedBox(),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Oyuncunun Şan puanı (sunucudan; bağlantı yoksa çizgi).
class _SanTile extends StatelessWidget {
  const _SanTile({required this.playerId});

  final String? playerId;

  @override
  Widget build(BuildContext context) {
    final id = playerId;
    return FutureBuilder<int?>(
      future: id == null ? Future.value() : PvpService.sanOf(id),
      builder: (context, snap) => _RecordTile(
        asset: UiAsset.iconPvp,
        icon: Icons.sports_kabaddi,
        label: tx('Şan', 'Glory'),
        value: snap.data == null ? '—' : _grouped(snap.data!),
      ),
    );
  }
}

/// Başka bir oyuncunun profili (Murat 19 Ara): sıralamadan ve sohbetten
/// açılır. Kimlik, güç, Şan, meydan okuma kaydı, çevrimiçi durumu ve
/// "Meydan oku". Kendi kimliğinle açılırsa kendi profilin gösterilir.
class PlayerProfileScreen extends StatefulWidget {
  const PlayerProfileScreen({super.key, required this.playerId, this.name});

  final String playerId;

  /// Yüklenene kadar gösterilecek ad (sıralamadaki satırdan).
  final String? name;

  /// Oyuncu profilini açar; kendi kimliğinse kendi profil ekranını.
  static Future<void> open(
    BuildContext context, {
    required String playerId,
    String? name,
  }) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      settings: const Seen('oyuncu_profili'),
      builder: (_) => playerId == PvpService.myId
          ? const ProfileScreen()
          : PlayerProfileScreen(playerId: playerId, name: name),
    ),
  );

  @override
  State<PlayerProfileScreen> createState() => _PlayerProfileScreenState();
}

class _PlayerProfileScreenState extends State<PlayerProfileScreen> {
  PlayerCard? _card;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    PvpService.card(widget.playerId).then((c) {
      if (mounted) {
        setState(() {
          _card = c;
          _loaded = true;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final c = _card;
    final name = c?.name ?? widget.name ?? '';
    final short = MediaQuery.sizeOf(context).height < 600;
    return KamPage(
      title: name.isEmpty ? l.profileTitle : name,
      maxWidth: 600,
      actions: [_PlayerMenu(playerId: widget.playerId, name: name)],
      children: [
        PlayerAvatar(
          playerId: widget.playerId,
          name: name,
          size: short ? 110 : 140,
        ),
        const SizedBox(height: 6),
        Center(child: _NamePlate(name: name, editable: false)),
        Center(
          child: PlayerTitle(
            playerId: widget.playerId,
            width: 220,
            padding: const EdgeInsets.only(top: 6),
          ),
        ),
        const SizedBox(height: 8),
        ValueListenableBuilder<Set<String>>(
          valueListenable: PvpService.online,
          builder: (_, online, _) {
            final on = online.contains(widget.playerId);
            return Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.circle,
                  size: 12,
                  color: on ? const Color(0xFF5BC26A) : const Color(0xFF7A6F62),
                ),
                const SizedBox(width: 6),
                Text(
                  on ? tx('Çevrimiçi', 'Online') : tx('Çevrimdışı', 'Offline'),
                  style: const TextStyle(
                    fontFamily: KamFonts.title,
                    fontWeight: FontWeight.w700,
                    color: KamColors.bone,
                  ),
                ),
              ],
            );
          },
        ),
        _InBattleTag(playerId: widget.playerId),
        _ObaLine(playerId: widget.playerId, name: name),
        const SizedBox(height: 12),
        _FriendActions(playerId: widget.playerId, name: name),
        const SizedBox(height: 16),
        if (!_loaded)
          const Center(child: CircularProgressIndicator(color: KamColors.gold))
        else if (c == null)
          Text(
            l.rankingUnavailable,
            textAlign: TextAlign.center,
            style: const TextStyle(color: KamColors.boneDim),
          )
        else
          KamPanel(
            padding: const EdgeInsets.fromLTRB(12, 16, 12, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SectionTitle(l.statsHeader),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _RecordTile(
                          asset: UiAsset.iconPower,
                          icon: Icons.shield_moon,
                          label: l.warPower,
                          value: _grouped(c.power),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _RecordTile(
                          asset: UiAsset.iconPvp,
                          icon: Icons.sports_kabaddi,
                          label: tx('Şan', 'Glory'),
                          value: _grouped(c.san),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                _RecordTile(
                  asset: UiAsset.iconPvp,
                  icon: Icons.military_tech,
                  label: tx('Meydan okuma zaferi', 'Challenge wins'),
                  value: '${c.wins} / ${c.played}',
                ),
              ],
            ),
          ),
        const SizedBox(height: 18),
        ValueListenableBuilder<Map<String, String>>(
          valueListenable: FriendService.blocked,
          builder: (context, blocked, _) {
            if (blocked.containsKey(widget.playerId)) {
              return const SizedBox.shrink();
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                KamButton(
                  label: tx('Meydan oku', 'Challenge'),
                  icon: Icons.sports_kabaddi,
                  asset: UiAsset.iconChallenge,
                  onPressed: () => PvpLobby.challenge(
                    context,
                    targetId: widget.playerId,
                    targetName: name,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  tx(
                    'Çevrimiçiyse canlı savaşırsınız: kalan canla girersin, '
                        'ganimet ve Şan kazanılır. Değilse ya da reddederse dijital '
                        'kopyasıyla ganimetsiz savaşabilirsin.',
                    'If they are online you fight live: you enter with your remaining health, '
                        'and spoils and Glory are won. If not, or if they decline, you can fight '
                        'their digital copy without spoils.',
                  ),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: KamColors.boneDim),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// Oyuncu şu an izlenebilir bir savaştaysa etiket; dokununca o savaş izlenir
/// (Murat 28 Ara). Profil açık kaldıkça arada bir yeniden bakılır.
class _InBattleTag extends StatefulWidget {
  const _InBattleTag({required this.playerId});

  final String playerId;

  @override
  State<_InBattleTag> createState() => _InBattleTagState();
}

class _InBattleTagState extends State<_InBattleTag> {
  String? _battleId;
  Timer? _timer;
  bool _opening = false;

  @override
  void initState() {
    super.initState();
    _look();
    _timer = Timer.periodic(const Duration(seconds: 20), (_) {
      // Üstte başka ekran varken (ör. savaş izlenirken) sorulmaz.
      if (ModalRoute.of(context)?.isCurrent ?? true) _look();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _look() async {
    final id = await WatchBattle.find(widget.playerId);
    if (mounted && id != _battleId) setState(() => _battleId = id);
  }

  Future<void> _watch(String id) async {
    if (_opening) return;
    _opening = true;
    await WatchBattle.open(context, battleId: id, playerId: widget.playerId);
    _opening = false;
    if (mounted) await _look();
  }

  @override
  Widget build(BuildContext context) {
    final id = _battleId;
    if (id == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Center(
        child: KamSmallButton(
          label: tx('Şu an savaşta · İzle', 'In battle · Watch'),
          icon: Icons.visibility,
          onTap: () => _watch(id),
        ),
      ),
    );
  }
}

/// Başka oyuncunun profilindeki arkadaşlık düğmeleri (Murat 20 Ara):
/// ekle / isteği geri al / kabul-ret / mesaj + dostluk maçı / engeli kaldır.
/// Profilde oyuncunun obası; oba yöneticisine "Obaya davet et".
class _ObaLine extends StatefulWidget {
  const _ObaLine({required this.playerId, required this.name});

  final String playerId;
  final String name;

  @override
  State<_ObaLine> createState() => _ObaLineState();
}

class _ObaLineState extends State<_ObaLine> {
  (int, String)? _oba;
  bool _loaded = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    ObaService.obaOfPlayer(widget.playerId).then((o) {
      if (mounted) {
        setState(() {
          _oba = o;
          _loaded = true;
        });
      }
    });
  }

  Future<void> _invite() async {
    setState(() => _busy = true);
    final err = await ObaService.invite(widget.playerId);
    if (!mounted) return;
    setState(() => _busy = false);
    showParchmentNote(
      context,
      err ??
          tx(
            '${widget.name} boya davet edildi.',
            '${widget.name} was invited to the clan.',
          ),
      warn: err != null,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) return const SizedBox.shrink();
    final oba = _oba;
    final st = ObaService.state.value;
    final canInvite =
        oba == null &&
        st.isStaff &&
        widget.playerId != ObaService.myId &&
        !st.sentInvites.any((r) => r.playerId == widget.playerId);
    if (oba == null && !canInvite) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Center(
        child: oba != null
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SlotIcon(UiAsset.iconOba, Icons.groups, size: 22),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      oba.$2,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: KamFonts.title,
                        fontWeight: FontWeight.w700,
                        color: KamColors.gold,
                      ),
                    ),
                  ),
                ],
              )
            : KamSmallButton(
                label: _busy
                    ? tx('Davet ediliyor…', 'Inviting…')
                    : tx('Boya davet et', 'Invite to clan'),
                icon: Icons.person_add,
                onTap: _busy ? null : _invite,
              ),
      ),
    );
  }
}

class _FriendActions extends StatefulWidget {
  const _FriendActions({required this.playerId, required this.name});

  final String playerId;
  final String name;

  @override
  State<_FriendActions> createState() => _FriendActionsState();
}

class _FriendActionsState extends State<_FriendActions> {
  bool _busy = false;

  Future<void> _run(Future<String?> Function() job, {bool warn = false}) async {
    if (_busy) return;
    setState(() => _busy = true);
    String? note;
    try {
      note = await job();
    } catch (_) {
      note = tx('Bağlantı kurulamadı.', 'Could not connect.');
      warn = true;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (note != null) showParchmentNote(context, note, warn: warn);
  }

  @override
  Widget build(BuildContext context) {
    final id = widget.playerId;
    final name = widget.name;
    return ValueListenableBuilder<Map<String, String>>(
      valueListenable: FriendService.blocked,
      builder: (context, blocked, _) => ValueListenableBuilder<FriendState>(
        valueListenable: FriendService.state,
        builder: (context, st, _) {
          if (_busy) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(8),
                child: CircularProgressIndicator(color: KamColors.gold),
              ),
            );
          }
          if (blocked.containsKey(id)) {
            return _note(
              tx('Bu oyuncuyu engelledin.', 'You blocked this player.'),
              KamButton(
                label: tx('Engeli kaldır', 'Unblock'),
                kind: KamButtonKind.secondary,
                onPressed: () => _run(() async {
                  await FriendService.unblock(id);
                  return tx(
                    '$name için engel kaldırıldı.',
                    '$name was unblocked.',
                  );
                }),
              ),
            );
          }
          final entry = st.entryOf(id);
          switch (st.relationTo(id)) {
            case FriendRelation.none:
              return _withMessage(
                KamButton(
                  label: tx('Arkadaş ekle', 'Add friend'),
                  icon: Icons.person_add,
                  kind: KamButtonKind.secondary,
                  onPressed: () => _run(() async {
                    final r = await FriendService.request(id);
                    return friendRequestText(r, name);
                  }),
                ),
              );
            case FriendRelation.outgoing:
              return _withMessage(
                _note(
                  tx(
                    'Arkadaş isteğin cevap bekliyor.',
                    'Your friend request is pending.',
                  ),
                  KamButton(
                    label: tx('İsteği geri al', 'Withdraw request'),
                    kind: KamButtonKind.secondary,
                    onPressed: () => _run(() async {
                      await FriendService.remove(id);
                      return null;
                    }),
                  ),
                ),
              );
            case FriendRelation.incoming:
              return _withMessage(
                _note(
                  tx(
                    '$name sana arkadaş isteği gönderdi.',
                    '$name sent you a friend request.',
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: KamButton(
                          label: tx('Reddet', 'Decline'),
                          kind: KamButtonKind.secondary,
                          onPressed: () => _run(() async {
                            await FriendService.answer(entry!, false);
                            return null;
                          }),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: KamButton(
                          label: tx('Kabul et', 'Accept'),
                          onPressed: () => _run(() async {
                            try {
                              final ok = await FriendService.answer(
                                entry!,
                                true,
                              );
                              return ok
                                  ? tx(
                                      '$name ile artık arkadaşsınız.',
                                      'You and $name are now friends.',
                                    )
                                  : tx(
                                      'İstek artık geçerli değil.',
                                      'The request is no longer valid.',
                                    );
                            } on FriendLimitError {
                              return tx(
                                'Arkadaş sınırı dolu '
                                    '(${FriendService.maxFriends}).',
                                'Friend limit reached '
                                    '(${FriendService.maxFriends}).',
                              );
                            }
                          }),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            case FriendRelation.friend:
              return _note(
                tx('Arkadaşsınız.', 'You are friends.'),
                Row(
                  children: [
                    Expanded(
                      child: KamButton(
                        label: tx('Mesaj', 'Message'),
                        icon: Icons.chat_bubble,
                        asset: UiAsset.iconMessage,
                        kind: KamButtonKind.secondary,
                        onPressed: () => ChatScreen.openDm(
                          context,
                          peerId: id,
                          peerName: name,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: KamButton(
                        label: tx('Dostluk maçı', 'Friendly match'),
                        icon: Icons.handshake,
                        asset: UiAsset.iconTraining,
                        kind: KamButtonKind.secondary,
                        onPressed: () => PvpLobby.inviteFriend(
                          context,
                          targetId: id,
                          targetName: name,
                        ),
                      ),
                    ),
                  ],
                ),
              );
          }
        },
      ),
    );
  }

  /// Arkadaş olmayanla da özel sohbet (Murat 20 Ara): asıl düğmenin altında
  /// "Mesaj".
  Widget _withMessage(Widget main) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      main,
      const SizedBox(height: 8),
      KamButton(
        label: tx('Mesaj', 'Message'),
        icon: Icons.chat_bubble,
        asset: UiAsset.iconMessage,
        kind: KamButtonKind.secondary,
        onPressed: () => ChatScreen.openDm(
          context,
          peerId: widget.playerId,
          peerName: widget.name,
        ),
      ),
    ],
  );

  Widget _note(String text, Widget action) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontFamily: KamFonts.title,
          fontWeight: FontWeight.w700,
          color: KamColors.bone,
        ),
      ),
      const SizedBox(height: 8),
      action,
    ],
  );
}

/// Profilin sağ üstündeki menü: şikâyet, engelle, arkadaşlıktan çıkar.
class _PlayerMenu extends StatelessWidget {
  const _PlayerMenu({required this.playerId, required this.name});

  final String playerId;
  final String name;

  Future<void> _open(BuildContext context) async {
    final blocked = FriendService.isBlocked(playerId);
    final friend = FriendService.relationTo(playerId) == FriendRelation.friend;
    final v = await showParchmentDialog<String>(
      context,
      title: name,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (friend)
            _MenuRow(
              asset: UiAsset.iconFriends,
              icon: Icons.person_remove,
              label: tx('Arkadaşlıktan çıkar', 'Unfriend'),
              value: 'unfriend',
            ),
          _MenuRow(
            asset: UiAsset.iconReport,
            icon: Icons.flag,
            label: tx('Şikâyet et', 'Report'),
            value: 'report',
          ),
          _MenuRow(
            asset: UiAsset.iconBlock,
            icon: Icons.block,
            label: blocked
                ? tx('Engeli kaldır', 'Unblock')
                : tx('Engelle', 'Block'),
            value: blocked ? 'unblock' : 'block',
          ),
        ],
      ),
      actions: [ParchmentAction(tx('Kapat', 'Close'), null)],
    );
    if (v == null || !context.mounted) return;
    switch (v) {
      case 'report':
        await showReportDialog(context, playerId: playerId, name: name);
      case 'block':
        await confirmBlock(context, playerId: playerId, name: name);
      case 'unblock':
        await FriendService.unblock(playerId);
        if (context.mounted) {
          showParchmentNote(
            context,
            tx('$name için engel kaldırıldı.', '$name was unblocked.'),
          );
        }
      case 'unfriend':
        final go = await showParchmentDialog<bool>(
          context,
          title: tx('Arkadaşlıktan çıkar', 'Unfriend'),
          message: tx(
            '$name arkadaş listenden çıkarılsın mı?',
            'Remove $name from your friends?',
          ),
          actions: [
            ParchmentAction(tx('Vazgeç', 'Cancel'), false),
            ParchmentAction(tx('Çıkar', 'Remove'), true, primary: true),
          ],
        );
        if (go == true) await FriendService.remove(playerId);
    }
  }

  @override
  Widget build(BuildContext context) => KamIconButton(
    asset: UiAsset.iconMore,
    icon: Icons.more_horiz,
    tooltip: tx('Diğer', 'More'),
    onPressed: () => _open(context),
  );
}

/// Parşömen menüde bir satır: simge + kazınmış yazı; dokununca [value].
class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.asset,
    required this.icon,
    required this.label,
    required this.value,
  });

  final UiAsset asset;
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: () => Navigator.of(context).pop(value),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          child: Row(
            children: [
              SlotIcon(asset, icon, size: 26, color: KamColors.inkDim),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontFamily: KamFonts.title,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    color: KamColors.ink,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RecordTile extends StatelessWidget {
  const _RecordTile({
    required this.asset,
    required this.icon,
    required this.label,
    required this.value,
  });

  final UiAsset asset;
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return KamFrame(
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      child: Row(
        children: [
          SlotIcon(asset, icon, size: 30),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    maxLines: 1,
                    style: const TextStyle(
                      fontFamily: KamFonts.title,
                      fontWeight: FontWeight.w900,
                      fontSize: 20,
                      color: KamColors.gold,
                    ),
                  ),
                ),
                Text(
                  label,
                  maxLines: 2,
                  style: const TextStyle(
                    fontFamily: KamFonts.title,
                    fontWeight: FontWeight.w700,
                    fontSize: 11.5,
                    height: 1.15,
                    color: KamColors.boneDim,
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

Future<void> _showRenameDialog(BuildContext context, String current) async {
  final l = L.of(context);
  final session = AppScope.read(context);
  final messenger = ScaffoldMessenger.of(context);
  final saved = await showDialog<bool>(
    context: context,
    builder: (_) => _RenameDialog(session: session, current: current),
  );
  if (saved == true) {
    messenger.showSnackBar(parchmentSnack(l.saved));
  }
}

class _RenameDialog extends StatefulWidget {
  const _RenameDialog({required this.session, required this.current});

  final AppSession session;
  final String current;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final _controller = TextEditingController(text: widget.current);
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final l = L.of(context);
    if (DisplayName.normalize(_controller.text) == null) {
      setState(() => _error = l.renameInvalid);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.session.rename(_controller.text);
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = l.saveFailed;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    return ParchmentDialog(
      title: l.rename,
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: DisplayName.maxLength,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _save(),
        // Mürekkep renkleri ParchmentBox'tan gelir.
        decoration: InputDecoration(
          labelText: l.playerName,
          hintText: l.renameHint,
          errorText: _error,
        ),
      ),
      actions: [
        SizedBox(
          width: 140,
          child: KamButton(
            label: l.cancel,
            kind: KamButtonKind.secondary,
            onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          ),
        ),
        SizedBox(
          width: 140,
          child: KamButton(label: l.save, busy: _busy, onPressed: _save),
        ),
      ],
    );
  }
}

class _AccountPanel extends StatefulWidget {
  const _AccountPanel();

  @override
  State<_AccountPanel> createState() => _AccountPanelState();
}

class _AccountPanelState extends State<_AccountPanel> {
  LinkProvider? _busy;
  bool _deleting = false;
  bool _claiming = false;

  static final _privacyUrl = Uri.parse(
    'https://kam.murattarslan.com/gizlilik/',
  );

  Future<void> _link(LinkProvider provider) async {
    final l = L.of(context);
    final session = AppScope.read(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = provider);
    try {
      final result = await session.link(
        provider,
        () => _confirmSwitch(context),
        googlePrompt: (button, done) => googlePrompt(context, button, done),
      );
      if (result is Linked) {
        messenger.showSnackBar(parchmentSnack(l.linkDone));
        if (mounted && linkRewardWaiting(linked: true)) await _claim();
      }
    } catch (e) {
      debugPrint('Hesap bağlama hatası: $e');
      messenger.showSnackBar(parchmentSnack(l.linkFailed));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _claim() async {
    setState(() => _claiming = true);
    try {
      await claimLinkReward(context);
    } finally {
      if (mounted) setState(() => _claiming = false);
    }
  }

  Future<void> _delete() async {
    final session = AppScope.read(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final failed = context.tx(
      'Hesap silinemedi. İnternetini kontrol edip yeniden dene.',
      "Your account couldn't be deleted. Check your connection and try again.",
    );
    final sure = await showParchmentDialog<bool>(
      context,
      title: context.tx('Hesabını sil', 'Delete account'),
      message: context.tx(
        'Kahramanların, ilerlemen, mesajların ve arkadaşların kalıcı olarak '
            'silinir. Bu işlem geri alınamaz.',
        'Your heroes, progress, messages and friends will be permanently '
            'deleted. This cannot be undone.',
      ),
      actions: [
        ParchmentAction(L.of(context).cancel, false, primary: true),
        ParchmentAction(context.tx('Hesabı sil', 'Delete'), true),
      ],
    );
    if (sure != true || !mounted) return;
    setState(() => _deleting = true);
    try {
      await session.deleteAccount();
      navigator.pushAndRemoveUntil(
        MaterialPageRoute<void>(
          settings: const Seen('acilis'),
          builder: (_) => const SplashScreen(),
        ),
        (_) => false,
      );
    } catch (e) {
      debugPrint('Hesap silme hatası: $e');
      messenger.showSnackBar(parchmentSnack(failed));
      if (mounted) setState(() => _deleting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final session = AppScope.of(context);
    final linked = session.linkedProviders;

    Widget providerButton(
      LinkProvider p,
      String linkLabel,
      String linkedLabel,
      IconData icon,
      bool available,
    ) {
      if (linked.contains(p)) {
        return Row(
          children: [
            const Icon(Icons.check_circle, color: KamColors.jade),
            const SizedBox(width: 8),
            Text(linkedLabel),
          ],
        );
      }
      return ListenableBuilder(
        listenable: GameServer.instance,
        builder: (context, _) {
          final game = GameServer.instance;
          final reward =
              linked.isEmpty && game.ready && !game.data.linkRewarded;
          return KamButton(
            label: linkLabel,
            icon: icon,
            trailing: reward ? const LinkRewardTag() : null,
            semanticLabel: reward ? '$linkLabel, $linkRewardText' : null,
            busy: _busy == p,
            onPressed: available && _busy == null ? () => _link(p) : null,
          );
        },
      );
    }

    return KamPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(l.accountHeader),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SlotIcon(
                UiAsset.iconLink,
                session.isGuest
                    ? Icons.warning_amber_rounded
                    : Icons.verified_user,
                size: 24,
                color: session.isGuest ? KamColors.ember : KamColors.jade,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  session.isGuest ? l.guestWarning : l.accountSafe,
                  style: const TextStyle(fontSize: 14, height: 1.35),
                ),
              ),
            ],
          ),
          ListenableBuilder(
            listenable: GameServer.instance,
            builder: (context, _) {
              // Ödülden önce bağlamış ya da ödülü alırken bağlantısı kopmuş.
              if (!linkRewardWaiting(linked: linked.isNotEmpty)) {
                return const SizedBox.shrink();
              }
              return Padding(
                padding: const EdgeInsets.only(top: 12),
                child: KamButton(
                  label: context.tx(
                    'Ödülünü al: $linkRewardText',
                    'Claim $linkRewardText',
                  ),
                  icon: Icons.card_giftcard,
                  asset: UiAsset.chestEvent,
                  busy: _claiming,
                  onPressed: _claiming || _busy != null ? null : _claim,
                ),
              );
            },
          ),
          const SizedBox(height: 14),
          // Not: mağaza için Google/Apple butonları resmi marka görselleriyle
          // değiştirilecek (bkz. v3 prompt dosyası, 1.6 notu).
          providerButton(
            LinkProvider.google,
            l.linkGoogle,
            l.linkedGoogle,
            Icons.g_mobiledata,
            session.canLinkGoogle,
          ),
          if (session.canLinkApple) ...[
            const SizedBox(height: 10),
            providerButton(
              LinkProvider.apple,
              l.linkApple,
              l.linkedApple,
              Icons.apple,
              true,
            ),
          ],
          if (!session.canLinkGoogle &&
              !linked.contains(LinkProvider.google)) ...[
            const SizedBox(height: 8),
            Text(
              l.linkUnavailable,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: KamColors.boneDim),
            ),
          ],
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            children: [
              TextButton(
                onPressed: () => launchUrl(
                  _privacyUrl,
                  mode: LaunchMode.externalApplication,
                ),
                style: TextButton.styleFrom(foregroundColor: KamColors.boneDim),
                child: Text(
                  context.tx('Gizlilik politikası', 'Privacy policy'),
                ),
              ),
              TextButton(
                onPressed: _deleting || _busy != null ? null : _delete,
                style: TextButton.styleFrom(foregroundColor: KamColors.boneDim),
                child: Text(
                  _deleting
                      ? context.tx('Siliniyor...', 'Deleting...')
                      : context.tx('Hesabı sil', 'Delete account'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Bağlanmak istenen hesabın zaten oyunu varsa sorulur.
Future<bool> _confirmSwitch(BuildContext context) async {
  final l = L.of(context);
  final go = await showParchmentDialog<bool>(
    context,
    title: l.switchTitle,
    message: l.switchBody,
    actions: [
      ParchmentAction(l.switchStay, false, primary: true),
      ParchmentAction(l.switchGo, true),
    ],
  );
  return go ?? false;
}
