/// Kam'ın yeni uygulaması: açılış, ana sayfa, profil.
///
/// Hesap packages/kam_account ile Supabase'tedir.
///
/// Çalıştırma:
///   flutter run -t lib/app/main.dart \
///     --dart-define=SUPABASE_URL=https://rcnhqwqjmnmclwyetlaf.supabase.co \
///     --dart-define=SUPABASE_KEY=PUBLISHABLE_ANAHTAR
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'audio/music.dart';
import 'audio/sfx.dart';
import 'kam_app.dart';
import 'reports.dart';
import 'session.dart';
import 'story/story_progress.dart';
import 'ui_assets.dart';
import 'analytics/play_log.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Reports.install();
  PlayLog.instance.install();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Color(0xFF120D09),
    ),
  );
  _registerLicenses();
  await UiAssets.load();
  final session = AppSession();
  await session.loadSettings();
  await Music.instance.load();
  await Sfx.instance.load();
  // Açılmış mucizeler hikaye ilerlemesinden okunur (savaş ekranı).
  await StoryProgress.instance.load();
  runApp(KamApp(session: session));
}

void _registerLicenses() {
  LicenseRegistry.addLicense(() async* {
    yield const LicenseEntryWithLineBreaks(
      ['game-icons.net'],
      'Some icons by Lorc, https://game-icons.net (recolored)\n'
      'Licensed under CC BY 3.0: https://creativecommons.org/licenses/by/3.0/',
    );
    // Emeği geçenler sayfasındaki marka simgelerinin bir kısmı.
    yield const LicenseEntryWithLineBreaks(
      ['LobeHub Icons'],
      'Copyright (c) 2023 LobeHub\n\n'
      'Permission is hereby granted, free of charge, to any person obtaining '
      'a copy of this software and associated documentation files (the '
      '"Software"), to deal in the Software without restriction, including '
      'without limitation the rights to use, copy, modify, merge, publish, '
      'distribute, sublicense, and/or sell copies of the Software, and to '
      'permit persons to whom the Software is furnished to do so, subject to '
      'the following conditions:\n\n'
      'The above copyright notice and this permission notice shall be '
      'included in all copies or substantial portions of the Software.\n\n'
      'THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, '
      'EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF '
      'MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. '
      'IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY '
      'CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, '
      'TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE '
      'SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.',
    );
    for (final (pkg, file) in [
      ('Cinzel', 'assets/fonts/OFL-Cinzel.txt'),
      ('Noto Sans, Noto Sans Old Turkic', 'assets/fonts/OFL-Noto.txt'),
    ]) {
      yield LicenseEntryWithLineBreaks([
        pkg,
      ], await rootBundle.loadString(file));
    }
  });
}
