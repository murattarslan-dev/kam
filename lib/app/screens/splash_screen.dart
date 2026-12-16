import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../session.dart';
import '../theme.dart';
import '../ui_assets.dart';
import '../widgets/kam_widgets.dart';
import '../widgets/nine_slice.dart';
import 'home_screen.dart';

/// Açılış: başlık, yükleme ve hesap. Hazır olunca ana sayfaya geçer.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..forward();

  /// Başlık görünsün diye en az bu kadar beklenir.
  static const _minShow = Duration(milliseconds: 1800);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _boot());
  }

  Future<void> _boot() async {
    final session = AppScope.read(context);
    await Future.wait([session.start(), Future<void>.delayed(_minShow)]);
    if (!mounted || session.step != BootStep.ready) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 700),
        pageBuilder: (_, _, _) => const HomeScreen(),
        transitionsBuilder: (_, anim, _, child) =>
            FadeTransition(opacity: anim, child: child),
      ),
    );
  }

  @override
  void dispose() {
    _intro.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final session = AppScope.of(context);
    final fade = CurvedAnimation(parent: _intro, curve: Curves.easeOut);
    return Scaffold(
      backgroundColor: KamColors.leatherDeep,
      body: Stack(
        fit: StackFit.expand,
        children: [
          const KamBackdrop(
            asset: UiAsset.splashBackground,
            glow: Alignment(0, 0.15),
          ),
          SafeArea(
            child: FadeTransition(
              opacity: fade,
              // Kısa ekranda (yatay, küçük telefon) öğeler küçülür, yine
              // sığmazsa kaydırılır; genişlik tablette sınırlanır.
              child: LayoutBuilder(
                builder: (context, box) {
                  final short = box.maxHeight < 700;
                  final tiny = box.maxHeight < 480;
                  final scroll = box.maxHeight < 640;
                  // Çok kısa ekranda boşluklar sabit, içerik kaydırılır.
                  final column = Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 480),
                      child: Column(
                        children: [
                          scroll
                              ? const SizedBox(height: 16)
                              : const Spacer(flex: 3),
                          if (!tiny) ...[
                            AssetOr(
                              UiAsset.logoEmblem,
                              width: short ? 84 : 120,
                              height: short ? 84 : 120,
                              fit: BoxFit.contain,
                              fallback: const _TamgaPlaceholder(),
                            ),
                            SizedBox(height: short ? 8 : 16),
                          ],
                          AssetOr(
                            UiAsset.logotype,
                            width: 260,
                            height: short ? 76 : 108,
                            fit: BoxFit.contain,
                            fallback: FittedBox(
                              child: Text(
                                l.gameTitle,
                                style: const TextStyle(
                                  fontFamily: KamFonts.title,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 64,
                                  letterSpacing: 14,
                                  color: KamColors.gold,
                                  shadows: [
                                    Shadow(
                                      color: Color(0xFFE0702A),
                                      blurRadius: 24,
                                    ),
                                    Shadow(
                                      color: Colors.black,
                                      offset: Offset(0, 3),
                                      blurRadius: 4,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                l.gameSubtitle,
                                style: const TextStyle(
                                  fontFamily: KamFonts.title,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 20,
                                  letterSpacing: 4,
                                  color: KamColors.bone,
                                ),
                              ),
                            ),
                          ),
                          SizedBox(height: short ? 10 : 18),
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 48),
                            child: OrhunStrip(size: 14),
                          ),
                          if (!scroll) const Spacer(flex: 4),
                          Padding(
                            padding: EdgeInsets.fromLTRB(
                              32,
                              16,
                              32,
                              short ? 20 : 40,
                            ),
                            child: session.step == BootStep.failed
                                ? _ErrorBox(session: session)
                                : _Progress(session: session),
                          ),
                        ],
                      ),
                    ),
                  );
                  if (scroll) return SingleChildScrollView(child: column);
                  return column;
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress({required this.session});

  final AppSession session;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final (label, value) = switch (session.step) {
      BootStep.assets || BootStep.connecting => (l.splashConnecting, 0.25),
      BootStep.signingIn => (l.splashSigningIn, 0.55),
      BootStep.loadingProfile => (l.splashLoadingProfile, 0.8),
      BootStep.ready || BootStep.failed => (l.splashLoadingProfile, 1.0),
    };
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(color: KamColors.boneDim, fontSize: 14),
        ),
        const SizedBox(height: 10),
        Stack(
          children: [
            if (UiAssets.instance.has(UiAsset.loadBar))
              const Positioned.fill(child: NineSlice(UiAsset.loadBar)),
            Container(
              height: 16,
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4.5),
              decoration: UiAssets.instance.has(UiAsset.loadBar)
                  ? null
                  : BoxDecoration(
                      color: KamColors.leatherDeep,
                      border: Border.all(color: KamColors.bronze, width: 1.5),
                      borderRadius: BorderRadius.circular(5),
                    ),
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: value),
                duration: const Duration(milliseconds: 500),
                curve: Curves.easeOut,
                builder: (_, v, _) => Align(
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                    widthFactor: v,
                    heightFactor: 1,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [
                            KamColors.emberDark,
                            KamColors.ember,
                            KamColors.gold,
                          ],
                        ),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ErrorBox extends StatelessWidget {
  const _ErrorBox({required this.session});

  final AppSession session;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final message = switch (session.error) {
      BootError.notConfigured => l.errorNotConfigured,
      BootError.offline => l.errorOffline,
      BootError.signInDisabled => l.errorSignInDisabled,
      _ => l.errorUnknown,
    };
    return KamPanel(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          KamButton(
            label: l.retry,
            icon: Icons.refresh,
            onPressed: () =>
                (context.findAncestorStateOfType<_SplashScreenState>())
                    ?._boot(),
          ),
        ],
      ),
    );
  }
}

/// Amblem gelene kadar: bronz halka içinde basit bir tamga.
class _TamgaPlaceholder extends StatelessWidget {
  const _TamgaPlaceholder();

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _TamgaPainter(), size: const Size.square(120));
}

class _TamgaPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFF3B2A1C), KamColors.leatherDeep],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    canvas.drawCircle(
      c,
      r - 4,
      Paint()
        ..color = KamColors.bronze
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5,
    );
    canvas.drawCircle(
      c,
      r - 12,
      Paint()
        ..color = KamColors.bronzeDark
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    // Yay ve ok biçiminde tamga (yer tutucu).
    final p = Paint()
      ..color = KamColors.gold
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    final s = r * 0.45;
    canvas.drawArc(
      Rect.fromCircle(center: c.translate(0, s * 0.2), radius: s),
      3.4,
      2.62,
      false,
      p,
    );
    canvas.drawLine(c.translate(0, -s * 1.05), c.translate(0, s * 1.1), p);
    canvas.drawLine(
      c.translate(-s * 0.35, -s * 0.7),
      c.translate(0, -s * 1.05),
      p,
    );
    canvas.drawLine(
      c.translate(s * 0.35, -s * 0.7),
      c.translate(0, -s * 1.05),
      p,
    );
  }

  @override
  bool shouldRepaint(_TamgaPainter oldDelegate) => false;
}
