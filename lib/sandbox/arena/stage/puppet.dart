/// Efektin sahneye koyduğu yardımcı beden: gölge it, toz yılkı.
library;

import 'package:flutter_scene/scene.dart' as sc;
import 'package:vector_math/vector_math.dart' as vm;

import 'fighter.dart';

class Puppet {
  Puppet(sc.Node body, this.material, this._scene)
    : _clips = clipsOf(body),
      _lengths = {for (final a in animationsOf(body)) a.name: a.endTime} {
    dress(body, material);
    _root
      ..add(body)
      ..visible = false;
    _scene.add(_root);
  }

  final sc.FmatMaterial material;
  final sc.Scene _scene;
  final _root = sc.Node();
  final Map<String, sc.AnimationClip> _clips;

  final Map<String, double> _lengths;

  /// Hareketin süresi.
  double length(String motion) => _lengths[motion] ?? 1;

  bool get visible => _root.visible;
  set visible(bool v) => _root.visible = v;

  void place(vm.Vector3 at, double yaw, double scale, {double rear = 0}) {
    _root.localTransform =
        vm.Matrix4.translation(at) *
        vm.Matrix4.rotationY(yaw) *
        vm.Matrix4.rotationZ(rear) *
        vm.Matrix4.diagonal3Values(scale, scale, scale);
  }

  /// [from] hareketinden [to] hareketine [mix] kadar geçmiş duruş.
  void pose(
    String to,
    double at, {
    String? from,
    double fromAt = 0,
    double mix = 1,
  }) {
    for (final e in _clips.entries) {
      e.value.weight = e.key == to
          ? mix
          : e.key == from
          ? 1 - mix
          : 0;
    }
    _clips[to]?.playbackTime = at;
    if (from != null) _clips[from]?.playbackTime = fromAt;
  }

  void dispose() => _scene.remove(_root);
}
