/// Gök takımının efektleri: Tulpar'ın şimşeği, Hüma'nın tüyleri, Abra'nın
/// girdabı, Talay Han'ın denizi.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_scene/scene.dart' as sc;
import 'package:vector_math/vector_math.dart' as vm;

import 'effects_ground.dart' show Stuck;
import 'fighter.dart';
import 'layers.dart';
import 'spec.dart';
import 'stage.dart';

const _tau = 2 * math.pi;

/// Yelede ve kuyrukta kemikten kemiğe atlayan kırık mavi çizgiler.
class Bolts extends StageEffect {
  final _paths = <(List<vm.Vector3>, double)>[];
  double _next = 0;

  static final _outer = shown(0x4aa8ff, 0.45);
  static final _core = shown(0xeaf6ff, 0.95);

  @override
  bool wants(ModelSpec spec) => spec.has('simsek');

  @override
  void clear() => _paths.clear();

  static List<vm.Vector3> _break(
    vm.Vector3 a,
    vm.Vector3 b,
    int n,
    double off,
  ) => [
    a,
    for (var i = 1; i < n; i++)
      a + (b - a) * (i / n) + v3(spread(off), spread(off), spread(off)),
    b,
  ];

  @override
  void step(ArenaStage stage, double dt) {
    if ((_next -= dt) <= 0) {
      _next = 0.045;
      _paths.clear();
      for (final a in stage.actors) {
        final s = a.spec.effect('simsek');
        final when = s?[a.motion] as List?;
        if (s == null || when == null) continue;
        final t = a.t % a.duration(a.motion);
        if (!when.any((w) => t >= number(w[0]) && t <= number(w[1]))) continue;
        _strike(a, [
          for (final k in s['kemik'] as List)
            if (a.hasBone(k as String)) a.bone(k),
        ]);
      }
    }
    for (final (half, color) in [(0.03, _outer), (0.0085, _core)]) {
      for (final (path, size) in _paths) {
        stage.layers.light.ribbon(
          path,
          (i) => half * size * (1 - i / path.length * 0.6),
          (_) => color,
        );
      }
    }
  }

  void _strike(Actor a, List<vm.Vector3> bones) {
    final size = a.scale;
    // Gövdenin içinde kalmasın, önünde çaksın.
    final front = lookDir * (-0.4 * size);
    for (var i = 0; i < bones.length; i++) {
      if (random.nextDouble() < 0.3) continue;
      final from = bones[i] + front;
      final next = i + 1 < bones.length ? bones[i + 1] + front : null;
      final to =
          random.nextDouble() < 0.55 &&
              next != null &&
              next.distanceTo(from) < 0.75 * size
          ? next
          : from + v3(spread(0.55), 0.1 + spread(0.35), spread(0.55)) * size;
      final path = _break(
        from + v3(spread(0.08), spread(0.08), spread(0.08)) * size,
        to,
        6,
        0.055 * size,
      );
      _paths.add((path, size));
      if (random.nextDouble() < 0.5) {
        final end =
            path[3] + v3(spread(0.25), spread(0.25), spread(0.25)) * size;
        _paths.add((_break(path[3], end, 4, 0.04 * size), size * 0.6));
      }
    }
  }
}

class _Dart {
  _Dart(this.strike, this.p0, this.p1, this.p2, this.size, this.fiery, this.t);

  final Strike strike;
  final vm.Vector3 p0, p1, p2;
  final double size;
  final bool fiery;

  /// Savuruşun ilk tüyü: rakibe değişi bu bildirir.
  bool first = false;
  double t;
  Stuck? stuck;

  vm.Vector3 at(double v) {
    final u = v.clamp(0.0, 1.0), a = 1 - u;
    return p0 * (a * a) + p1 * (2 * a * u) + p2 * (u * u);
  }
}

class _Down {
  _Down(this.at, this.v);

  final vm.Vector3 at, v;
  double t = 0, a = spread(3), b = spread(3), c = 0;
  final phase = random.nextDouble() * 6;
}

/// Hüma'nın fırlattığı devlet tüyleri ve düşerken dökülen tüyleri.
class Feathers extends StageEffect {
  final _darts = <_Dart>[];
  final _downs = <_Down>[];
  final _flares = <({vm.Vector3 at, bool fiery, double t0})>[];

  static const _slices = 12, _fly = 0.42, _stay = 0.5;

  static final _white = _make(raw(0xfff6df, 0), raw(0xffb52e, 0));
  static final _fire = _make(raw(0xffe9a0, 0), raw(0xff5a12, 0));
  static final _plain = _make(shown(0xfbf4e4, 0), shown(0xfbf4e4, 0));

  @override
  bool wants(ModelSpec spec) => spec.has('tuyok') || spec.has('tuy');

  @override
  void clear() {
    _darts.clear();
    _downs.clear();
    _flares.clear();
  }

  /// Sapı aşağıda, ucu yukarıda, hafif kıvrık tüy.
  static Shape _make(vm.Vector4 root, vm.Vector4 tip) {
    vm.Vector3 q(vm.Vector3 a, vm.Vector3 b, vm.Vector3 c, double u) =>
        a * ((1 - u) * (1 - u)) + b * (2 * u * (1 - u)) + c * (u * u);
    final bottom = v3(0, -1), top = v3(-0.04, 1);
    vm.Vector3 right(double u) => u < 0.75
        ? q(bottom, v3(0.34, -0.3), v3(0.2, 0.5), u / 0.75)
        : q(v3(0.2, 0.5), v3(0.12, 0.9), top, (u - 0.75) / 0.25);
    vm.Vector3 left(double u) => q(bottom, v3(-0.3, 0.3), top, u);
    final points = <vm.Vector3>[], colors = <vm.Vector4>[];
    void put(vm.Vector3 p) {
      points.add(p);
      final k = ease(0.35, 0.95, p.y * 0.5 + 0.5);
      colors.add(root * (1 - k) + tip * k);
    }

    const n = 8;
    for (var i = 0; i < n; i++) {
      final u = i / n, w = (i + 1) / n;
      put(left(u));
      put(right(u));
      put(right(w));
      put(left(u));
      put(right(w));
      put(left(w));
    }
    return Shape(points, [for (final _ in points) v3(0, 0, 1)], colors);
  }

  void _gold(
    Particles p,
    vm.Vector3 at,
    vm.Vector3 v,
    double half,
    double life,
  ) => p.add(at, v, half * 2, 0, life, Grain.gold).gravity = 2.2;

  /// Bir savuruşun tüyleri kanadın ucundan yelpaze gibi çıkar, rakibin
  /// gövdesinde toplanır.
  void _throw(Actor a, Strike s, Map<String, dynamic> d) {
    final n = d['n'] as int, wings = d['kanat'] as List;
    final fiery = d['alev'] == 1;
    final center = s.foe.bone('gogus');
    for (var i = 0; i < n; i++) {
      final wing = wings[i % wings.length], sign = wing == 'L' ? 1 : -1;
      final u = (i + 0.5) / n;
      final from = a.bone('kanat2_$wing'), end = a.bone('kanat3_$wing', 0.35);
      final p0 = from + (end - from) * (0.3 + 0.9 * random.nextDouble());
      final p2 =
          center + v3(spread(0.24), spread(0.26), spread(0.2)) - lookDir * 0.12;
      final way = p2 - p0;
      final out = v3(way.z, 0, -way.x)
        ..normalize()
        ..scale(sign * (0.3 + 0.75 * u));
      final p1 = p0 + way * 0.45 + out + v3(0, 0.15 + spread(0.25));
      final size = (fiery ? 0.36 : 0.32) * (0.85 + random.nextDouble() * 0.3);
      _darts.add(_Dart(s, p0, p1, p2, size, fiery, -0.1 * u)..first = i == 0);
    }
  }

  @override
  void step(ArenaStage stage, double dt) {
    final layers = stage.layers;
    for (final a in stage.actors) {
      final falls = a.spec.effect('tuy')?[a.motion] as List?;
      for (final (i, at) in (falls ?? const []).indexed) {
        if (a.t < number(at) || a.t > number(at) + 0.3 || !a.once((this, i))) {
          continue;
        }
        _downs.add(
          _Down(
            a.bone('gogus') +
                v3(spread(0.35), 0.1 + spread(0.2), spread(0.35)) -
                lookDir * 0.5,
            v3(spread(0.7), 0.7, spread(0.4)),
          ),
        );
      }
      final s = a.hitting, throws = a.spec.json['tuyok'] as List?;
      if (s == null || throws == null) continue;
      for (final (i, d) in throws.indexed) {
        final at = number(d['at']);
        _heat(a, d as Map<String, dynamic>, at, layers, dt);
        if (a.t >= at && a.once((this, 'at', i))) _throw(a, s, d);
      }
    }
    _darts.removeWhere((x) => !_soar(x, dt, stage));
    _flares.removeWhere((f) {
      final t = stage.now - f.t0, k = 1 - t / 0.4;
      if (k <= 0) return true;
      layers.light.billboard(
        f.at - lookDir * 1.2,
        (f.fiery ? 1.3 : 0.95) * (0.45 + 0.55 * ease(0, 0.12, t)),
        raw(f.fiery ? 0xff7a22 : 0xffc452, 1.1 * k * k),
        kind: Glow.soft,
        param: 2,
      );
      return false;
    });
    _downs.removeWhere((x) {
      x.t += dt;
      if (x.at.y > 0.03) {
        // Sallana sallana iner.
        x.v
          ..y += (-0.55 - x.v.y) * dt * 2.6
          ..x *= 1 - dt * 1.2
          ..z *= 1 - dt * 1.2;
        x.at
          ..addScaled(x.v, dt)
          ..x += math.sin(x.t * 3.4 + x.phase) * 0.55 * dt;
        x.c = 1.2 * math.sin(x.t * 3.4 + x.phase + 1.3);
        x.a += dt * 0.6;
      }
      final k = 0.13 * math.min((3.2 - x.t) / 0.5, 1);
      if (k <= 0) return true;
      layers.solid.shape(
        _plain,
        vm.Matrix4.translation(x.at) *
            vm.Matrix4.rotationX(x.a) *
            vm.Matrix4.rotationY(x.b) *
            vm.Matrix4.rotationZ(x.c) *
            vm.Matrix4.diagonal3Values(k, k, k),
      );
      return false;
    });
  }

  /// Kanatlarını gererken tüylerinin ucu kor gibi kızarır.
  void _heat(
    Actor a,
    Map<String, dynamic> d,
    double at,
    Layers layers,
    double dt,
  ) {
    final t = a.t;
    final k = ease(at - 0.55, at - 0.12, t) * (1 - ease(at, at + 0.12, t));
    if (k <= 0.01) return;
    final fiery = d['alev'] == 1;
    for (final wing in d['kanat'] as List) {
      final p = a.bone('kanat3_$wing', 0.22) - lookDir * 0.6;
      layers.light.billboard(
        p,
        fiery ? 0.75 : 0.575,
        raw(fiery ? 0xff6a1c : 0xffa838, k * (0.62 + 0.1 * math.sin(t * 40))),
        kind: Glow.soft,
        param: 2,
      );
      if (random.nextDouble() < dt * 30 * k) {
        _gold(
          layers.particles,
          p + v3(spread(0.3), spread(0.3), spread(0.2)),
          v3(spread(0.2), 0.6, spread(0.2)),
          0.012 + random.nextDouble() * 0.014,
          0.6,
        );
      }
    }
  }

  bool _soar(_Dart x, double dt, ArenaStage stage) {
    x.t += dt;
    if (x.t < 0) return true;
    final layers = stage.layers;
    final u = x.t / _fly, tip = math.min(u, 1.0);
    // Saplandıktan sonra iz arkasından yetişir.
    final tail = (u - 0.75).clamp(0.0, 1.0);
    if (tail < 1) {
      // Tüyün önünden geçer, ucuna varınca söner.
      final front = lookDir * -0.04;
      final hue = raw(x.fiery ? 0xff6a1c : 0xffb43a, 1);
      layers.light.ribbon(
        [
          for (var i = 0; i <= _slices; i++)
            x.at(tail + (tip - tail) * i / _slices) + front,
        ],
        (i) => x.size * 0.27 * (0.15 + 0.85 * i / _slices),
        (i) {
          final a = i / _slices;
          return (hue * (1 - a * a * 0.7) +
                vm.Vector4(1, 0.93, 0.66, 1) * (a * a * 0.7))
            ..w = math.min(a * 1.6, 1) * (1 - 0.8 * ease(0.65, 1, a));
        },
      );
    }
    final size = vm.Matrix4.diagonal3Values(x.size * 0.8, x.size, x.size);
    final shape = x.fiery ? _fire : _white;
    if (x.stuck == null) {
      final p = x.at(tip), y = (p - x.at(tip - 0.04))..normalize();
      final side = y.cross(lookDir)..normalize();
      final z = side.cross(y), c = p - y * (x.size * 0.7);
      final m = vm.Matrix4.columns(
        vm.Vector4(side.x, side.y, side.z, 0),
        vm.Vector4(y.x, y.y, y.z, 0),
        vm.Vector4(z.x, z.y, z.z, 0),
        vm.Vector4(c.x, c.y, c.z, 1),
      );
      if (u >= 1) {
        x.stuck = Stuck(x.strike.foe, m);
        if (x.first) {
          x.strike.touch();
          _flares.add((
            at: x.strike.foe.bone('gogus'),
            fiery: x.fiery,
            t0: stage.now,
          ));
        }
        for (var i = 0; i < (x.fiery ? 5 : 3); i++) {
          _gold(
            layers.particles,
            x.p2,
            v3(spread(1.3), 0.5 + spread(0.8), spread(1)),
            0.014 + random.nextDouble() * 0.016,
            0.45,
          );
        }
      }
      layers.solid.shape(shape, m * size);
      return true;
    }
    final s = x.t - _fly;
    // Saplanınca titrer.
    final m =
        x.stuck!.world *
        vm.Matrix4.rotationZ(0.12 * math.sin(s * 60) * math.exp(-s * 8));
    if (s < _stay) {
      layers.solid.shape(shape, m * size);
      return true;
    }
    for (var i = 0; i < (x.fiery ? 9 : 6); i++) {
      _gold(
        layers.particles,
        m.getTranslation() + v3(spread(0.1), spread(0.14), spread(0.1)),
        v3(spread(0.6), 0.5 + spread(0.5), spread(0.5)),
        0.012 + random.nextDouble() * 0.018,
        0.7,
      );
    }
    return false;
  }
}

/// Abra: rakibin altında açılan girdap, buz dikenleri ve düşerken kendisini
/// içine alan karanlık su.
class Whirlpools extends StageEffect {
  /// Düşenin suyu kapanırken geçen süre.
  final _closing = Expando<double>();

  @override
  bool wants(ModelSpec spec) => spec.has('girdap') || spec.has('batak');

  @override
  void step(ArenaStage stage, double dt) {
    for (final a in stage.actors) {
      if (a.spec.effect('batak') case final b?) {
        _sink(a, number(b['at']), number(b['boy']), stage, dt);
      }
      final s = a.hitting, g = a.spec.effect('girdap');
      if (s != null && g != null) _whirl(a, s, g, stage.layers, dt);
    }
  }

  void _sink(Actor a, double at, double size, ArenaStage stage, double dt) {
    final dead = a.motion == 'olum';
    final closed = _closing[a] = dead ? 0 : (_closing[a] ?? 9) + dt;
    final k = dead ? ease(at, at + 1.1, a.t) : 1 - ease(0, 0.7, closed);
    if (k <= 0.01) return;
    stage.layers.film.flat(
      v3(a.ground.x, 0.015, a.ground.z),
      size * (0.2 + 0.8 * k),
      vm.Vector4(math.min(1, k * 1.8), stage.now % 600, 0, 1),
      kind: Film.darkWater,
    );
    a.water = 0.015;
  }

  void _whirl(
    Actor a,
    Strike s,
    Map<String, dynamic> g,
    Layers layers,
    double dt,
  ) {
    final t = a.t, film = layers.film;
    final at = number(g['at']),
        leave = number(g['birak']),
        size = number(g['boy']);
    final foe = s.foe, y = foe.home;
    final open = ease(at, at + 0.3, t) - ease(leave + 0.15, leave + 0.7, t);
    if (open > 0.01) {
      final r = size * (0.25 + 0.75 * open);
      film.flat(
        v3(y.x, 0.02, y.z),
        r,
        vm.Vector4(math.min(1, open * 1.6), t - at, 0, 1),
        kind: Film.whirlpool,
      );
      final wrap =
          ease(at + 0.15, at + 0.55, t) - ease(leave - 0.15, leave + 0.25, t);
      if (wrap > 0.01) {
        _wall(film, y, r * 0.86, 0.8 * size * wrap, wrap, t - at);
      }
      // Rakip dönerek aşağı çekilir, sonra bırakılır.
      final pull =
          ease(at + 0.12, at + 0.8, t) - ease(leave - 0.1, leave + 0.3, t);
      if (foe is Actor && !foe.striking) {
        foe
          ..water = 0.02
          ..drag.y = -number(g['cek']) * pull
          ..leanX = 0.1 * pull * math.cos(t * 6)
          ..leanZ = 0.1 * pull * math.sin(t * 6)
          ..shake = _tau * ease(at + 0.15, leave + 0.25, t);
      }
      if (random.nextDouble() < dt * 70 * size * wrap) {
        final e = random.nextDouble() * _tau;
        layers.particles.drop(
          y + v3(math.cos(e) * r * 0.85, 0.05, math.sin(e) * r * 0.85),
          v3(
            -math.sin(e) * 1.6,
            1.4 + random.nextDouble() * 1.3,
            math.cos(e) * 1.6,
          ),
          0.018 + random.nextDouble() * 0.026,
        );
      }
    }
    // Ayağın ya da kuyruğun vurduğu yerden yayılan halka.
    final h = (t - at) / 0.6;
    if (h > 0 && h < 1) {
      final p = a.bone(g['kemik'] as String)..y = 0.03;
      if (a.once(this)) {
        for (var i = 0; i < 16; i++) {
          final e = i * 2.4;
          layers.particles.drop(
            p,
            v3(
              math.cos(e) * 1.3,
              1.2 + random.nextDouble() * 1.2,
              math.sin(e) * 1.3,
            ),
            0.02 + random.nextDouble() * 0.03,
          );
        }
      }
      film.flat(
        p,
        0.25 + 0.75 * size * math.sqrt(h),
        vm.Vector4(0.8 * (1 - h), 0, 0, 1),
        kind: Film.ripple,
      );
    }
    if (g['buz'] == true) _ice(film, y, t, at, leave, size);
  }

  /// Rakibi saran su duvarı: yukarı doğru genişleyen, dönen kollar.
  void _wall(
    Layer film,
    vm.Vector3 at,
    double r,
    double h,
    double power,
    double t,
  ) {
    const n = 32;
    final c = vm.Vector4(power, t, 0, 1);
    void put(double u, double v) {
      final e = u * _tau, k = r * (0.72 + 0.28 * v);
      film.vertex(
        v3(at.x + math.sin(e) * k, 0.02 + v * h, at.z + math.cos(e) * k),
        u,
        v,
        c,
        kind: Film.waterWall,
      );
    }

    for (var i = 0; i < n; i++) {
      final a = i / n, b = (i + 1) / n;
      put(a, 0);
      put(b, 0);
      put(b, 1);
      put(a, 0);
      put(b, 1);
      put(a, 1);
    }
  }

  /// Girdabın kenarından fışkırıp ortaya eğilen buz dikenleri.
  void _ice(
    Layer film,
    vm.Vector3 at,
    double t,
    double start,
    double leave,
    double size,
  ) {
    for (var i = 0; i < 9; i++) {
      final e = i * _tau / 9 + 0.3 * math.sin(i * 5.0);
      final late_ = 0.05 * ((i * 4) % 9);
      final a = start + 0.42 + late_, q = ease(a, a + 0.13, t);
      final end = ease(leave - 0.1 + late_ / 2, leave + 0.35 + late_ / 2, t);
      if (q <= 0.01 || end >= 0.99) continue;
      final r = (0.62 + 0.12 * math.sin(i * 3.1)) * size;
      final h =
          (0.75 + 0.4 * math.sin(i * 2.3).abs()) *
          (q + 0.12 * math.sin(math.pi * q));
      final lean = 0.42 * (1 + 0.2 * math.sin(e * 3));
      final base = v3(
        at.x + math.cos(e) * r,
        -0.02 - 0.5 * end,
        at.z + math.sin(e) * r,
      );
      final inward = v3(-math.cos(e), 0, -math.sin(e));
      final side = v3(-math.sin(e), 0, math.cos(e));
      final up = v3(0, math.cos(lean)) + inward * math.sin(lean);
      final out = up.cross(side);
      final top = base + up * h;
      const n = 5;
      vm.Vector3 dir(double k) =>
          side * math.cos(k * _tau / n) + out * math.sin(k * _tau / n);
      for (var k = 0; k < n; k++) {
        final normal = dir(k + 0.5) + up * (0.16 / math.max(h, 0.2))
          ..normalize();
        void put(vm.Vector3 p, double g) => film.vertex(
          p,
          0,
          0,
          vm.Vector4(1 - end, g, 0, 1),
          normal: normal,
          kind: Film.ice,
        );
        put(base + dir(k * 1.0) * 0.16, 0);
        put(base + dir(k + 1.0) * 0.16, 0);
        put(top, 1);
      }
    }
  }
}

/// Dalganın örgüsü: enine ve kesiti boyunca dilimlenmiş yüzey.
class _Wave {
  _Wave(this.material, sc.Scene scene) {
    final uv = Float32List(_count * 2), index = <int>[];
    for (var i = 0; i <= _across; i++) {
      for (var j = 0; j <= _along; j++) {
        final k = i * (_along + 1) + j;
        uv[2 * k] = i / _across * 2 - 1;
        uv[2 * k + 1] = j / _along;
        if (i < _across && j < _along) {
          index.addAll([k, k + 1, k + _along + 1]);
          index.addAll([k + 1, k + _along + 2, k + _along + 1]);
        }
      }
    }
    _uv = uv;
    _index = index;
    _geometry = sc.MeshGeometry.fromArrays(
      positions: _p,
      normals: _n,
      texCoords: _uv,
      colors: _c,
      indices: _index,
      storage: sc.GeometryStorage.updatable,
    );
    node = sc.Node(mesh: sc.Mesh(_geometry, material))
      ..frustumCulled = false
      ..visible = false;
    scene.add(node);
  }

  static const _across = 44, _along = 30;
  static const _count = (_across + 1) * (_along + 1);

  final sc.FmatMaterial material;
  late final sc.Node node;
  late final sc.MeshGeometry _geometry;
  final _p = Float32List(_count * 3), _n = Float32List(_count * 3);
  final _c = Float32List(_count * 4);
  late final Float32List _uv;
  late final List<int> _index;

  /// Kesit: ileri ve yukarı; [c] tepesinin öne kıvrılışı, 1'de yere iner.
  static List<(double, double)> _profile(double c) {
    final d = math.max(0, c - 0.55) / 0.45;
    return [
      (-1.0, 0),
      (-0.62, 0.13),
      (-0.3, 0.52),
      (-0.06, 0.93 - 0.25 * d),
      (0.12 + 0.3 * c, 1.02 - 0.1 * c - 0.45 * d),
      (0.2 + 0.62 * c, 0.93 - 0.32 * c - 0.5 * d),
      (0.13 + 0.42 * c, 0.74 - 0.2 * c - 0.35 * d),
      (0.08 + 0.12 * c, 0.45 - 0.2 * d),
      (0.2, 0.15),
      (0.55, 0),
    ];
  }

  static double _spline(double a, double b, double c, double d, double t) =>
      0.5 *
      (2 * b +
          (c - a) * t +
          (2 * a - 5 * b + 4 * c - d) * t * t +
          (3 * b - a - 3 * c + d) * t * t * t);

  static (double, double) _curve(List<(double, double)> p, double u) {
    final x = u * (p.length - 1), i = math.min(x.floor(), p.length - 2);
    final t = x - i;
    final a = p[math.max(i - 1, 0)], b = p[i], c = p[i + 1];
    final d = p[math.min(i + 2, p.length - 1)];
    return (
      _spline(a.$1, b.$1, c.$1, d.$1, t),
      _spline(a.$2, b.$2, c.$2, d.$2, t),
    );
  }

  /// [at] dibinin ortası, [way] aktığı yön, [height] yüksekliği, [half] yarı
  /// genişliği, [curl] kıvrılışı, [gap] ortasındaki açıklık, [arms] yanlarının
  /// öne geçişi.
  void put(
    vm.Vector3 at,
    vm.Vector3 way,
    double height,
    double half,
    double curl,
    double gap,
    double arms,
    double t, {
    double power = 1,
    double whale = -9,
  }) {
    if (height <= 0.02 || power <= 0.01) return;
    node.visible = true;
    const row = _along + 1;
    for (var i = 0; i <= _across; i++) {
      final u = i / _across * 2 - 1;
      final c = math.max(
        0.0,
        curl * (1 - 0.35 * u * u) +
            0.05 * math.sin(u * 7 + t * 2) * math.min(1, curl * 4),
      );
      final k = _profile(c);
      final h =
          math.pow(math.max(0, 1 - u * u), 0.85) *
          (1 - gap * math.exp(-math.pow(u / 0.3, 2))) *
          (1 +
              0.07 * math.sin(u * 5.3 + t * 2.3) +
              0.05 * math.sin(u * 11 - t * 3.1));
      for (var j = 0; j <= _along; j++) {
        final (s, z) = _curve(k, j / _along);
        final q = i * row + j;
        final f = s * height * 0.85 * (0.45 + 0.55 * h) + arms * u * u * half;
        _p[q * 3] = at.x + way.x * f + way.z * u * half;
        _p[q * 3 + 1] = z * height * h;
        _p[q * 3 + 2] = at.z + way.z * f - way.x * u * half;
        _c[q * 4] = math.max(0, z) * math.min(1, h * 1.02);
        _c[q * 4 + 3] = 1;
      }
    }
    _normals();
    _geometry.rebuild(
      positions: _p,
      normals: _n,
      texCoords: _uv,
      colors: _c,
      indices: _index,
    );
    material.parameters
      ..setFloat('zaman', t % 600)
      ..setFloat('guc', power)
      ..setFloat('balina', whale)
      ..setFloat('kirilma', curl);
  }

  void _normals() {
    _n.fillRange(0, _n.length, 0);
    for (var f = 0; f < _index.length; f += 3) {
      final a = _index[f] * 3, b = _index[f + 1] * 3, c = _index[f + 2] * 3;
      final ux = _p[b] - _p[a], uy = _p[b + 1] - _p[a + 1];
      final uz = _p[b + 2] - _p[a + 2];
      final vx = _p[c] - _p[a], vy = _p[c + 1] - _p[a + 1];
      final vz = _p[c + 2] - _p[a + 2];
      final nx = uy * vz - uz * vy, ny = uz * vx - ux * vz;
      final nz = ux * vy - uy * vx;
      for (final k in [a, b, c]) {
        _n[k] += nx;
        _n[k + 1] += ny;
        _n[k + 2] += nz;
      }
    }
    for (var k = 0; k < _n.length; k += 3) {
      final l = math.sqrt(
        _n[k] * _n[k] + _n[k + 1] * _n[k + 1] + _n[k + 2] * _n[k + 2],
      );
      if (l < 1e-9) {
        _n[k + 1] = 1;
        continue;
      }
      _n[k] /= l;
      _n[k + 1] /= l;
      _n[k + 2] /= l;
    }
  }
}

class _Sea {
  _Sea(this.wave);

  final _Wave wave;
  final seedA = random.nextDouble() * 9, seedB = random.nextDouble() * 9;

  /// Altındaki dalganın yükselişi (Talay Oğlu) ve düştükten sonra geçen süre.
  double ride = 0, sinceFall = 9;

  /// Dalgaların yerde bıraktığı su; sonuncusu uzamakta olabilir.
  final trails = <_Trail>[];
  _Trail? open;
}

/// Dalganın geçtiği yol: su bir süre durur, sonra toprak onu çeker.
class _Trail {
  final path = <({vm.Vector3 at, double half, double born})>[];
  final seed = random.nextDouble() * 9;

  static const _stay = 1.1, _soak = 1.9;

  void reach(vm.Vector3 at, double half, double now) {
    final p = v3(at.x, 0.012, at.z);
    // Duran dalganın altındaki su kurumaz.
    if (path.isNotEmpty && path.last.at.distanceTo(p) < 0.1) {
      path.last = (at: path.last.at, half: half, born: now);
      return;
    }
    path.add((at: p, half: half, born: now));
  }

  bool dry(double now) => path.isEmpty || now - path.last.born > _stay + _soak;

  static const _rows = 18;

  /// Çizilen şerit sudan bu kadar geniştir: kıyı çizgisini gölgelendirici
  /// çizer, su şeridin düz kenarına hiç dayanmaz.
  static const _room = 1.5;

  /// Suyun yüzü: öne yürüyen, tepesi sivri dalgalar. [a] enine, [s] boyuna yer.
  double _swell(double a, double s, double t) {
    double crest(double x) => math.pow(0.5 + 0.5 * math.sin(x), 2.2).toDouble();
    return 0.72 *
            crest(7.2 * s - 5 * t + 0.9 * math.sin(2.1 * a + 0.6 * t + seed)) +
        0.28 * crest(5.1 * s + 5.7 * a - 3.4 * t + seed);
  }

  /// Yolun iki ucuna, kıyının kıvrılacağı yer eklenir.
  List<({vm.Vector3 at, double half, double born})> _roomy() {
    ({vm.Vector3 at, double half, double born}) past(int end, int near) {
      final e = path[end], way = (e.at - path[near].at)..normalize();
      return (at: e.at + way * (e.half * 0.5), half: e.half, born: e.born);
    }

    final n = path.length;
    return [past(0, 1), ...path, past(n - 1, n - 2)];
  }

  void paint(Layer film, double now) {
    if (this.path.length < 2) return;
    final path = _roomy();
    final run = <double>[0];
    for (var i = 1; i < path.length; i++) {
      run.add(run.last + path[i].at.distanceTo(path[i - 1].at));
    }
    final points = <vm.Vector3>[], tints = <vm.Vector4>[], ups = <double>[];
    for (final (i, p) in path.indexed) {
      final way =
          path[math.min(i + 1, path.length - 1)].at -
                path[math.max(i - 1, 0)].at
            ..normalize();
      final age = now - p.born;
      final dry = ((age - _stay) / _soak).clamp(0.0, 1.0);
      // Düz bir yol gibi durmasın: eni yer yer açılıp daralır, ekseni salınır.
      final bend = run[i] * 1.5 + seed * 5;
      final half = p.half * _room * (1 + 0.16 * math.sin(bend * 1.35 + 2));
      final drift = 0.2 * p.half * math.sin(bend);
      final cap = math.min(run[i], run.last - run[i]) / half;
      // Dalga geçince kabarık, sonra ağır ağır yatışır.
      final power =
          0.3 * (1 + 0.4 * math.exp(-2 * age)) * (1 - ease(0.05, 0.6, dry));
      for (var k = 0; k <= _rows; k++) {
        final side = k / _rows * 2 - 1;
        final d = side * side + math.pow(1 - math.min(cap, 1), 2);
        final x = half * side + drift;
        final up = _swell(x, run[i], now);
        points.add(
          p.at +
              v3(
                way.z * x,
                up * power * math.max(0, 1 - d * d * 1.6),
                -way.x * x,
              ),
        );
        ups.add(up);
        tints.add(vm.Vector4(dry, now % 600, cap, seed));
      }
    }
    const row = _rows + 1;
    final normals = [
      for (var q = 0; q < points.length; q++)
        () {
          final i = q ~/ row, k = q % row;
          final along =
              points[math.min(i + 1, path.length - 1) * row + k] -
              points[math.max(i - 1, 0) * row + k];
          final across =
              points[i * row + math.min(k + 1, _rows)] -
              points[i * row + math.max(k - 1, 0)];
          final n = along.cross(across);
          if (n.y < 0) n.negate();
          return n.length2 < 1e-12 ? v3(0, 1) : (n..normalize());
        }(),
    ];
    void put(int q) => film.vertex(
      points[q],
      (q % row) / _rows * 2 - 1,
      ups[q],
      tints[q],
      normal: normals[q],
      kind: Film.trail,
    );
    for (var i = 1; i < path.length; i++) {
      for (var k = 0; k < _rows; k++) {
        final a = (i - 1) * row + k, b = i * row + k;
        [a, a + 1, b + 1, a, b + 1, b].forEach(put);
      }
    }
  }
}

/// Talay Han'ın denizi: rakibin üstüne kırılan dalga, Talay Oğlu'nu taşıyan
/// su, düşerken durulan su.
class Seas extends StageEffect {
  final _seas = <Actor, _Sea>{};

  @override
  bool wants(ModelSpec spec) => spec.has('deniz');

  late ArenaStage _stage;

  @override
  Future<void> open(ArenaStage stage) async {
    _stage = stage;
    _material = await [
      for (var i = 0; i < mostFighters; i++) ModelBank.material('dalga'),
    ].wait;
  }

  /// Boştaki dalga malzemeleri; her dalganın değerleri kendine özeldir.
  late final List<sc.FmatMaterial> _material;
  final _spare = <_Wave>[];

  @override
  void forget(Actor a) {
    final s = _seas.remove(a);
    if (s == null) return;
    s.wave.node.visible = false;
    _spare.add(s.wave);
  }

  @override
  void clear() => _seas.keys.toList().forEach(forget);

  _Sea? _sea(Actor a) {
    if (_seas[a] case final s?) return s;
    final _Wave wave;
    if (_spare.isNotEmpty) {
      wave = _spare.removeLast();
    } else if (_material.isNotEmpty) {
      wave = _Wave(_material.removeLast(), _stage.scene);
    } else {
      return null;
    }
    return _seas[a] = _Sea(wave);
  }

  static void _drop(
    Layers l,
    vm.Vector3 at,
    vm.Vector3 v,
    double half, [
    double life = 0.9,
  ]) => l.particles.drop(at, v, half, life: life);

  static void _wet(_Sea o, vm.Vector3 at, double half, double now) {
    if (o.open == null) o.trails.add(o.open = _Trail());
    o.open!.reach(at, half, now);
  }

  /// Rakibin üstünde patlayan su.
  static void _burst(Layers l, vm.Vector3 at, vm.Vector3 way, double size) {
    for (var i = 0; i < 40 * size; i++) {
      final e = i * 2.4, q = 0.5 + random.nextDouble() * 1.6;
      _drop(
        l,
        at +
            v3(
              spread(0.35 * size),
              0.3 + random.nextDouble() * 0.8 * size,
              spread(0.35 * size),
            ),
        v3(
          math.cos(e) * q + way.x * 1.1,
          1.2 + random.nextDouble() * 2.6,
          math.sin(e) * q + way.z * 1.1,
        ),
        0.018 + random.nextDouble() * 0.04,
      );
    }
  }

  static void _puddle(
    Layers l,
    vm.Vector3 at,
    double r,
    double power,
    double t,
    double calm,
    double seed,
  ) {
    if (power <= 0.01) return;
    l.film.flat(
      v3(at.x, 0.015, at.z),
      math.max(r, 0.01),
      vm.Vector4(power, t % 600, calm, seed),
      kind: Film.puddle,
    );
  }

  @override
  void step(ArenaStage stage, double dt) {
    for (final a in stage.actors) {
      final d = a.spec.effect('deniz');
      if (d == null) continue;
      final o = _sea(a);
      if (o == null) continue;
      o.wave.node.visible = false;
      o.trails.removeWhere((x) => x != o.open && x.dry(stage.now));
      for (final x in o.trails) {
        x.paint(stage.layers.film, stage.now);
      }
      final s = a.hitting;
      if (s != null && d['at'] != null) _crash(a, s, d, o, stage, dt);
      if (d['kay'] != null) _surf(a, s, number(d['kay']), o, stage, dt);
      _calm(a, d, o, stage, dt);
    }
  }

  /// Arkasında yükselir, yanından geçip rakibin üstüne kırılır.
  void _crash(
    Actor a,
    Strike s,
    Map<String, dynamic> d,
    _Sea o,
    ArenaStage stage,
    double dt,
  ) {
    final t = a.t,
        hit = a.spec.hitAt,
        b = number(d['boy']),
        at = number(d['at']);
    final full = number(d['dolu']),
        way = s.forward,
        whale = d['balina'] == true;
    final back = -0.75 - 0.35 * b;
    final u = ((t - at) / (hit - at)).clamp(0.0, 1.0);
    final rise = ease(number(d['kalk']), full, t);
    final end = ease(hit + 0.06, hit + 0.55, t);
    final x =
        back + (s.distance - 0.22 * b - back) * math.pow(u, 1.5) + 0.35 * end;
    final gap = 1 - ease(0.1, 0.9, x);
    final h =
        (0.75 + 0.75 * b) * rise * (1 - end) * (1 + 0.03 * math.sin(t * 5));
    final p = a.ground + way * x;
    o.wave.put(
      p,
      way,
      h,
      (0.75 + 0.5 * b) * (0.55 + 0.45 * rise),
      0.12 * rise +
          0.13 * ease(full, at, t) +
          0.3 * ease(0.4, 1, u) +
          0.45 * ease(hit - 0.06, hit + 0.3, t),
      (whale ? 0.26 : 0.42) * gap,
      0.38 * gap - 0.16 * (1 - gap),
      t,
      power: 1 - ease(hit + 0.38, hit + 0.58, t),
      whale: whale
          ? -1.3 + 2.5 * ((t - at + 0.25) / (hit - at + 0.3)).clamp(0.0, 1.0)
          : -9,
    );
    final l = stage.layers;
    if (t >= at - 0.1 && t < hit + 0.3) {
      // Kırılınca rakibin ardına yayılır.
      final past = 1.15 * ease(hit, hit + 0.3, t);
      _wet(o, p + way * past, (0.8 + 0.5 * b) * 0.95, stage.now);
    } else {
      o.open = null;
    }
    if (rise > 0.1 && t < at) {
      _puddle(
        l,
        a.ground + way * back,
        (0.7 + 0.6 * b) * rise,
        rise,
        t,
        0,
        o.seedA,
      );
    } else if (t >= at && t < hit + 0.25) {
      // Önüne süpürdüğü su.
      _puddle(l, p, 0.7 + 0.55 * b, 0.8, t, 0, o.seedA);
    }
    if (t < hit && random.nextDouble() < dt * 60 * b * rise) {
      final e = spread(1);
      _drop(
        l,
        p + v3(way.z * e * b, h * 0.95, -way.x * e * b),
        v3(
          way.x * u * 3 + spread(0.4),
          0.9 + random.nextDouble(),
          way.z * u * 3 + spread(0.4),
        ),
        0.014 + random.nextDouble() * 0.02,
        0.7,
      );
    }
    if (t >= hit && a.once((this, 'kir'))) _burst(l, s.foe.ground, way, b);
  }

  /// Talay Oğlu'nu taşıyan dalga.
  void _surf(
    Actor a,
    Strike? s,
    double height,
    _Sea o,
    ArenaStage stage,
    double dt,
  ) {
    final t = a.t, back = a.motion == 'geri';
    final on =
        back || a.motion == 'kosu' || (s != null && (t < 0.34 || t > 0.85));
    o.ride += ((on ? 1 : 0) - o.ride) * math.min(1, dt * (on ? 9 : 14));
    final l = stage.layers, forward = a.strike?.forward ?? a.facing;
    if (on && o.ride > 0.3) {
      _wet(o, a.ground, 0.75, stage.now);
    } else {
      o.open = null;
    }
    if (o.ride > 0.03) {
      final way = back || (s != null && t > 0.6) ? -forward : forward;
      final crash = s != null && t < 0.6 ? ease(0.05, 0.4, t) : 0.0;
      o.wave.put(
        a.ground + way * (0.02 + 0.75 * crash),
        way,
        (height + 0.2) * o.ride,
        0.85,
        0.35 + 0.5 * crash,
        0,
        -0.22,
        stage.now,
        power: math.min(1, o.ride * 1.5),
      );
      _puddle(
        l,
        a.ground - way * 0.2,
        0.95 * o.ride,
        o.ride * 0.9,
        stage.now,
        0,
        o.seedA,
      );
      if (random.nextDouble() < dt * 34) {
        _drop(
          l,
          a.ground + v3(spread(0.5), 0.15, spread(0.5)),
          v3(
            -way.x + spread(0.5),
            1 + random.nextDouble(),
            -way.z + spread(0.5),
          ),
          0.014 + random.nextDouble() * 0.02,
          0.6,
        );
      }
    }
    if (s != null && t >= a.spec.hitAt - 0.05 && a.once((this, 'zıpkın'))) {
      _burst(l, a.ground + forward * 0.9, forward, 0.55);
    }
  }

  /// Yarım kalan son dalga: ayaklarının dibine dökülür ve durulur.
  void _calm(
    Actor a,
    Map<String, dynamic> d,
    _Sea o,
    ArenaStage stage,
    double dt,
  ) {
    final dead = a.motion == 'olum';
    o.sinceFall = dead ? 0 : o.sinceFall + dt;
    if (o.sinceFall >= 0.8) return;
    final l = stage.layers, way = a.facing, b = number(d['boy']);
    final fall = d['olum'] as Map, pour = number(fall['dok']);
    final s = dead ? a.t : 99.0;
    final rise = ease(number(fall['kalk']), pour - 0.35, s);
    final poured = ease(pour, pour + 0.42, s);
    if (poured < 1) {
      o.wave.put(
        a.ground + way * (-0.75 + 0.45 * poured),
        way,
        (0.45 + 0.35 * b) * rise * (1 - poured),
        0.65 + 0.35 * b,
        0.1,
        0.45,
        0.3,
        s,
        power: 1 - ease(0.7, 1, poured),
      );
    }
    if (s >= pour && s < pour + 1 && a.once((this, 'dok'))) {
      for (var i = 0; i < 26; i++) {
        final e = i * 2.4;
        _drop(
          l,
          a.ground + v3(spread(0.5), 0.4, spread(0.5)),
          v3(math.cos(e), 0.6 + random.nextDouble(), math.sin(e)),
          0.018 + random.nextDouble() * 0.03,
          0.7,
        );
      }
    }
    _puddle(
      l,
      a.ground - way * (0.35 * (1 - ease(pour, pour + 0.6, s))),
      (0.95 + 0.3 * b) * (0.45 * rise + 0.55 * ease(pour, pour + 1.3, s)),
      math.min(1, rise * 2) * (1 - ease(0, 0.7, o.sinceFall)),
      stage.now,
      ease(pour + 0.5, pour + 1.9, s),
      o.seedA,
    );
  }
}
