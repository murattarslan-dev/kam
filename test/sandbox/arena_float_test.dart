import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kam/sandbox/arena/arena_fx.dart';

void main() {
  FloatText f(double t0, {String id = 'a', int lane = 0}) =>
      FloatText(id, '−120', Colors.red, t0, lane: lane);

  test('tek yazı yerinde durur, başka kahramanınki itmez', () {
    final one = f(0);
    expect(floatLift(one, [one, f(0, id: 'b')], 0.5), 0);
  });

  test('yeni hasar eskisini bir satır yukarı iter', () {
    final old = f(0), fresh = f(1);
    final all = [old, fresh];
    expect(floatLift(old, all, 0.9), 0);
    expect(floatLift(old, all, 1.2), closeTo(fresh.row, 1e-9));
    expect(floatLift(fresh, all, 1.2), 0);
  });

  test('aynı anda çıkanlar ilk kareden ayrı durur', () {
    final x = f(0), y = f(0);
    expect(floatLift(x, [x, y], 0), closeTo(y.row, 1e-9));
  });

  test('kısa ad hasar sayısının üstünde kalır', () {
    final name = f(0, lane: 1), hit = f(0.2);
    for (final all in [
      [name, hit],
      [hit, name],
    ]) {
      expect(floatLift(name, all, 0.5), closeTo(hit.row, 1e-9));
      expect(floatLift(hit, all, 0.5), 0);
    }
  });
}
