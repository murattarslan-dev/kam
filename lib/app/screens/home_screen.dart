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
import 'coming_soon_screen.dart';
import 'inventory_panel.dart';
import 'market_panel.dart';
import '../economy/wallet.dart';
import 'profile_screen.dart';
import '../heroes/hero_catalog.dart';
import '../heroes/hero_progress.dart';
import '../heroes/heroes_screen.dart';
import '../story/story_map.dart';
import '../story/story_progress.dart';
import '../worlds/worlds_screen.dart';
import '../widgets/parchment.dart';
import '../ranking/power_ranking.dart';
import '../ranking/ranking_screen.dart';
import '../chat/chat_screen.dart';
import '../chat/chat_service.dart';
import '../chat/stickers.dart';
import '../mail/mail_screen.dart';
import '../mail/mail_service.dart';
import '../profile/player_avatar.dart';
import '../pvp/pvp_lobby.dart';
import '../friends/dm_service.dart';
import '../friends/friend_service.dart';
import '../friends/friends_screen.dart';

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

  @override
  void initState() {
    super.initState();
    // Tüm sekmelerde ana menü listesi; sekme değişince müzik kesintisiz sürer.
    Music.instance.playMenu();
    // Savaş gücü bütün kahramanların gelişiminden hesaplanır.
    HeroProgress.loadAll();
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
      // PvP: çevrimiçi görünür ol, gelen meydan okumaları dinle.
      PvpLobby.listenIncoming(this);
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
      _Section.market => const MarketPanel(),
      _Section.battle => ComingSoonPanel(
        key: const ValueKey('arena'),
        title: title,
        asset: asset,
        icon: icon,
        body: l.arenaIntro,
        action: _ArenaModes(
          onFriendly: () => PvpLobby.openFriendly(context),
          onPractice: () => _openPractice(context),
        ),
      ),
    };
    // Android geri tuşu: başka sekmedeyken önce Hikaye'ye döner.
    return PopScope(
      canPop: _tab == _Section.story,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        setState(() => _tab = _Section.story);
      },
      // Tarayıcı ilk dokunuşa kadar sesi engeller; dokunuşta müzik başlar.
      child: Listener(
        onPointerDown: (_) => Music.instance.unlock(),
        child: Scaffold(
          body: Stack(
            fit: StackFit.expand,
            children: [
              // Hikaye sekmesi = hikaye haritası, tüm ekranın arkasında; çubuklar
              // ve kenar ikonları üstünde durur. Diğer sekmelerde koyu zemin.
              if (_tab == _Section.story)
                StoryMap(
                  indicatorArea: _StoryHome.mapArea,
                  // Üst köşelerdeki kenar ikonlarının altında kalsın.
                  indicatorPadding: const EdgeInsets.only(top: 130),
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
                    const _TopBar(),
                    Expanded(child: content),
                    _BottomMenu(
                      selected: _tab,
                      onSelect: (s) {
                        if (s == _tab) return;
                        Sfx.instance.play(SfxSound.sayfaGecis);
                        setState(() => _tab = s);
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
      ),
    );
  }
}

/// Hikaye sekmesi = ana sayfa: arkada hikaye haritası (kabukta çizilir),
/// kenar ikonları, "Devam et", sohbet şeridi.
class _StoryHome extends StatelessWidget {
  const _StoryHome();

  /// Kenar oklarının durabileceği bölge: üst çubukla "Devam et" arası.
  static final mapArea = GlobalKey(debugLabel: 'mapArea');

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    return Column(
      children: [
        Expanded(
          child: Stack(
            key: mapArea,
            children: const [
              Positioned(
                left: 6,
                top: 10,
                child: _SideColumn([_Side.events, _Side.ranking]),
              ),
              Positioned(
                right: 6,
                top: 10,
                child: _SideColumn([_Side.mail, _Side.friends, _Side.oba]),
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

enum _Section { story, heroes, battle, market, inventory }

/// Ana sayfanın kenarlarındaki ikonlar: solda Etkinlikler ve altında
/// Sıralama (genel güç sıralaması, Murat 19 Ara), sağda Posta ve Arkadaşlar.
/// Sohbet alt menünün üstündeki şeritten açılır. Posta (Murat 20 Ara)
/// okunmamış sayısını, Arkadaşlar gelen istek + okunmamış özel mesaj
/// sayısını rozetle gösterir. Etkinlikler şimdilik "yakında".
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
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const RankingScreen()));
    return;
  }
  if (side == _Side.events) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const EventsScreen()));
    return;
  }
  if (side == _Side.friends) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const FriendsScreen()));
    return;
  }
  if (side == _Side.oba) {
    ObaScreen.open(context);
    return;
  }
  if (side == _Side.mail) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const MailScreen()));
    return;
  }
  if (side == _Side.chat) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const ChatScreen()));
    return;
  }
  final (title, asset, icon) = _sideInfo(L.of(context), side);
  Navigator.of(context).push(
    MaterialPageRoute<void>(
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
  Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => const WorldsScreen()));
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
  const _TopBar();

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
    void openProfile() => Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const ProfileScreen()));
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
                  listenable: Wallet.instance,
                  builder: (_, _) => _CrystalCounter(
                    value: Wallet.instance.crystals,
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
  });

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
      return Tooltip(
        message: label,
        child: SizedBox(
          height: h,
          child: NineSlice(
            UiAsset.powerBadge,
            child: Stack(
              children: [
                Positioned(
                  left: h * 0.22,
                  top: h * 0.22,
                  child: SlotIcon(asset, icon, size: h * 0.56),
                ),
                Positioned(
                  left: h * 1.08,
                  right: h * 0.42,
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

class _CrystalCounter extends StatelessWidget {
  const _CrystalCounter({required this.value, this.height = 34});

  final int value;
  final double height;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    void buy() => ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(parchmentSnack(l.shopComingSoon));
    final amount = Text(
      _formatNumber(value),
      style: const TextStyle(
        fontFamily: KamFonts.title,
        fontWeight: FontWeight.w700,
        fontSize: 14,
      ),
    );
    if (UiAssets.instance.has(UiAsset.crystalCounter)) {
      // Plaka 800×270: solda kristal yuvası, sağda + düğmesi; orta uzar.
      final h = height;
      return Semantics(
        button: true,
        label: l.buyCrystals,
        child: GestureDetector(
          onTap: buy,
          child: SizedBox(
            height: h,
            child: NineSlice(
              UiAsset.crystalCounter,
              child: Stack(
                children: [
                  Positioned(
                    left: h * 0.16,
                    top: h * 0.16,
                    child: SlotIcon(
                      UiAsset.iconCrystal,
                      Icons.diamond,
                      size: h * 0.68,
                    ),
                  ),
                  Positioned(
                    left: h * 1.04,
                    right: h * 0.78,
                    top: 0,
                    bottom: 0,
                    child: Center(
                      child: FittedBox(fit: BoxFit.scaleDown, child: amount),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    return Container(
      height: 34,
      padding: const EdgeInsets.only(left: 4),
      decoration: BoxDecoration(
        color: const Color(0xCC120D09),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: KamColors.bronze),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SlotIcon(
            UiAsset.iconCrystal,
            Icons.diamond,
            size: 22,
            color: Color(0xFFBFE3F2),
          ),
          const SizedBox(width: 6),
          amount,
          const SizedBox(width: 4),
          Semantics(
            button: true,
            label: l.buyCrystals,
            child: GestureDetector(
              onTap: buy,
              child: Container(
                width: 28,
                height: 28,
                margin: const EdgeInsets.all(2),
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [KamColors.gold, KamColors.bronzeDark],
                  ),
                ),
                child: const Icon(
                  Icons.add,
                  size: 18,
                  color: KamColors.leatherDeep,
                ),
              ),
            ),
          ),
        ],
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
                    return _MenuTab(
                      title: title,
                      asset: asset,
                      icon: icon,
                      tile: (box.maxWidth - 4).clamp(40.0, 62.0),
                      selected: s == selected,
                      onTap: () => onSelect(s),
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

class _SideColumn extends StatelessWidget {
  const _SideColumn(this.items);

  final List<_Side> items;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final compact = MediaQuery.sizeOf(context).width < 380;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final s in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Builder(
              builder: (context) {
                final (title, asset, icon) = _sideInfo(l, s);
                Widget button(int badge) => _SideButton(
                  title: title,
                  asset: asset,
                  icon: icon,
                  size: compact ? 42 : 48,
                  badge: badge,
                  onTap: () => _openSide(context, s),
                );
                if (s == _Side.friends) {
                  // Arkadaşlar: gelen istek + okunmamış özel mesaj rozeti.
                  return _FriendsBadge(builder: button);
                }
                if (s == _Side.oba) {
                  // Oba: gelen davetler ya da (yöneticiye) başvurular.
                  return ValueListenableBuilder<ObaState>(
                    valueListenable: ObaService.state,
                    builder: (context, st, _) => button(
                      st.oba == null
                          ? st.invites.length
                          : st.isStaff
                          ? st.applications.length
                          : 0,
                    ),
                  );
                }
                if (s != _Side.mail) return button(0);
                return ValueListenableBuilder<int>(
                  valueListenable: MailService.unread,
                  builder: (context, n, _) => button(n),
                );
              },
            ),
          ),
      ],
    );
  }
}

/// Arkadaşlar ikonunun rozeti: gelen istekler + okunmamış özel mesajlar.
class _FriendsBadge extends StatelessWidget {
  const _FriendsBadge({required this.builder});

  final Widget Function(int badge) builder;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<FriendState>(
      valueListenable: FriendService.state,
      builder: (context, st, _) => ValueListenableBuilder<Map<String, int>>(
        valueListenable: DmService.unread,
        builder: (context, unread, _) {
          final n =
              st.incoming.length + unread.values.fold<int>(0, (a, b) => a + b);
          return builder(n);
        },
      ),
    );
  }
}

class _SideButton extends StatelessWidget {
  const _SideButton({
    required this.title,
    required this.asset,
    required this.icon,
    required this.size,
    required this.onTap,
    this.badge = 0,
  });

  final String title;
  final UiAsset asset;
  final IconData icon;
  final double size;
  final VoidCallback onTap;

  /// Okunmamış sayısı (0: rozet yok).
  final int badge;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: title,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: size + 18,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox.square(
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
                          gradient: const RadialGradient(
                            colors: [
                              KamColors.leatherLight,
                              KamColors.leatherDeep,
                            ],
                          ),
                          border: Border.all(color: KamColors.bronze, width: 2),
                          boxShadow: const [
                            BoxShadow(color: Color(0x99000000), blurRadius: 6),
                          ],
                        ),
                      ),
                    ),
                    Center(
                      child: SlotIcon(
                        asset,
                        icon,
                        size: size * 0.58,
                        color: KamColors.gold,
                      ),
                    ),
                    if (badge > 0)
                      Positioned(
                        top: 0,
                        right: 0,
                        child: Container(
                          constraints: const BoxConstraints(minWidth: 18),
                          height: 18,
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: KamColors.kilimRed,
                            borderRadius: BorderRadius.circular(9),
                            border: Border.all(color: KamColors.gold),
                          ),
                          child: Text(
                            badge > 99 ? '99+' : '$badge',
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: KamColors.bone,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  title,
                  maxLines: 1,
                  style: const TextStyle(
                    fontFamily: KamFonts.title,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: KamColors.bone,
                    shadows: [Shadow(color: Colors.black, blurRadius: 4)],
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

/// Alt menünün hemen üstündeki sohbet şeridi: son iki mesaj görünür,
/// dokununca sohbet açılır. Yeni mesaj gelince anında güncellenir.
class _ChatStrip extends StatelessWidget {
  const _ChatStrip();

  @override
  Widget build(BuildContext context) {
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

  Widget _build(BuildContext context, List<(String, String, String)> last) {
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
                          l.chatEmpty,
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

/// Arena modları: dostluk, hazırlık, sıralama (sıralama yakında).
class _ArenaModes extends StatelessWidget {
  const _ArenaModes({required this.onFriendly, required this.onPractice});

  final VoidCallback onFriendly;
  final VoidCallback onPractice;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    void soon(String mode) => ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(parchmentSnack(l.arenaModeSoon(mode)));
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KamButton(
          label: l.arenaFriendly,
          icon: Icons.handshake,
          asset: UiAsset.iconTraining,
          kind: KamButtonKind.secondary,
          onPressed: onFriendly,
        ),
        const SizedBox(height: 10),
        KamButton(
          label: l.arenaPractice,
          icon: Icons.sports_martial_arts,
          asset: UiAsset.iconPractice,
          onPressed: onPractice,
        ),
        const SizedBox(height: 10),
        KamButton(
          label: l.arenaRanked,
          icon: Icons.emoji_events,
          asset: UiAsset.trophyGold,
          kind: KamButtonKind.secondary,
          onPressed: () => soon(l.arenaRanked),
        ),
      ],
    );
  }
}
