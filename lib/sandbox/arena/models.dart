/// Savaş alanının gerçek 3D kahramanları (deneme: yalnız Semruk, 2. kademe).
///
/// Modeller `assets/models/{id}_{kademe}.glb` olarak durur (anim/hat/parcali.py
/// üretir); derleme kancası (hook/build.dart) bunları oyunun okuduğu biçime
/// çevirir. Her kahraman kendi küçük sahnesinde çizilip savaş alanının
/// tuvaline kare sayfası gibi yerleşir; böylece parlama, yanıp sönme ve
/// derinlik sırası iki türde de aynı işler. Cihaz 3D çizemiyorsa ya da model
/// yoksa null döner ve kare sayfası kullanılır.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_scene/scene.dart' as sc;
import 'package:kam_engine/kam_engine.dart';
import 'package:vector_math/vector_math.dart' as vm;

import 'arena_fx.dart';

/// Arena kamerasının yükselişi (kare sayfalarıyla aynı).
const _pitch = 35 * math.pi / 180;

/// Bir model biriminin kare sayfası pikseli karşılığı (hat.py kamerası 256
/// piksele 3,8 birim sığdırır).
const modelUnitPx = 256 / 3.8;

/// Modelin savaşta gereken ölçüleri.
class ModelSpec {
  const ModelSpec({
    required this.durations,
    required this.shots,
    this.speeds = const {},
  });

  /// Hareketlerin süresi (saniye, hızlandırılmamış).
  final Map<String, double> durations;

  /// Hareketlerin oynatma hızı (yoksa 1).
  final Map<String, double> speeds;

  /// Saldırıda atışların çıktığı kemik, kemik ucuna uzaklık ve an.
  final List<({double at, String bone, double reach})> shots;

  double speed(String motion) => speeds[motion] ?? 1;

  /// Hareketin ekrandaki süresi.
  double duration(String motion) => durations[motion]! / speed(motion);

  /// Atışların ekrandaki anları.
  double shotTime(int i) => shots[i].at / speed('saldiri');
}

const _specs = {
  'semruk_2': ModelSpec(
    durations: {'bekleme': 4, 'saldiri': 2.2, 'darbe': 1, 'olum': 2.7},
    speeds: {'saldiri': 1.25, 'darbe': 1.25, 'olum': 1.15},
    shots: [
      (at: 0.96, bone: 'kafa_L', reach: 0.34),
      (at: 1.10, bone: 'kafa_R', reach: 0.27),
    ],
  ),
};

/// Sahnedeki 3D kahramanları yükler ve saklar.
abstract final class ModelBank {
  static final _actors = <String, ModelActor>{};
  static final _loading = <String>{};
  static bool _failed = false;

  /// Yüklenen her modelden sonra çağrılır (ekranı yenilemek için).
  static void Function()? onLoaded;

  static ModelSpec? _specOf(ViewUnit u) => _specs['${u.heroId}_${u.tier}'];

  /// Kahramanın 3D oyuncusu; model yoksa ya da henüz yüklenmediyse null.
  static ModelActor? get(ViewUnit u) {
    if (_failed) return null;
    final spec = _specOf(u);
    if (spec == null) return null;
    final key = '${u.id}_${u.tier}';
    final actor = _actors[key];
    if (actor == null) _load(key, u, spec);
    return actor;
  }

  static Future<void> _load(String key, ViewUnit u, ModelSpec spec) async {
    if (!_loading.add(key)) return;
    try {
      await sc.Scene.initializeStaticResources();
      final path = 'assets/models/${u.heroId}_${u.tier}';
      final (node, material) = await (
        sc.loadScene('$path.glb'),
        sc.loadFmatMaterial('assets/models/boyali.fmat'),
      ).wait;
      final actor = ModelActor._(node, material, spec, u.side);
      await actor._warmUp();
      // Yükleme sürerken savaş kapandıysa sahne boşta kalmasın.
      if (!_loading.contains(key)) {
        actor._dispose();
        return;
      }
      _actors[key] = actor;
      onLoaded?.call();
    } catch (e) {
      // Cihaz 3D çizemiyor: savaş kare sayfalarıyla sürer.
      _failed = true;
      debugPrint('3D kahraman açılamadı: $e');
    } finally {
      _loading.remove(key);
    }
  }

  /// Savaş kapanınca sahneleri bırakır.
  static void clear() {
    onLoaded = null;
    _loading.clear();
    for (final a in _actors.values) {
      a._dispose();
    }
    _actors.clear();
  }
}

/// Oynayan bir hareket: adı ve başladığı an.
typedef _Play = ({String motion, double t0});

/// Tek bir kahramanın sahnesi, kemikleri ve hareketleri.
class ModelActor {
  ModelActor._(this._node, sc.FmatMaterial material, this.spec, Side side) {
    _paint(_node, material);
    _node.localTransform =
        vm.Matrix4.rotationY((side == arenaMe ? 45 : 225) * math.pi / 180) *
        _node.localTransform;
    _scene
      ..toneMapping = sc.ToneMappingMode.linear
      ..antiAliasingMode = sc.AntiAliasingMode.msaa
      ..add(_node);
    for (final a in _node.parsedAnimations) {
      if (spec.durations.containsKey(a.name)) {
        _clips[a.name] = _node.createAnimationClip(a)..weight = 0;
      }
    }
  }

  final sc.Node _node;
  final ModelSpec spec;
  final _scene = sc.Scene();
  final _clips = <String, sc.AnimationClip>{};

  /// Modelin çizildiği alan, ayak noktasına göre (model birimi).
  static const _box = ui.Rect.fromLTRB(-2.5, -3.5, 2.5, 1.7);

  static final _up = vm.Vector3(0, math.cos(_pitch), -math.sin(_pitch));

  static final _camera = () {
    final target = _up * -_box.center.dy;
    return sc.OrthographicCamera(
      projection: sc.OrthographicProjection(
        size: sc.OrthographicSize.stretch(_box.width, _box.height),
        near: 0.1,
        far: 40,
      ),
      target: target,
      position:
          target + vm.Vector3(0, math.sin(_pitch), math.cos(_pitch)) * 20.0,
    );
  }();

  _Play _now = (motion: 'bekleme', t0: 0);
  _Play? _before;
  double _blendT0 = -10;

  static void _paint(sc.Node node, sc.FmatMaterial material) {
    for (final p in node.mesh?.primitives ?? const <sc.MeshPrimitive>[]) {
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
    node.frustumCulled = false;
    for (final c in node.children) {
      _paint(c, material);
    }
  }

  Future<void> _warmUp() => _scene.warmUp([sc.RenderView(camera: _camera)]);

  void _dispose() => _scene.dispose();

  /// Kahramanın o an oynaması gereken hareket: tek seferlik hareket bitince
  /// beklemeye döner, ölüm son karede kalır.
  _Play _wanted(ViewUnit u, double now) {
    final m = u.motion;
    if (m == 'bekleme' || !spec.durations.containsKey(m)) {
      return (motion: 'bekleme', t0: -u.phase);
    }
    if (m != 'olum' && now - u.motionT0 >= spec.duration(m)) {
      return (motion: 'bekleme', t0: -u.phase);
    }
    return (motion: m, t0: u.motionT0);
  }

  double _clipTime(_Play p, double now) {
    final t = (now - p.t0) * spec.speed(p.motion);
    final d = spec.durations[p.motion]!;
    return p.motion == 'bekleme' ? t % d : t.clamp(0.0, d);
  }

  void _pose(ViewUnit u, double now) {
    final next = _wanted(u, now);
    if (next != _now) {
      _before = _now;
      _now = next;
      _blendT0 = now;
    }
    // Darbe hemen girer, öbür geçişler yumuşar.
    final blend = _now.motion == 'darbe' ? 0.06 : 0.16;
    final k = ((now - _blendT0) / blend).clamp(0.0, 1.0);
    if (k >= 1) _before = null;
    for (final c in _clips.values) {
      c.weight = 0;
    }
    final before = _before;
    // Aynı hareket baştan başladıysa tek klip iki ayrı ana bakamaz.
    if (before != null && before.motion != _now.motion) {
      _clips[before.motion]!
        ..playbackTime = _clipTime(before, now)
        ..weight = 1 - k;
      _clips[_now.motion]!.weight = k;
    } else {
      _clips[_now.motion]!.weight = 1;
    }
    _clips[_now.motion]!.playbackTime = _clipTime(_now, now);
  }

  /// O anki pozu çizer. Dönen resim, ayak noktası (0, 0) olacak şekilde ve
  /// bir model birimi [unit] ekran pikseli olarak durur.
  ui.Picture draw(ViewUnit u, double now, double unit) {
    _pose(u, now);
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    _scene.render(_camera, canvas, viewport: bounds(unit));
    return recorder.endRecording();
  }

  /// Çizim alanı, ayak noktasına göre (ekran pikseli).
  static ui.Rect bounds(double unit) => ui.Rect.fromLTRB(
    _box.left * unit,
    _box.top * unit,
    _box.right * unit,
    _box.bottom * unit,
  );

  /// Kemik ucunun ekrandaki yeri, ayak noktasına göre (model birimi).
  ui.Offset? _project(String bone, double reach) {
    final n = _node.getChildByName(bone);
    if (n == null) return null;
    final p = n.globalTransform.transform3(vm.Vector3(0, reach, 0));
    return ui.Offset(p.x, -p.dot(_up));
  }

  /// [i]. atışın çıktığı ağız, kare sayfası pikseliyle.
  ui.Offset? shot(int i) {
    final s = spec.shots[i];
    final p = _project(s.bone, s.reach);
    return p == null ? null : p * modelUnitPx;
  }

  /// Gölgenin yeri (model birimi) ve büyüklüğü: gövdenin altında kalır,
  /// gövde yükseldikçe küçülür.
  (ui.Offset, double) get shadow {
    final p = _node.getChildByName('kalca')?.globalTransform.getTranslation();
    if (p == null) return (ui.Offset.zero, 1);
    return (
      ui.Offset(p.x, p.z * math.sin(_pitch)),
      (1 - 0.55 * math.max(0.0, p.y - 0.7)).clamp(0.55, 1.0),
    );
  }
}
