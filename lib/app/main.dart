/// Kam'ın yeni uygulaması: açılış, ana sayfa, profil.
///
/// Eski Firebase'li uygulamadan (lib/main.dart) bağımsızdır; hesap
/// packages/kam_account ile Supabase'tedir.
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
import 'session.dart';
import 'story/story_progress.dart';
import 'ui_assets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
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
      'Icons by Lorc and Delapouite, https://game-icons.net\n'
      'Licensed under CC BY 3.0: https://creativecommons.org/licenses/by/3.0/',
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
