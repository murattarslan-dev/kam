/// AdMob bağlanana kadar "reklam izle" düğmelerinin oynattığı 30 saniyelik
/// yer tutucu (Murat 22 Ara): rastgele bir kahramanın üç kademesini gösteren
/// tanıtım. Görüntüler oyunun kendi görselleri; dışarıya veri gitmez.
library;

import 'dart:math';

import 'package:flutter/material.dart';

import '../heroes/hero_catalog.dart';
import '../l10n/tx.dart';
import '../theme.dart';
import '../ui_assets.dart';
import '../widgets/kam_widgets.dart';
import 'ad_backend_api.dart';

class PreviewAds implements AdBackend {
  final _rng = Random();
  String? _last;

  @override
  Future<bool> start() async => true;

  @override
  Future<bool?> showRewarded(BuildContext context) async {
    // Art arda aynı video çıkmasın.
    final pool = [
      for (final h in heroCatalog)
        if (h.art(1) != null && h.id != _last) h,
    ];
    if (pool.isEmpty) return null;
    final hero = pool[_rng.nextInt(pool.length)];
    _last = hero.id;
    final earned = await Navigator.of(context, rootNavigator: true).push<bool>(
      PageRouteBuilder<bool>(
        pageBuilder: (_, _, _) => PreviewAdScreen(
          hero: hero,
          background: PreviewAdScreen
              .backgrounds[_rng.nextInt(PreviewAdScreen.backgrounds.length)],
        ),
        transitionsBuilder: (_, a, _, child) =>
            FadeTransition(opacity: a, child: child),
      ),
    );
    return earned ?? false;
  }

  /// Bölüm arası yer tutucu yok: oyuncu istemeden 30 saniye bekletilmez.
  @override
  void loadInterstitial() {}
  @override
  Future<bool> showInterstitial() async => false;

  @override
  Future<bool> needsPrivacyOptions() async => false;
  @override
  Future<void> showPrivacyOptions() async {}
}

class PreviewAdScreen extends StatefulWidget {
  const PreviewAdScreen({
    super.key,
    required this.hero,
    required this.background,
  });

  static const length = Duration(seconds: 30);

  static const backgrounds = [
    'assets/story/bg_p1_dere.jpg',
    'assets/story/bg_p1_aciklik.jpg',
    'assets/story/bg_p2_orman.jpg',
    'assets/story/bg_b1_sarp_yamac.jpg',
    'assets/story/bg_b1_magara.jpg',
    'assets/story/bg_b1_kopru.jpg',
  ];

  final HeroEntry hero;
  final String background;

  @override
  State<PreviewAdScreen> createState() => _PreviewAdScreenState();
}

class _PreviewAdScreenState extends State<PreviewAdScreen>
    with SingleTickerProviderStateMixin {
  // Uygulama arka plandayken durur: süre ancak izlenirken işler.
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: PreviewAdScreen.length,
    animationBehavior: AnimationBehavior.preserve,
  )..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _close() => Navigator.of(context).pop(_c.isCompleted);

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _close();
    },
    child: Scaffold(
      backgroundColor: Colors.black,
      body: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => _frame(context),
      ),
    ),
  );

  Widget _frame(BuildContext context) {
    final t = _c.value * 3;
    final i = min(2, t.floor());
    final local = t - i;
    final tier = i + 1;
    final names = widget.hero.tierNames;
    final left = (PreviewAdScreen.length.inSeconds * (1 - _c.value)).ceil();
    // Kademe değişirken beyaz parlama, ardından yeni görsel belirir.
    final flash = i == 0 ? 0.0 : (1 - local * 12).clamp(0.0, 1.0);
    final show = (local * 8).clamp(0.0, 1.0);
    return Stack(
      fit: StackFit.expand,
      children: [
        Transform.scale(
          scale: 1.08 + 0.22 * _c.value,
          alignment: Alignment(-0.6 + 1.2 * _c.value, 0),
          child: Image.asset(
            widget.background,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x99000000), Color(0x22000000), Color(0xDD000000)],
              stops: [0, 0.4, 0.85],
            ),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 60, 20, 20),
            child: Column(
              children: [
                Expanded(
                  child: Opacity(
                    opacity: show,
                    child: Transform.translate(
                      offset: Offset(0, sin(_c.value * 40) * 5),
                      child: Transform.scale(
                        scale: 0.86 + 0.14 * local,
                        child: Image.asset(
                          widget.hero.art(tier)!,
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) => const SizedBox.shrink(),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  names == null ? '' : names[i],
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: KamFonts.title,
                    fontWeight: FontWeight.w700,
                    fontSize: 26,
                    color: KamColors.gold,
                  ),
                ),
                Text(
                  tx('$tier. kademe', 'Tier $tier'),
                  style: const TextStyle(fontSize: 14, color: KamColors.bone),
                ),
                const SizedBox(height: 10),
                const Text(
                  "Kam: Kut'un Doğuşu",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: KamFonts.title,
                    fontSize: 15,
                    color: KamColors.boneDim,
                  ),
                ),
                const SizedBox(height: 14),
                // Yer hep ayrılı: düğme gelince görüntü zıplamaz.
                SizedBox(
                  height: 60,
                  child: _c.isCompleted
                      ? Center(
                          child: KamButton(
                            label: tx('Ödülü al', 'Claim reward'),
                            onPressed: _close,
                          ),
                        )
                      : null,
                ),
              ],
            ),
          ),
        ),
        if (flash > 0)
          IgnorePointer(
            child: ColoredBox(color: Colors.white.withValues(alpha: flash)),
          ),
        SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Row(
                children: [
                  KamCloseButton(
                    tooltip: tx('Reklamı kapat', 'Close ad'),
                    onPressed: _close,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      tx('Deneme reklamı', 'Test ad'),
                      style: const TextStyle(
                        fontSize: 13,
                        color: KamColors.bone,
                      ),
                    ),
                  ),
                  if (left > 0)
                    Text(
                      tx('$left sn', '${left}s'),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: KamColors.gold,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
