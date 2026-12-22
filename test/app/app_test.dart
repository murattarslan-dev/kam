import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/audio/music.dart';
import 'package:kam/app/kam_app.dart';
import 'package:kam/app/l10n/gen/app_localizations.dart';
import 'package:kam/app/screens/home_screen.dart';
import 'package:kam/app/session.dart';
import 'package:kam/app/theme.dart';
import 'package:kam_account/kam_account.dart';

AppSession _session() => AppSession(
  config: const AccountConfig(
    supabaseUrl: '',
    supabasePublishableKey: '',
    googleWebClientId: '',
  ),
);

Widget _wrap(
  AppSession session,
  Widget child, {
  Locale locale = const Locale('tr'),
}) => AppScope(
  session: session,
  child: MaterialApp(
    locale: locale,
    supportedLocales: L.supportedLocales,
    localizationsDelegates: L.localizationsDelegates,
    home: child,
  ),
);

/// Alt menü sekmeleri yazısız; erişilebilirlik etiketinden bulunur.
Finder _tab(String label) => find.byWidgetPredicate(
  (w) => w is Semantics && w.properties.label == label,
);

void main() {
  // Ana menü müzik listesi tekil bir zamanlayıcı başlatır; testin sahte
  // zamanında başlarsa ilk ana sayfa testi "Timer still pending" ile düşer.
  // Burada gerçek zamanda başlatılır (testte ses eklentisi yok, hatası yutulur).
  setUpAll(() {
    runZonedGuarded(Music.instance.playMenu, (_, _) {});
  });

  testWidgets('sunucu ayarı yoksa açılış hata ve tekrar dene gösterir', (
    tester,
  ) async {
    await tester.pumpWidget(
      KamApp(session: _session()..locale = const Locale('tr')),
    );
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.textContaining('Sunucu ayarları eksik'), findsOneWidget);
    expect(find.text('TEKRAR DENE'), findsOneWidget);
  });

  testWidgets('ana sayfa adı, Devam et ve dört sekmeyi gösterir', (
    tester,
  ) async {
    final session = _session()..displayName = 'Kam4821';
    await tester.pumpWidget(_wrap(session, const HomeScreen()));
    // Haritadaki sıradaki bölüm pini sürekli nabız atar; settle olmaz.
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Kam4821'), findsOneWidget);
    expect(find.text('DEVAM ET'), findsOneWidget);
    for (final t in ['Hikaye', 'Kahramanlar', 'Arena', 'Pazar', 'Envanter']) {
      expect(_tab(t), findsOneWidget);
      expect(find.text(t), findsNothing);
    }
    // Kalan ekranlar açılır menüde (home_menu_test.dart).
    expect(_tab('Menü'), findsOneWidget);
    expect(find.text('Posta'), findsNothing);
  });

  testWidgets('İngilizce ana sayfa', (tester) async {
    final session = _session()..displayName = 'Kam1';
    await tester.pumpWidget(
      _wrap(session, const HomeScreen(), locale: const Locale('en')),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('CONTINUE'), findsOneWidget);
    expect(_tab('Inventory'), findsOneWidget);
  });

  testWidgets('sekmeler alt menüde açılır; Pazar takas gösterir', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(_session()..displayName = 'A', const HomeScreen()),
    );
    await tester.tap(_tab('Pazar'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(find.text('Raflar'), findsOneWidget);
    // Alt menü sabit kalır; Hikaye ana sayfaya döner, yeni sayfa açmaz.
    await tester.tap(_tab('Hikaye'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(find.text('Raflar'), findsNothing);
    expect(find.text('DEVAM ET'), findsOneWidget);
    await tester.tap(_tab('Arena'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(find.text('HAZIRLIK MAÇI'), findsOneWidget);
    expect(find.text('TEST SAVAŞI'), findsNothing);
    expect(_tab('Hikaye'), findsOneWidget);
  });

  testWidgets('Envanter parçaları ve altı cevheri gösterir', (tester) async {
    await tester.pumpWidget(
      _wrap(_session()..displayName = 'A', const HomeScreen()),
    );
    await tester.tap(_tab('Envanter'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(find.text('KAHRAMAN PARÇALARI'), findsOneWidget);
    expect(find.text('CEVHERLER'), findsOneWidget);
    expect(find.text('Od'), findsOneWidget);
    expect(find.text('Temür'), findsOneWidget);
  });

  testWidgets('Türkçe büyük harf i/ı kuralı', (tester) async {
    late String upper;
    await tester.pumpWidget(
      _wrap(
        _session(),
        Builder(
          builder: (context) {
            upper = kamUpper(context, 'Google ile bağla, kılıç');
            return const SizedBox();
          },
        ),
      ),
    );
    expect(upper, 'GOOGLE İLE BAĞLA, KILIÇ');
  });
}
