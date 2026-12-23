/// Yer takımının efektleri: Dağ Hanı'nın kayası, Bayanay'ın oku, Şahmeran'ın
/// zehirli suyu.
library;

import 'dart:math' as math;

import 'package:vector_math/vector_math.dart' as vm;

import 'fighter.dart';
import 'layers.dart';
import 'spec.dart';
import 'stage.dart';

const _tau = 2 * math.pi;

/// Kesilmiş taş: kahramanlarla aynı boyalı ışık; üstü yosunlu ya da karlı.
Shape _stone(int seed, vm.Vector3? cover, int cuts) {
  var s = seed;
  double r() => (s = (s * 16807) % 2147483647) / 2147483647;
  final planes = [
    for (var i = 0; i < 13; i++)
      (v3(r() - 0.5, r() - 0.5, r() - 0.5)..normalize(), 0.66 + r() * 0.2),
  ];
  final g = (1 + math.sqrt(5)) / 2;
  final corners = [
    v3(-1, g), v3(1, g), v3(-1, -g), v3(1, -g), //
    v3(0, -1, g), v3(0, 1, g), v3(0, -1, -g), v3(0, 1, -g), //
    v3(g, 0, -1), v3(g, 0, 1), v3(-g, 0, -1), v3(-g, 0, 1),
  ];
  const faces = [
    [0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], //
    [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8], //
    [3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], //
    [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1],
  ];
  vm.Vector3 cut(vm.Vector3 p) {
    p.normalize();
    for (final (n, c) in planes) {
      final d = p.dot(n) - c;
      if (d > 0) p.addScaled(n, -d);
    }
    return v3(p.x * 1.12, p.y, p.z * 0.95);
  }

  final points = <vm.Vector3>[], normals = <vm.Vector3>[];
  final colors = <vm.Vector4>[];
  void face(vm.Vector3 a, vm.Vector3 b, vm.Vector3 c) {
    final n = (b - a).cross(c - a)..normalize();
    final m = (a + b + c) / 3;
    final l =
        0.9 +
        0.07 * math.sin(m.x * 4 + m.y * 5) +
        0.05 * math.sin(m.z * 6 - m.y * 3);
    final top =
        cover != null && n.y > 0.35 + 0.25 * math.sin(m.x * 7 + m.z * 6);
    final t = (top ? cover : v3(0.5, 0.46, 0.41)) * l;
    points.addAll([a, b, c]);
    normals.addAll([n, n, n]);
    final k = vm.Vector4(t.x, t.y, t.z, 1);
    colors.addAll([k, k, k]);
  }

  for (final f in faces) {
    final [a, b, c] = [for (final i in f) corners[i]];
    vm.Vector3 at(int i, int j) =>
        cut(a + (b - a) * (i / cuts) + (c - a) * (j / cuts));
    for (var i = 0; i < cuts; i++) {
      for (var j = 0; j < cuts - i; j++) {
        face(at(i, j), at(i + 1, j), at(i, j + 1));
        if (j < cuts - i - 1) {
          face(at(i + 1, j), at(i + 1, j + 1), at(i, j + 1));
        }
      }
    }
  }
  return Shape(points, normals, colors);
}

class _Rock {
  _Rock(this.self, this.strike, this.shape) : info = self.spec.effect('kaya')!;

  final Actor self;
  final Strike strike;
  final Shape shape;
  final Map<String, dynamic> info;
  double t = 0;
  vm.Vector3? from;
  vm.Vector3 at = v3();
  final turn = v3();

  double num_(String k) => (info[k] as num).toDouble();
  late final double size = num_('boy');
}

class _Chip {
  _Chip(this.at, this.v, this.size, this.shape);

  final vm.Vector3 at, v;
  double size;
  final Shape shape;
  double t = 0, a = 0, b = 0;
  final life = 0.9 + random.nextDouble() * 0.4;
}

/// Yerden kopup rakibe uçan kaya ve saçılan taşlar.
class Rocks extends StageEffect {
  final _rocks = <_Rock>[];
  final _chips = <_Chip>[];

  static final _big = <int, Shape>{};
  static final _small = [for (var i = 1; i <= 3; i++) _stone(i * 977, null, 2)];
  static final _cover = {1: v3(0.33, 0.42, 0.16), 3: v3(0.6, 0.64, 0.7)};

  @override
  bool wants(ModelSpec s) => s.has('kaya');

  @override
  void clear() {
    _rocks.clear();
    _chips.clear();
  }

  void _scatter(vm.Vector3 at, int n, double speed, double size) {
    for (var i = 0; i < n; i++) {
      final e = i * 2.4 + random.nextDouble();
      final h = speed * (0.25 + 0.3 * random.nextDouble());
      _chips.add(
        _Chip(
          at.clone(),
          v3(
            math.cos(e) * h,
            speed * (0.5 + 0.6 * random.nextDouble()),
            math.sin(e) * h,
          ),
          size * (0.5 + random.nextDouble()),
          _small[i % 3],
        ),
      );
    }
  }

  @override
  void step(ArenaStage stage, double dt) {
    for (final a in stage.actors) {
      final s = a.hitting, k = a.spec.effect('kaya');
      if (s == null || k == null || a.t < (k['cik'] as num)) continue;
      if (!a.once(this)) continue;
      final tier = a.spec.tier;
      _rocks.add(
        _Rock(a, s, _big[tier] ??= _stone(4711 * tier, _cover[tier], 4)),
      );
    }
    final solid = stage.layers.solid;
    _rocks.removeWhere((x) => !_fly(x, dt, stage));
    for (final x in _rocks) {
      solid.shape(
        x.shape,
        vm.Matrix4.translation(x.at) *
            vm.Matrix4.rotationX(x.turn.x) *
            vm.Matrix4.rotationY(x.turn.y) *
            vm.Matrix4.rotationZ(x.turn.z) *
            vm.Matrix4.diagonal3Values(x.size, x.size, x.size),
      );
    }
    _chips.removeWhere((c) {
      c.t += dt;
      c.v.y -= 9 * dt;
      c.at.addScaled(c.v, dt);
      if (c.at.y < c.size * 0.5) {
        c.at.y = c.size * 0.5;
        c.v
          ..scale(0.35)
          ..y = c.v.y.abs() * 0.6;
      } else {
        c.a += dt * 8;
        c.b += dt * 6;
      }
      if (c.t > c.life) c.size *= math.max(0, 1 - dt * 7);
      solid.shape(
        c.shape,
        vm.Matrix4.translation(c.at) *
            vm.Matrix4.rotationX(c.a) *
            vm.Matrix4.rotationY(c.b) *
            vm.Matrix4.diagonal3Values(c.size, c.size, c.size),
      );
      return c.t > c.life + 0.5;
    });
  }

  bool _fly(_Rock x, double dt, ArenaStage stage) {
    final first = x.t == 0;
    x.t += dt;
    final [ox, oz] = [for (final v in x.info['yer'] as List) (v as num) * 1.0];
    final hang = x.num_('asili'), launch = x.num_('at') - x.num_('cik');
    if (x.from == null && x.t < launch) {
      final u = math.min(x.t / hang, 1.0);
      final e = 1 - math.pow(1 - u, 2.6).toDouble();
      final y =
          -x.size +
          (x.num_('kalk') + x.size) * e +
          (u >= 1 ? 0.02 * math.sin((x.t - hang) * 9) : 0);
      x.at = x.self.local(v3(ox, y, -oz));
      x.turn.setValues(0.5 * e, 0.9 * x.t + x.self.yaw, 0.35 * e);
      final foot = x.self.local(v3(ox, 0, -oz));
      stage.marks.add((
        at: foot,
        size: x.size,
        power: math.min(x.t / 0.1, 1),
        height: math.max(0, y),
      ));
      if (first) {
        _scatter(foot..y = 0.02, 9, 3.4, x.size * 0.2);
        stage.layers.particles.slam(foot, 0.5);
      }
      return true;
    }
    final from = x.from ??= x.at.clone();
    final foe = x.strike.foe;
    final u = math.min((x.t - launch) / 0.42, 1.0);
    // Gövdenin önüne çarpar.
    final to = foe.ground + v3(0, 1.05) - x.strike.forward * 0.45;
    if (u >= 1 - foe.guard / 0.42) x.strike.land();
    x.at = from + (to - from) * u + v3(0, 0.3 * math.sin(math.pi * u));
    x.turn
      ..x += dt * 9
      ..z += dt * 5;
    if (u < 1) return true;
    _scatter(to, 14, 3.2, x.size * 0.36);
    for (var i = 0; i < 10; i++) {
      stage.layers.particles.dust(
        to + v3(spread(0.2), spread(0.2), spread(0.2)),
        v3(spread(0.9), 0.3 + spread(0.4), spread(0.9)),
        0.3,
        0.9,
        0.7,
      );
    }
    return false;
  }
}

/// Bir kemiğe saplanıp onunla birlikte sallanan parça.
class Stuck {
  Stuck(this.foe, vm.Matrix4 world)
    : _local = vm.Matrix4.inverted(foe.frame('gogus')) * world;

  final Fighter foe;
  final vm.Matrix4 _local;

  vm.Matrix4 get world => foe.frame('gogus') * _local;
}

class _Arrow {
  _Arrow(this.strike, this.shape, this.from, this.to)
    : time = from.distanceTo(to) / 17;

  final Strike strike;
  final Shape shape;
  final vm.Vector3 from, to;
  final double time;
  double t = 0;
  Stuck? stuck;

  vm.Matrix4 at(double u) {
    vm.Vector3 p(double v) =>
        from + (to - from) * v + v3(0, 0.1 * math.sin(math.pi * v));
    final a = p(u), z = (p(u + 0.02) - a)..normalize();
    final x = v3(0, 1).cross(z)..normalize();
    final y = z.cross(x);
    return vm.Matrix4.columns(
      vm.Vector4(x.x, x.y, x.z, 0),
      vm.Vector4(y.x, y.y, y.z, 0),
      vm.Vector4(z.x, z.y, z.z, 0),
      vm.Vector4(a.x, a.y, a.z, 1),
    );
  }
}

/// Yaydan çıkan ok: hafif kavisle göğse saplanır, titrer, sonra kaybolur.
class Arrows extends StageEffect {
  final _all = <_Arrow>[];

  @override
  bool wants(ModelSpec s) => s.has('ok');

  @override
  void clear() => _all.clear();

  /// Ucu +z'ye bakan ok.
  static Shape _make(double size) {
    final points = <vm.Vector3>[], normals = <vm.Vector3>[];
    final colors = <vm.Vector4>[];
    void tri(vm.Vector3 a, vm.Vector3 b, vm.Vector3 c, vm.Vector4 k) {
      points.addAll([a, b, c]);
      normals.addAll([v3(0, 1), v3(0, 1), v3(0, 1)]);
      colors.addAll([k, k, k]);
    }

    final wood = vm.Vector4(0.58, 0.41, 0.24, 0);
    final iron = vm.Vector4(0.65, 0.64, 0.6, 0);
    final down = vm.Vector4(0.8, 0.74, 0.62, 0);
    vm.Vector3 rim(double r, double e, double z) =>
        v3(math.cos(e) * r, math.sin(e) * r, z);
    for (var i = 0; i < 6; i++) {
      final a = i * _tau / 6, b = (i + 1) * _tau / 6;
      const r = 0.013;
      final z0 = -size * 0.46, z1 = size * 0.46;
      tri(rim(r, a, z0), rim(r, b, z0), rim(r, b, z1), wood);
      tri(rim(r, a, z0), rim(r, b, z1), rim(r, a, z1), wood);
    }
    for (var i = 0; i < 4; i++) {
      final a = i * _tau / 4, b = (i + 1) * _tau / 4;
      tri(
        rim(0.032, a, size * 0.42),
        rim(0.032, b, size * 0.42),
        v3(0, 0, size * 0.55),
        iron,
      );
    }
    for (var i = 0; i < 3; i++) {
      final e = i * math.pi / 3;
      final z0 = -size * 0.44, z1 = -size * 0.28;
      final a = rim(0.045, e, z0), b = rim(0.045, e + math.pi, z0);
      final c = rim(0.045, e, z1), d = rim(0.045, e + math.pi, z1);
      tri(a, b, d, down);
      tri(a, d, c, down);
    }
    return Shape(points, normals, colors);
  }

  final _shapes = <double, Shape>{};

  @override
  void step(ArenaStage stage, double dt) {
    for (final a in stage.actors) {
      final s = a.hitting, k = a.spec.effect('ok');
      if (s == null || k == null || a.t < (k['at'] as num)) continue;
      if (!a.once(this)) continue;
      final size = (k['boy'] as num).toDouble();
      final p0 = a.bone(k['kemik'] as String), p1 = s.foe.bone('gogus');
      final way = (p1 - p0)..normalize();
      _all.add(
        _Arrow(
          s,
          _shapes[size] ??= _make(size),
          p0 + way * (size / 2 + 0.2),
          p1 - way * (size * 0.45),
        ),
      );
    }
    const stay = 1.5;
    _all.removeWhere((x) {
      x.t += dt;
      var m = vm.Matrix4.identity();
      if (x.stuck == null) {
        m = x.at(math.min(x.t / x.time, 1));
        if (x.t >= x.time) {
          x.stuck = Stuck(x.strike.foe, m);
          x.t = 0;
          x.strike.land();
        }
      } else {
        // Saplanınca titrer.
        final k = math.max(1 - math.max(x.t - stay, 0) / 0.25, 1e-3);
        m =
            x.stuck!.world *
            vm.Matrix4.rotationX(
              0.1 * math.sin(x.t * 70) * math.exp(-x.t * 9),
            ) *
            vm.Matrix4.diagonal3Values(k, k, k);
      }
      if (x.t > stay + 0.25) return true;
      stage.layers.solid.shape(x.shape, m);
      return false;
    });
  }
}

class _Stream {
  _Stream(this.self, this.strike) : info = self.spec.effect('su')!;

  final Actor self;
  final Strike strike;
  final Map<String, dynamic> info;
  double t = 0;
  bool splashed = false;
  final born = <int, vm.Vector3>{};
}

/// Fırlatılan zehirli su: başı önde, arkası damlalara dağılan akıntı ve
/// hedefte sıçrama.
class Venom extends StageEffect {
  final _all = <_Stream>[];

  static const _fly = 0.4, _rings = 34;

  @override
  bool wants(ModelSpec s) => s.has('su');

  @override
  void clear() => _all.clear();

  @override
  void step(ArenaStage stage, double dt) {
    for (final a in stage.actors) {
      final s = a.hitting, k = a.spec.effect('su');
      if (s == null || k == null || a.t < (k['at'] as num)) continue;
      if (!a.once(this)) continue;
      _all.add(_Stream(a, s));
    }
    _all.removeWhere((x) => !_flow(x, dt, stage.layers));
  }

  bool _flow(_Stream x, double dt, Layers layers) {
    x.t += dt;
    final thick = (x.info['kalin'] as num).toDouble();
    final span = (x.info['akis'] as num).toDouble();
    final bones = x.info['kemik'] as List;
    final mouth = v3();
    for (final b in bones) {
      final [name, up] = b as List;
      mouth.add(x.self.bone(name as String, (up as num).toDouble()));
    }
    mouth.scale(1 / bones.length);
    final foe = x.strike.foe;
    final to = foe.ground + v3(0, 1.1) - x.strike.forward * 0.3;
    // j: 0 baş, 1 kuyruk; su çıktığı noktadan hedefe kavisle gider.
    vm.Vector3 at(double j, double u, double stray) {
      final from = x.born[(j * _rings).round()] ?? mouth;
      final s = stray * thick * math.sin(math.pi * math.min(u * 1.2, 1));
      return from +
          (to - from) * u +
          v3(
            math.cos(j * 17) * s,
            0.32 * math.sin(math.pi * u) + math.sin(j * 17) * s,
            math.sin(j * 9) * s,
          );
    }

    double part(double j) => (x.t - span * j) / _fly;
    final path = <vm.Vector3>[], radius = <double>[];
    for (var i = 0; i <= _rings; i++) {
      final j = i / _rings, u = part(j);
      if (u >= 0) x.born.putIfAbsent(i, mouth.clone);
      path.add(at(j, u.clamp(0.0, 1.0), 0.35 * j));
      // Yuvarlak baş, incelen kuyruk.
      final body =
          math.sqrt(math.min(j * 9, 1)) *
          (1 - 0.75 * j) *
          (1 + 0.16 * math.sin(i * 1.1 - x.t * 26));
      radius.add(
        i == _rings || u < 0 || u >= 1
            ? 0.12 * thick * (u < 0 ? math.max(0, 1 + u * 3) : 0)
            : thick * body,
      );
    }
    final c = vm.Vector4(1, 0, 0, 0);
    layers.film.tube(
      path,
      (i) => radius[i],
      (_, _) => c,
      sides: 10,
      kind: Film.venom,
    );
    if (random.nextDouble() < dt * 40 && x.t < _fly + span * 0.6) {
      final j = random.nextDouble() * 0.6, u = part(j);
      if (u > 0.05 && u < 0.95) {
        layers.particles.drop(
          at(j, u, 1.9),
          (to - mouth) * 1.2,
          thick * (0.15 + 0.15 * random.nextDouble()),
          life: 0.35,
          kind: Grain.venom,
        );
      }
    }
    if (x.t >= _fly - foe.guard) x.strike.land();
    if (!x.splashed && x.t >= _fly) {
      x.splashed = true;
      for (var i = 0; i < 26; i++) {
        final e = i * 2.4, h = 0.5 + 1.1 * random.nextDouble();
        layers.particles.drop(
          to,
          v3(math.cos(e) * h, 0.8 + 1.8 * random.nextDouble(), math.sin(e) * h),
          thick * (0.2 + 0.4 * random.nextDouble()),
          life: 1.2,
          kind: Grain.venom,
        );
      }
    }
    return x.t < _fly + span;
  }
}
