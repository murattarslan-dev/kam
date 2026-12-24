import 'dart:async';

import 'package:flutter/gestures.dart' show HitTestTarget;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'ambience.dart';
import 'music.dart';
import 'sfx.dart';

/// Uygulamanın her yerinde tıklama sesi (Murat 17 Ara: "her tıklanabilir
/// yer ses versin").
///
/// Kökte bir dinleyici dokunuşları izler. Parmak kalkınca (kaydırma değil,
/// kısa dokunuş) o noktada ekranda tıklanabilir bir öğe var mı diye bakar:
/// dokunma işleyicisi olan her GestureDetector, InkWell ve Malzeme düğmesi
/// sayılır; işleyicisi null olan (pasif) düğmeler sayılmaz. Öğe kendi
/// sesini çaldıysa (kart seçimi, sayfa geçişi vb.) ikinci ses çalınmaz.
/// Sessiz kalması gereken dokunma alanları (hikayede satır geçme) [QuietTap]
/// ile sarılır.
class TapSounds extends StatefulWidget {
  const TapSounds({super.key, required this.child});

  final Widget child;

  @override
  State<TapSounds> createState() => _TapSoundsState();
}

class _TapSoundsState extends State<TapSounds> {
  final Map<int, (Offset, Duration)> _downs = {};

  static const _slop = 18.0;
  static const _maxPress = Duration(milliseconds: 600);

  void _down(PointerDownEvent e) {
    _downs[e.pointer] = (e.position, e.timeStamp);
    // Tarayıcı sesi ilk dokunuşa dek açmaz.
    Music.instance.unlock();
    Sfx.instance.unlock();
    Ambience.instance.unlock();
  }

  void _up(PointerUpEvent e) {
    final d = _downs.remove(e.pointer);
    if (d == null) return;
    final (pos, t) = d;
    if ((e.position - pos).distance > _slop) return;
    if (e.timeStamp - t > _maxPress) return;
    if (!_isTappable(e.position, e.viewId)) return;
    // Öğenin kendi onTap'i bu olaydan SONRA (jest alanında) çalışır; kendi
    // sesini çaldıysa ikinci sesi çalma.
    final before = Sfx.instance.lastPlayed;
    Timer(const Duration(milliseconds: 30), () {
      if (Sfx.instance.lastPlayed != before) return;
      Sfx.instance.play(SfxSound.tiklama);
    });
  }

  bool _isTappable(Offset position, int viewId) {
    final result = HitTestResult();
    WidgetsBinding.instance.hitTestInView(result, position, viewId);
    final path = result.path.map((e) => e.target).toList();
    for (var i = 0; i < path.length; i++) {
      if (!_tappable(path[i])) continue;
      // Bu işleyiciden sonraki ilk tıklanabilire dek bir QuietTap varsa sus.
      for (var j = i + 1; j < path.length; j++) {
        final a = path[j];
        if (a is _RenderQuietTap) return false;
        if (_tappable(a)) break;
      }
      return true;
    }
    return false;
  }

  /// GestureDetector (onTap) ya da InkWell/Malzeme düğmesi (Semantics onTap).
  static bool _tappable(HitTestTarget t) =>
      (t is RenderSemanticsGestureHandler && t.onTap != null) ||
      (t is RenderSemanticsAnnotations && t.properties.onTap != null);

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: _down,
    onPointerUp: _up,
    onPointerCancel: (e) => _downs.remove(e.pointer),
    child: widget.child,
  );
}

/// İçindeki dokunma alanı tıklama sesi çalmaz (ör. hikayede ekrana dokunup
/// satır geçmek). İçindeki düğmeler yine ses verir.
class QuietTap extends SingleChildRenderObjectWidget {
  const QuietTap({super.key, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderQuietTap();
}

class _RenderQuietTap extends RenderProxyBox {}
