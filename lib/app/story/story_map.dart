import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../audio/sfx.dart';
import '../l10n/gen/app_localizations.dart';
import '../theme.dart';
import '../ui_assets.dart';
import '../widgets/kam_widgets.dart';
import '../widgets/nine_slice.dart';
import 'chapter_script.dart';
import 'story_map_data.dart';
import 'story_player.dart';
import 'story_progress.dart';
import '../research/research_screen.dart';
import '../l10n/tx.dart';
import '../widgets/parchment.dart';

/// Ana sayfanın hikaye haritası.
///
/// Büyük harita parmakla kaydırılır. Oynanan bölümler tikli, sıradaki bölüm
/// köz rengiyle parlar, gelecek bölümler sis altındadır ve görünmez. Ekranda
/// olmayan OYNANABİLİR pinler (sıradaki bölüm, açık yan hikayeler) kenarda
/// yön okuyla durur; dokununca harita oraya kayar.
class StoryMap extends StatefulWidget {
  const StoryMap({
    super.key,
    this.indicatorArea,
    this.indicatorPadding = EdgeInsets.zero,
  });

  /// Kenar oklarının durabileceği bölgeyi gösteren widget'ın anahtarı (ana
  /// sayfada üst çubukla alt menü arası). Verilmezse haritanın tamamı.
  final GlobalKey? indicatorArea;

  /// Bölgenin içinde ayrıca boş bırakılacak pay (ör. kenar ikonları).
  final EdgeInsets indicatorPadding;

  @override
  State<StoryMap> createState() => _StoryMapState();
}

class _StoryMapState extends State<StoryMap> with TickerProviderStateMixin {
  final _controller = TransformationController();
  final _progress = StoryProgress.instance;
  late final AnimationController _pan = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 550),
  );
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat(reverse: true);
  Animation<Matrix4>? _panAnim;

  Size _viewport = Size.zero;
  Size _map = Size.zero;

  /// Üst çubukla alt kısım (Devam et, sohbet şeridi, alt menü) arasındaki
  /// açık bölge; pinler bunun dışında çubukların arkasında kalır.
  Rect? _visible;

  /// Kenar oklarının durduğu bölge (açık bölge eksi kenar ikonları payı).
  Rect? _area;

  @override
  void initState() {
    super.initState();
    _progress.addListener(_onProgress);
    _pan.addListener(() {
      final a = _panAnim;
      if (a != null) _controller.value = a.value;
    });
    _FogTexture.load();
    _progress.load();
  }

  @override
  void dispose() {
    _progress.removeListener(_onProgress);
    _pan.dispose();
    _pulse.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _onProgress() {
    if (!mounted) return;
    setState(() {});
    final target = _progress.current?.pos;
    if (target != null) _centerOn(target, animate: true);
  }

  /// Haritanın ekrandaki yerleşimi: genişlik ekranın ~2,6 katı (Murat:
  /// "görece büyük harita"), yükseklik görsel oranından (3:4); ekranı her
  /// zaman doldurur.
  Size _mapSizeFor(Size v) {
    var w = math.max(v.width * 2.6, v.height * 0.9);
    if (w > 2400) w = math.max(2400, v.width * 1.15);
    w = math.max(w, math.max(v.width, v.height * 0.75));
    return Size(w, w * 4 / 3);
  }

  Rect get _open => _visible ?? Offset.zero & _viewport;

  /// Harita, kenarları açık bölgenin kenarına gelene kadar kayabilir; böylece
  /// en üstteki ya da en alttaki pin de çubukların arkasından çıkar.
  EdgeInsets get _margin => EdgeInsets.fromLTRB(
    0,
    _open.top,
    0,
    math.max(0, _viewport.height - _open.bottom),
  );

  Matrix4 _matrixCentering(Offset rel) {
    final open = _open;
    final p = Offset(rel.dx * _map.width, rel.dy * _map.height);
    final tx = (open.center.dx - p.dx).clamp(_viewport.width - _map.width, 0.0);
    final double ty = (open.center.dy - p.dy).clamp(
      math.min(open.bottom - _map.height, open.top),
      open.top,
    );
    return Matrix4.translationValues(tx, ty, 0);
  }

  void _centerOn(Offset rel, {bool animate = false}) {
    if (_map == Size.zero) return;
    final m = _matrixCentering(rel);
    if (!animate) {
      _controller.value = m;
      return;
    }
    _panAnim = Matrix4Tween(
      begin: _controller.value,
      end: m,
    ).animate(CurvedAnimation(parent: _pan, curve: Curves.easeInOutCubic));
    _pan.forward(from: 0);
  }

  void _measureArea() {
    final key = widget.indicatorArea;
    final me = context.findRenderObject() as RenderBox?;
    final other = key?.currentContext?.findRenderObject() as RenderBox?;
    Rect? r;
    if (me != null && other != null && me.attached && other.attached) {
      final o = me.globalToLocal(other.localToGlobal(Offset.zero));
      r = o & other.size;
    }
    final visible = r;
    var area = r == null ? null : widget.indicatorPadding.deflateRect(r);
    if (area != null && (area.width < 80 || area.height < 80)) area = visible;
    if (visible != _visible || area != _area) {
      final first = _visible == null && visible != null;
      setState(() {
        _visible = visible;
        _area = area;
      });
      // İlk ölçümde sıradaki bölüm açık bölgenin ortasına gelsin.
      if (first) _centerOn(_focusTarget);
    }
  }

  Offset get _focusTarget => _progress.current?.pos ?? const Offset(0.5, 0.5);

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _measureArea();
    });
    return LayoutBuilder(
      builder: (context, c) {
        final v = Size(c.maxWidth, c.maxHeight);
        if (v != _viewport) {
          _viewport = v;
          _map = _mapSizeFor(v);
          _controller.value = _matrixCentering(_focusTarget);
        }
        return Stack(
          fit: StackFit.expand,
          children: [
            InteractiveViewer(
              transformationController: _controller,
              constrained: false,
              scaleEnabled: false,
              minScale: 1,
              maxScale: 1,
              boundaryMargin: _margin,
              onInteractionStart: (_) => _pan.stop(),
              child: _MapContent(
                size: _map,
                progress: _progress,
                pulse: _pulse,
              ),
            ),
            Positioned.fill(
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, _) => _EdgeIndicators(
                  matrix: _controller.value,
                  map: _map,
                  visible: _open,
                  area: _area ?? _open,
                  progress: _progress,
                  onTap: (rel) => _centerOn(rel, animate: true),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Haritanın kendisi: görsel, sis, yol, pinler.
class _MapContent extends StatelessWidget {
  const _MapContent({
    required this.size,
    required this.progress,
    required this.pulse,
  });

  final Size size;
  final StoryProgress progress;
  final Animation<double> pulse;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final cur = progress.current;
    Offset at(Offset rel) => Offset(rel.dx * size.width, rel.dy * size.height);
    final pins = <Widget>[];
    for (var i = 0; i < progress.done; i++) {
      final c = storyChapters[i];
      pins.add(
        _place(
          at(c.pos),
          36,
          _DonePin(
            label: '${c.badge(l)} ${c.title(l)}',
            onTap: () => showChapterSheet(context, c, done: true),
          ),
        ),
      );
    }
    for (final s in sideStories) {
      // Yalnız sıradaki bölümün pini; geçilenler ve yol gösterilmez.
      final pos = progress.sidePin(s);
      if (pos == null) continue;
      pins.add(
        _place(
          at(pos),
          58,
          _SidePin(story: s, onTap: () => showSideStorySheet(context, s)),
        ),
      );
    }
    // Hayat Ağacı (Murat 20 Ara): hikaye bitince haritanın ortasında belirir.
    if (progress.finished) {
      pins.add(
        _place(
          at(const Offset(0.5, 0.5)),
          130,
          _TreePin(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const ResearchScreen()),
            ),
          ),
        ),
      );
    }
    if (cur != null) {
      pins.add(
        _place(
          at(cur.pos),
          150,
          _CurrentPin(
            chapter: cur,
            pulse: pulse,
            onTap: () => showChapterSheet(context, cur, done: false),
          ),
          dy: 22,
        ),
      );
    }
    return SizedBox.fromSize(
      size: size,
      child: Stack(
        children: [
          Positioned.fill(
            child: AssetOr(
              UiAsset.storyMap,
              fit: BoxFit.fill,
              fallback: const ColoredBox(color: Color(0xFF4A3A28)),
            ),
          ),
          if (!progress.finished)
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _FogPainter(
                    reveals: _reveals(),
                    route: _route(),
                    version: _FogTexture.version,
                  ),
                ),
              ),
            ),
          Positioned.fill(child: CustomPaint(painter: _RoadPainter(_route()))),
          ...pins,
        ],
      ),
    );
  }

  /// Oynanan yol: ilk bölümden sıradakine (bittiyse sonuna) kadar.
  List<Offset> _route() {
    final last = progress.finished ? storyChapters.length - 1 : progress.done;
    final pts = <Offset>[];
    for (var i = 0; i <= last; i++) {
      final c = storyChapters[i];
      pts.add(Offset(c.x * size.width, c.y * size.height));
      if (i < last) {
        for (final w in c.waypoints) {
          pts.add(Offset(w.dx * size.width, w.dy * size.height));
        }
      }
    }
    return pts;
  }

  List<Offset> _reveals() => [
    for (var i = 0; i <= progress.done && i < storyChapters.length; i++)
      Offset(storyChapters[i].x * size.width, storyChapters[i].y * size.height),
    for (final s in sideStories)
      if (progress.sidePin(s) case final p?)
        Offset(p.dx * size.width, p.dy * size.height),
  ];

  Widget _place(Offset p, double box, Widget child, {double dy = 0}) =>
      Positioned(
        left: p.dx - box / 2,
        top: p.dy - box / 2 + dy,
        width: box,
        height: box + dy * 2,
        child: child,
      );
}

/// Haritanın ortasındaki Hayat Ağacı; dokununca araştırma ekranı.
class _TreePin extends StatelessWidget {
  const _TreePin({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = tx('Hayat Ağacı', 'Tree of Life');
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: () {
          Sfx.instance.play(SfxSound.tiklama);
          onTap();
        },
        child: Column(
          children: [
            Expanded(
              child: UiAssets.instance.has(UiAsset.lifeTree)
                  ? Image.asset(UiAsset.lifeTree.path, fit: BoxFit.contain)
                  : CustomPaint(
                      size: Size.infinite,
                      painter: LifeTreePainter(),
                    ),
            ),
            _PinLabel(label),
          ],
        ),
      ),
    );
  }
}

/// Pin madalyonu: Murat'ın bronz halkası (side_button), içinde altın
/// Cinzel yazı; görsel yoksa kilim kırmızısı daire.
class _Medallion extends StatelessWidget {
  const _Medallion({required this.size, this.text, this.icon});

  final double size;
  final String? text;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final inner = icon != null
        ? Icon(icon, size: size * 0.42, color: KamColors.gold)
        : FittedBox(
            child: Padding(
              padding: EdgeInsets.all(size * 0.08),
              child: Text(
                text ?? '',
                style: const TextStyle(
                  fontFamily: KamFonts.title,
                  fontWeight: FontWeight.w900,
                  fontSize: 18,
                  color: KamColors.gold,
                  shadows: [Shadow(color: Color(0xEE000000), blurRadius: 4)],
                ),
              ),
            ),
          );
    final has = UiAssets.instance.has(UiAsset.sideButton);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: has ? null : KamColors.kilimRed,
        border: has ? null : Border.all(color: KamColors.gold, width: 3),
        boxShadow: const [BoxShadow(color: Color(0xAA000000), blurRadius: 8)],
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (has) Image.asset(UiAsset.sideButton.path, cacheWidth: 256),
          Padding(
            padding: EdgeInsets.all(size * 0.2),
            child: Center(child: inner),
          ),
        ],
      ),
    );
  }
}

/// Pin adı: Murat'ın kırlangıç kuyruklu kırmızı deri etiketi (9-slice).
class _PinLabel extends StatelessWidget {
  const _PinLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final label = Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textScaler: TextScaler.noScaling,
      style: const TextStyle(
        fontFamily: KamFonts.title,
        fontWeight: FontWeight.w700,
        fontSize: 12.5,
        letterSpacing: 0.5,
        color: KamColors.bone,
        shadows: [Shadow(color: Color(0xCC000000), blurRadius: 3)],
      ),
    );
    if (!UiAssets.instance.has(UiAsset.namePlate)) {
      return Container(
        constraints: const BoxConstraints(maxWidth: 170),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(
          color: KamColors.kilimRed,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: KamColors.bronze, width: 1.5),
        ),
        child: label,
      );
    }
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 190),
      child: SizedBox(
        height: 28,
        child: NineSlice(
          UiAsset.namePlate,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 0, 22, 2),
            child: Center(widthFactor: 1, child: label),
          ),
        ),
      ),
    );
  }
}

class _DonePin extends StatelessWidget {
  const _DonePin({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    child: GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: const Center(child: _Medallion(size: 32, icon: Icons.check)),
    ),
  );
}

class _CurrentPin extends StatelessWidget {
  const _CurrentPin({
    required this.chapter,
    required this.pulse,
    required this.onTap,
  });

  final StoryChapter chapter;
  final Animation<double> pulse;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    return Semantics(
      button: true,
      label: '${chapter.badge(l)} ${chapter.title(l)}',
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.translucent,
        child: Column(
          children: [
            SizedBox(
              width: 104,
              height: 104,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  AnimatedBuilder(
                    animation: pulse,
                    builder: (context, _) => Container(
                      width: 70 + 30 * pulse.value,
                      height: 70 + 30 * pulse.value,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            KamColors.ember.withValues(
                              alpha: 0.75 - 0.35 * pulse.value,
                            ),
                            KamColors.ember.withValues(alpha: 0),
                          ],
                        ),
                      ),
                    ),
                  ),
                  _Medallion(size: 56, text: chapter.badge(l)),
                ],
              ),
            ),
            Transform.translate(
              offset: const Offset(0, -22),
              child: _PinLabel(chapter.title(l)),
            ),
          ],
        ),
      ),
    );
  }
}

const _spiritBlue = Color(0xFF7FD0E8);

class _SidePin extends StatelessWidget {
  const _SidePin({required this.story, required this.onTap});

  final SideStory story;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: L.of(context).sideStoryOf(story.hero(L.of(context))),
    child: GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Center(child: _Diamond(story: story, size: 40)),
    ),
  );
}

/// Yan hikaye pini: portreli baklava ve köz noktası.
class _Diamond extends StatelessWidget {
  const _Diamond({required this.story, required this.size});

  final SideStory story;
  final double size;

  @override
  Widget build(BuildContext context) {
    final box = size * 1.42;
    final frame = UiAssets.instance.has(UiAsset.portraitFrame);
    return SizedBox(
      width: box,
      height: box,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Ruh ışığı: yan hikaye pini ana pinden ayrılsın.
          Container(
            width: box,
            height: box,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  _spiritBlue.withValues(alpha: 0.55),
                  _spiritBlue.withValues(alpha: 0),
                ],
              ),
            ),
          ),
          SizedBox.square(
            dimension: size * 1.1,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Padding(
                  padding: EdgeInsets.all(size * 0.14),
                  child: ClipRect(
                    child: AssetOr(
                      story.portrait,
                      fit: BoxFit.cover,
                      fallback: const ColoredBox(
                        color: KamColors.leatherDeep,
                        child: Icon(Icons.pets, color: KamColors.bone),
                      ),
                    ),
                  ),
                ),
                if (frame)
                  Image.asset(UiAsset.portraitFrame.path, cacheWidth: 200)
                else
                  DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border.all(color: _spiritBlue, width: 3),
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

/// Ekranda olmayan oynanabilir pinler için kenar okları.
class _EdgeIndicators extends StatelessWidget {
  const _EdgeIndicators({
    required this.matrix,
    required this.map,
    required this.visible,
    required this.area,
    required this.progress,
    required this.onTap,
  });

  final Matrix4 matrix;
  final Size map;

  /// Pinin görünür sayıldığı bölge (çubukların arası).
  final Rect visible;

  /// Okların durduğu bölge.
  final Rect area;
  final StoryProgress progress;
  final ValueChanged<Offset> onTap;

  static const _r = 26.0;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final targets = <(Offset, Widget, String)>[];
    final cur = progress.current;
    if (cur != null) {
      targets.add((
        cur.pos,
        _badge(cur.badge(l)),
        '${cur.badge(l)} ${cur.title(l)}',
      ));
    }
    for (final s in sideStories) {
      final pos = progress.sidePin(s);
      if (pos == null) continue;
      targets.add((
        pos,
        _Diamond(story: s, size: 30),
        l.sideStoryOf(s.hero(l)),
      ));
    }
    final box = area.deflate(_r + 6);
    if (box.width <= 0 || box.height <= 0) return const SizedBox.shrink();
    final placed = <Offset>[];
    final children = <Widget>[];
    for (final (rel, icon, label) in targets) {
      final p = MatrixUtils.transformPoint(
        matrix,
        Offset(rel.dx * map.width, rel.dy * map.height),
      );
      // Pin çubukların arkasındaysa da ekranda sayılmaz, ok çıkar.
      if (visible.deflate(18).contains(p)) continue;
      final c = box.center;
      final d = p - c;
      final kx = d.dx == 0 ? double.infinity : (box.width / 2) / d.dx.abs();
      final ky = d.dy == 0 ? double.infinity : (box.height / 2) / d.dy.abs();
      final k = math.min(kx, ky);
      var e = c + d * k;
      for (final q in placed) {
        if ((q - e).distance < _r * 2.3) {
          e = kx < ky
              ? Offset(e.dx, (e.dy + _r * 2.4).clamp(box.top, box.bottom))
              : Offset((e.dx - _r * 2.4).clamp(box.left, box.right), e.dy);
        }
      }
      placed.add(e);
      children.add(
        Positioned(
          left: e.dx - _r,
          top: e.dy - _r,
          width: _r * 2,
          height: _r * 2,
          child: Semantics(
            button: true,
            label: label,
            child: GestureDetector(
              onTap: () => onTap(rel),
              child: CustomPaint(
                painter: _ArrowPainter(d.direction),
                child: Center(child: icon),
              ),
            ),
          ),
        ),
      );
    }
    return Stack(children: children);
  }

  Widget _badge(String text) => _Medallion(size: 42, text: text);
}

class _ArrowPainter extends CustomPainter {
  _ArrowPainter(this.angle);

  final double angle;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    canvas
      ..save()
      ..translate(c.dx, c.dy)
      ..rotate(angle);
    final r = size.width / 2;
    final path = Path()
      ..moveTo(r + 9, 0)
      ..lineTo(r - 4, -10)
      ..lineTo(r - 4, 10)
      ..close();
    canvas
      ..drawPath(
        path,
        Paint()
          ..color = const Color(0xAA000000)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
      )
      ..drawPath(path, Paint()..color = KamColors.gold)
      ..restore();
  }

  @override
  bool shouldRepaint(_ArrowPainter old) => old.angle != angle;
}

/// Oynanan yol: kesik altın noktalar, altında koyu gölge.
class _RoadPainter extends CustomPainter {
  _RoadPainter(this.points);

  final List<Offset> points;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    final path = _smooth(points);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7
        ..strokeCap = StrokeCap.round
        ..color = const Color(0x732B1B11),
    );
    final dot = Paint()..color = KamColors.gold;
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 11) {
        final t = m.getTangentForOffset(d);
        if (t != null) canvas.drawCircle(t.position, 2.1, dot);
      }
    }
  }

  @override
  bool shouldRepaint(_RoadPainter old) => !_same(old.points, points);
}

bool _same(List<Offset> a, List<Offset> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// Catmull-Rom eğrisi: yol pinlerden yumuşakça geçer.
Path _smooth(List<Offset> p) {
  final path = Path()..moveTo(p[0].dx, p[0].dy);
  for (var i = 0; i < p.length - 1; i++) {
    final p0 = i > 0 ? p[i - 1] : p[i];
    final p1 = p[i];
    final p2 = p[i + 1];
    final p3 = i + 2 < p.length ? p[i + 2] : p2;
    final c1 = p1 + (p2 - p0) / 6;
    final c2 = p2 - (p3 - p1) / 6;
    path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, p2.dx, p2.dy);
  }
  return path;
}

/// Sis dokusu (döşenebilir), bir kez yüklenir.
abstract final class _FogTexture {
  static ui.Image? image;
  static int version = 0;
  static bool _loading = false;

  static Future<void> load() async {
    if (image != null || _loading) return;
    if (!UiAssets.instance.has(UiAsset.mapFog)) return;
    _loading = true;
    try {
      final data = await rootBundle.load(UiAsset.mapFog.path);
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      image = (await codec.getNextFrame()).image;
      version++;
      _repaint.value = version;
    } catch (_) {
      // Doku yoksa düz sis çizilir.
    } finally {
      _loading = false;
    }
  }

  static final _repaint = ValueNotifier<int>(0);
}

/// Sis: haritayı örter; oynanan bölümlerin, sıradaki bölümün ve açık yan
/// hikayelerin çevresi ile aralarındaki yol açılır.
class _FogPainter extends CustomPainter {
  _FogPainter({
    required this.reveals,
    required this.route,
    required this.version,
  }) : super(repaint: _FogTexture._repaint);

  final List<Offset> reveals;
  final List<Offset> route;
  final int version;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.saveLayer(rect, Paint());
    final img = _FogTexture.image;
    if (img != null) {
      // Doku harita genişliğinin ~yarısı kadar döşenir.
      final s = (size.width / 2) / img.width;
      canvas.drawRect(
        rect,
        Paint()
          ..shader = ImageShader(
            img,
            TileMode.repeated,
            TileMode.repeated,
            Matrix4.diagonal3Values(s, s, 1).storage,
          ),
      );
    } else {
      canvas.drawRect(rect, Paint()..color = const Color(0xEE2C231E));
    }
    final r = size.width * 0.12;
    final clear = Paint()..blendMode = BlendMode.dstOut;
    if (route.length >= 2) {
      canvas.drawPath(
        _smooth(route),
        Paint()
          ..blendMode = BlendMode.dstOut
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = r * 1.1
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.35),
      );
    }
    for (final p in reveals) {
      clear.shader = ui.Gradient.radial(
        p,
        r * 1.5,
        const [Color(0xFF000000), Color(0xFF000000), Color(0x00000000)],
        const [0, 0.45, 1],
      );
      canvas.drawCircle(p, r * 1.5, clear);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_FogPainter old) =>
      old.version != version ||
      !_same(old.reveals, reveals) ||
      !_same(old.route, route);
}

/// Bölüm kartı: başlık, kitap, Oyna / Yeniden oyna.
Future<void> showChapterSheet(
  BuildContext context,
  StoryChapter c, {
  required bool done,
}) {
  final l = L.of(context);
  return _sheet(
    context,
    title: '${c.badge(l)} · ${c.title(l)}',
    subtitle: done ? '${c.bookTitle(l)} · ${l.chapterDone}' : c.bookTitle(l),
    button: done ? l.replayChapter : l.playChapter,
    onPlay: (navContext) => playChapter(navContext, c),
  );
}

/// Bölümün metni varsa oynatıcıyı açar; bitirilirse (ve sıradaki bölümse)
/// ilerlemeyi kaydeder. Metni yoksa "yakında" der. Bölüm sonunda "Sonraki
/// bölüm"e dokunulursa sıradaki bölüm hemen açılır (Murat 20 Ara).
Future<void> playChapter(BuildContext context, StoryChapter c) async {
  final messenger = ScaffoldMessenger.of(context);
  final l = L.of(context);
  var chapter = c;
  var script = await ChapterScript.load(chapter.id);
  if (!context.mounted) return;
  if (script == null) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(parchmentSnack(l.chapterMissing));
    return;
  }
  while (script != null && context.mounted) {
    final index = storyChapters.indexOf(chapter);
    final next = index + 1 < storyChapters.length
        ? storyChapters[index + 1]
        : null;
    final nextScript = next == null ? null : await ChapterScript.load(next.id);
    if (!context.mounted) return;
    final end = await StoryPlayer.open(
      context,
      script,
      hasNext: nextScript != null,
    );
    if (end == StoryEnd.closed) return;
    final progress = StoryProgress.instance;
    if (index == progress.done) {
      // İlerleme ve ilk bitiriş akçesi sunucuda (denge tablosu, Murat 19 Ara).
      await progress.finishChapter(index);
    }
    if (end != StoryEnd.next || next == null) return;
    chapter = next;
    script = nextScript;
  }
}

Future<void> showSideStorySheet(BuildContext context, SideStory s) {
  final l = L.of(context);
  final n = StoryProgress.instance.sideDone(s) + 1;
  return _sheet(
    context,
    title: l.sideStoryOf(s.hero(l)),
    subtitle: l.sideEpisode(n, s.episodes.length),
    button: l.playChapter,
  );
}

Future<void> _sheet(
  BuildContext context, {
  required String title,
  required String subtitle,
  required String button,
  void Function(BuildContext context)? onPlay,
}) {
  final messenger = ScaffoldMessenger.of(context);
  final soon = L.of(context).storyComingSoon;
  Sfx.instance.play(SfxSound.parsomenAc);
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (sheet) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: ParchmentBox(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: KamFonts.title,
                  fontWeight: FontWeight.w700,
                  fontSize: 18,
                  color: KamColors.ink,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(color: KamColors.inkDim),
              ),
              const SizedBox(height: 14),
              KamButton(
                label: button,
                icon: Icons.play_arrow_rounded,
                asset: UiAsset.iconPlay,
                onPressed: () {
                  Navigator.of(sheet).pop();
                  if (onPlay != null) {
                    onPlay(context);
                    return;
                  }
                  messenger
                    ..hideCurrentSnackBar()
                    ..showSnackBar(parchmentSnack(soon));
                },
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
