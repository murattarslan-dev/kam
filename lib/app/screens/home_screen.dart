import 'package:flutter/material.dart';

import '../../sandbox/main.dart' show sandboxTheme;
import '../../sandbox/setup_screen.dart';
import '../l10n/gen/app_localizations.dart';
import '../session.dart';
import '../theme.dart';
import '../ui_assets.dart';
import '../widgets/kam_widgets.dart';
import 'coming_soon_screen.dart';
import 'profile_screen.dart';
import 'settings_sheet.dart';

/// Ana sayfa: üst çubuk, ortada genç kam + Kök Börü + ak kuş, "Devam et",
/// alt menü (Hikaye, Kahramanlar, Savaş, Mucizeler).
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          const KamBackdrop(
            asset: UiAsset.homeBackgroundS1,
            glow: Alignment(0, 0.25),
          ),
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                const _TopBar(),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: AssetOr(
                      UiAsset.homeCharacter,
                      fit: BoxFit.contain,
                      fallback: SizedBox.expand(
                        child: CustomPaint(painter: _CharacterPlaceholder()),
                      ),
                    ),
                  ),
                ),
                Container(
                  constraints: const BoxConstraints(maxWidth: 420),
                  padding: const EdgeInsets.fromLTRB(40, 4, 40, 16),
                  child: KamButton(
                    label: l.continueStory,
                    icon: Icons.play_arrow_rounded,
                    onPressed: () => _open(context, _Section.story),
                  ),
                ),
                const _BottomMenu(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

enum _Section { story, heroes, battle, miracles }

void _open(BuildContext context, _Section section) {
  final l = L.of(context);
  if (section == _Section.battle) {
    // Savaş: şimdilik motor test akışı (takım seçimi, bot/aynı telefon,
    // düzenleme paneli). Gerçek savaş ekranı tasarlanınca değişecek.
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Theme(data: sandboxTheme(), child: const SetupScreen()),
      ),
    );
    return;
  }
  final (title, asset, icon) = _sectionInfo(l, section);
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
  _Section.miracles => (
    l.navMiracles,
    UiAsset.iconMiracles,
    Icons.brightness_5,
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
    final content = Padding(
      padding: EdgeInsets.fromLTRB(compact ? 8 : 12, 8, compact ? 6 : 8, 10),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              button: true,
              label: l.profileTitle,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const ProfileScreen(),
                  ),
                ),
                child: Row(
                  children: [
                    KamAvatar(
                      name: session.displayName,
                      size: compact ? 42 : 50,
                    ),
                    SizedBox(width: compact ? 6 : 10),
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            session.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: compact ? 14 : 16,
                              color: KamColors.bone,
                            ),
                          ),
                          const SizedBox(height: 3),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: _PowerBadge(
                              value: session.warPower,
                              label: l.warPower,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          _CrystalCounter(value: session.crystals, height: compact ? 28 : 34),
          SizedBox(width: compact ? 4 : 6),
          KamIconButton(
            asset: UiAsset.iconSettings,
            icon: Icons.settings,
            tooltip: l.settingsTitle,
            size: compact ? 34 : 40,
            onPressed: () => showSettingsSheet(context),
          ),
        ],
      ),
    );
    if (!UiAssets.instance.has(UiAsset.topBar)) return content;
    return Stack(
      children: [
        Positioned.fill(
          child: Image.asset(
            UiAsset.topBar.path,
            centerSlice: UiAsset.topBar.slice,
            fit: BoxFit.fill,
          ),
        ),
        content,
      ],
    );
  }
}

class _PowerBadge extends StatelessWidget {
  const _PowerBadge({required this.value, required this.label});

  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final text = Text(
      _formatNumber(value),
      style: const TextStyle(
        fontWeight: FontWeight.w700,
        fontSize: 13,
        color: KamColors.gold,
      ),
    );
    if (UiAssets.instance.has(UiAsset.powerBadge)) {
      // Plaka 512×128: soldaki yuvarlak yuvada ikon, sayı x≈80-440.
      const h = 26.0;
      return Tooltip(
        message: label,
        child: SizedBox(
          width: h * 4,
          height: h,
          child: Stack(
            children: [
              Positioned.fill(
                child: Image.asset(UiAsset.powerBadge.path, fit: BoxFit.fill),
              ),
              const Positioned(
                left: h * 0.18,
                top: h * 0.18,
                child: SlotIcon(
                  UiAsset.iconPower,
                  Icons.shield_moon,
                  size: h * 0.64,
                ),
              ),
              Positioned(
                left: h * 0.66,
                right: h * 0.6,
                top: 0,
                bottom: 0,
                child: Center(child: text),
              ),
            ],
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
            const SlotIcon(UiAsset.iconPower, Icons.shield_moon, size: 16),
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
      // Plaka 512×128: solda ikon yuvası, sağda + butonu.
      final h = height;
      return Semantics(
        button: true,
        label: l.buyCrystals,
        child: GestureDetector(
          onTap: buy,
          child: SizedBox(
            width: h * 4,
            height: h,
            child: Stack(
              children: [
                Positioned.fill(
                  child: Image.asset(
                    UiAsset.crystalCounter.path,
                    fit: BoxFit.fill,
                  ),
                ),
                Positioned(
                  left: h * 0.2,
                  top: h * 0.2,
                  child: SlotIcon(
                    UiAsset.iconCrystal,
                    Icons.diamond,
                    size: h * 0.6,
                  ),
                ),
                Positioned(
                  left: h * 0.66,
                  right: h * 0.62,
                  top: 0,
                  bottom: 0,
                  child: Center(child: amount),
                ),
              ],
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
  const _BottomMenu();

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return Column(
      children: [
        const KilimBand(height: 12),
        Container(
          decoration: UiAssets.instance.has(UiAsset.bottomBar)
              ? BoxDecoration(
                  image: DecorationImage(
                    image: AssetImage(UiAsset.bottomBar.path),
                    fit: BoxFit.fill,
                  ),
                )
              : const BoxDecoration(color: Color(0xF0120D09)),
          padding: EdgeInsets.fromLTRB(8, 10, 8, 8 + bottomInset),
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Row(
              children: [
                for (final s in _Section.values)
                  Expanded(
                    child: Builder(
                      builder: (context) {
                        final (title, asset, icon) = _sectionInfo(l, s);
                        return _MenuTab(
                          title: title,
                          asset: asset,
                          icon: icon,
                          onTap: () => _open(context, s),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _MenuTab extends StatelessWidget {
  const _MenuTab({
    required this.title,
    required this.asset,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final UiAsset asset;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: title,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox.square(
                dimension: 52,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    AssetOr(
                      UiAsset.tab,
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
                    Center(child: SlotIcon(asset, icon, size: 30)),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  title,
                  maxLines: 1,
                  style: const TextStyle(
                    fontFamily: KamFonts.title,
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                    letterSpacing: 0.5,
                    color: KamColors.bone,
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
