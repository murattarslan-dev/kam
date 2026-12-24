/// Yeraltı takımının efektleri: Semruk'un alevi, Yalçuk'un ay ışığı, Al
/// Karısı'nın dumanı, Itbarak'ın dişi ve gölge itleri.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_scene/scene.dart' as sc;
import 'package:vector_math/vector_math.dart' as vm;

import '../arena_fx.dart' show arenaMe;
import 'fighter.dart';
import 'layers.dart';
import 'puppet.dart';
import 'spec.dart';
import 'stage.dart';

const _tau = 2 * math.pi;

/// Semruk: gagasından püsküren alev, Kül Semruk'un boşa çıkan dumanı, Ulu
/// Semruk'un birleşen iki alevi, düşünce göğsünde kalan tek kıvılcım.
class Flames extends StageEffect {
  /// Alevin rakibe varış süresi.
  static const _fly = 0.3;

  /// Birleşen iki alevin buluşma yerine varış süresi.
  static const _meet = 0.11;

  @override
  bool wants(ModelSpec spec) => spec.has('alev') || spec.has('kivilcim');

  @override
  void step(ArenaStage stage, double dt) {
    for (final a in stage.actors) {
      final s = a.hitting, bursts = a.spec.json['alev'] as List?;
      if (s != null && bursts != null) {
        for (final (i, b) in bursts.indexed) {
          _breathe(a, s, i, b as Map<String, dynamic>, stage.layers, dt);
        }
        _merge(a, s, bursts.cast(), stage.layers, dt);
      }
      if (a.motion == 'olum' && a.spec.has('kivilcim')) _ember(a, stage, dt);
    }
  }

  /// İki başın alevinin önünde buluştuğu yer; [bursts] birleşmiyorsa null.
  static vm.Vector3? _meeting(
    Actor a,
    Strike s,
    List<Map<String, dynamic>> bursts,
  ) {
    final share = bursts.first['bulus'];
    if (share == null) return null;
    var from = v3();
    for (final b in bursts) {
      from += a.bone(b['kafa'] as String, number(b['uc']) * 0.95);
    }
    from /= bursts.length.toDouble();
    return from + (s.foe.bone('gogus') - from) * number(share);
  }

  /// Buluşma yerinde büyüyen tek ateş, oradan rakibe akan kalın alev.
  void _merge(
    Actor a,
    Strike s,
    List<Map<String, dynamic>> bursts,
    Layers l,
    double dt,
  ) {
    final from = _meeting(a, s, bursts);
    if (from == null) return;
    final first = bursts.first, span = number(first['sure']);
    final age = a.t - number(first['at']) - _meet;
    if (age < 0 || age > span + 0.1) return;
    final way = s.foe.bone('gogus') - from, fly = _fly - _meet;
    final swell =
        math.min(1.0, age / 0.25) * math.min(1.0, (span - age) * 5 + 1);
    l.light.billboard(
      from,
      (0.75 + 0.1 * math.sin(age * 41)) * swell,
      vm.Vector4(1, 0.5, 0.14, 0.75),
      kind: Glow.soft,
      param: 2,
    );
    for (var j = perFrame(70, dt); j > 0; j--) {
      l.particles.add(
        from + v3(spread(0.16), spread(0.16), spread(0.16)),
        way * 0.5 + v3(spread(1.1), spread(1.1), spread(0.9)),
        0.42 * swell,
        1.6,
        0.24,
        Grain.flame,
      );
    }
    final n = perFrame(250, dt);
    for (var j = 0; j < n; j++) {
      final v =
          way * ((0.9 + random.nextDouble() * 0.2) / fly) +
          v3(spread(1.5), spread(1.5), spread(1.1));
      l.particles
              .add(
                from + v * (dt * j / n),
                v,
                0.34 * swell,
                2.6,
                fly + 0.18 + spread(0.06),
                Grain.flame,
              )
              .stopAt =
          fly;
      if (random.nextDouble() < 0.14) {
        l.particles
                .add(
                  from,
                  v * 0.7 + v3(spread(1.2), 1 + spread(0.8), spread(0.9)),
                  0.08,
                  0,
                  0.9,
                  Grain.spark,
                )
                .drag =
            1.2;
      }
    }
  }

  void _breathe(
    Actor a,
    Strike s,
    int i,
    Map<String, dynamic> b,
    Layers l,
    double dt,
  ) {
    final t = a.t, at = number(b['at']), span = number(b['sure']);
    if (t < at - 0.4 || t > at + span + 1.2) return;
    final smoky = b['duman'] == 1, power = number(b['guc'] ?? 1);
    final p = l.particles;
    final beak = a.bone(b['kafa'] as String, number(b['uc']) * 0.95);
    final to = s.foe.bone('gogus');
    final joint = b['bulus'] == null
        ? null
        : _meeting(a, s, (a.spec.json['alev'] as List).cast());
    final fly = joint == null ? _fly : _meet;
    if (t < at) {
      // Nefes alırken gagası kızarır.
      if (random.nextDouble() < dt * 26) {
        p.add(
          beak - lookDir * 0.3,
          v3(spread(0.15), 0.35, spread(0.1)),
          0.09,
          0.1,
          0.35,
          smoky ? Grain.soot : Grain.spark,
        );
      }
      return;
    }
    if (t < at + span) {
      final way = (joint ?? to) - beak, n = perFrame(smoky ? 70 : 230, dt);
      for (var j = 0; j < n; j++) {
        if (smoky) {
          p.add(
              beak,
              way * (1.1 + spread(0.35)) +
                  v3(spread(0.35), 0.1 + spread(0.3), spread(0.3)),
              0.16,
              0.75,
              1.1 + spread(0.3),
              Grain.soot,
            )
            ..drag = 3.4
            ..rise = 0.5;
          continue;
        }
        final k = power * (0.85 + random.nextDouble() * 0.4);
        final v =
            way * ((0.92 + random.nextDouble() * 0.16) / fly) +
            v3(spread(0.9), spread(0.9), spread(0.7)) * power;
        p
                .add(
                  beak + v * (dt * j / n),
                  v,
                  0.14 * k,
                  1.5 * k,
                  fly + 0.12 + spread(0.05),
                  Grain.flame,
                )
                .stopAt =
            fly;
        if (random.nextDouble() < 0.12) {
          p
                  .add(
                    beak,
                    v * 0.8 + v3(spread(0.8), 0.8 + spread(0.6), spread(0.6)),
                    0.06,
                    0,
                    0.75,
                    Grain.spark,
                  )
                  .drag =
              1.2;
        }
      }
    }
    if (smoky || t < at + _fly) return;
    if (a.once((this, i))) s.touch();
    if (t > at + span + _fly + 0.5) return;
    // Vardığı yerde yalayıp yükselir.
    final last = t > at + span + _fly, wide = joint == null ? 1.0 : 1.5;
    for (var j = perFrame(last ? 26 : 80, dt); j > 0; j--) {
      p.add(
        to + v3(spread(0.3), spread(0.4), spread(0.25)) * wide - lookDir * 0.5,
        v3(spread(0.6), 0.9 + spread(0.5), spread(0.4)),
        0.2 * wide,
        last ? 0.3 : 0.7 * wide,
        0.42,
        Grain.flame,
      );
    }
  }

  /// Koru sönerken közleri uçuşur; sonunda göğsünde tek kıvılcım kalır.
  void _ember(Actor a, ArenaStage stage, double dt) {
    final [out, single] = [
      for (final v in a.spec.json['kivilcim'] as List) number(v),
    ];
    final t = a.t, p = stage.layers.particles;
    final at = a.bone('gogus', 0.18) - lookDir * 0.8;
    if (t > out - 0.5 && t < single && random.nextDouble() < dt * 34) {
      p.add(
        at + v3(spread(0.4), spread(0.15), spread(0.3)),
        v3(spread(0.25), 0.55 + spread(0.2), spread(0.2)),
        0.07,
        0,
        0.9,
        Grain.spark,
      );
    }
    if (t > out && t < single + 0.6 && random.nextDouble() < dt * 14) {
      p.add(
        at + v3(spread(0.35), 0, spread(0.3)),
        v3(spread(0.08), 0.4),
        0.14,
        0.35,
        1.3,
        Grain.soot,
      );
    }
    if (t > single) {
      final now = stage.now;
      stage.layers.light.billboard(
        at,
        0.1 + 0.05 * math.sin(now * 5) + 0.015 * math.sin(now * 23),
        vm.Vector4(1, 0.62, 0.22, 1.15),
        kind: Glow.spark,
      );
    }
  }
}

class _Moon {
  /// Hilalin geçtiği yerler: yer, iki ekseni.
  final trail = <(vm.Vector3, vm.Vector3, vm.Vector3)>[];
  double spin = 0;
}

/// Yalçuk: kalkanın ay ışığı, darbede açılan halkalar, dönerek gidip ele dönen
/// ışık hilali, göğe kalkan dolunaydan inen ışık sütunu.
class Moons extends StageEffect {
  static const _trail = 7;

  final _state = Expando<_Moon>();

  @override
  bool wants(ModelSpec spec) => spec.has('ay');

  static void _dust(
    Layers l,
    vm.Vector3 at,
    vm.Vector3 v,
    double half,
    double life,
  ) =>
      l.particles.add(at, v, half * 2.4, -half / life, life, Grain.moon)
        ..drag = 2.2;

  @override
  void step(ArenaStage stage, double dt) {
    for (final a in stage.actors) {
      final info = a.spec.effect('ay');
      if (info == null) continue;
      _shield(a, number(info['guc']), stage, dt);
      final s = a.hitting, state = _state[a] ??= _Moon();
      final crescent = info['hilal'] as Map<String, dynamic>?;
      final column = info['sutun'] as Map<String, dynamic>?;
      if (s != null && crescent != null) {
        _throw(a, s, crescent, state, stage.layers, dt);
      } else {
        state
          ..trail.clear()
          ..spin = 0;
      }
      if (s != null && column != null) _column(a, s, column, stage, dt);
    }
  }

  void _shield(Actor a, double power, ArenaStage stage, double dt) {
    final m = a.moon, t = a.t, l = stage.layers;
    final k = math.min(1.0, dt * 14);
    final light =
        a.spec.curve('ay/isik/${a.motion}')?.at(t) ??
        1 + 0.45 * math.sin(stage.now * 1.5);
    m.power += (light * power - m.power) * k;
    m.eclipse +=
        ((a.spec.curve('ay/tut/${a.motion}')?.at(t) ?? 0) - m.eclipse) * k;
    m.center.setFrom(a.bone('kalkan'));
    m.out
      ..setFrom(a.bone('kalkan', 1) - m.center)
      ..normalize();
    m.across
      ..setFrom(screenRight - m.out * m.out.dot(screenRight))
      ..normalize();
    l.light.billboard(
      m.center + lookDir * 0.6,
      m.radius * 2.3,
      raw(0xa9d0ff, 0.42 * m.power * (1 - m.eclipse)),
      kind: Glow.soft,
      param: 2.2,
    );
    if (a.motion != 'darbe') return;
    // Kalkanın üstünde açılan ay ışığı halkaları.
    final up = m.out.cross(m.across);
    for (var i = 0; i < 3; i++) {
      final v = (t - 0.17 - i * 0.13) / 0.55;
      if (v <= 0 || v >= 1) continue;
      l.light.quad(
        m.center + m.out * 0.09 - lookDir * 0.05,
        m.across * (m.radius * 1.7),
        up * (m.radius * 1.7),
        vm.Vector4(1, 1, 1, (1 - v) * 1.3),
        kind: Glow.ring,
        param: 0.12 + 0.85 * (1 - (1 - v) * (1 - v)),
      );
    }
    if (t > 0.17 && a.once(this)) {
      for (var i = 0; i < 14; i++) {
        _dust(
          l,
          m.center + m.out * 0.1 - lookDir * 0.3,
          m.out * 0.8 + v3(spread(1.2), spread(1.2), spread(0.9)),
          0.05,
          0.5,
        );
      }
    }
  }

  void _throw(
    Actor a,
    Strike s,
    Map<String, dynamic> h,
    _Moon state,
    Layers l,
    double dt,
  ) {
    final t = a.t, born = number(h['dog']), gone = number(h['sonra']);
    if (t <= born || t >= gone) return;
    final at = number(h['at']), hit = number(h['vur']), back = number(h['don']);
    final hand = a.bone(h['kemik'] as String, number(h['uc']));
    final to = s.foe.bone('gogus') - lookDir * 0.7;
    final going = t < hit, flying = t > at && t < back;
    final u = t < at
        ? 0.0
        : going
        ? (t - at) / (hit - at)
        : t < back
        ? 1 - (t - hit) / (back - hit)
        : 0.0;
    final way = to - hand, side = v3(way.z, 0, -way.x)..normalize();
    final p =
        hand +
        way * (going ? u : ease(0, 1, u) * 0.5 + u * 0.5) +
        side * (math.sin(math.pi * u) * (going ? -0.55 : 0.55));
    if (!flying) p.sub(lookDir * 0.25);
    final size =
        number(h['boy']) *
        ease(born, at - 0.25, t) *
        (1 - ease(back + 0.1, gone, t)) *
        (flying ? 1.25 : 0.8);
    // Uçarken döner, eldeyken süzülür.
    state.spin += dt * (flying ? 21 : 5);
    final shine =
        ease(hit - 0.02, hit + 0.05, t) * (1 - ease(hit + 0.15, back, t));
    final thin = h['kara'] == true, dark = thin ? 1 - shine : 0.0;
    // Disk gibi yatık döner, kameraya yarı dönük.
    final lean = flying ? 0.45 : 0.8;
    final n = (v3(0, 1) * (1 - lean) - lookDir * lean)..normalize();
    final x0 = (screenRight - n * n.dot(screenRight))..normalize();
    final y0 = n.cross(x0);
    final c = math.cos(state.spin), q = math.sin(state.spin);
    final x = (x0 * c - y0 * q) * (size * 1.3);
    final y = (x0 * q + y0 * c) * (size * 1.3);
    state.trail.insert(0, (p, x, y));
    if (state.trail.length > _trail * 2) state.trail.length = _trail * 2;
    for (var i = flying ? _trail - 1 : 0; i >= 0; i--) {
      final k = i * 2 - (i > 0 ? 1 : 0);
      if (k >= state.trail.length) continue;
      final (tp, tx, ty) = state.trail[k];
      final f = 1 - i * 0.05;
      l.film.quad(
        tp + lookDir * (0.02 * i),
        tx * f,
        ty * f,
        vm.Vector4(
          i > 0 ? 0.16 * (1 - i / _trail) : 1,
          i > 0 ? dark * 0.5 : dark,
          thin ? 1 : 0,
          1,
        ),
        kind: Film.crescent,
      );
    }
    if (t >= hit - s.foe.guard) s.land();
    if (t >= hit && a.once((this, 'vur'))) {
      for (var i = 0; i < 26; i++) {
        _dust(
          l,
          to,
          v3(spread(2.2), 0.4 + spread(1.6), spread(1.5)),
          0.05 + random.nextDouble() * 0.05,
          0.4 + random.nextDouble() * 0.45,
        );
      }
    }
    final v = t - hit, w = t - back, near = v < 0.35;
    final flash = v > 0 && near
        ? 1 - v / 0.35
        : w > 0 && w < 0.3
        ? 0.55 * (1 - w / 0.3)
        : 0.0;
    if (flash > 0) {
      l.light.billboard(
        (near ? to : hand) - lookDir * 0.3,
        near ? 0.55 + 1.2 * v : 0.4,
        raw(0xf2f8ff, 0.95 * flash),
        kind: Glow.soft,
        param: 2.2,
      );
    }
  }

  void _column(
    Actor a,
    Strike s,
    Map<String, dynamic> d,
    ArenaStage stage,
    double dt,
  ) {
    final t = a.t, start = number(d['bas']), hit = number(d['vur']);
    final end = number(d['son']), l = stage.layers;
    if (t <= start) return;
    final power = 1 - ease(end - 0.5, end, t), down = ease(start, hit, t);
    if (power <= 0) return;
    final foot = s.foe.bone('kalca')..y = 0;
    // Üst ucu ekranın dışında kalır.
    final height =
        math.max(6.4, (stage.top - foot.dot(screenUp) + 0.22) * 1.12) / 2;
    final narrow = 1 - ease(end - 0.6, end, t) * 0.7;
    final flicker = 1 + 0.05 * math.sin(stage.now * 17);
    // Ekranda dik duran ışık.
    l.light.quad(
      foot + screenUp * (height - 0.22) - lookDir * 4,
      screenRight * (0.95 * narrow * flicker * (0.5 + 0.5 * down)),
      screenUp * height,
      vm.Vector4(stage.now % 600, 1 - down, 0, power),
      kind: Glow.beam,
    );
    l.light.flat(
      foot + v3(0, 0.03),
      1.35 * narrow,
      raw(0xa9d0ff, power * down * 1.1),
      kind: Glow.soft,
      param: 2.2,
    );
    if (t >= hit - s.foe.guard) s.land();
    if (t >= hit && a.once((this, 'vur'))) {
      for (var i = 0; i < 24; i++) {
        _dust(
          l,
          foot + v3(spread(0.3), 0.15, spread(0.3)) - lookDir,
          v3(spread(2.4), 0.7 + random.nextDouble(), spread(2)),
          0.07,
          0.6 + random.nextDouble() * 0.4,
        );
      }
    }
    // Işığın içinde yükselen tozlar.
    if (down >= 1 && random.nextDouble() < dt * 40) {
      _dust(
        l,
        foot +
            v3(spread(0.6), random.nextDouble() * 1.5, spread(0.5)) -
            lookDir * 2,
        v3(spread(0.1), 0.9),
        0.05,
        0.9,
      );
    }
  }
}

/// Al Karısı düşünce yerde kalan boş al örtü.
class _Cloth {
  _Cloth(this.material, sc.Scene scene) {
    const n = 56;
    final uv = <double>[], index = <int>[];
    for (var i = 0; i <= n; i++) {
      for (var j = 0; j <= n; j++) {
        uv.addAll([i / n * 2 - 1, j / n * 2 - 1]);
        if (i == n || j == n) continue;
        final k = i * (n + 1) + j;
        index.addAll([k, k + 1, k + n + 1, k + 1, k + n + 2, k + n + 1]);
      }
    }
    node =
        sc.Node(
            mesh: sc.Mesh(
              sc.MeshGeometry.fromArrays(
                positions: Float32List((n + 1) * (n + 1) * 3),
                texCoords: Float32List.fromList(uv),
                indices: index,
              ),
              material,
            ),
          )
          ..frustumCulled = false
          ..visible = false;
    scene.add(node);
  }

  final sc.FmatMaterial material;
  late final sc.Node node;
}

/// Yerden çıkan ellerin bir savaşçıya ait takımı.
class _Hands {
  _Hands(this.material, sc.Scene scene) : layer = Layer(material, scene);

  final sc.FmatMaterial material;
  final Layer layer;

  void limb(List<vm.Vector3> path, List<double> radius) =>
      layer.tube(path, (i) => radius[i], (_, _) => vm.Vector4.zero(), sides: 7);
}

class _Haze {
  double? scatter;

  /// Saldırıda en son durduğu yer: bir anda uzaklaşırsa arada duman akar.
  vm.Vector3? at;
  _Cloth? cloth;
}

/// Al Karısı: dumana karışıp yeniden toplanan beden, rakipten sökülen kızıl
/// nefes, üflenen ateş, yerden çıkan duman eller.
class Smokes extends StageEffect {
  static const _height = 2.0;

  final _state = <Actor, _Haze>{};
  final _spare = <_Cloth>[];

  /// Sırayla, o an el çıkaran savaşçılara verilir.
  late final List<_Hands> _hands;

  @override
  bool wants(ModelSpec spec) => spec.has('duman');

  @override
  Future<void> open(ArenaStage stage) async {
    _hands = [
      for (final m in await [
        for (var i = 0; i < mostFighters; i++) ModelBank.material('el'),
      ].wait)
        _Hands(m, stage.scene),
    ];
    for (final m in await [
      for (var i = 0; i < mostFighters; i++) ModelBank.material('ortu'),
    ].wait) {
      _spare.add(_Cloth(m, stage.scene));
    }
  }

  @override
  void forget(Actor a) {
    if (_state.remove(a)?.cloth case final c?) {
      c.node.visible = false;
      _spare.add(c);
    }
  }

  @override
  void clear() => _state.keys.toList().forEach(forget);

  static void _smoke(
    Layers l,
    vm.Vector3 at,
    vm.Vector3 v,
    double size,
    double grow,
    double life, [
    double drag = 0,
  ]) => l.particles.add(at, v, size, grow, life, Grain.smoke).drag = drag;

  static void _coal(
    Layers l,
    vm.Vector3 at,
    vm.Vector3 v,
    double size,
    double life, [
    double drag = 0,
  ]) => l.particles.add(at, v, size, 0, life, Grain.coal).drag = drag;

  @override
  void step(ArenaStage stage, double dt) {
    for (final h in _hands) {
      h.layer.begin();
    }
    var hands = 0;
    for (final a in stage.actors) {
      final d = a.spec.effect('duman');
      if (d == null) continue;
      final o = _state[a] ??= _Haze();
      _body(a, d, o, stage, dt);
      final s = a.hitting;
      if (d['ates'] case final Map<String, dynamic> f?) {
        _fire(a, s, f, stage.layers, dt);
      }
      if (s == null) continue;
      _breath(a, s, d['nefes'] as Map<String, dynamic>, stage.layers, dt);
      if (d['eller'] case final Map<String, dynamic> h?) {
        _grasp(a, s, h, _hands[hands++ % _hands.length], stage);
      }
    }
    for (final h in _hands) {
      h.layer.commit();
    }
  }

  void _body(
    Actor a,
    Map<String, dynamic> d,
    _Haze o,
    ArenaStage stage,
    double dt,
  ) {
    final m = a.smoke, t = a.t, l = stage.layers, now = stage.now;
    final dead = a.motion == 'olum', tier = a.spec.tier;
    double track(String k, double rest) =>
        a.spec.curve('duman/$k/${a.motion}')?.at(t) ?? rest;
    final foot = a.bone('kalca')..y = 0;
    final want = track('dag', 0), k = math.min(1.0, dt * 30);
    m.scatter += (want - m.scatter) * k;
    m.gust += (track('pus', 0) - m.gust) * k;
    m
      ..time = now % 600
      ..cloth = dead
      ..fall = dead
          ? math.pow(a.spec.curve('duman/ortu')!.at(t), 1.6).toDouble()
          : 0
      ..wind.setFrom(-a.facing);
    _cloth(o, dead ? ease(0.35, 1, m.fall) : 0, foot, tier);
    // Gözleri ara ara kısılır.
    final blink = (now * 0.21 + (a.view.side == arenaMe ? 0 : 0.5)) % 1 - 0.5;
    final eyes = track('goz', 1 - 0.75 * math.exp(-math.pow(blink / 0.05, 2)));
    m.eyes += (eyes - m.eyes) * k;
    m.embers = 0.75 + 0.25 * math.sin(now * 1.7) + math.max(eyes - 1, 0) * 0.5;
    final whole = 1 - m.scatter;
    final skull = a.frame('kafa');
    final [ea, eb] = [
      for (final p in d['goz_yer'] as List)
        skull.transform3(v3(number(p[0]), number(p[1]), number(p[2]))),
    ];
    m.eyeA.setFrom(ea);
    m.eyeB.setFrom(eb);
    final look = (ea + eb) * 0.5 - skull.getTranslation()
      ..y = 0;
    // Arkadan görünmez.
    if (look.dot(lookDir) < 0.05 && m.eyes > 0.03 && (dead || whole > 0.06)) {
      final f = 0.8 + 0.25 * m.eyes;
      for (final p in [ea, eb]) {
        l.light.billboard(
          p - lookDir * 0.02,
          0.085 * f,
          raw(0xff3a10, math.min(0.75 * m.eyes, 1.5) * ease(0, 0.1, whole)),
          kind: Glow.hot,
          height: (0.05 + 0.02 * math.min(m.eyes, 2)) * f,
        );
      }
    }
    // Eteğinden sürekli tüten duman.
    final hem = tier == 3 ? 0.62 : 0.42;
    final rate = dead ? math.max(0.0, 1 - t / 3.6) : whole;
    for (var i = perFrame(24 * rate, dt); i > 0; i--) {
      final e = random.nextDouble() * _tau;
      final r = hem * (0.55 + 0.6 * random.nextDouble());
      _smoke(
        l,
        foot +
            v3(
              math.cos(e) * r,
              0.05 + random.nextDouble() * 0.25,
              math.sin(e) * r,
            ),
        v3(
          math.cos(e) * 0.1 + spread(0.05),
          0.16 + random.nextDouble() * 0.26,
          math.sin(e) * 0.1,
        ),
        0.38,
        0.3,
        1.5 + random.nextDouble() * 0.8,
      );
    }
    if (!a.view.fallen && random.nextDouble() < dt * 5 * whole) {
      _coal(
        l,
        foot + v3(spread(hem), 0.1, spread(hem)),
        v3(spread(0.1), 0.35 + random.nextDouble() * 0.3, spread(0.1)),
        0.045,
        1.3,
      );
    }
    _dissolve(a, o, foot, want, l, dt);
    _leap(a, o, foot, l);
  }

  void _cloth(_Haze o, double open, vm.Vector3 foot, int tier) {
    if (open <= 0.01) {
      o.cloth?.node.visible = false;
      return;
    }
    if (o.cloth == null && _spare.isNotEmpty) o.cloth = _spare.removeLast();
    final c = o.cloth;
    if (c == null) return;
    c.node.visible = true;
    c.material.parameters
      ..setVec4(
        'yer',
        vm.Vector4(foot.x, 0.01, foot.z, const [0.62, 0.7, 0.85][tier - 1]),
      )
      ..setFloat('acilma', open);
  }

  /// Dağılırken ve toplanırken gövdesinden kopan duman ve közler.
  void _dissolve(
    Actor a,
    _Haze o,
    vm.Vector3 foot,
    double want,
    Layers l,
    double dt,
  ) {
    final hit = a.motion == 'darbe', t = a.t;
    final change = (want - (o.scatter ?? want)).abs() / math.max(dt, 1e-3);
    o.scatter = want;
    if (change <= 0.2 && !(hit && t < 0.4)) return;
    final rate =
        math.min(60 + change * 60, 190.0) *
        (a.motion == 'olum' ? 1.05 - 0.95 * want : 1);
    for (var i = perFrame(rate, dt); i > 0; i--) {
      final y = hit
          ? 0.3 + random.nextDouble() * 1.4
          : (want * 1.15 - 0.1).clamp(0.05, 1) * _height * 0.95 + spread(0.18);
      final r = 0.12 + 0.3 * (1 - y / _height);
      final v = v3(
        spread(0.35),
        0.25 + random.nextDouble() * 0.45,
        spread(0.35),
      );
      if (hit) v.addScaled(a.smoke.wind, 1.1 + random.nextDouble());
      vm.Vector3 at() => foot + v3(spread(r), y, spread(r)) - lookDir * 0.27;
      _smoke(l, at(), v, 0.3, 0.55, 0.7 + random.nextDouble() * 0.5, 1.6);
      if (i % 3 == 0) _coal(l, at(), v * 1.5, 0.05, 0.7, 1);
    }
  }

  /// Bir anda yer değiştirdi: eski yerinden yenisine kol kol duman akar.
  void _leap(Actor a, _Haze o, vm.Vector3 foot, Layers l) {
    if (a.motion != 'saldiri' || a.spec.path == null) {
      o.at = null;
      return;
    }
    final from = o.at ?? foot;
    o.at = foot;
    if (from.distanceTo(foot) <= 0.6) return;
    final way = foot - from;
    for (var i = 0; i < 70; i++) {
      _smoke(
        l,
        from +
            v3(spread(0.25), 0.25 + random.nextDouble() * 1.3, spread(0.25)) +
            way * (random.nextDouble() * 0.35),
        way * ((0.6 + 0.3 * random.nextDouble()) / 0.34) + v3(0, spread(0.5)),
        0.34,
        0.5,
        0.55 + random.nextDouble() * 0.3,
        2.2,
      );
      if (i % 4 != 0) continue;
      _coal(
        l,
        from + v3(spread(0.2), 0.4 + random.nextDouble(), spread(0.2)),
        way * 2.2,
        0.06,
        0.5,
        1.5,
      );
    }
  }

  /// Avucundaki ateş; üfleyince rakibin başına savrulur.
  void _fire(Actor a, Strike? s, Map<String, dynamic> f, Layers l, double dt) {
    final t = a.t, blow = number(f['ufle']), span = number(f['sure']);
    final hand = a.bone(f['kemik'] as String, 0.1) + v3(0, 0.13);
    if (s != null && t > blow && t < blow + span) {
      final way = s.foe.bone('kafa') - hand, n = perFrame(210, dt);
      for (var i = 0; i < n; i++) {
        final v =
            way * ((0.92 + random.nextDouble() * 0.16) / 0.36) +
            v3(spread(0.55), spread(0.55), spread(0.4));
        final at = hand - lookDir * 0.4;
        l.particles.add(
          at + v * (dt * i / n),
          v,
          0.16,
          0.75,
          0.42,
          Grain.breath,
        );
        if (i % 3 == 0) {
          _coal(l, at, v * 0.95 + v3(spread(0.6), spread(0.8)), 0.055, 0.6);
        }
      }
    } else {
      final out = a.motion == 'olum'
          ? t > 0.5
          : s != null && t > blow + span && t < 4.1;
      if (!out && a.smoke.scatter < 0.3) {
        for (var i = perFrame(42, dt); i > 0; i--) {
          l.particles.add(
            hand + v3(spread(0.04), spread(0.03), spread(0.04)),
            v3(spread(0.05), 0.42 + random.nextDouble() * 0.25, spread(0.05)),
            0.17,
            -0.18,
            0.5,
            Grain.breath,
          );
        }
      }
    }
    if (s == null || t <= blow + 0.34) return;
    if (a.once((this, 'yandi'))) s.touch();
    if (t > blow + 1.9) return;
    // Sersemleyen başın çevresinde döner.
    for (var i = perFrame(34, dt); i > 0; i--) {
      final e = t * 5 + random.nextDouble() * 0.9;
      _coal(
        l,
        s.foe.bone('kafa', 0.15) +
            v3(math.cos(e) * 0.3, spread(0.08), math.sin(e) * 0.3),
        v3(-math.sin(e) * 0.8, 0.12, math.cos(e) * 0.8),
        0.07,
        0.55,
      );
    }
  }

  /// Rakibin göğsünden eline (ya da ibriğine) kıvrılarak akan kızıl nefes.
  void _breath(Actor a, Strike s, Map<String, dynamic> d, Layers l, double dt) {
    final t = a.t, at = number(d['at']), span = number(d['sure']);
    final wisp = d['tutam'] == true, bowls = d['kap'] as List;
    vm.Vector3 chest() => s.foe.bone('gogus', 0.1);
    vm.Vector3 bowl(Object? b) {
      final [name, up] = b as List;
      return a.bone(name as String, number(up));
    }

    if (t >= at && a.once((this, 'nefes'))) s.touch();
    final g =
        ease(at - 0.15, at + 0.1, t) *
        (1 - ease(at + span, at + span + 0.25, t));
    if (g > 0.01) {
      l.light.billboard(
        chest() - lookDir * 0.5,
        0.26 + 0.06 * math.sin(t * 31),
        raw(0xff2a14, g * 1.2),
        kind: Glow.hot,
      );
    }
    if (t > at && t < at + span) {
      final rate = wisp ? 110.0 : 330 / math.sqrt(bowls.length);
      for (final b in bowls) {
        for (var i = perFrame(rate, dt); i > 0; i--) {
          final from = chest() + v3(spread(0.09), spread(0.12), spread(0.09));
          final side = v3(spread(1), 0, spread(1))..normalize();
          final p = l.particles.add(
            from,
            v3(),
            0.15 + random.nextDouble() * 0.12,
            -0.08,
            0.42 + random.nextDouble() * 0.16,
            random.nextDouble() < 0.12 ? Grain.coal : Grain.breath,
          );
          p.path = (u) {
            final y = math.sin(math.pi * u);
            return from +
                (bowl(b) - from) * smooth(u) +
                side * (y * math.sin(u * 7 + p.seed * 6.28) * 0.16) +
                v3(0, y * (0.16 + 0.12 * math.sin(p.seed * 40))) -
                lookDir * 0.6;
          };
        }
      }
    }
    // Elinde ya da ibriğinde toplanan ışık.
    final full = t > at + 0.25
        ? ease(at + 0.25, at + span + 0.3, t) *
              (1 - ease(at + span + 0.9, at + span + 1.7, t))
        : 0.0;
    if (full <= 0.01) return;
    for (final (i, b) in bowls.indexed) {
      l.light.billboard(
        bowl(b) - lookDir * 0.35,
        (wisp ? 0.13 : 0.24) *
            (0.7 + 0.3 * full) *
            (1 + 0.1 * math.sin(t * 19 + i)),
        raw(0xff2a14, 1.35 * full),
        kind: Glow.hot,
      );
    }
  }

  /// Parmakların avuçtaki yeri ve açıklığı.
  static const _fingers = [
    (-0.075, -0.55),
    (-0.027, -0.2),
    (0.024, 0.12),
    (0.07, 0.45),
  ];

  /// Rakibin çevresinde topraktan yükselen, onu kavrayıp geri çekilen eller.
  void _grasp(
    Actor a,
    Strike s,
    Map<String, dynamic> h,
    _Hands hands,
    ArenaStage stage,
  ) {
    final t = a.t, now = stage.now;
    final out = number(h['cik']), hold = number(h['tut']);
    final sink = number(h['bat']), n = h['n'] as int;
    if (t <= out || t >= sink + 0.7) return;
    final center = s.foe.bone('kalca')..y = 0;
    final gone = ease(sink, sink + 0.65, t);
    hands.material.parameters
      ..setFloat('sonme', gone)
      ..setFloat('zaman', now % 600);
    final up = v3(0, 1);
    for (var i = 0; i < n; i++) {
      final e = i / n * _tau + 0.45;
      final delay = 0.07 * ((i * 5) % n) / n * 4;
      final rise = ease(out + delay, out + 0.5 + delay, t);
      if (rise <= 0) continue;
      final grip = ease(
        hold - 0.14 + delay * 0.3,
        hold + 0.06 + delay * 0.3,
        t,
      );
      final sway = math.sin(now * 2.3 + i * 1.7) * 0.05 * (1 - grip);
      final away = v3(math.cos(e), 0, math.sin(e));
      final side = v3(-away.z, 0, away.x);
      final long = (i.isOdd ? 1.3 : 0.95) * rise * (1 - 0.5 * gone);
      // Önce dik yükselir, sonra içeri kapanır.
      final lean = 0.1 - 0.62 * grip + sway;
      vm.Vector3 step(vm.Vector3 p, vm.Vector3 d, double l) =>
          p + d.normalized() * l;
      final root = center + away * 0.74 + v3(0, -0.12);
      final elbow = step(root, up + away * 0.18 + side * sway, long * 0.55);
      final wrist = step(elbow, up + away * lean + side * sway, long * 0.5);
      hands.limb([root, elbow, wrist], [0.085, 0.065, 0.045]);
      final arm = (up + away * (lean * 1.3))..normalize();
      final inward = (arm * away.dot(arm) - away)..normalize();
      final k = 1.5 * rise + 0.01;
      final curl = grip * 1.15 + 0.25 + 0.12 * math.sin(now * 3 + i);
      for (final (j, (y, open)) in _fingers.indexed) {
        final path = [wrist + side * (y * k * 0.4), wrist + side * (y * k)];
        path.add(step(path.last, arm + side * (open * 0.35), 0.1 * k));
        for (var m = 1; m < 3; m++) {
          final bend = curl * m * 0.62;
          path.add(
            step(
              path.last,
              arm * math.cos(bend) +
                  inward * math.sin(bend) +
                  side * (open * 0.4 * (1 - grip * 0.6)),
              (0.1 - 0.012 * m - (j % 3 == 0 ? 0.015 : 0)) * k,
            ),
          );
        }
        hands.limb(path, [0.03 * k, 0.03 * k, 0.027 * k, 0.018 * k, 0.008 * k]);
      }
      final thumb = [wrist, wrist - side * (0.07 * k)];
      thumb
        ..add(
          step(
            thumb.last,
            arm * 0.5 - side * 0.9 + inward * (0.3 + grip),
            0.09 * k,
          ),
        )
        ..add(
          step(
            thumb.last,
            arm * 0.7 - side * 0.3 + inward * (0.4 + grip),
            0.08 * k,
          ),
        );
      hands.limb(thumb, [0.03 * k, 0.026 * k, 0.018 * k, 0.007 * k]);
      if (rise < 1) {
        _smoke(
          stage.layers,
          center + away * 0.62,
          v3(spread(0.3), 0.3, spread(0.3)),
          0.3,
          0.4,
          0.7,
        );
      }
    }
  }
}

/// Itbarak'ın dişi geçmişken rakip de silkelenir.
class Bites extends StageEffect {
  @override
  bool wants(ModelSpec spec) => spec.has('kap');

  @override
  void step(ArenaStage stage, double dt) {
    for (final a in stage.actors) {
      final s = a.hitting, k = a.spec.effect('kap');
      if (s == null || k == null) continue;
      final foe = s.foe, at = number(k['at']);
      if (foe is! Actor || a.t < at || a.t > number(k['birak'])) continue;
      // Palanın ardından diş.
      if (a.spec.hitAt < at - 0.1 && a.once(this)) foe.flinch();
      if (foe.striking) continue;
      foe
        ..shake = 0.06 * a.spec.curve('kap/sal')!.at(a.t)
        ..holdHit = 0.24;
    }
  }
}

class _Hound {
  _Hound(this.body, this.side);

  final Puppet body;
  final int side;
  double? yaw;
  double run = 0;
}

/// Barak Han'ın gölge itleri: uluyunca iki yanından fırlar, rakibi iki yandan
/// ısırıp tutar, balta inince dumana karışırlar.
class Hounds extends StageEffect {
  static const _size = 0.92, _bite = 0.36;

  final _packs = <Actor, List<_Hound>>{};
  late final sc.Node _dog;

  /// Boştaki malzemeler; her itin solması kendine özeldir.
  late final List<sc.FmatMaterial> _skins;

  @override
  bool wants(ModelSpec spec) => spec.has('golge');

  @override
  Future<void> open(ArenaStage stage) async {
    _dog = await ModelBank.body('bozkurt_1');
    _skins = await [
      for (var i = 0; i < 2 * mostFighters; i++) ModelBank.material('golge'),
    ].wait;
  }

  @override
  void forget(Actor a) {
    for (final h in _packs.remove(a) ?? const <_Hound>[]) {
      h.body.dispose();
      _skins.add(h.body.material);
    }
  }

  @override
  void clear() => _packs.keys.toList().forEach(forget);

  @override
  void step(ArenaStage stage, double dt) {
    for (final a in stage.actors) {
      final g = a.spec.effect('golge');
      if (g == null) continue;
      final pack = _packs[a] ??= [
        for (final side in const [-1, 1])
          _Hound(Puppet(_dog.clone(), _skins.removeLast(), stage.scene), side),
      ];
      final s = a.hitting;
      for (final h in pack) {
        if (s == null || !_hunt(a, s, h, g, stage, dt)) {
          h
            ..body.visible = false
            ..yaw = null
            ..run = 0;
        }
      }
      if (s == null) continue;
      final foe = s.foe, bite = number(g['var']), leave = number(g['birak']);
      if (foe is! Actor || a.t < bite || a.t > leave) continue;
      if (a.once(this)) foe.flinch();
      if (foe.striking) continue;
      // Rakip iki yandan çekiştirilir.
      foe
        ..shake =
            0.125 *
            math.sin((a.t - bite) * 9) *
            (1 - 0.5 * ease(bite, leave, a.t))
        ..holdHit = 0.24;
    }
  }

  bool _hunt(
    Actor a,
    Strike s,
    _Hound h,
    Map<String, dynamic> g,
    ArenaStage stage,
    double dt,
  ) {
    final t = a.t, leave = number(g['birak']);
    final late_ = h.side > 0 ? 0.12 : 0.0;
    final out = number(g['cik']) + late_, there = number(g['var']) + late_;
    if (t <= out || t >= leave + 0.8) return false;
    final from = s.stand, foe = s.foe.home;
    final long = s.distance - s.advance;
    final side = s.side * -h.side.toDouble();
    vm.Vector3 at(double w) =>
        from +
        s.forward * (w * (long - 0.12) - 0.25 * (1 - w)) +
        side *
            (0.55 +
                0.75 * math.sin(math.pi * math.pow(math.min(w, 1), 0.9)) +
                0.42 * w);
    final w = math
        .pow(((t - out) / (there - out)).clamp(0.0, 1.0), 1.25)
        .toDouble();
    final p = at(w);
    final look = (w < 0.93 ? at(math.min(w + 0.03, 1.03)) : foe) - p
      ..y = 0
      ..normalize();
    final want = math.atan2(-look.z, look.x);
    final old = h.yaw ?? want;
    final d = (want - old + math.pi) % _tau - math.pi;
    final yaw = h.yaw = old + d * math.min(1, dt * 16);
    final hold = ease(there, there + 0.1, t);
    final tug =
        math.sin((t - there) * 13 + h.side) *
        hold *
        (1 - ease(leave - 0.1, leave, t));
    p.addScaled(look, -0.12 * hold * math.max(0, math.sin((t - there) * 6.5)));
    h.body
      ..visible = true
      ..place(p, yaw + tug * 0.16, _size);
    h.run += dt * 1.15;
    final bite = t - there + _bite, run = h.run % h.body.length('kosu');
    if (bite < 0) {
      h.body.pose('kosu', run);
    } else {
      h.body.pose(
        'saldiri',
        math.min(bite, _bite - 0.02),
        from: 'kosu',
        fromAt: run,
        mix: math.min(bite / 0.1, 1),
      );
    }
    final fade = math.max(
      1 - ease(out, out + 0.3, t),
      ease(leave, leave + 0.6, t),
    );
    h.body.material.parameters
      ..setFloat('tur', 0)
      ..setFloat('sonme', fade)
      ..setFloat('zaman', stage.now % 600);
    final thick = fade > 0.05;
    for (var i = perFrame(thick ? 90 : 36, dt); i > 0; i--) {
      stage.layers.particles.add(
        p +
            look * spread(0.55) +
            v3(
              spread(0.12),
              0.1 + random.nextDouble() * (thick ? 0.8 : 0.45),
              spread(0.12),
            ),
        v3(spread(0.15), 0.12 + random.nextDouble() * 0.35, spread(0.15)),
        0.26,
        0.4,
        0.6 + random.nextDouble() * 0.5,
        Grain.smoke,
      );
    }
    return true;
  }
}
