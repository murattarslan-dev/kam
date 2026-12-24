/// Genel savaş gücü değişince ekranın ortasında farkı gösterir (Murat 20
/// Ara): artış yeşil ve yükselerek, düşüş kırmızı ve alçalarak kaybolur.
///
/// Uygulamanın en üstünde (bütün sayfaların üzerinde) durur; güç telefonda
/// [accountWarPower] ile hesaplanır. Bir işlem birden çok kaydı değiştirebilir
/// (savaş sonu: XP, kam, parça), bu yüzden değişiklikler kısa bir süre
/// toplanıp net fark bir kez gösterilir.
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../heroes/hero_catalog.dart';
import '../heroes/hero_progress.dart';
import '../server/game_server.dart';
import '../theme.dart';

class PowerDeltaLayer extends StatefulWidget {
  const PowerDeltaLayer({super.key, required this.child});

  final Widget child;

  /// Değişikliklerin toplandığı süre.
  static const gather = Duration(milliseconds: 400);

  /// Yazının ekranda kalma süresi.
  static const show = Duration(milliseconds: 1700);

  @override
  State<PowerDeltaLayer> createState() => _PowerDeltaLayerState();
}

class _PowerDeltaLayerState extends State<PowerDeltaLayer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: PowerDeltaLayer.show,
  );
  int? _base;
  Timer? _timer;
  int _delta = 0;
  bool _disposed = false;

  @override
  void initState() {
    super.initState();
    // Kayıtlar yüklenirken güç sıfırdan yükselir; o artış gösterilmez.
    // Taban yükleme bitince alınır, dinleme ondan sonra başlar.
    HeroProgress.loadAll().then((_) {
      if (_disposed) return;
      HeroProgress.listenable.addListener(_changed);
      _changed();
    });
  }

  void _changed() {
    // Açılışta ya da hesap değişince gelen veri oyuncunun kazancı değildir:
    // yalnız taban olur.
    if (!GameServer.instance.ready) {
      _timer?.cancel();
      _timer = null;
      _base = null;
      return;
    }
    if (_base == null) {
      _base = accountWarPower();
      return;
    }
    // Can dolumu gibi sık bildirimler zamanlayıcıyı sürekli ertelemesin:
    // ilk bildirimden sonra bir kez ölçülür.
    _timer ??= Timer(PowerDeltaLayer.gather, _measure);
  }

  void _measure() {
    _timer = null;
    final base = _base;
    if (base == null || _disposed) return;
    final now = accountWarPower();
    if (now == base) return;
    _base = now;
    setState(() => _delta = now - base);
    _anim.forward(from: 0);
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    HeroProgress.listenable.removeListener(_changed);
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _anim,
              builder: (context, _) {
                if (_delta == 0 || !_anim.isAnimating) {
                  return const SizedBox.shrink();
                }
                return _DeltaText(delta: _delta, t: _anim.value);
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _DeltaText extends StatelessWidget {
  const _DeltaText({required this.delta, required this.t});

  final int delta;

  /// 0-1 animasyon ilerlemesi.
  final double t;

  static const _up = Color(0xFF6FD08C);
  static const _down = Color(0xFFE5534B);

  @override
  Widget build(BuildContext context) {
    final gain = delta > 0;
    // Kısa bir büyüyerek beliriş, sonra kayarak ve solarak kaybolma.
    final pop = Curves.easeOutBack.transform((t / 0.18).clamp(0.0, 1.0));
    final fade = t < 0.55
        ? 1.0
        : 1 - Curves.easeIn.transform((t - 0.55) / 0.45);
    final shift = Curves.easeOut.transform(t) * 90 * (gain ? -1 : 1);
    final color = gain ? _up : _down;
    final text = '${gain ? '+' : '−'}${kamNum(delta.abs())}';
    return Center(
      child: Transform.translate(
        offset: Offset(0, shift),
        child: Opacity(
          opacity: fade.clamp(0.0, 1.0),
          child: Transform.scale(
            scale: 0.6 + 0.4 * pop,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  gain
                      ? Icons.arrow_upward_rounded
                      : Icons.arrow_downward_rounded,
                  color: color,
                  size: 34,
                  shadows: const [Shadow(color: Colors.black, blurRadius: 8)],
                ),
                const SizedBox(width: 4),
                Text(
                  text,
                  style: TextStyle(
                    fontFamily: KamFonts.title,
                    fontWeight: FontWeight.w700,
                    fontSize: 38,
                    color: color,
                    decoration: TextDecoration.none,
                    shadows: const [
                      Shadow(color: Colors.black, blurRadius: 10),
                      Shadow(color: Colors.black, blurRadius: 3),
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
