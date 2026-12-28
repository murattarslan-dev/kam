import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:kam_core/kam_core.dart' show Loot, chapterLoot, sideLoot;
import 'package:kam_engine/kam_engine.dart' show Battle;

import '../audio/sfx.dart';
import '../l10n/gen/app_localizations.dart';
import '../theme.dart';
import '../server/battle_room.dart';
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
import '../widgets/reward_tile.dart';
import '../screens/market_panel.dart' show TradeItemIcon, tradeItemName;
import '../analytics/play_log.dart';

/// Ana sayfanın hikaye haritası.
///
/// Büyük harita parmakla kaydırılır. Oynanan bölümler tikli, sıradaki bölüm
/// köz rengiyle parlar; gelecek bölümlerin pini, yolu ve yer simgesi hiç
/// çizilmez (Murat 21 Ara: sis yok). Her sezonun yolu kendi renginde. Ekranda
/// olmayan OYNANABİLİR pinler (sıradaki bölüm, açık yan hikayeler) kenarda
/// yön okuyla durur; dokununca harita oraya kayar.
class StoryMap extends StatefulWidget {
  const StoryMap({
    super.key,
    this.indicatorArea,
    this.indicatorPadding = EdgeInsets.zero,
    this.covers = const [],
  });

  /// Kenar oklarının durabileceği bölgeyi gösteren widget'ın anahtarı (ana
  /// sayfada üst çubukla alt menü arası). Verilmezse haritanın tamamı.
  final GlobalKey? indicatorArea;

  /// Bölgenin içinde ayrıca boş bırakılacak pay (ör. kenar ikonları).
  final EdgeInsets indicatorPadding;

  /// Haritanın üstünde duran düğmeler: altlarında kalan oynanabilir pin
  /// görünmez sayılır ve kenar oku çıkar.
  final List<GlobalKey> covers;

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

  List<Rect> _covers = const [];

  @override
  void initState() {
    super.initState();
    _progress.addListener(_onProgress);
    _pan.addListener(() {
      final a = _panAnim;
      if (a != null) _controller.value = a.value;
    });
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

  Rect? _rectOf(GlobalKey? key) {
    final me = context.findRenderObject() as RenderBox?;
    final other = key?.currentContext?.findRenderObject() as RenderBox?;
    if (me == null || other == null || !me.attached || !other.attached) {
      return null;
    }
    return me.globalToLocal(other.localToGlobal(Offset.zero)) & other.size;
  }

  void _measureArea() {
    final r = _rectOf(widget.indicatorArea);
    final covers = [for (final k in widget.covers) ?_rectOf(k)];
    final visible = r;
    var area = r == null ? null : widget.indicatorPadding.deflateRect(r);
    if (area != null && (area.width < 80 || area.height < 80)) area = visible;
    if (visible != _visible || area != _area || !_same(covers, _covers)) {
      final first = _visible == null && visible != null;
      setState(() {
        _visible = visible;
        _area = area;
        _covers = covers;
      });
      // İlk ölçümde sıradaki bölüm açık bölgenin ortasına gelsin.
      if (first) _centerOn(_focusTarget);
    }
  }

  /// Hikaye bitince ortada Hayat Ağacı durur; yoksa adı kenar ikonunun
  /// altında kalıyordu.
  Offset get _focusTarget => _progress.current?.pos ?? lifeTreePos;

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
                  covers: _covers,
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

  int get _done => progress.done;
  bool get _finished => _done >= storyChapters.length;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final cur = progress.current;
    Offset at(Offset rel) => Offset(rel.dx * size.width, rel.dy * size.height);
    final pins = <Widget>[];
    for (var i = 0; i < _done; i++) {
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
          progress.sideLocked(s)
              ? _SidePin(
                  story: s,
                  locked: true,
                  onTap: () => showParchmentNote(context, sideLockNote(cur)),
                )
              : _SidePin(story: s, onTap: () => showSideStorySheet(context, s)),
        ),
      );
    }
    // Hayat Ağacı (Murat 20 Ara): hikaye bitince haritanın ortasında belirir.
    if (_finished) {
      pins.add(
        _place(
          at(lifeTreePos),
          130,
          _TreePin(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                settings: const Seen('hayat_agaci'),
                builder: (_) => const ResearchScreen(),
              ),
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
          for (final m in mapLandmarks)
            if (m.visible(_done) && UiAssets.instance.has(m.asset))
              Positioned(
                left: (m.x - m.width / 2) * size.width,
                bottom: (1 - m.bottom) * size.height,
                width: m.width * size.width,
                child: IgnorePointer(
                  child: Image.asset(
                    m.asset.path,
                    fit: BoxFit.fitWidth,
                    cacheWidth: 512,
                  ),
                ),
              ),
          Positioned.fill(child: CustomPaint(painter: _RoadPainter(_route()))),
          ...pins,
        ],
      ),
    );
  }

  /// Oynanan yol: ilk bölümden sıradakine (bittiyse sonuna) kadar. Her
  /// noktanın rengi ondan sonraki parçanın sezonudur.
  List<_RoadPoint> _route() {
    final last = _finished ? storyChapters.length - 1 : _done;
    final pts = <_RoadPoint>[];
    for (var i = 0; i <= last && i < storyChapters.length; i++) {
      final c = storyChapters[i];
      final book = i < last ? storyChapters[i + 1].book : c.book;
      final color = _seasonColors[book];
      pts.add(_RoadPoint(Offset(c.x * size.width, c.y * size.height), color));
      if (i < last) {
        for (final w in c.waypoints) {
          pts.add(
            _RoadPoint(Offset(w.dx * size.width, w.dy * size.height), color),
          );
        }
      }
    }
    return pts;
  }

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
              // Ağacın kendisi haritadaki yer simgesi; burası dokunma alanı.
              child: UiAssets.instance.has(UiAsset.mapHayatAgaci)
                  ? const SizedBox.expand()
                  : UiAssets.instance.has(UiAsset.lifeTree)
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
  const _SidePin({
    required this.story,
    required this.onTap,
    this.locked = false,
  });

  final SideStory story;
  final VoidCallback onTap;

  /// Ana hikaye kapalı bir yaydayken soluk ve kilitli.
  final bool locked;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: locked
        ? '${L.of(context).sideStoryOf(story.hero(L.of(context)))}, '
              '${tx('kilitli', 'locked')}'
        : L.of(context).sideStoryOf(story.hero(L.of(context))),
    child: GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Center(
        child: locked
            ? Stack(
                alignment: Alignment.center,
                children: [
                  Opacity(
                    opacity: 0.75,
                    child: ColorFiltered(
                      colorFilter: _faded,
                      child: _Diamond(story: story, size: 40),
                    ),
                  ),
                  // Köşede: kahramanın yüzü kapanmasın.
                  const Positioned(
                    right: 4,
                    bottom: 4,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: KamColors.leatherDeep,
                      ),
                      child: Padding(
                        padding: EdgeInsets.all(4),
                        child: Icon(
                          Icons.lock,
                          size: 13,
                          color: KamColors.bone,
                        ),
                      ),
                    ),
                  ),
                ],
              )
            : _Diamond(story: story, size: 40),
      ),
    ),
  );
}

/// Rengi çekilmiş (gri tonlu) görünüm.
const _faded = ColorFilter.matrix([
  0.2126, 0.7152, 0.0722, 0, 0, //
  0.2126, 0.7152, 0.0722, 0, 0, //
  0.2126, 0.7152, 0.0722, 0, 0, //
  0, 0, 0, 1, 0,
]);

/// Kilitli yan hikaye pinine dokununca çıkan yazı; [current] sıradaki ana
/// bölüm.
String sideLockNote(StoryChapter? current) => switch (current?.book) {
  3 => tx("Ergenekon'dan çıkınca", 'Once you leave Ergenekon'),
  2 => tx("Kutlu Dağ'dan dönünce", 'Once you return from Kutlu Dag'),
  _ => tx("Tamag'dan dönünce", 'Once you return from Tamag'),
};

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
    required this.covers,
    required this.area,
    required this.progress,
    required this.onTap,
  });

  final Matrix4 matrix;
  final Size map;

  /// Pinin görünür sayıldığı bölge (çubukların arası).
  final Rect visible;

  /// Üstte duran düğmelerin yeri; altındaki pin görünür sayılmaz.
  final List<Rect> covers;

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
      if (pos == null || progress.sideLocked(s)) continue;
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
      if (visible.deflate(18).contains(p) &&
          !covers.any((r) => r.contains(p))) {
        continue;
      }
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
/// Sezon renkleri temanın paletinden (Murat 21 Ara): Önsöz kemik, 1. Sezon
/// okra, 2. kilim kırmızısı, 3. yeşim.
const _seasonColors = [
  KamColors.bone,
  KamColors.ochre,
  KamColors.kilimRed,
  KamColors.jade,
];

class _RoadPoint {
  const _RoadPoint(this.pos, this.color);

  final Offset pos;
  final Color color;

  @override
  bool operator ==(Object other) =>
      other is _RoadPoint && other.pos == pos && other.color == color;

  @override
  int get hashCode => Object.hash(pos, color);
}

class _RoadPainter extends CustomPainter {
  _RoadPainter(this.points);

  final List<_RoadPoint> points;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    final p = [for (final r in points) r.pos];
    // Yumuşak, bulanık iz (ilk sürümdeki gibi) üstüne adım adım noktalar.
    canvas.drawPath(
      _smooth(p),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(0x402B1B11)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
    final shade = Paint()..color = const Color(0x552B1B11);
    for (var i = 0; i < p.length - 1; i++) {
      final dot = Paint()..color = points[i].color;
      for (final m in _segment(p, i).computeMetrics()) {
        for (var d = 0.0; d < m.length; d += 13) {
          final t = m.getTangentForOffset(d);
          if (t == null) continue;
          canvas.drawCircle(t.position, 3.4, shade);
          canvas.drawCircle(t.position, 2.4, dot);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_RoadPainter old) => !_same(old.points, points);
}

bool _same<T>(List<T> a, List<T> b) {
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
    _cubic(path, p, i);
  }
  return path;
}

/// Eğrinin yalnız i. parçası (sezon rengiyle ayrı çizmek için).
Path _segment(List<Offset> p, int i) {
  final path = Path()..moveTo(p[i].dx, p[i].dy);
  _cubic(path, p, i);
  return path;
}

void _cubic(Path path, List<Offset> p, int i) {
  final p0 = i > 0 ? p[i - 1] : p[i];
  final p1 = p[i];
  final p2 = p[i + 1];
  final p3 = i + 2 < p.length ? p[i + 2] : p2;
  // Teğetler Catmull-Rom'dan biraz uzun: kıvrımlar daha yuvarlak.
  final c1 = p1 + (p2 - p0) / 4.5;
  final c2 = p2 - (p3 - p1) / 4.5;
  path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, p2.dx, p2.dy);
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
    loot: done ? null : chapterLoot[c.id],
    onPlay: (navContext) => playChapter(navContext, c),
  );
}

/// Bölümün metni varsa oynatıcıyı açar; bitirilirse (ve sıradaki bölümse)
/// ilerlemeyi kaydeder. Metni yoksa "yakında" der. Bölüm sonunda "Sonraki
/// bölüm"e dokunulursa sıradaki bölüm hemen açılır (Murat 20 Ara).
///
/// [locked] (ilk açılış): [c] bitmeden çıkılamaz; yarım kalmış savaşı
/// sorulmadan sürer. [onSignIn] verilirse o bölümde "Hesabım var" çıkar.
Future<void> playChapter(
  BuildContext context,
  StoryChapter c, {
  bool locked = false,
  Future<void> Function(BuildContext context)? onSignIn,
}) async {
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
  // Yarım kalmış savaşı varsa kaldığı yerden sürdürebilir (Murat 23 Ara).
  var paused = await _unfinished(script);
  if (!context.mounted) return;
  if (paused != null && !locked) {
    final resume = await _askResume(context, paused);
    if (resume == null || !context.mounted) return;
    if (!resume) paused = null;
  }
  while (script != null && context.mounted) {
    final index = storyChapters.indexOf(chapter);
    final next = index + 1 < storyChapters.length
        ? storyChapters[index + 1]
        : null;
    final nextScript = next == null ? null : await ChapterScript.load(next.id);
    if (!context.mounted) return;
    // İlk bitirişte ilerleme ve ganimet sunucuda yazılır, ganimet bölüm
    // sonunda görünür (Murat 22 Ara).
    final progress = StoryProgress.instance;
    final end = await StoryPlayer.open(
      context,
      script,
      hasNext: nextScript != null,
      closable: !locked || chapter != c,
      onSignIn: chapter == c ? onSignIn : null,
      onFinished: index == progress.done
          ? () => progress.finishChapter(index)
          : null,
      onDouble: () => progress.doubleChapter(index),
      resume: paused,
    );
    paused = null;
    if (end != StoryEnd.next || next == null) return;
    chapter = next;
    script = nextScript;
  }
}

Future<BattleRoom?> _unfinished(ChapterScript script) =>
    BattleRoom.unfinishedStory({
      for (final s in script.scenes)
        for (final line in s.lines) ?line.battle,
    });

/// Yan hikayenin sıradaki bölümünü oynatır; bitince ganimeti sunucu verir.
Future<void> playSideEpisode(BuildContext context, SideStory s) async {
  final messenger = ScaffoldMessenger.of(context);
  final l = L.of(context);
  final progress = StoryProgress.instance;
  final episode = progress.sideDone(s);
  final script = await ChapterScript.load(s.def.episodeId(episode));
  if (!context.mounted) return;
  if (script == null) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(parchmentSnack(l.chapterMissing));
    return;
  }
  var paused = await _unfinished(script);
  if (!context.mounted) return;
  if (paused != null) {
    final resume = await _askResume(context, paused);
    if (resume == null || !context.mounted) return;
    if (!resume) paused = null;
  }
  await StoryPlayer.open(
    context,
    script,
    onFinished: () => progress.finishSideEpisode(s, episode),
    resume: paused,
  );
}

/// Yarım kalan savaş sürsün mü: true devam, false baştan, null vazgeçti.
Future<bool?> _askResume(BuildContext context, BattleRoom room) {
  final battle = Battle.replay(room.setup, [
    for (final m in room.history) m.action,
  ]);
  final round = battle.state.round;
  return showParchmentDialog<bool>(
    context,
    title: tx('Yarım kalan savaş', 'Unfinished battle'),
    message: tx(
      'Bu bölümdeki savaşın $round. turda yarım kaldı. Baştan başlarsan '
          'o savaş silinir.',
      'Your battle in this chapter stopped at round $round. Starting over '
          'discards it.',
    ),
    actions: [
      ParchmentAction(tx('Baştan başla', 'Start over'), false),
      ParchmentAction(tx('Devam et', 'Continue'), true, primary: true),
    ],
  );
}

Future<void> showSideStorySheet(BuildContext context, SideStory s) {
  final l = L.of(context);
  final progress = StoryProgress.instance;
  final episode = progress.sideDone(s);
  final playable = progress.sidePlayable(s);
  final part = l.sideEpisode(episode + 1, s.episodes.length);
  final title = s.title(episode);
  return _sheet(
    context,
    title: l.sideStoryOf(s.hero(l)),
    subtitle: title == null ? part : '$title · $part',
    button: l.playChapter,
    loot: playable ? sideLoot(s.def, episode) : null,
    onPlay: playable ? (navContext) => playSideEpisode(navContext, s) : null,
  );
}

Future<void> _sheet(
  BuildContext context, {
  required String title,
  required String subtitle,
  required String button,
  Loot? loot,
  void Function(BuildContext context)? onPlay,
}) {
  final messenger = ScaffoldMessenger.of(context);
  final soon = L.of(context).storyComingSoon;
  Sfx.instance.play(SfxSound.parsomenAc);
  return showModalBottomSheet<void>(
    context: context,
    routeSettings: const Seen('bolum_karti'),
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
              if (loot != null) ...[
                const SizedBox(height: 12),
                _LootLine(loot),
              ],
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

/// Bölüm kartında ilk bitirişte kazanılacaklar.
class _LootLine extends StatelessWidget {
  const _LootLine(this.loot);

  final Loot loot;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    const style = TextStyle(
      fontFamily: KamFonts.title,
      fontWeight: FontWeight.w700,
      fontSize: 14,
      color: KamColors.ink,
    );
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 6,
      children: [
        Text('${l.chapterLoot}:', style: style),
        for (final (item, n) in lootItems(loot))
          Semantics(
            label: '${tradeItemName(l, item)} $n',
            excludeSemantics: true,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                TradeItemIcon(item, size: 28),
                const SizedBox(width: 4),
                Text(kamNum(n), style: style),
              ],
            ),
          ),
      ],
    );
  }
}
