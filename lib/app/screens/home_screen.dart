import 'package:flutter/material.dart';

import '../../sandbox/main.dart' show sandboxTheme;
import '../../sandbox/setup_screen.dart';
import '../l10n/gen/app_localizations.dart';
import '../session.dart';
import '../theme.dart';
import '../ui_assets.dart';
import '../widgets/kam_widgets.dart';
import '../widgets/nine_slice.dart';
import 'coming_soon_screen.dart';
import 'profile_screen.dart';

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
  Widget build(BuildContext context) {
    final l = L.of(context);
    final (title, asset, icon) = _sectionInfo(l, _tab);
    final Widget content = switch (_tab) {
      _Section.story => const _StoryHome(),
      _Section.battle => ComingSoonPanel(
        key: const ValueKey('arena'),
        title: title,
        asset: asset,
        icon: icon,
        body: l.arenaIntro,
        action: KamButton(
          label: l.arenaTestBattle,
          icon: Icons.local_fire_department,
          onPressed: () => _openTestBattle(context),
        ),
      ),
      _ => ComingSoonPanel(
        key: ValueKey(_tab),
        title: title,
        asset: asset,
        icon: icon,
      ),
    };
    // Android geri tuşu: başka sekmedeyken önce Hikaye'ye döner.
    return PopScope(
      canPop: _tab == _Section.story,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _tab = _Section.story);
      },
      child: Scaffold(
        body: Stack(
          fit: StackFit.expand,
          children: [
            const KamBackdrop(
              asset: UiAsset.homeBackgroundS1,
              glow: Alignment(0, 0.25),
            ),
            // Diğer sekmelerde arka plan kararır, içerik öne çıkar.
            IgnorePointer(
              child: AnimatedOpacity(
                opacity: _tab == _Section.story ? 0 : 1,
                duration: const Duration(milliseconds: 200),
                child: const ColoredBox(color: Color(0xB30C0805)),
              ),
            ),
            SafeArea(
              bottom: false,
              child: Column(
                children: [
                  const _TopBar(),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 180),
                      child: content,
                    ),
                  ),
                  _BottomMenu(
                    selected: _tab,
                    onSelect: (s) => setState(() => _tab = s),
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

/// Hikaye sekmesi = ana sayfa. (Hikaye haritası gelince buraya yerleşecek.)
class _StoryHome extends StatelessWidget {
  const _StoryHome();

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    return Column(
      children: [
        Expanded(
          child: Stack(
            children: [
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  // Arka plan görseli karakterleri zaten içeriyorsa
                  // yer tutucu siluet çizilmez.
                  child: AssetOr(
                    UiAsset.homeCharacter,
                    fit: BoxFit.contain,
                    fallback: UiAssets.instance.has(UiAsset.homeBackgroundS1)
                        ? const SizedBox.expand()
                        : SizedBox.expand(
                            child: CustomPaint(
                              painter: _CharacterPlaceholder(),
                            ),
                          ),
                  ),
                ),
              ),
              const Positioned(
                left: 6,
                top: 10,
                child: _SideColumn([_Side.events]),
              ),
              const Positioned(
                right: 6,
                top: 10,
                child: _SideColumn([_Side.mail, _Side.friends]),
              ),
            ],
          ),
        ),
        Container(
          constraints: const BoxConstraints(maxWidth: 420),
          padding: const EdgeInsets.fromLTRB(40, 4, 40, 10),
          child: KamButton(
            label: l.continueStory,
            icon: Icons.play_arrow_rounded,
            onPressed: () => _openChapter(context),
          ),
        ),
        const _ChatStrip(),
      ],
    );
  }
}

enum _Section { story, heroes, battle, market, inventory }

/// Ana sayfanın kenarlarındaki ikonlar: solda Etkinlikler, sağda Posta ve
/// Arkadaşlar. Sohbet alt menünün üstündeki şeritten açılır; sıralama
/// Arena'da. Hepsi şimdilik "yakında".
enum _Side { events, mail, friends, chat }

(String, UiAsset, IconData) _sideInfo(L l, _Side s) => switch (s) {
  _Side.events => (l.navEvents, UiAsset.iconEvents, Icons.event),
  _Side.mail => (l.navMail, UiAsset.iconMail, Icons.mail),
  _Side.chat => (l.navChat, UiAsset.iconChat, Icons.forum),
  _Side.friends => (l.navFriends, UiAsset.iconFriends, Icons.groups),
};

void _openSide(BuildContext context, _Side side) {
  final (title, asset, icon) = _sideInfo(L.of(context), side);
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ComingSoonScreen(title: title, asset: asset, icon: icon),
    ),
  );
}

/// Arena'daki geçici test savaşı: motor test akışı (takım seçimi, bot/aynı
/// telefon, düzenleme paneli). Gerçek Arena ekranları gelince değişecek.
void _openTestBattle(BuildContext context) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => Theme(data: sandboxTheme(), child: const SetupScreen()),
    ),
  );
}

/// "Devam et": kalınan bölümü açar; bölüm ekranı gelene kadar "yakında".
void _openChapter(BuildContext context) {
  final (title, asset, icon) = _sectionInfo(L.of(context), _Section.story);
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ComingSoonScreen(title: title, asset: asset, icon: icon),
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
              child: KamAvatar(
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
                      fontWeight: FontWeight.w700,
                      fontSize: compact ? 14 : 16,
                      color: KamColors.bone,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: compact ? 110 : 130),
                  child: _PlateBadge(
                    asset: UiAsset.iconPower,
                    icon: Icons.shield_moon,
                    value: session.warPower,
                    label: l.warPower,
                    height: resH,
                    color: KamColors.gold,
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
                _CrystalCounter(value: session.crystals, height: resH),
                const SizedBox(height: 3),
                _PlateBadge(
                  asset: UiAsset.iconYada,
                  icon: Icons.water_drop,
                  value: session.yada,
                  label: l.resYada,
                  height: resH,
                ),
                const SizedBox(height: 3),
                _PlateBadge(
                  asset: UiAsset.iconBitig,
                  icon: Icons.menu_book,
                  value: session.bitig,
                  label: l.resBitig,
                  height: resH,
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
      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: color),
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
            text,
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
      ..showSnackBar(SnackBar(content: Text(l.shopComingSoon)));
    final amount = Text(
      _formatNumber(value),
      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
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
                    // 5 sekme dar ekranda sığsın diye kare kutuya göre küçülür.
                    return _MenuTab(
                      title: title,
                      asset: asset,
                      icon: icon,
                      tile: (box.maxWidth - 6).clamp(36.0, 54.0),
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
                      child: SlotIcon(widget.asset, widget.icon, size: 34),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  title,
                  maxLines: 1,
                  style: TextStyle(
                    fontFamily: KamFonts.title,
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                    letterSpacing: 0.5,
                    color: widget.selected ? KamColors.gold : KamColors.bone,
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

String _formatNumber(int v) {
  final s = v.toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
    b.write(s[i]);
  }
  return b.toString();
}

/// Karakter görseli gelene kadar: genç kam, yaşlı kurt ve ak kuşun silueti.
class _CharacterPlaceholder extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height.clamp(0.0, size.width * 1.5);
    final base = Offset(size.width / 2, size.height * 0.95);
    final u = h / 10;
    final shadow = Paint()..color = const Color(0xFF0B0806);
    final rim = Paint()
      ..color = KamColors.ember.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    // Zemin gölgesi
    canvas.drawOval(
      Rect.fromCenter(center: base, width: u * 6, height: u * 0.6),
      Paint()..color = Colors.black.withValues(alpha: 0.5),
    );

    // Kam: kukuletalı figür, sırtında davul
    final kx = base.dx - u * 0.8;
    final body = Path()
      ..moveTo(kx - u * 1.1, base.dy)
      ..lineTo(kx - u * 0.75, base.dy - u * 4.6)
      ..quadraticBezierTo(
        kx,
        base.dy - u * 5.4,
        kx + u * 0.75,
        base.dy - u * 4.6,
      )
      ..lineTo(kx + u * 1.1, base.dy)
      ..close();
    final hood = Path()
      ..addOval(
        Rect.fromCenter(
          center: Offset(kx, base.dy - u * 5.6),
          width: u * 1.25,
          height: u * 1.45,
        ),
      );
    final drum = Path()
      ..addOval(
        Rect.fromCenter(
          center: Offset(kx + u * 0.95, base.dy - u * 3.9),
          width: u * 1.0,
          height: u * 1.5,
        ),
      );
    for (final p in [drum, body, hood]) {
      canvas.drawPath(p, shadow);
      canvas.drawPath(p, rim);
    }

    // Kök Börü: oturan yaşlı kurt
    final wx = base.dx + u * 1.6;
    final wolf = Path()
      ..moveTo(wx - u * 1.0, base.dy)
      ..quadraticBezierTo(
        wx - u * 1.2,
        base.dy - u * 1.8,
        wx - u * 0.3,
        base.dy - u * 2.6,
      )
      ..lineTo(wx - u * 0.1, base.dy - u * 3.3)
      ..lineTo(wx + u * 0.05, base.dy - u * 3.75) // kulak
      ..lineTo(wx + u * 0.3, base.dy - u * 3.35)
      ..lineTo(wx + u * 0.5, base.dy - u * 3.7) // kulak
      ..lineTo(wx + u * 0.6, base.dy - u * 3.2)
      ..lineTo(wx + u * 1.25, base.dy - u * 2.9) // burun
      ..lineTo(wx + u * 0.7, base.dy - u * 2.55)
      ..quadraticBezierTo(
        wx + u * 0.9,
        base.dy - u * 1.2,
        wx + u * 0.8,
        base.dy,
      )
      ..close();
    canvas.drawPath(wolf, shadow);
    canvas.drawPath(wolf, rim);

    // Ak kuş
    final bx = base.dx + u * 0.2, by = base.dy - u * 7.6;
    final bird = Path()
      ..moveTo(bx - u * 0.9, by)
      ..quadraticBezierTo(bx - u * 0.4, by - u * 0.45, bx, by + u * 0.05)
      ..quadraticBezierTo(bx + u * 0.4, by - u * 0.45, bx + u * 0.9, by);
    canvas.drawPath(
      bird,
      Paint()
        ..color = KamColors.bone
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_CharacterPlaceholder oldDelegate) => false;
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
                return _SideButton(
                  title: title,
                  asset: asset,
                  icon: icon,
                  size: compact ? 42 : 48,
                  onTap: () => _openSide(context, s),
                );
              },
            ),
          ),
      ],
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
  });

  final String title;
  final UiAsset asset;
  final IconData icon;
  final double size;
  final VoidCallback onTap;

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
/// dokununca sohbet açılır. Sohbet altyapısı gelene kadar boş durum.
class _ChatStrip extends StatelessWidget {
  const _ChatStrip();

  /// Son mesajlar (gönderen, metin); sohbet bağlanınca doldurulacak.
  static const List<(String, String)> _last = [];

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    const style = TextStyle(fontSize: 12, height: 1.3, color: KamColors.bone);
    return Semantics(
      button: true,
      label: l.navChat,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _openSide(context, _Side.chat),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 600),
          margin: const EdgeInsets.fromLTRB(10, 0, 10, 4),
          padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
          decoration: BoxDecoration(
            color: const Color(0xB3120D09),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0x80A87A3D)),
          ),
          child: Row(
            children: [
              const SlotIcon(
                UiAsset.iconChat,
                Icons.forum,
                size: 28,
                color: KamColors.gold,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _last.isEmpty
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
                          for (final (who, text) in _last.take(2))
                            Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(
                                    text: '$who: ',
                                    style: const TextStyle(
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
    );
  }
}
