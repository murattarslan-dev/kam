/// Savaş alanının gerçek 3D sahnesi.
///
/// Bütün savaşçılar ve onların efektleri tek sahnede, tek çizimle arenanın
/// tuvaline yerleşir. Zemin düzlemi gerçektir: alan ofseti [groundPoint] ile
/// yere iner. Modeli olmayan savaşçı kare sayfasıyla çizilmeye devam eder;
/// cihaz 3D çizemiyorsa bütün savaş kare sayfalarıyla sürer.
library;

import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_scene/scene.dart' as sc;
import 'package:flutter_scene/gpu.dart' as gpu;
import 'package:vector_math/vector_math.dart' as vm;

import '../../../app/stage_quality.dart';
import '../arena_fx.dart';
import '../sprites.dart';
import 'effects_ground.dart';
import 'effects_kambar.dart';
import 'effects_sky.dart';
import 'effects_under.dart';
import 'fighter.dart';
import 'layers.dart';
import 'spec.dart';

export 'fighter.dart' show Strike, pitch, worldPerArena;

/// Yüklü bir model: hareket bilgisi ve kopyalanacak bedeni.
class ModelAsset {
  ModelAsset(this.spec, this._body);

  final ModelSpec spec;
  final sc.Node _body;

  sc.Node body() => _body.clone();
}

/// `assets/models` altındaki modelleri yükler ve savaş boyunca saklar.
abstract final class ModelBank {
  static final _models = <String, Future<ModelAsset>>{};
  static final _bodies = <String, Future<sc.Node>>{};

  /// Cihaz 3D çizemedi; kare sayfaları kullanılır.
  static bool failed = false;

  static String _path(String key) => 'assets/models/$key';

  static bool has(String heroId, int tier) =>
      !failed && SpriteBank.hasAsset('${_path('${heroId}_$tier')}.glb');

  static Future<ModelAsset> load(String key) => _models[key] ??= _load(key);

  static Future<ModelAsset> _load(String key) async {
    final (node, info) = await (
      body(key),
      rootBundle.loadString('${_path(key)}.json'),
    ).wait;
    return ModelAsset(
      ModelSpec(key, jsonDecode(info) as Map<String, dynamic>),
      node,
    );
  }

  /// Yalnız beden; sahneye koymadan önce kopyalanır.
  static Future<sc.Node> body(String name) => _bodies[name] ??= () async {
    await sc.Scene.initializeStaticResources();
    return sc.Node.fromGlbAsset('${_path(name)}.glb');
  }();

  static Future<sc.FmatMaterial> material(String name) =>
      sc.loadFmatMaterial('assets/models/$name.fmat');

  static void clear() {
    _models.clear();
    _bodies.clear();
  }
}

/// Sahada en çok bu kadar savaşçı olur; hepsi aynı kahraman da olabilir.
/// Savaşçı başına ayrılan parçalar (dalga, örtü, gölge it) bu sayıya yeter.
const mostFighters = 6;

/// Sahnedeki savaşçılara bakıp kendi parçalarını oynatan efekt.
abstract class StageEffect {
  /// Bu savaşçının efekti mi? Alanda isteyeni yoksa hiç açılmaz.
  bool wants(ModelSpec spec);

  /// Kendi malzemelerini ve bedenlerini yükler.
  Future<void> open(ArenaStage stage) async {}

  void step(ArenaStage stage, double dt);

  /// Alandan ayrılan savaşçının parçalarını kaldırır.
  void forget(Actor a) {}

  /// Süren her şeyi kaldırır.
  void clear() {}
}

/// Yerdeki iz: ortası, büyüklüğü, gücü ve üstündeki taşın yüksekliği.
typedef GroundMark = ({
  vm.Vector3 at,
  double size,
  double power,
  double height,
});

class ArenaStage {
  ArenaStage();

  sc.Scene? _scene;
  sc.Scene get scene => _scene!;

  final fighters = <String, Fighter>{};
  final _loading = <String>{};
  final effects = <StageEffect>[];
  final _waiting = <StageEffect>[
    Rocks(),
    Arrows(),
    Venom(),
    Bolts(),
    Feathers(),
    Whirlpools(),
    Seas(),
    Flames(),
    Moons(),
    Smokes(),
    Bites(),
    Hounds(),
    Lassos(),
    Herds(),
  ];
  Future<Layers>? _opening;
  late Layers layers;

  /// Yerdeki izler: kalkan kayanın çatlağı ve gölgesi.
  final marks = <GroundMark>[];
  bool _disposed = false;
  bool _opened = false;

  Iterable<Actor> get actors => fighters.values.whereType<Actor>();

  /// Ortalığın kararması: 0 gündüz, 1 karanlık, ve karartan savaşçı.
  double eclipse = 0;
  Actor? eclipsedBy;

  double now = 0;

  /// Ekranın üst kenarı, [screenUp] boyunca (ilk çizime dek 0).
  double top = 0;
  double _last = -1;
  final _pace = Pace();

  static QualityLevel get quality => StageQuality.instance.level;

  /// Bir model biriminin ekran pikseli (efektlerin nokta boyu için).
  double pixelsPerUnit = 40;

  Actor? actor(ViewUnit v) {
    final f = fighters[v.id];
    return f is Actor && f.view == v ? f : null;
  }

  /// Bu savaşçı 3D çizilecek (yüklenmesi sürüyor olabilir).
  static bool handles(ViewUnit v) => ModelBank.has(v.heroId, v.tier);

  /// Savaşçıları görünümdekilerle eşitler; eksik modelleri yükler.
  void _reconcile(Iterable<ViewUnit> units) {
    final live = {for (final u in units) u.id: u};
    fighters.removeWhere((id, f) {
      if (live[id] == f.view) return false;
      _remove(f);
      return true;
    });
    for (final u in live.values) {
      final f = fighters[u.id];
      if (handles(u)) {
        if (f is Actor && f.spec.key == '${u.heroId}_${u.tier}') continue;
        if (f is Actor && f.striking) continue;
        _load(u);
      }
      if (f == null) fighters[u.id] = SpriteFighter(u);
    }
  }

  /// Birazdan görünecek modeli önden yükler (evrim, sahaya sürme).
  void preload(String heroId, int tier) {
    if (ModelBank.has(heroId, tier)) {
      ModelBank.load('${heroId}_$tier').ignore();
    }
  }

  /// [a] ile [t]'ye saldırır; [a] 3D değilse null döner.
  Strike? strike(ViewUnit a, ViewUnit t, void Function() onHit) {
    final foe = fighters[t.id];
    return foe == null ? null : actor(a)?.attack(foe, onHit);
  }

  void _remove(Fighter f) {
    if (f is Actor) {
      _scene?.remove(f.root);
      for (final e in effects) {
        e.forget(f);
      }
    }
    f.dispose();
  }

  Future<void> _load(ViewUnit u) async {
    final key = '${u.heroId}_${u.tier}';
    final job = '${u.id}/$key';
    if (!_loading.add(job)) return;
    try {
      final (model, material, shade) = await (
        ModelBank.load(key),
        ModelBank.material('boyali'),
        ModelBank.material('yer_golge'),
      ).wait;
      if (_disposed) return;
      final scene = _scene ??= _open();
      layers = await (_opening ??= Layers.load(scene, ModelBank.material));
      _opened = true;
      await _equip(model.spec);
      if (_disposed) return;
      final actor = Actor(u, model.spec, model.body(), material, shade);
      final old = fighters[u.id];
      if (old == null || old.view != u) return;
      if (old is Actor) {
        actor
          ..yaw = old.yaw
          ..play(old.motion, at: old.t, blend: 0);
      }
      actor
        ..advance(now, 0)
        ..paint(now, eclipse);
      scene.add(actor.root);
      _remove(old);
      fighters[u.id] = actor;
    } catch (e, s) {
      // Cihaz 3D çizemiyor: savaş kare sayfalarıyla sürer.
      ModelBank.failed = true;
      debugPrint('3D kahraman açılamadı ($key): $e\n$s');
    } finally {
      _loading.remove(job);
    }
  }

  /// Savaşçının efektlerini açar.
  Future<void> _equip(ModelSpec spec) async {
    for (final e in _waiting.where((e) => e.wants(spec)).toList()) {
      _waiting.remove(e);
      await e.open(this);
      effects.add(e);
    }
  }

  sc.Scene _open() => sc.Scene()
    ..toneMapping = sc.ToneMappingMode.linear
    ..antiAliasingMode = sc.AntiAliasingMode.msaa;

  /// Sahneyi [at] anına getirir. Çizimden önce, karede bir kez çağrılır.
  void advance(
    Iterable<ViewUnit> units,
    double at, {
    Map<String, ui.Color> auras = const {},
  }) {
    if (_disposed || at == _last) return;
    final dt = _last < 0 ? 0.0 : (at - _last).clamp(0.0, 0.1);
    if (_last >= 0) _pace.frame(at - _last, busy: _loading.isNotEmpty);
    _last = now = at;
    _reconcile(units);
    for (final f in fighters.values) {
      if (f is Actor) {
        f
          ..aura = auras[f.view.id]
          ..advance(at, dt);
        _look(f, dt);
      } else {
        f.place(at);
      }
    }
    final scene = _scene;
    if (scene == null) return;
    scene.update(dt);
    for (final a in actors) {
      _swallow(a, dt);
      _land(a);
    }
    if (_pace.slow) {
      _pace.restart();
      // Çizimin ortasında haber verilmez.
      SchedulerBinding.instance.addPostFrameCallback(
        (_) => StageQuality.instance.lower(),
      );
    }
    _darken(dt);
    marks.clear();
    if (_opened) {
      layers.begin();
      for (final e in effects) {
        e.step(this, dt);
      }
      layers.particles.step(dt, layers.grains, layers.light);
      layers.commit();
    }
    for (final a in actors) {
      a.paint(at, eclipse, sharp: quality.sharp, shadows: quality.shadows);
    }
  }

  /// Yakın dövüşçünün vuruşu; uzaktan saldıranınkini efekti bildirir.
  void _land(Actor a) {
    final s = a.strike;
    if (s == null || s.landed || a.motion != 'saldiri') return;
    if (a.spec.launches) return;
    if (a.t >= a.spec.hitAt - s.foe.guard) s.land();
  }

  void _darken(double dt) {
    var want = 0.0;
    for (final a in actors) {
      final k = a.spec.track('tutulma', a.motion)?.at(a.t);
      if (k == null || k < want) continue;
      eclipsedBy = a;
      want = k;
    }
    eclipse += (want - eclipse) * math.min(1, dt * 12);
    if (eclipse < 0.01) eclipsedBy = null;
  }

  /// Kahramana özel ışık çizelgeleri: kor, buz, rün, kuruma, tutulma.
  void _look(Actor a, double dt) {
    final s = a.spec, m = a.motion, t = a.t;
    if (s.has('kor')) {
      // Kor saldırıda parlar, düşünce söner; beklerken nefes gibi.
      final want = s.track('kor', m)?.at(t) ?? 1 + 0.12 * math.sin(now * 2.2);
      a.ember += (want - a.ember) * math.min(1, dt * 20);
    }
    if (s.has('buz')) {
      a.ice += ((s.track('buz', m)?.at(t) ?? 0) - a.ice) * math.min(1, dt * 14);
    }
    if (s.has('yesil')) {
      final want = s.track('yesil', m)?.at(t) ?? 1 + 0.12 * math.sin(now * 1.8);
      a.rune += (want - a.rune) * math.min(1, dt * 18);
    }
    if (s.has('kuru')) {
      a.wither = s.track('kuru', m)?.at(t) ?? math.max(0, a.wither - dt * 3);
    }
  }

  /// Yutpa'nın yuttuğu ışık: ağzından göğsüne kemikler boyunca iner.
  final _swallowed = Expando<double>();

  void _swallow(Actor a, double dt) {
    final e = a.spec.effect('lokma');
    if (e == null) return;
    final path = a.spec.track('lokma', a.motion);
    final way = e['kemik'] as List;
    final u = _swallowed[a] = path?.at(a.t) ?? _swallowed[a] ?? 0;
    final k = u * (way.length - 1);
    final i = math.min(k.floor(), way.length - 2);
    vm.Vector3 at(int n) {
      final p = way[n] as List;
      return a.bone(p[0] as String, (p[1] as num).toDouble());
    }

    vm.Vector3.mix(at(i), at(i + 1), k - i, a.glow.at);
    // Ağzın içinde küçük, boğazda geniş.
    a.glow.radius = 0.2 * a.scale * (0.5 + 0.5 * math.min(u / 0.3, 1));
    a.glow.power +=
        ((path?.at(a.t, 2) ?? 0) - a.glow.power) * math.min(1, dt * 18);
  }

  static final _up = vm.Vector3(0, math.cos(pitch), -math.sin(pitch));
  static final _toCamera = vm.Vector3(0, math.sin(pitch), math.cos(pitch));

  /// Noktanın, dizilişin ortasına göre ekran yeri (model birimi).
  static ui.Offset project(vm.Vector3 p) => ui.Offset(p.x, -p.dot(_up));

  /// Sahneyi çizer. [center] dizilişin ortası, [unit] arena birimi (piksel).
  void render(ui.Canvas canvas, ui.Size size, ui.Offset center, double unit) {
    final scene = _scene;
    if (scene == null || _disposed || size.isEmpty) return;
    final px = pixelsPerUnit = unit / worldPerArena;
    final target =
        _up * ((center.dy - size.height / 2) / px) +
        vm.Vector3((size.width / 2 - center.dx) / px, 0, 0);
    top = target.dot(_up) + size.height / px / 2;
    final camera = sc.OrthographicCamera(
      projection: sc.OrthographicProjection(
        size: sc.OrthographicSize.stretch(size.width / px, size.height / px),
        near: 0.1,
        far: 80,
      ),
      target: target,
      position: target + _toCamera * 40,
    );
    scene.presentViews(
      [
        // Gölge düşük çözünürlükte çizilir; büyütülürken kenarı yumuşar.
        sc.RenderView(camera: camera, layerMask: shadowLayer, renderScale: 0.3),
        sc.RenderView(
          camera: camera,
          layerMask: ~shadowLayer,
          order: 1,
          renderScale: quality.resolution,
        ),
      ],
      _Presenter(
        sc.CanvasViewPresenter(scene, canvas),
        canvas,
        quality.shadows ? _shadows : null,
      ),
      region: sc.Rect2D.fromLTWH(0, 0, size.width, size.height),
    );
  }

  /// Tuvale verilmiş son gölge görüntüleri; eskiyen bırakılır.
  final _shadows = <ui.Image>[];

  void clear() {
    for (final e in effects) {
      e.clear();
    }
    if (_opened) layers.particles.clear();
    fighters.values.forEach(_remove);
    fighters.clear();
  }

  void dispose() {
    if (_disposed) return;
    clear();
    _disposed = true;
    _scene?.dispose();
    _scene = null;
    for (final i in _shadows) {
      i.dispose();
    }
    _shadows.clear();
  }
}

/// Kare hızını izler: 60'ar karelik iki ölçüm art arda 33 kare/sn'nin altında
/// kalırsa cihaz yavaştır. Model yüklenirken ve uygulama arkadayken geçen
/// kareler sayılmaz.
class Pace {
  static const _window = 60, _limit = 1 / 33;

  double _sum = 0;
  int _count = 0;
  int _bad = 0;

  bool get slow => _bad >= 2;

  void restart() {
    _sum = 0;
    _count = 0;
    _bad = 0;
  }

  void frame(double dt, {required bool busy}) {
    if (busy) {
      _sum = 0;
      _count = 0;
      return;
    }
    if (dt > 0.5) return;
    _sum += dt;
    if (++_count < _window) return;
    _bad = _sum / _count > _limit ? _bad + 1 : 0;
    _sum = 0;
    _count = 0;
  }
}

/// Görünümleri tuvale koyar. [_shadows] varsa ilk görünüm gölgedir; saydam ve
/// toprağın renginde iner.
class _Presenter implements sc.ViewPresenter {
  _Presenter(this._views, this._canvas, this._shadows);

  final sc.CanvasViewPresenter _views;
  final ui.Canvas _canvas;
  final List<ui.Image>? _shadows;

  static final _shade = ui.Paint()
    ..filterQuality = ui.FilterQuality.medium
    ..colorFilter = const ui.ColorFilter.matrix([
      0, 0, 0, 0, 18, //
      0, 0, 0, 0, 9, //
      0, 0, 0, 0, 6, //
      0, 0, 0, 0.52, 0, //
    ]);

  static ui.Rect _rect(sc.Rect2D r) =>
      ui.Rect.fromLTRB(r.left, r.top, r.right, r.bottom);

  @override
  sc.Rect2D get bounds => _views.bounds;

  @override
  void present(
    gpu.Texture texture,
    int viewIndex,
    sc.Rect2D source,
    sc.Rect2D destination,
    sc.SamplingQuality quality,
  ) {
    final shadows = _shadows;
    if (shadows == null || viewIndex > 0) {
      _views.present(texture, viewIndex, source, destination, quality);
      return;
    }
    final image = texture.asImage();
    shadows.add(image);
    if (shadows.length > 3) shadows.removeAt(0).dispose();
    _canvas.drawImageRect(image, _rect(source), _rect(destination), _shade);
  }
}
