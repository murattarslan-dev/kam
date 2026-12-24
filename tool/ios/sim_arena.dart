// iOS denemesi: sunucuya bağlanmadan doğrudan bota karşı savaşı açar ve
// saniyedeki kare sayısını kayda yazar. Uygulamaya girmez, yalnız CI'da
// benzeticide çalışır (.github/workflows/ios.yml).
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:kam/app/audio/music.dart';
import 'package:kam/app/audio/sfx.dart';
import 'package:kam/app/theme.dart';
import 'package:kam/app/ui_assets.dart';
import 'package:kam/sandbox/arena/sprites.dart';
import 'package:kam/sandbox/battle_screen.dart';
import 'package:kam/sandbox/heroes.dart';
import 'package:kam_engine/kam_engine.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await UiAssets.load();
  await Music.instance.load();
  await Sfx.instance.load();
  await SpriteBank.init();
  var frames = 0;
  SchedulerBinding.instance.addTimingsCallback((t) => frames += t.length);
  Stream.periodic(const Duration(seconds: 5)).listen((_) {
    debugPrint('KAM_FPS ${frames / 5}');
    frames = 0;
  });
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildKamTheme(),
      home: BattleScreen(setup: _setup(), vsBot: true, practice: true),
    ),
  );
}

BattleSetup _setup() {
  SideSetup side(List<(String, int)> team) => SideSetup(
    field: [
      for (final (id, tier) in team)
        UnitSetup(def: currentDef(id), ownedTier: 3, startTier: tier),
    ],
    bench: const [],
    miracles: MiracleId.values.toSet(),
  );
  return BattleSetup(
    mode: BattleMode.practice,
    seed: 7,
    firstSide: Side.a,
    a: side([('bozkurt', 2), ('kambar', 3), ('huma', 3)]),
    b: side([('semruk', 2), ('yelbegen', 3), ('talayHan', 3)]),
  );
}
