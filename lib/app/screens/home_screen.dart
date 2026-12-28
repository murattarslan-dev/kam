import 'dart:async';

import 'package:flutter/material.dart';

import '../economy/inventory_sync.dart';
import '../oba/oba_screen.dart';
import '../oba/oba_service.dart';
import '../audio/music.dart';
import '../audio/sfx.dart';
import '../../sandbox/setup_screen.dart';
import '../l10n/gen/app_localizations.dart';
import '../l10n/tx.dart';
import '../session.dart';
import '../events/events_screen.dart';
import '../theme.dart';
import '../ui_assets.dart';
import '../widgets/kam_widgets.dart';
import '../widgets/nine_slice.dart';
import '../widgets/notice_badge.dart';
import '../widgets/prologue_lock.dart';
import '../arena/arena_screen.dart';
import 'coming_soon_screen.dart';
import 'inventory_panel.dart';
import 'market_panel.dart';
import '../ads/ads.dart';
import '../economy/crystal_store.dart';
import '../economy/wallet.dart';
import 'crystal_shop.dart';
import 'profile_screen.dart';
import '../heroes/hero_catalog.dart';
import '../heroes/hero_progress.dart';
import '../heroes/heroes_screen.dart';
import '../story/story_map.dart';
import '../story/story_map_data.dart';
import '../story/story_progress.dart';
import '../worlds/worlds_screen.dart';
import '../ranking/power_ranking.dart';
import '../ranking/ranking_screen.dart';
import '../chat/chat_screen.dart';
import '../chat/chat_service.dart';
import '../chat/chat_unread.dart';
import '../push/notice_prefs.dart';
import '../push/push_service.dart';
import '../chat/stickers.dart';
import '../mail/mail_screen.dart';
import '../mail/mail_service.dart';
import '../profile/player_avatar.dart';
import '../pvp/pvp_lobby.dart';
import '../friends/dm_service.dart';
import '../friends/friend_service.dart';
import '../friends/friends_screen.dart';
import '../analytics/play_log.dart';

/// Ana kabuk: üst çubuk ve alt menü sabit, ortadaki içerik seçili sekmeye
/// göre değişir. Hikaye sekmesi ana sayfanın kendisi (genç kam + Kök Börü +
/// ak kuş, "Devam et", sohbet şeridi). Alt menü: Hikaye, Kahramanlar, Arena,
/// Pazar, Envanter.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  _Section _tab = _Section.story;
  MarketTab _marketTab = MarketTab.shelves;
  StreamSubscription<(CrystalNews, int)>? _crystalNews;

  @override
  void initState() {
    super.initState();
    // Tüm sekmelerde ana menü listesi; sekme değişince müzik kesintisiz sürer.
    Music.instance.playMenu();
    // Savaş gücü bütün kahramanların gelişiminden hesaplanır.
    HeroProgress.loadAll();
    Ads.instance.start();
    _crystalNews = CrystalStore.instance.news.listen((n) {
      if (mounted) showCrystalNews(context, n);
    });
  }

  @override
  void dispose() {
    _crystalNews?.cancel();
    super.dispose();
  }

  void _openCrystals() {
    PlayLog.instance.tab(context, MarketTab.crystals.seen);
    setState(() {
      _marketTab = MarketTab.crystals;
      _tab = _Section.market;
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Genel güç sıralaması: güç değiştikçe sunucudaki profile yazılır.
    final session = AppScope.of(context);
    final account = session.account;
    if (account != null) {
      PowerRanking.startSync(account.client, account.playerId);
      // Oyun içi sohbet: son mesajlar ve anlık yenileri (şerit ve ekran).
      ChatService.start(account.client, account.playerId);
      PlayerAvatars.start(account.client, account.playerId);
      // Arkadaşlar, engelli listesi ve özel mesajlar (Murat 20 Ara).
      FriendService.start(account.client, account.playerId);
      DmService.start(
        account.client,
        account.playerId,
        AppScope.of(context).displayName,
      );
      // Posta kutusu: okunmamış rozeti ve anlık yeni postalar.
      MailService.start(account.client, account.playerId);
      // Sunucu envanteri (oba takası için) ve obalar (Murat 20 Ara).
      InventorySync.instance.start(account.client, account.playerId);
      ObaService.start(account.client, account.playerId);
      // Kristal satışı: ürünler ve yarım kalmış satın almalar.
      if (account.playerId case final id?) CrystalStore.instance.start(id);
      // PvP: çevrimiçi görünür ol, gelen meydan okumaları dinle.
      PvpLobby.listenIncoming(this);
      unawaited(PushService.instance.start(account.playerId, _openNotice));
    }
  }

  /// Dokunulan bildirimin gösterdiği yer (sunucudaki push.ts `open`).
  void _openNotice(Map<String, dynamic> data) {
    if (!mounted) return;
    void push(String seen, Widget screen) => Navigator.of(context).push(
      MaterialPageRoute<void>(settings: Seen(seen), builder: (_) => screen),
    );
    switch (data['open']) {
      case 'meydan':
        unawaited(PvpLobby.checkIncoming());
      case 'turnuva':
        push('etkinlikler', const EventsScreen());
      case 'arkadas':
        push('arkadaslar', const FriendsScreen());
      case 'boy':
        unawaited(ObaScreen.open(context));
      case 'boy_sohbet':
        unawaited(ChatScreen.openOba(context));
      case 'posta':
        push('posta', const MailScreen());
      case 'ozel':
        final peer = data['peer'];
        if (peer is! String || peer.isEmpty) return;
        unawaited(
          ChatScreen.openDm(
            context,
            peerId: peer,
            peerName: '${data['name'] ?? ''}',
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final (title, asset, icon) = _sectionInfo(l, _tab);
    final Widget content = switch (_tab) {
      _Section.story => const _StoryHome(),
      _Section.heroes => const HeroesTab(),
      _Section.inventory => const InventoryPanel(),
      _Section.market => MarketPanel(
        key: ValueKey(_marketTab),
        initial: _marketTab,
      ),
      _Section.battle => ComingSoonPanel(
        key: const ValueKey('arena'),
        title: title,
        asset: asset,
        icon: icon,
        body: l.arenaIntro,
        action: _ArenaModes(
          onRanked: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              settings: const Seen('arena/siralama'),
              builder: (_) => const ArenaScreen(),
            ),
          ),
          onPractice: () => _openPractice(context),
        ),
      ),
    };
    // Android geri tuşu: başka sekmedeyken önce Hikaye'ye döner.
    return PopScope(
      canPop: _tab == _Section.story,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        PlayLog.instance.tab(context, _Section.story.seen);
        setState(() => _tab = _Section.story);
      },
      child: Scaffold(
        body: Stack(
          fit: StackFit.expand,
          children: [
            const _PushAsk(),
            // Hikaye sekmesi = hikaye haritası, tüm ekranın arkasında; çubuklar
            // ve kenar ikonları üstünde durur. Diğer sekmelerde koyu zemin.
            if (_tab == _Section.story)
              StoryMap(
                indicatorArea: _StoryHome.mapArea,
                // Sağ üstteki menü düğmesinin altında kalsın.
                indicatorPadding: const EdgeInsets.only(top: 60),
                covers: [_StoryHome.menuButton],
              )
            else ...[
              const KamBackdrop(
                asset: UiAsset.homeBackgroundS1,
                glow: Alignment(0, 0.25),
              ),
              const ColoredBox(color: Color(0xB30C0805)),
            ],
            SafeArea(
              bottom: false,
              child: Column(
                children: [
                  _TopBar(onCrystals: _openCrystals),
                  Expanded(child: content),
                  _BottomMenu(
                    selected: _tab,
                    onSelect: (s) {
                      if (s == _tab) return;
                      Sfx.instance.play(SfxSound.sayfaGecis);
                      PlayLog.instance.tab(context, s.seen);
                      setState(() {
                        _tab = s;
                        _marketTab = MarketTab.shelves;
                      });
                      // Yarım kalan PvP savaşı varsa Arena doğrudan ona
                      // alır (Murat 19 Ara).
                      if (s == _Section.battle) {
                        PvpLobby.resumeIfAny(context);
                      }
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bildirim iznini önsöz bitince sorar (Murat 24 Ara): başka bir ekran ya da
/// pencere açıkken değil, ana sayfaya dönülünce.
class _PushAsk extends StatefulWidget {
  const _PushAsk();

  @override
  State<_PushAsk> createState() => _PushAskState();
}

class _PushAskState extends State<_PushAsk> {
  @override
  void initState() {
    super.initState();
    PushService.instance.addListener(_check);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Üstteki ekran kapanınca yeniden çağrılır.
    if (ModalRoute.isCurrentOf(context) == true) _check();
  }

  void _check() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted || !StoryProgress.instance.prologueDone) return;
    if (ModalRoute.of(context)?.isCurrent != true) return;
    unawaited(PushService.instance.maybeAsk(context, stage: 1));
  });

  @override
  void dispose() {
    PushService.instance.removeListener(_check);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

/// Hikaye sekmesi = ana sayfa: arkada hikaye haritası (kabukta çizilir),
/// sağ üstte açılır menü, "Devam et", sohbet şeridi.
class _StoryHome extends StatelessWidget {
  const _StoryHome();

  /// Kenar oklarının durabileceği bölge: üst çubukla "Devam et" arası.
  static final mapArea = GlobalKey(debugLabel: 'mapArea');

  /// Açılır menünün düğmesi: altında kalan pin için kenar oku çıkar.
  static final menuButton = GlobalKey(debugLabel: 'menuButton');

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    return Column(
      children: [
        Expanded(
          child: Stack(
            key: mapArea,
            children: [
              Positioned(
                right: 8,
                top: 8,
                child: _SideMenuButton(key: menuButton),
              ),
            ],
          ),
        ),
        Container(
          constraints: const BoxConstraints(maxWidth: 420),
          padding: const EdgeInsets.fromLTRB(40, 4, 40, 10),
          child: ListenableBuilder(
            listenable: StoryProgress.instance,
            builder: (context, _) => KamButton(
              label: StoryProgress.instance.current == null
                  ? tx('Üç Dünya', 'Three Worlds')
                  : l.continueStory,
              icon: Icons.play_arrow_rounded,
              asset: UiAsset.iconPlay,
              onPressed: () => _openChapter(context),
            ),
          ),
        ),
        const _ChatStrip(),
      ],
    );
  }
}

enum _Section {
  story('hikaye'),
  heroes('kahramanlar'),
  battle('arena'),
  market('pazar'),
  inventory('envanter');

  const _Section(this.seen);

  /// Ekran kaydındaki adı (analytics/play_log.dart).
  final String seen;
}

/// Ana sayfanın açılır menüsü (Murat 22 Ara: kenar ikonları harita pinlerine
/// karışıyordu): Etkinlikler, Sıralama, Posta, Arkadaşlar, Boy. Sohbet alt
/// menünün üstündeki şeritten açılır.
enum _Side { events, ranking, mail, friends, oba, chat }

(String, UiAsset, IconData) _sideInfo(L l, _Side s) => switch (s) {
  _Side.events => (l.navEvents, UiAsset.iconEvents, Icons.event),
  _Side.ranking => (
    l.navLeaderboard,
    UiAsset.iconLeaderboard,
    Icons.leaderboard,
  ),
  _Side.mail => (l.navMail, UiAsset.iconMail, Icons.mail),
  _Side.chat => (l.navChat, UiAsset.iconChat, Icons.forum),
  _Side.friends => (l.navFriends, UiAsset.iconFriends, Icons.groups),
  _Side.oba => (
    tx('Boy', 'Clan'),
    UiAsset.iconOba,
    Icons.holiday_village_outlined,
  ),
};

void _openSide(BuildContext context, _Side side) {
  if (side == _Side.ranking) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const Seen('siralama'),
        builder: (_) => const RankingScreen(),
      ),
    );
    return;
  }
  if (side == _Side.events) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const Seen('etkinlikler'),
        builder: (_) => const EventsScreen(),
      ),
    );
    return;
  }
  if (side == _Side.friends) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const Seen('arkadaslar'),
        builder: (_) => const FriendsScreen(),
      ),
    );
    return;
  }
  if (side == _Side.oba) {
    ObaScreen.open(context);
    return;
  }
  if (side == _Side.mail) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const Seen('posta'),
        builder: (_) => const MailScreen(),
      ),
    );
    return;
  }
  if (side == _Side.chat) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const Seen('sohbet'),
        builder: (_) => const ChatScreen(),
      ),
    );
    return;
  }
  final (title, asset, icon) = _sideInfo(L.of(context), side);
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      settings: const Seen('yakinda'),
      builder: (_) => ComingSoonScreen(title: title, asset: asset, icon: icon),
    ),
  );
}

/// Arena'daki hazırlık maçı (rakip botun kişiliği ve takımı ayarlanır,
/// gelişime etkisi yok). Savaş hazırlığında hazırlık, savaşta savaş müziği
/// çalar (savaş ekranı kendisi değiştirir); çıkınca önceki parça döner.
Future<void> _openPractice(BuildContext context) async {
  final music = Music.instance;
  final before = music.state;
  unawaited(music.play(MusicTrack.prep));
  try {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const Seen('takim_secimi'),
        builder: (_) => Theme(
          data: buildKamTheme(),
          child: const SetupScreen(practice: true),
        ),
      ),
    );
  } finally {
    unawaited(music.restore(before));
  }
}

/// "Devam et": sıradaki bölümün kartı; hikaye bittiyse Üç Dünya.
void _openChapter(BuildContext context) {
  final cur = StoryProgress.instance.current;
  if (cur != null) {
    showChapterSheet(context, cur, done: false);
    return;
  }
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      settings: const Seen('uc_dunya'),
      builder: (_) => const WorldsScreen(),
    ),
  );
}

(String, UiAsset, IconData) _sectionInfo(L l, _Section s) => switch (s) {
  _Section.story => (l.navStory, UiAsset.iconStory, Icons.auto_stories),
  _Section.heroes => (l.navHeroes, UiAsset.iconHeroes, Icons.pets),
  _Section.battle => (
    l.navBattle,
    UiAsset.iconBattle,
    Icons.local_fire_department,
  ),
  _Section.market => (l.navMarket, UiAsset.iconMarket, Icons.storefront),
  // Envanter: kahraman parçaları, değerli materyaller, hediye sandıkları.
  _Section.inventory => (
    l.navInventory,
    UiAsset.iconInventory,
    Icons.inventory_2,
  ),
};

class _TopBar extends StatelessWidget {
  const _TopBar({required this.onCrystals});

  /// Kristal sayacındaki +: Pazar'ın Kristal bölümü (satış açıksa).
  final VoidCallback onCrystals;

  @override
  Widget build(BuildContext context) {
    final session = AppScope.of(context);
    final l = L.of(context);
    // Dar ekranda (320-370 nokta) avatar ve sayaçlar küçülür.
    final compact = MediaQuery.sizeOf(context).width < 380;
    // Murat'ın çubuğunda uçlarda kemik dişler (~37 nokta), altta kilim ve
    // bronz şerit (~30 nokta): içerik deri bölgede durur.
    final barImage = UiAssets.instance.has(UiAsset.topBar);
    final resH = compact ? 22.0 : 24.0;
    void openProfile() => Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const Seen('profil'),
        builder: (_) => const ProfileScreen(),
      ),
    );
    final content = Padding(
      padding: barImage
          ? EdgeInsets.fromLTRB(compact ? 34 : 40, 10, compact ? 34 : 40, 30)
          : EdgeInsets.fromLTRB(compact ? 8 : 12, 8, compact ? 6 : 8, 10),
      child: Row(
        children: [
          // Avatar ve ad profile götürür (ayarlar profilde); adın altında
          // savaş gücü. Sağda değerli materyaller üst üste, aynı boyutta.
          Semantics(
            button: true,
            label: l.profileTitle,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: openProfile,
              child: PlayerAvatar(
                playerId: session.account?.playerId,
                name: session.displayName,
                size: compact ? 46 : 54,
              ),
            ),
          ),
          SizedBox(width: compact ? 6 : 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: openProfile,
                  child: Text(
                    session.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: KamFonts.title,
                      fontWeight: FontWeight.w700,
                      fontSize: compact ? 14 : 16,
                      color: KamColors.bone,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: compact ? 110 : 130),
                  child: ListenableBuilder(
                    listenable: HeroProgress.listenable,
                    builder: (context, _) => _PlateBadge(
                      asset: UiAsset.iconPower,
                      icon: Icons.shield_moon,
                      value: accountWarPower(),
                      label: l.warPower,
                      height: resH,
                      color: KamColors.gold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: compact ? 4 : 8),
          SizedBox(
            width: compact ? 104 : 124,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListenableBuilder(
                  listenable: Listenable.merge([
                    Wallet.instance,
                    CrystalStore.instance,
                  ]),
                  builder: (_, _) => _PlateBadge(
                    onPlus: CrystalStore.instance.open ? onCrystals : null,
                    asset: UiAsset.iconCrystal,
                    icon: Icons.diamond,
                    value: Wallet.instance.crystals,
                    label: l.resCrystal,
                    height: resH,
                  ),
                ),
                const SizedBox(height: 3),
                // Murat 19 Ara: para birimleri kristal + akçe; cevherler
                // Envanter'de.
                ListenableBuilder(
                  listenable: Wallet.instance,
                  builder: (context, _) => _PlateBadge(
                    asset: UiAsset.iconAkce,
                    icon: Icons.toll,
                    value: Wallet.instance.akce,
                    label: l.resAkce,
                    height: resH,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    if (!barImage) return content;
    return NineSlice(UiAsset.topBar, child: content);
  }
}

/// Yuvarlak yuvalı, ok uçlu plaka: savaş gücü ve materyal sayaçları.
class _PlateBadge extends StatelessWidget {
  const _PlateBadge({
    required this.asset,
    required this.icon,
    required this.value,
    required this.label,
    required this.height,
    this.color = KamColors.bone,
    this.onPlus,
  });

  /// Verilirse plakanın sağında + düğmesi çıkar.
  final VoidCallback? onPlus;
  final UiAsset asset;
  final IconData icon;
  final int value;
  final String label;
  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final text = Text(
      _formatNumber(value),
      style: TextStyle(
        fontFamily: KamFonts.title,
        fontWeight: FontWeight.w700,
        fontSize: 14,
        color: color,
      ),
    );
    if (UiAssets.instance.has(UiAsset.powerBadge)) {
      // Plaka 800×270: soldaki yuvarlak yuva yüksekliğin tamamı, sağda ok
      // ucu; orta yatayda uzar.
      final h = height;
      final plus =
          onPlus != null && UiAssets.instance.has(UiAsset.crystalCounter);
      final plate = Tooltip(
        message: label,
        child: SizedBox(
          height: h,
          child: NineSlice(
            plus ? UiAsset.crystalCounter : UiAsset.powerBadge,
            child: Stack(
              children: [
                Positioned(
                  left: h * 0.22,
                  top: h * 0.22,
                  child: SlotIcon(asset, icon, size: h * 0.56),
                ),
                Positioned(
                  left: h * 1.08,
                  right: h * (plus ? 0.74 : 0.42),
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: FittedBox(fit: BoxFit.scaleDown, child: text),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      if (onPlus == null) return plate;
      return Semantics(
        button: true,
        label: context.tx('Kristal al', 'Buy crystals'),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onPlus,
          child: plate,
        ),
      );
    }
    return Tooltip(
      message: label,
      child: Container(
        padding: const EdgeInsets.fromLTRB(4, 2, 10, 2),
        decoration: BoxDecoration(
          color: const Color(0xCC120D09),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: KamColors.bronzeDark),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SlotIcon(asset, icon, size: 16),
            const SizedBox(width: 5),
            Flexible(
              child: FittedBox(fit: BoxFit.scaleDown, child: text),
            ),
          ],
        ),
      ),
    );
  }
}

class _BottomMenu extends StatelessWidget {
  const _BottomMenu({required this.selected, required this.onSelect});

  final _Section selected;
  final ValueChanged<_Section> onSelect;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final barImage = UiAssets.instance.has(UiAsset.bottomBar);
    final menu = Container(
      // Murat'ın çubuğunda kilim üstte (~26 nokta), köşeler ~37 nokta.
      padding: barImage
          ? EdgeInsets.fromLTRB(34, 28, 34, 14 + bottomInset)
          : EdgeInsets.fromLTRB(8, 10, 8, 8 + bottomInset),
      color: barImage ? null : const Color(0xF0120D09),
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: Row(
          children: [
            for (final s in _Section.values)
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) {
                    final (title, asset, icon) = _sectionInfo(l, s);
                    // Sekmeler yazısız (Murat 17 Ara); 5 sekme dar ekranda sığsın diye
                    // kare kutuya göre küçülür.
                    final tab = _MenuTab(
                      title: title,
                      asset: asset,
                      icon: icon,
                      tile: (box.maxWidth - 4).clamp(40.0, 62.0),
                      selected: s == selected,
                      onTap: () => onSelect(s),
                    );
                    if (s != _Section.heroes) return tab;
                    // Açılmayı ya da kademe atlamayı bekleyen kahramanlar
                    // (Murat 25 Ara).
                    return ListenableBuilder(
                      listenable: HeroProgress.listenable,
                      child: tab,
                      builder: (context, tab) {
                        final n = HeroProgress.readyCount;
                        return Stack(
                          clipBehavior: Clip.none,
                          alignment: Alignment.topCenter,
                          children: [
                            tab!,
                            if (n > 0)
                              Positioned(
                                top: -2,
                                right: 0,
                                child: IgnorePointer(child: NoticeBadge(n)),
                              ),
                          ],
                        );
                      },
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
    if (!barImage) {
      return Column(children: [const KilimBand(height: 12), menu]);
    }
    return NineSlice(UiAsset.bottomBar, child: menu);
  }
}

class _MenuTab extends StatefulWidget {
  const _MenuTab({
    required this.title,
    required this.asset,
    required this.icon,
    required this.onTap,
    this.tile = 52,
    this.selected = false,
  });

  final String title;
  final UiAsset asset;
  final IconData icon;
  final VoidCallback onTap;
  final double tile;
  final bool selected;

  @override
  State<_MenuTab> createState() => _MenuTabState();
}

class _MenuTabState extends State<_MenuTab> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final title = widget.title;
    return Semantics(
      button: true,
      label: title,
      selected: widget.selected,
      child: InkWell(
        onTap: widget.onTap,
        onHighlightChanged: (v) => setState(() => _pressed = v),
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox.square(
                dimension: widget.tile,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    AssetOr(
                      _pressed || widget.selected
                          ? UiAsset.tabActive
                          : UiAsset.tab,
                      fit: BoxFit.contain,
                      fallback: DecoratedBox(
                        decoration: BoxDecoration(
                          color: KamColors.leatherLight,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: KamColors.bronze,
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                    Center(
                      child: SlotIcon(
                        widget.asset,
                        widget.icon,
                        size: widget.tile * 0.64,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _formatNumber(int v) {
  final s = v.toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
    b.write(s[i]);
  }
  return b.toString();
}

/// Menüdeki sıra.
const _menuSides = [
  _Side.events,
  _Side.ranking,
  _Side.mail,
  _Side.friends,
  _Side.oba,
];

/// Bildirim sayıları değişince menü ve düğmesi yenilenir.
final _badgeSources = Listenable.merge([
  MailService.unread,
  FriendService.state,
  ChatUnread.instance,
  ObaService.state,
]);

/// Bekleyen bildirim sayısı (0: rozet yok).
int _badgeOf(_Side s) {
  switch (s) {
    case _Side.mail:
      return MailService.unread.value;
    case _Side.friends:
      // Gelen istekler + okunmamış özel mesajlar.
      return FriendService.state.value.incoming.length +
          ChatUnread.instance.of(ChatBadge.private);
    case _Side.oba:
      if (!StoryProgress.instance.prologueDone) return 0;
      // Gelen davetler ya da (yöneticiye) başvurular.
      final st = ObaService.state.value;
      if (st.oba == null) return st.invites.length;
      return st.isStaff ? st.applications.length : 0;
    case _Side.events || _Side.ranking || _Side.chat:
      return 0;
  }
}

/// Bronz halka içinde simge.
class _RingIcon extends StatelessWidget {
  const _RingIcon({required this.asset, required this.icon, this.size = 48});

  final UiAsset asset;
  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: Stack(
      fit: StackFit.expand,
      children: [
        AssetOr(
          UiAsset.sideButton,
          fit: BoxFit.contain,
          fallback: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: KamColors.leatherDeep,
              border: Border.all(color: KamColors.bronze, width: 2),
            ),
          ),
        ),
        Center(
          child: SlotIcon(
            asset,
            icon,
            size: size * 0.56,
            color: KamColors.gold,
          ),
        ),
      ],
    ),
  );
}

/// Haritanın sağ üstündeki tek düğme. Menü kapalıyken bütün bildirimlerin
/// toplamı üstünde durur.
class _SideMenuButton extends StatefulWidget {
  const _SideMenuButton({super.key});

  @override
  State<_SideMenuButton> createState() => _SideMenuButtonState();
}

class _SideMenuButtonState extends State<_SideMenuButton> {
  bool _open = false;

  Future<void> _show() async {
    final navigator = Navigator.of(context);
    final box = context.findRenderObject()! as RenderBox;
    final anchor =
        box.localToGlobal(
          Offset.zero,
          ancestor: navigator.context.findRenderObject(),
        ) &
        box.size;
    Sfx.instance.play(SfxSound.tiklama);
    setState(() => _open = true);
    final side = await navigator.push(_SideMenuRoute(anchor));
    if (!mounted) return;
    setState(() => _open = false);
    if (side != null) _openSide(context, side);
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    expanded: _open,
    label: tx('Menü', 'Menu'),
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _show,
      child: ListenableBuilder(
        listenable: _badgeSources,
        builder: (context, _) {
          final count = _menuSides.fold<int>(0, (n, s) => n + _badgeOf(s));
          return Stack(
            children: [
              _RingIcon(
                asset: _open ? UiAsset.iconClose : UiAsset.iconMore,
                icon: _open ? Icons.close : Icons.more_horiz,
              ),
              if (count > 0 && !_open)
                Positioned(top: 0, right: 0, child: NoticeBadge(count)),
            ],
          );
        },
      ),
    ),
  );
}

/// Düğmenin altına açılan menü. Dışarı dokununca ve geri tuşuyla kapanır.
class _SideMenuRoute extends PopupRoute<_Side> {
  _SideMenuRoute(this.anchor);

  final Rect anchor;

  @override
  Color? get barrierColor => const Color(0x33000000);

  @override
  bool get barrierDismissible => true;

  @override
  String? get barrierLabel => tx('Menüyü kapat', 'Close menu');

  @override
  Duration get transitionDuration => const Duration(milliseconds: 180);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final screen = MediaQuery.sizeOf(context);
    final bottom = MediaQuery.paddingOf(context).bottom;
    final top = anchor.bottom + 4;
    final curve = CurvedAnimation(parent: animation, curve: Curves.easeOut);
    return Stack(
      children: [
        Positioned(
          top: top,
          right: screen.width - anchor.right,
          child: FadeTransition(
            opacity: curve,
            child: SizeTransition(
              sizeFactor: curve,
              axisAlignment: -1,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: 230,
                  // Kısa ekranda (yatay telefon) menü kendi içinde kayar.
                  maxHeight: screen.height - top - bottom - 8,
                ),
                child: const _SideMenuPanel(),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SideMenuPanel extends StatelessWidget {
  const _SideMenuPanel();

  @override
  Widget build(BuildContext context) {
    final image = UiAssets.instance.has(UiAsset.battlePanel);
    final list = SingleChildScrollView(
      child: ListenableBuilder(
        listenable: _badgeSources,
        builder: (context, _) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final s in _menuSides) _SideMenuRow(s, badge: _badgeOf(s)),
          ],
        ),
      ),
    );
    return Material(
      type: MaterialType.transparency,
      child: image
          ? NineSlice(
              UiAsset.battlePanel,
              // Üstte kilim şeridi, kenarlarda perçinli bronz.
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 28, 16, 14),
                child: list,
              ),
            )
          : Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: KamColors.leatherDeep,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: KamColors.bronze, width: 2),
              ),
              child: list,
            ),
    );
  }
}

/// Menü satırı: halkalı simge, ad, varsa bildirim sayısı.
class _SideMenuRow extends StatelessWidget {
  const _SideMenuRow(this.side, {required this.badge});

  final _Side side;
  final int badge;

  @override
  Widget build(BuildContext context) {
    final (title, asset, icon) = _sideInfo(L.of(context), side);
    return Semantics(
      button: true,
      child: InkWell(
        onTap: () => Navigator.of(context).pop(side),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: Row(
            children: [
              _RingIcon(asset: asset, icon: icon, size: 42),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: KamFonts.title,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: KamColors.bone,
                  ),
                ),
              ),
              if (badge > 0) NoticeBadge(badge),
              if ((side == _Side.ranking || side == _Side.oba) &&
                  !StoryProgress.instance.prologueDone)
                const Icon(
                  Icons.lock_outline,
                  size: 18,
                  color: KamColors.boneDim,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Alt menünün hemen üstündeki sohbet şeridi: son iki mesaj görünür,
/// dokununca sohbet açılır. Yeni mesaj gelince anında güncellenir.
class _ChatStrip extends StatelessWidget {
  const _ChatStrip();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: StoryProgress.instance,
    builder: (context, _) => StoryProgress.instance.prologueDone
        ? _messages()
        : _build(context, const [], locked: true),
  );

  Widget _messages() {
    return ValueListenableBuilder<Map<String, String>>(
      valueListenable: ChatService.tags,
      builder: (context, tags, _) => ValueListenableBuilder<List<ChatMessage>>(
        valueListenable: ChatService.messages,
        builder: (context, msgs, _) => _build(context, [
          for (final m in msgs.reversed.take(2).toList().reversed)
            (tags[m.playerId] ?? '', m.name, chatPreview(m.body)),
        ]),
      ),
    );
  }

  Widget _build(
    BuildContext context,
    List<(String, String, String)> last, {
    bool locked = false,
  }) {
    final l = L.of(context);
    const style = TextStyle(fontSize: 12, height: 1.3, color: KamColors.bone);
    return Semantics(
      button: true,
      label: l.navChat,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _openSide(context, _Side.chat),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 600, minHeight: 48),
          margin: const EdgeInsets.fromLTRB(10, 0, 10, 4),
          // Murat'ın bronz halkalı satır plakası: solda sohbet ikonu
          // halkanın içinde, yanında son mesajlar.
          child: _ChatPlate(
            child: Row(
              children: [
                const SlotIcon(
                  UiAsset.iconChat,
                  Icons.forum,
                  size: 30,
                  color: KamColors.gold,
                ),
                const SizedBox(width: 18),
                Expanded(
                  child: last.isEmpty
                      ? Text(
                          locked ? prologueLockText() : l.chatEmpty,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: style.copyWith(color: KamColors.boneDim),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final (tag, who, text) in last)
                              Text.rich(
                                TextSpan(
                                  children: [
                                    if (tag.isNotEmpty) chatTagSpan(tag),
                                    TextSpan(
                                      text: '$who: ',
                                      style: const TextStyle(
                                        fontFamily: KamFonts.title,
                                        fontWeight: FontWeight.w700,
                                        color: KamColors.gold,
                                      ),
                                    ),
                                    TextSpan(text: text),
                                  ],
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: style,
                              ),
                          ],
                        ),
                ),
                ListenableBuilder(
                  listenable: ChatUnread.instance,
                  builder: (context, _) {
                    final n = ChatUnread.instance.total;
                    if (n == 0) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: NoticeBadge(n),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ChatPlate extends StatelessWidget {
  const _ChatPlate({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!UiAssets.instance.has(UiAsset.statRow)) {
      return Container(
        padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
        decoration: BoxDecoration(
          color: const Color(0xB3120D09),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: KamColors.bronze),
        ),
        child: child,
      );
    }
    return NineSlice(
      UiAsset.statRow,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 16, 8),
        child: child,
      ),
    );
  }
}

/// Arena modları: sıralama savaşı ve hazırlık maçı. Dostluk maçı arkadaşın
/// profilinden (Murat 22 Ara).
class _ArenaModes extends StatelessWidget {
  const _ArenaModes({required this.onRanked, required this.onPractice});

  final VoidCallback onRanked;
  final VoidCallback onPractice;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KamButton(
          label: l.arenaRanked,
          icon: Icons.emoji_events,
          asset: UiAsset.trophyGold,
          onPressed: onRanked,
        ),
        const SizedBox(height: 10),
        KamButton(
          label: l.arenaPractice,
          icon: Icons.sports_martial_arts,
          asset: UiAsset.iconPractice,
          kind: KamButtonKind.secondary,
          onPressed: onPractice,
        ),
      ],
    );
  }
}
