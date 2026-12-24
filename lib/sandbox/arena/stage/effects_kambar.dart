/// Kambar'ın efektleri: kuruğunun ilmeği ve Kambar Ata'nın topraktan kopan
/// yılkısı.
library;

import 'dart:math' as math;

import 'package:flutter_scene/scene.dart' as sc;
import 'package:vector_math/vector_math.dart' as vm;

import 'fighter.dart';
import 'layers.dart';
import 'puppet.dart';
import 'spec.dart';
import 'stage.dart';

const _tau = 2 * math.pi;

/// Kuruğun ucundaki ilmek başının üstünde döner, rakibin boynuna geçer (Kara
/// Tay'da yere düşer), çekilince gerilir, çözülünce kuruğa toplanır.
class Lassos extends StageEffect {
  /// İlmeğin elden çıktığı yer.
  final _thrown = Expando<vm.Vector3>();

  @override
  bool wants(ModelSpec spec) => spec.has('kement');

  @override
  void step(ArenaStage stage, double dt) {
    for (final a in stage.actors) {
      final s = a.hitting, k = a.spec.effect('kement');
      if (s == null || k == null) continue;
      final t = a.t, particles = stage.layers.particles;
      if (t > number(k['cevir']) && t < number(k['topla'])) {
        _rope(a, s, k, stage.layers.solid, particles);
      }
      final caught = k['tut'] != null;
      if (caught) _pull(a, s, k);
      // Toynağın indiği yer.
      if (t >= a.spec.hitAt && a.once((this, 'toynak'))) {
        final hoof = a.bone(caught ? 'on4_L' : 'on4_R')..y = 0;
        particles.slam(hoof, 1.1);
      }
    }
  }

  /// Rakip boynundaki ilmekle çekilir, toynağın altında geri savrulur.
  void _pull(Actor a, Strike s, Map<String, dynamic> k) {
    final foe = s.foe, t = a.t;
    if (foe is! Actor || t < number(k['tut'])) return;
    if (a.once((this, 'tut'))) foe.flinch();
    if (foe.striking) return;
    final [from, to] = [for (final v in k['cek'] as List) number(v)];
    final kick = number(k['vur']);
    foe.drag.addScaled(
      s.forward,
      -duelDistance *
          number(k['gel']) *
          ease(from, to, t) *
          (1 - ease(kick + 0.05, kick + 0.6, t)),
    );
    if (t < kick) foe.holdHit = 0.4;
  }

  static vm.Vector3 _neck(Fighter f) {
    final n = f.bone(f.hasBone('boyun') ? 'boyun' : 'kafa');
    return n + (f.bone('kafa') - n) * 0.35;
  }

  void _rope(
    Actor a,
    Strike s,
    Map<String, dynamic> k,
    Layer solid,
    Particles particles,
  ) {
    final t = a.t, tip = a.bone('mizrak', number(k['yer']));
    final caught = k['tut'] != null;
    final spin = number(k['cevir']), at = number(k['at']);
    final land = number(k['tut'] ?? k['dus']);
    final loose = number(k['birak']), gather = number(k['topla']);
    final way = s.forward, side = -s.side;
    // İlmeğin ortası, yarıçapı ve düzlemi (iki dik eksen).
    final top = a.bone('kafa') + v3(0, 0.62);
    final d = tip - top;
    final angle = math.atan2(d.z, d.x) - 1.1;
    var c =
        top +
        v3(math.cos(angle), 0.05 * math.sin(t * 9), math.sin(angle)) * 0.3;
    var r = 0.1 + 0.3 * ease(spin, spin + 0.3, t);
    var e1 = v3(1), e2 = v3(0, 0.16, 1)..normalize();
    var sag = 0.12;
    if (t < at) {
      _thrown[a] = c.clone();
    } else {
      final u = math.min((t - at) / (land - at), 1.0);
      final v = 1 - math.pow(1 - u, 1.6).toDouble();
      final arc = math.sin(math.pi * v);
      final to = caught
          ? _neck(s.foe)
          : s.foe.home + side * 0.62 - way * 0.35 + v3(0, 0.02);
      final from = _thrown[a] ?? c;
      c = from + (to - from) * v + v3(0, (caught ? 0.28 : 0.55) * arc);
      r = caught ? 0.4 - 0.2 * ease(land - 0.03, land + 0.16, t) : 0.38;
      e1 = way;
      e2 = (side + v3(0, 0.25 * arc - (caught ? 0.12 : 0)))..normalize();
      sag = 0.25;
      if (caught) {
        final tight = number((k['cek'] as List).first);
        sag = 0.16 * (1 - ease(land, tight + 0.05, t)) + 0.02;
      } else if (t > land && a.once((this, 'dus'))) {
        particles.slam(to, 0.35);
      }
      if (t > loose) {
        // Çözülür, kuruğun ucuna toplanır.
        final w = (t - loose) / (gather - loose), q = w * w;
        if (caught) {
          r = 0.2 + 0.2 * math.min(1, w * 4) - 0.32 * q;
          c.y += 0.5 * math.min(1, w * 3.2) * (1 - q);
        } else {
          r = 0.38 - 0.3 * q;
        }
        c += (tip - c) * q;
        sag = 0.3 * (1 - q) * math.min(1, w * 5);
      }
    }
    final into = tip - c;
    final f0 = math.atan2(into.dot(e2), into.dot(e1));
    vm.Vector3 ring(double f) =>
        c + e1 * (math.cos(f) * r) + e2 * (math.sin(f) * r);
    final knot = ring(f0), long = tip.distanceTo(knot);
    final points = <vm.Vector3>[];
    for (var i = 0; i < 9; i++) {
      final u = i / 9, p = tip + (knot - tip) * u;
      p.y -= sag * long * 2 * u * (1 - u);
      if (t < at) {
        p.addScaled(
          v3(math.cos(angle + 0.5), 0, math.sin(angle + 0.5)),
          0.12 * math.sin(math.pi * u),
        );
      }
      points.add(p..y = math.max(p.y, 0.02));
    }
    final wave = !caught && t > at ? 0.05 : 0.012;
    for (var i = 0; i <= 20; i++) {
      final f = f0 + i / 20 * _tau, p = ring(f);
      p.y += wave * math.sin(3 * f + 1) + (i == 20 ? 0.02 : 0);
      points.add(p..y = math.max(p.y, 0.02));
    }
    const n = 120, sides = 5;
    final path = [for (var i = 0; i <= n; i++) _spline(points, i / n)];
    // Burgulu ip: açık ve koyu teller sarmal döner.
    solid.tube(path, (_) => 0.017, (i, j) {
      final b = ease(-0.9, 0.6, math.sin(i * 1.7 + j * _tau / sides));
      return vm.Vector4(0.4 + 0.4 * b, 0.26 + 0.34 * b, 0.13 + 0.21 * b, 1);
    }, sides: sides);
  }

  static vm.Vector3 _spline(List<vm.Vector3> p, double u) {
    final x = u * (p.length - 1), i = math.min(x.floor(), p.length - 2);
    final t = x - i;
    final a = p[math.max(i - 1, 0)], b = p[i], c = p[i + 1];
    final d = p[math.min(i + 2, p.length - 1)];
    return (b * 2.0 +
            (c - a) * t +
            (a * 2.0 - b * 5.0 + c * 4.0 - d) * (t * t) +
            (b * 3.0 - a - c * 3.0 + d) * (t * t * t)) *
        0.5;
  }
}

/// Kambar Ata'nın yılkısı: mızrağın vurduğu yerden yeşil çatlaklar yayılır,
/// topraktan tozla kökten atlar kopar, rakibi çiğneyip geçer, toza karışır.
class Herds extends StageEffect {
  /// Yana kayma, gecikme, boy.
  static const _horses = [
    (0.0, 0.0, 1.0),
    (0.5, 0.14, 0.86),
    (-0.48, 0.2, 0.9),
  ];

  final _herds = <Actor, List<Puppet>>{};
  late final sc.Node _horse;

  /// Boştaki malzemeler; her atın solması kendine özeldir.
  late final List<sc.FmatMaterial> _skins;

  @override
  bool wants(ModelSpec spec) => spec.has('yilki');

  @override
  Future<void> open(ArenaStage stage) async {
    _horse = await ModelBank.body('yilki');
    _skins = await [
      for (var i = 0; i < _horses.length * mostFighters; i++)
        ModelBank.material('golge'),
    ].wait;
  }

  @override
  void forget(Actor a) {
    for (final h in _herds.remove(a) ?? const <Puppet>[]) {
      h.dispose();
      _skins.add(h.material);
    }
  }

  @override
  void clear() => _herds.keys.toList().forEach(forget);

  @override
  void step(ArenaStage stage, double dt) {
    for (final a in stage.actors) {
      final k = a.spec.effect('yilki');
      if (k == null) continue;
      final herd = _herds[a] ??= [
        for (final _ in _horses)
          Puppet(_horse.clone(), _skins.removeLast(), stage.scene),
      ];
      for (final h in herd) {
        h.visible = false;
      }
      final s = a.hitting;
      if (s != null && a.t > number(k['vur'])) {
        _ride(a, s, k, herd, stage, dt);
      }
    }
  }

  void _ride(
    Actor a,
    Strike s,
    Map<String, dynamic> k,
    List<Puppet> herd,
    ArenaStage stage,
    double dt,
  ) {
    final t = a.t, end = number(k['bit']), hit = number(k['vur']);
    if (t >= end) return;
    final p = stage.layers.particles;
    final [ahead, aside] = [for (final v in k['yer'] as List) number(v)];
    final from = s.stand;
    final foot = from + s.forward * ahead + s.side * aside;
    stage.layers.film.flat(
      foot + v3(0, 0.01),
      1.25,
      vm.Vector4(
        1.6 * (1 - ease(hit + 0.25, end, t)),
        0.15 + 0.85 * ease(hit, hit + 0.35, t),
        0,
        1,
      ),
      kind: Film.crack,
    );
    if (a.once(this)) {
      p.slam(foot);
      for (var i = 0; i < 20; i++) {
        p.rune(
          foot,
          v3(spread(1.2), 0.8 + random.nextDouble() * 1.6, spread(1.2)),
          0.09,
          0.8,
        );
      }
    }
    final long = s.distance - s.advance;
    for (final (i, (side, wait, size)) in _horses.indexed) {
      final out = number(k['cik']) + wait;
      if (t <= out) continue;
      final w = (t - out) / (number(k['var']) + wait * 0.5 - out);
      const start = 0.95;
      final way =
          start +
          (long - 0.25 - start) *
              (w < 1 ? math.pow(w, 1.5) : 1 + (w - 1) * 1.35);
      final up = ease(out, out + 0.34, t);
      final ground =
          from + s.forward * way + s.side * (side * (0.75 + 0.35 * w));
      final fade = ease(end - 0.55, end, t) * 0.95;
      herd[i]
        ..visible = true
        // Topraktan yükselir, kopup sıçrar.
        ..place(
          ground +
              v3(
                0,
                -1.25 * (1 - up) +
                    (w < 0.62
                        ? 0.22 * math.sin(math.pi * math.min(1, w * 1.6))
                        : 0),
              ),
          math.atan2(-s.forward.z, s.forward.x),
          size,
          rear: 0.42 * (1 - ease(out, out + 0.5, t)),
        )
        ..pose('kosu', ((t - out) * 1.15 + i * 0.21) % herd[i].length('kosu'))
        ..material.parameters.setFloat('tur', 1)
        ..material.parameters.setFloat('sonme', fade)
        ..material.parameters.setFloat('zaman', stage.now % 600);
      final ends = fade > 0.05;
      final rate = up < 1
          ? 120.0
          : ends
          ? 110.0
          : 55.0;
      for (var n = perFrame(rate, dt); n > 0; n--) {
        final q =
            ground +
            s.forward * spread(0.6) +
            v3(
              spread(0.14),
              ends
                  ? random.nextDouble() * 1.3
                  : 0.05 + random.nextDouble() * 0.25,
              spread(0.14),
            );
        p.dust(
          q,
          v3(spread(0.25), 0.2 + random.nextDouble() * 0.45, spread(0.25)) +
              s.forward * (ends ? 1.1 : -0.2),
          0.2,
          0.8,
          0.55 + random.nextDouble() * 0.5,
        );
        if (random.nextDouble() < 0.25) {
          p.shard(
            q,
            v3(spread(0.8), 1 + random.nextDouble() * 1.4, spread(0.8)),
            0.05 + random.nextDouble() * 0.07,
            0.8,
          );
        }
        if (random.nextDouble() < 0.1) {
          p.rune(q, v3(spread(0.4), 0.7, spread(0.4)), 0.07, 0.7);
        }
      }
    }
  }
}
