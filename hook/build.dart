import 'package:flutter_scene/build_hooks.dart';
import 'package:hooks/hooks.dart';

/// 3D kahramanların boyalı görünüm gölgelendiricisini (*.fmat) derler. Modeller
/// (assets/models/*.glb) çevrilmeden paketlenir: çevrilmiş biçim dört kat yer
/// tutuyor.
void main(List<String> args) async {
  await build(args, (input, output) async {
    // flutter_scene:init:start
    // Import .glb and .fscene sources under assets/, loadable by source path
    // with loadScene (and hot-reloadable). A no-op when there are no scenes.
    // Compile .fmat materials under assets/, loadable by source path with
    // loadFmatMaterial (and hot-reloadable). A no-op when there are none.
    await buildMaterials(buildInput: input, buildOutput: output);
    // flutter_scene:init:end
  });
}
