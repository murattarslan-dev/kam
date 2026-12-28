import 'widgets/power_delta.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'audio/tap_sound.dart';
import 'l10n/gen/app_localizations.dart';
import 'l10n/tx.dart';
import 'screens/splash_screen.dart';
import 'session.dart';
import 'theme.dart';
import 'analytics/play_log.dart';

class KamApp extends StatelessWidget {
  const KamApp({super.key, required this.session});

  final AppSession session;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      session: session,
      child: ListenableBuilder(
        listenable: session,
        builder: (context, _) => MaterialApp(
          onGenerateTitle: (context) => L.of(context).appTitle,
          debugShowCheckedModeBanner: false,
          navigatorObservers: [PlayLog.instance],
          theme: buildKamTheme(),
          locale: session.locale,
          supportedLocales: L.supportedLocales,
          localizationsDelegates: const [
            L.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          // Telefon dili Türkçe değilse İngilizce.
          localeResolutionCallback: (device, supported) =>
              device?.languageCode == 'tr'
              ? const Locale('tr')
              : const Locale('en'),
          // Büyük yazı ayarı desteklenir ama oyun arayüzü bozulmasın diye
          // 1,3 katla sınırlı.
          // Genel güç değişince ortada yeşil/kırmızı fark (Murat 20 Ara).
          builder: (context, child) {
            setAppLanguage(Localizations.localeOf(context).languageCode);
            return TapSounds(
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.3,
                child: PowerDeltaLayer(child: child!),
              ),
            );
          },
          home: const SplashScreen(),
        ),
      ),
    );
  }
}
