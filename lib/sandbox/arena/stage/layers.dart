/// Efektlerin çizildiği ortak katmanlar.
///
/// Her katman her karede baştan doldurulan tek bir örgüdür; bütün
/// savaşçıların taşı, ışığı, suyu ve tozu türüne göre aynı örgüye yazılır.
/// Böylece alandaki efekt sayısı ne olursa olsun çizim sayısı artmaz.
library;

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Color;

import 'package:flutter_scene/scene.dart' as sc;
import 'package:vector_math/vector_math.dart' as vm;

import 'fighter.dart' show linear, pitch;

final random = math.Random();

/// JSON sayısı.
double number(Object? v) => (v as num).toDouble();

/// -[a] ile [a] arasında rastgele.
double spread(double a) => (random.nextDouble() - 0.5) * 2 * a;

vm.Vector3 v3([double x = 0, double y = 0, double z = 0]) =>
    vm.Vector3(x, y, z);

/// [per] saniyedeki sayıdan bu kareye düşen (küsuratı şansa bağlı).
int perFrame(double perSecond, double dt) =>
    (dt * perSecond + random.nextDouble()).floor();

/// Kameranın baktığı yön ve ekranın eksenleri.
final lookDir = vm.Vector3(0, -math.sin(pitch), -math.cos(pitch));
final screenUp = vm.Vector3(0, math.cos(pitch), -math.sin(pitch));
final screenRight = vm.Vector3(1, 0, 0);

/// Ham ışık rengi: sayfanın gölgelendiricileri renk kodunun doğrusal değerini
/// olduğu gibi ekrana ekler.
vm.Vector4 raw(int rgb, double power) => linear(Color(0xFF000000 | rgb), power);

/// Ekran rengi.
vm.Vector4 shown(int rgb, [double a = 1]) => vm.Vector4(
  (rgb >> 16 & 255) / 255,
  (rgb >> 8 & 255) / 255,
  (rgb & 255) / 255,
  a,
);

/// `isik.fmat` türleri.
abstract final class Glow {
  static const flat = 0.0;
  static const soft = 1.0;
  static const ring = 2.0;
  static const beam = 3.0;
  static const spark = 4.0;
  static const hot = 5.0;
}

/// `film.fmat` türleri.
abstract final class Film {
  static const whirlpool = 0.0;
  static const waterWall = 1.0;
  static const darkWater = 2.0;
  static const ripple = 3.0;
  static const ice = 4.0;
  static const puddle = 5.0;
  static const venom = 6.0;
  static const crack = 7.0;
  static const crescent = 8.0;
  static const trail = 9.0;
}

/// Üçgenleri katı bir biçim (kaya, ok, tüy): yer, yön ve ekran rengi.
class Shape {
  Shape(this.points, this.normals, this.colors);

  final List<vm.Vector3> points;
  final List<vm.Vector3> normals;

  /// rgb ekran değeri, a: 1 ışık alır, 0 düz durur.
  final List<vm.Vector4> colors;
}

class Layer {
  Layer(sc.Material material, sc.Scene scene, {double order = 0}) {
    _geometry = sc.MeshGeometry.fromArrays(
      positions: Float32List(9),
      normals: Float32List(9),
      texCoords: Float32List(6),
      texCoords1: Float32List(6),
      colors: Float32List(12),
      storage: sc.GeometryStorage.updatable,
    );
    _node = sc.Node(mesh: sc.Mesh(_geometry, material))
      ..frustumCulled = false
      ..renderOrder = order
      ..visible = false;
    scene.add(_node);
  }

  late final sc.MeshGeometry _geometry;
  late final sc.Node _node;

  var _p = Float32List(3 * 512);
  var _n = Float32List(3 * 512);
  var _u = Float32List(2 * 512);
  var _k = Float32List(2 * 512);
  var _c = Float32List(4 * 512);
  int _count = 0;

  bool get isEmpty => _count == 0;

  void begin() => _count = 0;

  static Float32List _grown(Float32List l) =>
      Float32List(l.length * 2)..setAll(0, l);

  void vertex(
    vm.Vector3 p,
    double u,
    double v,
    vm.Vector4 c, {
    vm.Vector3? normal,
    double kind = 0,
    double param = 0,
  }) {
    if (_count * 3 == _p.length) {
      _p = _grown(_p);
      _n = _grown(_n);
      _u = _grown(_u);
      _k = _grown(_k);
      _c = _grown(_c);
    }
    final i = _count++;
    _p[i * 3] = p.x;
    _p[i * 3 + 1] = p.y;
    _p[i * 3 + 2] = p.z;
    _n[i * 3] = normal?.x ?? 0;
    _n[i * 3 + 1] = normal?.y ?? 1;
    _n[i * 3 + 2] = normal?.z ?? 0;
    _u[i * 2] = u;
    _u[i * 2 + 1] = v;
    _k[i * 2] = kind;
    _k[i * 2 + 1] = param;
    _c[i * 4] = c.x;
    _c[i * 4 + 1] = c.y;
    _c[i * 4 + 2] = c.z;
    _c[i * 4 + 3] = c.w;
  }

  /// Merkezi [at], yarı eksenleri [x] ve [y] olan kare; uv -1..1.
  void quad(
    vm.Vector3 at,
    vm.Vector3 x,
    vm.Vector3 y,
    vm.Vector4 c, {
    double kind = 0,
    double param = 0,
  }) {
    void put(double u, double v) =>
        vertex(at + x * u + y * v, u, v, c, kind: kind, param: param);
    put(-1, -1);
    put(1, -1);
    put(1, 1);
    put(-1, -1);
    put(1, 1);
    put(-1, 1);
  }

  /// Kameraya dönük kare.
  void billboard(
    vm.Vector3 at,
    double half,
    vm.Vector4 c, {
    double kind = 0,
    double param = 0,
    double? height,
  }) => quad(
    at,
    screenRight * half,
    screenUp * (height ?? half),
    c,
    kind: kind,
    param: param,
  );

  /// Yere yatık kare; uv'nin ikinci ekseni ekranın üstüne bakar.
  void flat(
    vm.Vector3 at,
    double half,
    vm.Vector4 c, {
    double kind = 0,
    double param = 0,
  }) => quad(
    at,
    vm.Vector3(half, 0, 0),
    vm.Vector3(0, 0, -half),
    c,
    kind: kind,
    param: param,
  );

  /// [path] boyunca kameraya dönük şerit; [half] ve [color] noktaya göre.
  void ribbon(
    List<vm.Vector3> path,
    double Function(int i) half,
    vm.Vector4 Function(int i) color,
  ) {
    vm.Vector3? a, b;
    for (var i = 0; i < path.length; i++) {
      final along =
          path[math.min(i + 1, path.length - 1)] - path[math.max(i - 1, 0)];
      final side = along.cross(lookDir)..normalize();
      final l = path[i] + side * half(i), r = path[i] - side * half(i);
      if (a != null && b != null) {
        final c0 = color(i - 1), c1 = color(i);
        vertex(a, 0, 0, c0);
        vertex(b, 0, 0, c0);
        vertex(l, 0, 0, c1);
        vertex(l, 0, 0, c1);
        vertex(b, 0, 0, c0);
        vertex(r, 0, 0, c1);
      }
      a = l;
      b = r;
    }
  }

  /// [path] boyunca boru: kesiti [sides] köşeli, yarıçapı noktaya göre.
  void tube(
    List<vm.Vector3> path,
    double Function(int i) radius,
    vm.Vector4 Function(int i, int side) color, {
    int sides = 6,
    double kind = 0,
  }) {
    List<(vm.Vector3, vm.Vector3)>? before;
    for (var i = 0; i < path.length; i++) {
      final t =
          path[math.min(i + 1, path.length - 1)] - path[math.max(i - 1, 0)];
      if (t.length2 < 1e-10) t.setValues(1, 0, 0);
      t.normalize();
      final a = t.cross(t.y.abs() > 0.9 ? vm.Vector3(1, 0, 0) : _y)
        ..normalize();
      final b = t.cross(a);
      final r = radius(i);
      final ring = [
        for (var s = 0; s <= sides; s++)
          () {
            final e = s * 2 * math.pi / sides;
            final n = a * math.cos(e) + b * math.sin(e);
            return (path[i] + n * r, n);
          }(),
      ];
      if (before != null) {
        for (var s = 0; s < sides; s++) {
          void put((vm.Vector3, vm.Vector3) q, int i, int s) =>
              vertex(q.$1, 0, 0, color(i, s), normal: q.$2, kind: kind);
          put(before[s], i - 1, s);
          put(ring[s], i, s);
          put(before[s + 1], i - 1, s + 1);
          put(before[s + 1], i - 1, s + 1);
          put(ring[s], i, s);
          put(ring[s + 1], i, s + 1);
        }
      }
      before = ring;
    }
  }

  static final _y = vm.Vector3(0, 1, 0);

  void shape(Shape s, vm.Matrix4 m) {
    final r = m.getRotation();
    for (var i = 0; i < s.points.length; i++) {
      vertex(
        m.transform3(s.points[i].clone()),
        0,
        0,
        s.colors[i],
        normal: r.transformed(s.normals[i])..normalize(),
      );
    }
  }

  void commit() {
    _node.visible = _count > 0;
    if (_count == 0) return;
    _geometry.rebuild(
      positions: Float32List.sublistView(_p, 0, _count * 3),
      normals: Float32List.sublistView(_n, 0, _count * 3),
      texCoords: Float32List.sublistView(_u, 0, _count * 2),
      texCoords1: Float32List.sublistView(_k, 0, _count * 2),
      colors: Float32List.sublistView(_c, 0, _count * 4),
    );
  }
}

/// Tanenin türü. İlk sekizi `parcacik.fmat`'taki sırayla örter, öbürleri ışık
/// ekler.
enum Grain {
  flame,
  smoke,
  dust,
  shard,
  soot,
  drop,
  venom,
  gold,
  spark,
  rune,
  breath,
  coal,
  moon;

  bool get glows => index >= spark.index;
}

class Particle {
  Particle(this.at, this.v, this.size, this.grow, this.life, this.kind);

  vm.Vector3 at;
  final vm.Vector3 v;

  /// Çapı ve saniyede büyümesi.
  final double size, grow;
  final double life;
  final Grain kind;
  double t = 0;
  final seed = random.nextDouble();

  double gravity = 0;
  double drag = 0;
  double rise = 0;

  /// Bu ana varınca yavaşlayıp yükselir (hedefte yalayan alev).
  double? stopAt;

  /// Bu yüksekliğin altına inmez.
  double? floor;

  /// Verilirse yerini kendisi hesaplar (0..1).
  vm.Vector3 Function(double u)? path;
}

/// Bütün taneler.
class Particles {
  final _all = <Particle>[];
  static const _most = 1500;

  void clear() => _all.clear();

  Particle add(
    vm.Vector3 at,
    vm.Vector3 v,
    double size,
    double grow,
    double life,
    Grain kind,
  ) {
    final p = Particle(at.clone(), v, size, grow, life, kind);
    if (_all.length < _most) _all.add(p);
    return p;
  }

  /// Yayılıp yavaşlayan toprak tozu.
  void dust(
    vm.Vector3 at,
    vm.Vector3 v,
    double size,
    double grow,
    double life,
  ) => add(at, v, size, grow, life, Grain.dust).drag = 2.6;

  /// Sıçrayıp düşen toprak kırıntısı.
  void shard(vm.Vector3 at, vm.Vector3 v, double size, double life) =>
      add(at, v, size, 0, life, Grain.shard)
        ..gravity = 6.5
        ..floor = 0;

  void rune(vm.Vector3 at, vm.Vector3 v, double size, double life) =>
      add(at, v, size, 0, life, Grain.rune).drag = 2.6;

  /// Düşen su damlası; [half] yarıçapı.
  void drop(
    vm.Vector3 at,
    vm.Vector3 v,
    double half, {
    double life = 0.8,
    Grain kind = Grain.drop,
  }) => add(at, v, half * 2, 0, life, kind)
    ..gravity = 6.3
    ..floor = 0.02;

  /// Yere inen darbe: halka gibi yayılan toz, sıçrayan kırıntılar.
  void slam(vm.Vector3 at, [double power = 1, vm.Vector3? push]) {
    final yon = push ?? v3();
    for (var i = 0; i < 26 * power; i++) {
      final a = random.nextDouble() * 6.28;
      final s = (0.7 + random.nextDouble() * 1.1) * power;
      dust(
        at + v3(spread(0.12), 0.04, spread(0.12)),
        v3(math.cos(a) * s, 0.25 + random.nextDouble() * 0.5, math.sin(a) * s) +
            yon * 0.8,
        0.22,
        0.75,
        0.7 + random.nextDouble() * 0.5,
      );
    }
    for (var i = 0; i < 16 * power; i++) {
      final a = random.nextDouble() * 6.28;
      final s = 0.6 + random.nextDouble() * 1.2;
      shard(
        at,
        v3(math.cos(a) * s, 1.4 + random.nextDouble() * 1.8, math.sin(a) * s) +
            yon * 0.6,
        0.05 + random.nextDouble() * 0.05,
        0.8 + random.nextDouble() * 0.4,
      );
    }
  }

  static final _hue = {
    Grain.spark: (Glow.spark, 0.0, vm.Vector3(1, 0.62, 0.22), 1.2),
    Grain.coal: (Glow.spark, 0.0, vm.Vector3(1, 0.35, 0.12), 1.2),
    Grain.rune: (Glow.soft, 2.2, vm.Vector3(0.25, 1, 0.5), 1.5),
    Grain.breath: (Glow.soft, 1.6, vm.Vector3(1, 0.17, 0.1), 0.75),
    Grain.moon: (Glow.soft, 2.2, vm.Vector3(0.89, 0.95, 1), 1.6),
  };

  void step(double dt, Layer grains, Layer light) {
    _all.removeWhere((p) => p.t + dt >= p.life);
    for (final p in _all) {
      p.t += dt;
      final u = p.t / p.life;
      if (p.path case final f?) {
        p.at = f(u);
      } else {
        p.v.y += (p.rise - p.gravity) * dt;
        if (p.drag > 0) p.v.scale(math.exp(-p.drag * dt));
        if (p.stopAt case final s? when p.t > s) {
          p.stopAt = null;
          p.v
            ..scale(0.08)
            ..y += 0.9;
        }
        p.at.addScaled(p.v, dt);
        final f = p.floor;
        if (f != null && p.at.y < f && p.v.y < 0) {
          p.at.y = f;
          p.v.setZero();
        }
      }
      final half = (p.size + p.grow * p.t) / 2;
      if (half <= 0) continue;
      if (p.kind.glows) {
        final (kind, param, c, power) = _hue[p.kind]!;
        final k = switch (p.kind) {
          Grain.breath => math.sin(3.14 * math.min(u * 1.05 + 0.08, 1)),
          Grain.moon => math.sin(math.pi * math.min(u * 1.3 + 0.2, 1)),
          _ => 1 - u,
        };
        light.billboard(
          p.at,
          half,
          vm.Vector4(c.x, c.y, c.z, power * k),
          kind: kind,
          param: param,
        );
      } else {
        grains.billboard(
          p.at,
          half,
          vm.Vector4(u, p.kind.index.toDouble(), p.seed, 1),
          height: -half,
        );
      }
    }
  }
}

/// Bir sahnenin efekt katmanları.
class Layers {
  Layers._(this.solid, this.film, this.grains, this.light);

  static Future<Layers> load(
    sc.Scene scene,
    Future<sc.FmatMaterial> Function(String name) material,
  ) async {
    final m = await ['cisim', 'film', 'parcacik', 'isik'].map(material).wait;
    return Layers._(
      Layer(m[0], scene),
      Layer(m[1], scene),
      Layer(m[2], scene),
      Layer(m[3], scene),
    );
  }

  final Layer solid, film, grains, light;
  final particles = Particles();

  void begin() {
    solid.begin();
    film.begin();
    grains.begin();
    light.begin();
  }

  void commit() {
    solid.commit();
    film.commit();
    grains.commit();
    light.commit();
  }
}
