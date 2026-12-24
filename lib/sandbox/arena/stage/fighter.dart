/// 3D savaş alanındaki savaşçılar: kemikli gerçek model ([Actor]) ya da kare
/// sayfasıyla çizilip efektlere yalnız yerini bildiren savaşçı
/// ([SpriteFighter]).
library;

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show Color, Offset;

import 'package:flutter_scene/scene.dart' as sc;
import 'package:vector_math/vector_math.dart' as vm;

import '../arena_fx.dart';
import 'spec.dart';

/// Arena kamerasının yükselişi (kare sayfalarıyla aynı).
const pitch = 35 * math.pi / 180;

/// Alan genişliğinin model birimi karşılığı: 256 piksellik kare 3,8 birim
/// taşır ve alanın 0,4'ü kadar çizilir.
const worldPerArena = 3.8 / 0.4;

/// Hareketlerin tasarlandığı karşılıklı uzaklık (model birimi).
const duelDistance = 2.935;

/// Alan ofsetinin yerdeki noktası.
vm.Vector3 groundPoint(Offset o) =>
    vm.Vector3(o.dx * worldPerArena, 0, o.dy * worldPerArena / math.sin(pitch));

/// Yerdeki noktanın alan ofseti.
Offset arenaOffset(vm.Vector3 p) =>
    Offset(p.x / worldPerArena, p.z * math.sin(pitch) / worldPerArena);

double smooth(double x) {
  final v = x.clamp(0.0, 1.0);
  return v * v * (3 - 2 * v);
}

/// [a]'dan [b]'ye yumuşak geçiş.
double ease(double a, double b, double t) => smooth((t - a) / (b - a));

/// Ekran renginin doğrusal karşılığı.
vm.Vector4 linear(Color c, double alpha) {
  double f(double v) =>
      v <= 0.04045 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return vm.Vector4(f(c.r), f(c.g), f(c.b), alpha);
}

/// Bedenin bütün parçalarını [material] ile boyar; dokusu modelden gelir.
void dress(sc.Node n, sc.FmatMaterial material) {
  for (final p in n.mesh?.primitives ?? const <sc.MeshPrimitive>[]) {
    final old = p.material;
    final sc.TextureSource? map = switch (old) {
      sc.PhysicallyBasedMaterial m => m.baseColorTexture,
      sc.UnlitMaterial m => m.baseColorTexture,
      _ => null,
    };
    if (map != null) material.parameters.setTextureSource('doku', map);
    p.material = material;
  }
  // Kanat açılınca bağlama pozunun kutusundan taşar.
  n.frustumCulled = false;
  for (final c in n.children) {
    dress(c, material);
  }
}

/// Yalnız gölge görünümünde çizilen katman.
const shadowLayer = 1 << 1;

/// Bedenin her parçasının yanına, aynı iskelete bağlı gölge eşini koyar;
/// eşleri döner.
List<sc.Node> castShadow(sc.Node n, sc.FmatMaterial material) {
  final cast = [
    for (final c in n.children.toList()) ...castShadow(c, material),
  ];
  final mesh = n.mesh;
  if (mesh == null) return cast;
  final shadow =
      sc.Node(
          mesh: sc.Mesh.primitives(
            primitives: [
              for (final p in mesh.primitives)
                sc.MeshPrimitive(p.geometry, material),
            ],
          ),
        )
        ..skin = n.skin
        ..layers = shadowLayer
        ..frustumCulled = false;
  n.add(shadow);
  return cast..add(shadow);
}

/// Bedendeki hareketler.
List<sc.Animation> animationsOf(sc.Node n) {
  if (n.parsedAnimations.isNotEmpty) return n.parsedAnimations;
  for (final c in n.children) {
    final l = animationsOf(c);
    if (l.isNotEmpty) return l;
  }
  return const [];
}

/// Bedenin hareketleri oynatılmaya hazır; ağırlıkları 0, zamanı biz veririz.
Map<String, sc.AnimationClip> clipsOf(sc.Node body) => {
  for (final a in animationsOf(body))
    a.name: body.createAnimationClip(a)..weight = 0,
};

abstract class Fighter {
  Fighter(this.view);

  final ViewUnit view;

  /// Yerinde bastığı nokta.
  vm.Vector3 home = vm.Vector3.zero();

  /// O an bastığı nokta (saldırırken yerinden ayrılır).
  vm.Vector3 ground = vm.Vector3.zero();

  /// Gövdenin baktığı yön (radyan); x ekseni 0.
  double yaw = 0;

  /// Oynayan hareket ve içindeki an.
  String motion = 'bekleme';
  double t = 0;

  double get guard => 0;
  double get scale => 1;

  /// Modelin kemik ucunun yeri; [up] kemik boyunca uzaklık.
  vm.Vector3 bone(String name, [double up = 0]);

  bool hasBone(String name) => false;

  /// Kemiğin tam duruşu (saplanan parçalar bununla taşınır).
  vm.Matrix4 frame(String name) => vm.Matrix4.translation(bone(name));

  /// Baktığı yön.
  vm.Vector3 get facing => vm.Vector3(math.cos(yaw), 0, -math.sin(yaw));

  /// Hasar almadan sarsılır: aynı saldırının sonraki değişi.
  void flinch() {}

  vm.Vector3 get chest => bone('gogus', 0.15);
  vm.Vector3 get head => bone('kafa', 0.1);

  void place(double now) {
    home = groundPoint(view.standing(now));
  }

  void dispose() {}
}

/// Kare sayfasıyla çizilen savaşçı (boss ya da modeli olmayan kahraman).
class SpriteFighter extends Fighter {
  SpriteFighter(super.view);

  /// Boyu (model birimi).
  double height = 2;

  @override
  void place(double now) {
    super.place(now);
    ground = home;
    motion = view.motion;
  }

  @override
  vm.Vector3 bone(String name, [double up = 0]) {
    final k = switch (name) {
      _ when name.startsWith('kafa') => 0.85,
      'kalca' => 0.45,
      _ when name.startsWith('ayak') => 0.0,
      _ => 0.6,
    };
    return ground + vm.Vector3(0, height * k, 0);
  }
}

enum _Leg { none, going, striking, returning }

/// Süren bir saldırı: kim, kime, ne kadar yoldan.
class Strike {
  Strike(this.self, this.foe, this._onHit) {
    final d = foe.home - self.home
      ..y = 0;
    distance = math.max(d.length, 0.01);
    forward = d / distance;
    side = vm.Vector3(forward.z, 0, -forward.x);
    final s = self.spec;
    // Vuruş yerinde rakibe kalan uzaklık sayfadakiyle aynı olur.
    advance = switch (s.approach) {
      Approach.stay => 0,
      Approach.run ||
      Approach.stretch => math.max(0, distance - duelDistance * (1 - s.reach)),
      Approach.runThenStep => math.max(0, distance - duelDistance),
    };
  }

  final Actor self;
  final Fighter foe;
  final void Function() _onHit;

  /// Rakibe doğru ve yolun soluna birim yönler (yer düzleminde).
  late final vm.Vector3 forward, side;
  late final double distance;

  /// Koşarak (ya da uçarak) alınan yol.
  late final double advance;

  final _hit = Completer<void>();
  final _done = Completer<void>();

  bool get landed => _hit.isCompleted;

  /// Vuruşun değdiği an tamamlanır.
  Future<void> get hit => _hit.future;

  /// Saldıran yerine dönünce tamamlanır.
  Future<void> get done => _done.future;

  /// Vuruş değdi: hasarı oyuna bildirir (yalnız ilk çağrıda).
  void land() {
    if (landed) return;
    _hit.complete();
    _onHit();
  }

  /// Rakibin önündeki vuruş yeri (yerinden saldıranın kendi yeri).
  vm.Vector3 get stand => self.home + forward * advance;

  /// Saldırının rakibe her değişi: ilki vurur, sonrakiler sarsar.
  void touch() => landed ? foe.flinch() : land();

  void finish() {
    land();
    if (!_done.isCompleted) _done.complete();
  }
}

/// Boğazdan inen lokmanın ışığı (Yutpa).
class SwallowGlow {
  final at = vm.Vector3.zero();
  double radius = 0.2;
  double power = 0;
}

/// Ay kalkanının ışığı ve tutulması (Yalçuk).
class MoonShield {
  final center = vm.Vector3.zero();
  final out = vm.Vector3(0, 1, 0);
  final across = vm.Vector3(1, 0, 0);
  double radius = 1;
  double power = 0;
  double eclipse = 0;
}

/// Duman beden (Al Karısı).
class SmokeBody {
  double scatter = 0;
  double gust = 0;
  bool cloth = false;
  double fall = 0;
  double eyes = 1;
  double embers = 1;
  double time = 0;
  final wind = vm.Vector3(1, 0, 0);
  final eyeA = vm.Vector3.zero();
  final eyeB = vm.Vector3.zero();
}

class Actor extends Fighter {
  Actor(super.view, this.spec, sc.Node body, this.material, this.shade)
    : _body = body,
      _base = body.localTransform.clone() {
    dress(body, material);
    root.add(body);
    _collect(body);
    _shadows = castShadow(body, shade);
    yaw = homeYaw;
    home = groundPoint(view.home);
    ground = home.clone();
    motion = 'bekleme';
    t = view.phase;
    if (spec.has('kor')) ember = 1;
    if (spec.has('yesil')) rune = 1;
    glow.radius = 0.2 * spec.scale;
    if (spec.effect('ay') case final ay?) moon.radius = (ay['r'] as num) * 1.0;
  }

  final ModelSpec spec;
  final sc.FmatMaterial material;

  /// Yere düşen gölgesinin malzemesi.
  final sc.FmatMaterial shade;
  late final List<sc.Node> _shadows;

  /// Sahneye eklenen düğüm; yerini ve yönünü taşır.
  final root = sc.Node();
  final sc.Node _body;
  final vm.Matrix4 _base;
  late final Map<String, sc.AnimationClip> _clips = clipsOf(_body);
  final _bones = <String, sc.Node>{};

  void _collect(sc.Node n) {
    if (n.name.isNotEmpty) _bones.putIfAbsent(n.name, () => n);
    n.children.forEach(_collect);
  }

  // ------------------------------------------------------------------
  // Efektlerin yazdığı görünüm

  double ember = -1;
  double rune = -1;
  double wither = 0;
  double ice = 0;

  /// Bu yüksekliğin altı suda kalır, çizilmez.
  double water = -99;
  final glow = SwallowGlow();
  final moon = MoonShield();
  final smoke = SmokeBody();

  /// Rakibin sarsmasıyla gövdenin dönüşü ve sürüklenmesi; her karede sıfırlanır.
  double shake = 0;
  final drag = vm.Vector3.zero();

  /// Girdabın gövdeyi yatırması (x ve z ekseninde).
  double leanX = 0, leanZ = 0;

  /// Darbe hareketinin geçemeyeceği an (tutulurken doğrulamaz).
  double? holdHit;

  // ------------------------------------------------------------------
  // Hareket

  double get homeYaw => (view.side == arenaMe ? 45 : 225) * math.pi / 180;

  /// Ara vermeden dönülecek yön: saldırırken rakibe, darbede saldırana.
  double? _face;
  double _turn = 0;

  _Leg _leg = _Leg.none;
  double _legT = 0;
  Strike? strike;

  ({String motion, double t})? _before;
  double _blend = 1, _blendDur = 0.14;
  double _rate = 1;

  String _seenMotion = 'bekleme';
  double _seenT0 = 0;

  double duration(String m) => spec.durations[m] ?? 0;

  bool get striking => strike != null;

  @override
  double get guard => spec.guard;
  @override
  double get scale => spec.scale;

  @override
  bool hasBone(String name) => _bones.containsKey(name);

  @override
  vm.Matrix4 frame(String name) =>
      _bones[name]?.globalTransform.clone() ?? super.frame(name);

  /// Süren saldırı hareketi (koşarken ve dönerken null).
  Strike? get hitting => motion == 'saldiri' ? strike : null;

  final _fired = <Object>{};

  /// Bu hareket içinde yalnız ilk soruşta true döner.
  bool once(Object key) => _fired.add(key);

  /// Bedene bağlı noktanın dünyadaki yeri.
  vm.Vector3 local(vm.Vector3 p) => root.globalTransform.transform3(p);

  @override
  void flinch() {
    if (!striking && motion != 'olum') play('darbe', blend: 0.06);
  }

  @override
  vm.Vector3 bone(String name, [double up = 0]) {
    final n = _bones[name] ?? _bones['gogus'] ?? _bones['kalca'];
    if (n == null) return ground + vm.Vector3(0, 1, 0);
    return n.globalTransform.transform3(vm.Vector3(0, up, 0));
  }

  void play(String m, {double blend = 0.14, double at = 0, double rate = 1}) {
    if (!_clips.containsKey(m)) m = 'bekleme';
    // Aynı hareket baştan başlıyorsa tek klip iki ayrı ana bakamaz.
    _before = m == motion || blend <= 0 ? null : (motion: motion, t: t);
    _blend = 0;
    _blendDur = math.max(blend, 0.001);
    motion = m;
    t = at;
    _rate = rate;
    _fired.clear();
  }

  /// [foe]'ya saldırır; vuruş değince [onHit] bir kez çağrılır.
  Strike attack(Fighter foe, void Function() onHit) {
    strike?.finish();
    final s = strike = Strike(this, foe, onHit);
    _face = math.atan2(-s.forward.z, s.forward.x);
    if (foe is Actor && !foe.striking) foe._face = _face! + math.pi;
    if (s.advance > 0.05 && spec.approach != Approach.stretch) {
      _leg = _Leg.going;
      _legT = 0;
      play('kosu', rate: _legRate(spec.goTime));
    } else {
      _leg = _Leg.striking;
      play('saldiri');
    }
    return s;
  }

  /// Koşunun süresi (gidiş ya da dönüş): sayfadaki hızla; uzun yolda çevikleşir
  /// ki sıra bekletmesin.
  double _legTime(double pageTime) {
    final s = strike!;
    return spec.approach == Approach.runThenStep
        ? s.advance / 3.4
        : math.min(
            pageTime * s.advance / (duelDistance * spec.reach) / 1.3,
            1.15,
          );
  }

  /// Adımların hızı yolun hızına uyar.
  double _legRate(double pageTime) {
    if (spec.approach == Approach.runThenStep) return 1.1;
    final pace =
        strike!.advance /
        (duelDistance * spec.reach) *
        pageTime /
        _legTime(pageTime);
    return pace.clamp(1.0, 1.8);
  }

  void _finishStrike({double blend = 0.2}) {
    final s = strike;
    strike = null;
    _leg = _Leg.none;
    _turn = 0;
    _face = null;
    if (s != null) {
      final foe = s.foe;
      if (foe is Actor && !foe.striking) foe._face = null;
      s.finish();
    }
    if (motion != 'olum') play('bekleme', blend: blend, at: view.phase);
  }

  /// Oyunun istediği hareketi (darbe, ölüm, kalkış) uygular.
  void _follow(double now) {
    if (view.motion == _seenMotion && view.motionT0 == _seenT0) return;
    _seenMotion = view.motion;
    _seenT0 = view.motionT0;
    switch (view.motion) {
      case 'olum':
        if (striking) _finishStrike(blend: 0);
        play('olum', at: math.max(0, now - view.motionT0));
      case 'darbe':
        if (!striking && motion != 'olum') play('darbe', blend: 0.06);
      case 'saldiri':
        if (!striking && motion != 'olum') play('saldiri');
      default:
        if (motion == 'olum') play('bekleme', at: view.phase);
    }
  }

  void advance(double now, double dt) {
    place(now);
    _follow(now);
    t += dt * _rate;
    _legT += dt;
    _blend += dt;
    ground = home.clone();
    _turn = 0;
    var direct = false;
    final s = strike;
    if (s != null) {
      switch (_leg) {
        case _Leg.going:
          final u = math.min(_legT / _legTime(spec.goTime), 1.0);
          ground += s.forward * (s.advance * u);
          if (u >= 1) {
            _leg = _Leg.striking;
            play('saldiri', blend: 0.1);
          }
        case _Leg.striking:
          if (spec.approach != Approach.stretch) {
            ground += s.forward * s.advance;
          }
          if (spec.path case final p?) {
            direct = _alongPath(s, p);
          }
          if (t >= duration('saldiri')) {
            if (s.advance > 0.05 && spec.approach != Approach.stretch) {
              s.land();
              _leg = _Leg.returning;
              _legT = 0;
              play(spec.backMotion, blend: 0.15, rate: _legRate(spec.backTime));
            } else {
              _finishStrike();
            }
          }
        case _Leg.returning:
          final u = math.min(_legT / _legTime(spec.backTime), 1.0);
          ground += s.forward * (s.advance * (1 - u));
          if (spec.turnsBack) {
            _turn =
                math.pi *
                (math.min(u / 0.2, 1.0) - math.max((u - 0.8) / 0.2, 0.0));
          }
          if (u >= 1) _finishStrike();
        case _Leg.none:
          _finishStrike();
      }
    } else if (motion == 'darbe' || motion == 'saldiri') {
      if (t > duration(motion)) play('bekleme', blend: 0.2, at: view.phase);
    }
    if (motion == 'darbe' && holdHit != null) t = math.min(t, holdHit!);
    holdHit = null;
    if (!direct) {
      final want = _face ?? homeYaw;
      final d = (want - yaw + math.pi) % (2 * math.pi) - math.pi;
      yaw += d * math.min(1, dt * 9);
    }
    ground += drag;
    drag.setZero();
    _pose();
    root.localTransform =
        vm.Matrix4.translation(ground) *
        vm.Matrix4.rotationX(leanX) *
        vm.Matrix4.rotationZ(leanZ) *
        vm.Matrix4.rotationY(yaw + _turn + shake) *
        vm.Matrix4.diagonal3Values(scale, scale, scale);
    shake = leanX = leanZ = 0;
    water = -99;
    view.stageShift = arenaOffset(ground - home);
  }

  /// Uçarak ya da adım adım gider: yolun payı hareketin kendi zamanına bağlı.
  /// Yönü yol belirlediyse true döner.
  bool _alongPath(Strike s, Track p) {
    final u = p.orZero(t, 1);
    final mirror = spec.facesFoe && view.side != arenaMe ? -1 : 1;
    final sideways = p.orZero(t, 2) * mirror * duelDistance * spec.reach;
    final span = duelDistance * spec.reach;
    final along = spec.approach == Approach.stretch
        ? math.min(u, 1.0) * s.advance + math.max(u - 1, 0) * span
        : u * span;
    ground += s.forward * along + s.side * sideways;
    _turn = p.orZero(t, 3) * math.pi / 180;
    if (!spec.facesFoe || u <= 0.5) return false;
    final d = s.foe.ground - ground;
    yaw = math.atan2(-d.z, d.x);
    return true;
  }

  double _clipTime(String m, double at) {
    final d = duration(m);
    if (d <= 0) return 0;
    return switch (m) {
      'bekleme' || 'kosu' || 'geri' || 'ucus' => at % d,
      _ => at.clamp(0.0, d - 1e-3),
    };
  }

  void _pose() {
    final k = (_blend / _blendDur).clamp(0.0, 1.0);
    if (k >= 1) _before = null;
    for (final c in _clips.values) {
      c.weight = 0;
    }
    final before = _before;
    if (before != null) {
      _clips[before.motion]
        ?..playbackTime = _clipTime(before.motion, before.t + _blend)
        ..weight = 1 - k;
    }
    _clips[motion]
      ?..playbackTime = _clipTime(motion, t)
      ..weight = before == null ? 1 : k;
    _body.localTransform = _base;
  }

  // ------------------------------------------------------------------
  // Boya

  /// Kalıcı etkinin rengi (zehir, lanet...); yoksa null.
  Color? aura;

  final _v = vm.Vector4.zero();

  vm.Vector4 _xyzw(vm.Vector3 p, double w) => _v..setValues(p.x, p.y, p.z, w);

  void paint(
    double now,
    double eclipse, {
    bool sharp = true,
    bool shadows = true,
  }) {
    for (final n in _shadows) {
      n.visible = shadows;
    }
    final m = material.parameters;
    final o = view.opacity(now);
    shade.parameters.setFloat('belirme', o * (1 - smoke.scatter));
    m
      ..setFloat('belirme', view.fallen ? math.min(1, o / 0.7) : o)
      ..setVec4('renk', _tint(now))
      ..setVec4('neon', _neon(now))
      ..setFloat('tutulma', eclipse)
      ..setFloat('keskin', sharp ? 1 : 0);
    if (spec.has('tutulma') && !spec.has('ay')) m.setFloat('parlak', 1);
    if (ember >= 0) m.setFloat('kor', ember);
    if (rune >= 0) m.setFloat('yesil', rune);
    if (spec.has('kuru')) m.setFloat('kuru', wither);
    if (spec.has('buz')) m.setFloat('buz', ice);
    m.setFloat('su', water);
    if (spec.has('lokma')) {
      m
        ..setVec4('lokma', _xyzw(glow.at, glow.radius))
        ..setFloat('lokma_guc', glow.power);
    }
    if (spec.has('ay')) {
      m
        ..setFloat('ay', 1)
        ..setVec4('ay_orta', _xyzw(moon.center, moon.radius))
        ..setVec4('ay_dis', _xyzw(moon.out, moon.power))
        ..setVec4('ay_yan', _xyzw(moon.across, moon.eclipse));
    }
    if (spec.has('duman')) {
      m
        ..setFloat('duman', 1)
        ..setVec4('du_yer', _xyzw(ground, 0))
        ..setVec4('du_yel', _xyzw(smoke.wind, 0))
        ..setVec4('du_g0', _xyzw(smoke.eyeA, smoke.embers))
        ..setVec4('du_g1', _xyzw(smoke.eyeB, smoke.eyes))
        ..setFloat('du_dag', smoke.scatter)
        ..setFloat('du_pus', smoke.gust)
        ..setFloat('du_ortu', smoke.cloth ? 1 : 0)
        ..setFloat('du_dus', smoke.fall)
        ..setFloat('du_t', smoke.time);
    }
  }

  /// Darbede bembeyaz parlama, ardından darbe renginde iki kez yanıp sönme;
  /// canı çok azalan kırmızı nabız atar, düşen kararır.
  vm.Vector4 _tint(double now) {
    final h = now - view.hitT0;
    if (h >= 0 && h < 0.08) return vm.Vector4(1, 1, 1, 0.55);
    if (h >= 0.08 && h < 0.4) {
      final on = ((h - 0.08) / 0.08).floor().isEven;
      if (on) return linear(view.hitColor, 0.5 * (1 - (h - 0.08) / 0.32));
    }
    if (view.fallen) return vm.Vector4(0.02, 0.018, 0.02, 0.35);
    if (view.maxHp > 0 && view.hp > 0 && view.hp / view.maxHp < 0.25) {
      return linear(const Color(0xFFFF2A1A), 0.1 + 0.1 * math.sin(now * 7));
    }
    return vm.Vector4.zero();
  }

  vm.Vector4 _neon(double now) {
    if (view.fallen) return vm.Vector4.zero();
    final flash = view.glow == null || view.glowDur <= 0
        ? 0.0
        : (1 - (now - view.glowT0) / view.glowDur).clamp(0.0, 1.0);
    if (flash > 0) return linear(view.glow!, 1.5 * flash);
    final a = aura ?? (now < view.burnUntil ? FxColors.fire : null);
    if (a == null) return vm.Vector4.zero();
    return linear(a, 0.45 + 0.15 * math.sin(now * 4 + view.phase * 3));
  }

  /// Dik duran savaşçının tepesinin yüksekliği (arena birimi).
  late final double headTop = () {
    var top = 0.0;
    for (final e in _bones.entries) {
      if (!e.key.startsWith('kafa')) continue;
      final p = e.value.globalTransform.getTranslation() - ground;
      top = math.max(top, p.y * math.cos(pitch) - p.z * math.sin(pitch));
    }
    return (math.max(top, 0.9) + 0.5 * scale) / worldPerArena;
  }();

  /// Gölgenin yerdeki noktası ve büyüklüğü: gövdenin altında kalır, gövde
  /// yükseldikçe küçülür.
  (vm.Vector3, double) get shadow {
    // Yılan gövdelinin gölgesi halkasının altında kalır.
    final v = hasBone('halka1')
        ? ground
        : (bone('kalca') + bone('gogus', 0.15)) * 0.5;
    final k =
        (1 + (scale - 1) * 0.5) *
        (1 - smoke.scatter) /
        (1 + 0.3 * math.max(v.y - 1.1, 0));
    return (vm.Vector3(v.x, 0, v.z), k);
  }

  @override
  void dispose() {
    strike?.finish();
    view.stageShift = Offset.zero;
  }
}
