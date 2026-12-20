import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/story/miracle_unlocks.dart';
import 'package:kam/app/story/story_map_data.dart';
import 'package:kam_engine/kam_engine.dart';

void main() {
  test('Önsöz bitince hiç mucize açık değil', () {
    expect(unlockedMiracles(0), isEmpty);
    expect(unlockedMiracles(4), isEmpty);
  });

  test('kitap sonlarında tengri mucizeleri açılır', () {
    final b1 = storyChapters.indexWhere((c) => c.id == 'b1_9') + 1;
    expect(unlockedMiracles(b1).map((m) => miracleDefs[m]!.tengri).toSet(), {
      Tengri.erlik,
    });
    expect(unlockedMiracles(storyChapters.length), MiracleId.values.toSet());
  });
}
