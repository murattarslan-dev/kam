import 'package:flutter_test/flutter_test.dart';
import 'package:kam/sandbox/arena/stage/stage.dart';

void main() {
  void run(Pace p, double fps, int frames, {bool busy = false}) {
    for (var i = 0; i < frames; i++) {
      p.frame(1 / fps, busy: busy);
    }
  }

  test('sürekli yavaş cihaz sadeleşir', () {
    final p = Pace();
    run(p, 25, 60);
    expect(p.slow, isFalse);
    run(p, 25, 60);
    expect(p.slow, isTrue);
  });

  test('elli kare/sn, geçici takılma ve yükleme sadeleştirmez', () {
    final p = Pace();
    run(p, 50, 600);
    run(p, 20, 60);
    run(p, 50, 120);
    run(p, 10, 600, busy: true);
    p.frame(30, busy: false);
    expect(p.slow, isFalse);
  });
}
