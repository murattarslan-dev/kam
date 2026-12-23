import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/heroes/hero_catalog.dart';
import 'package:kam/sandbox/arena/stage/spec.dart';

/// Ulu Semruk'un modeli henüz yok; arenada kare sayfasıyla çizilir.
const waiting = {'semruk_3'};

void main() {
  for (final hero in heroCatalog) {
    for (var tier = 1; tier <= 3; tier++) {
      final key = '${hero.id}_$tier';
      if (waiting.contains(key)) continue;
      test('$key modeli ve hareketleri tam', () {
        expect(File('assets/models/$key.glb').existsSync(), isTrue);
        final info = File('assets/models/$key.json').readAsStringSync();
        final spec = ModelSpec(key, jsonDecode(info) as Map<String, dynamic>);
        for (final m in ['bekleme', 'saldiri', 'darbe', 'olum']) {
          expect(spec.durations[m], greaterThan(0), reason: m);
        }
        expect(spec.hitAt, inExclusiveRange(0, spec.durations['saldiri']!));
      });
    }
  }
}
