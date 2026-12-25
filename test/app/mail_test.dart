import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/l10n/gen/app_localizations.dart';
import 'package:kam/app/mail/mail_screen.dart';
import 'package:kam/app/mail/mail_service.dart';

import 'responsive_test.dart' show sampleMail;

Widget _wrap(Widget child, {Locale locale = const Locale('tr')}) => MaterialApp(
  locale: locale,
  supportedLocales: L.supportedLocales,
  localizationsDelegates: L.localizationsDelegates,
  home: child,
);

void main() {
  test('sunucu satırı postaya çevrilir, bilinmeyen tür atlanır', () {
    final m = MailItem.fromRow({
      'id': 5,
      'kind': 'pvp',
      'sender_id': 'x',
      'data': {
        'battle_kind': 'pvp',
        'opponent_id': 'x',
        'opponent_name': 'Kam1',
        'outcome': 'loss',
        'san': -16,
        'moves': 12,
      },
      'read_at': null,
      'created_at': '2026-12-20T10:00:00Z',
    })!;
    expect(m.kind, MailKind.pvp);
    expect(m.outcome, MailOutcome.loss);
    expect(m.sanDelta, -16);
    expect(m.isChallenge, isTrue);
    expect(m.unread, isTrue);
    expect(
      MailItem.fromRow({
        'id': 1,
        'kind': 'yeni',
        'created_at': '2026-12-20T10:00:00Z',
      }),
      isNull,
    );
  });

  testWidgets('posta türleri, okunmamış sayısı ve sekmeler', (tester) async {
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    MailService.debugSet(sampleMail());
    expect(MailService.unread.value, 5);
    await tester.pumpWidget(_wrap(const MailScreen()));
    await tester.pump();

    expect(find.text('Satın alım onaylandı'), findsOneWidget);
    expect(find.textContaining('Bir avuç kristal'), findsOneWidget);
    expect(find.text('Meydan okuma: zafer'), findsOneWidget);
    expect(find.text('Şan +16'), findsOneWidget);
    expect(find.text('Nevruz etkinliği başladı'), findsOneWidget);

    // Açınca okundu sayılır ve rakibin profili düğmesi görünür.
    await tester.tap(find.text('Meydan okuma: zafer'));
    await tester.pump();
    expect(MailService.unread.value, 4);
    expect(
      find.byWidgetPredicate(
        (w) => w is Text && (w.data ?? '').toUpperCase().contains('PROFİL'),
      ),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate((w) => w is Tooltip && w.message == 'Sil'),
      findsWidgets,
    );

    // PvP sekmesi yalnız raporları gösterir; Boy sekmesi yakında notu.
    await tester.tap(find.text('PvP'));
    await tester.pump();
    expect(find.text('Satın alım onaylandı'), findsNothing);
    expect(find.text('Dostluk maçı: yenilgi'), findsOneWidget);
    await tester.tap(find.text('Boy'));
    await tester.pump();
    expect(find.textContaining('Boy postası yok'), findsOneWidget);
  });

  testWidgets('İngilizce metinler', (tester) async {
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    MailService.debugSet(sampleMail());
    await tester.pumpWidget(
      _wrap(const MailScreen(), locale: const Locale('en')),
    );
    await tester.pump();
    expect(find.text('Purchase confirmed'), findsOneWidget);
    expect(find.text("Battle results didn't match"), findsOneWidget);
  });

  testWidgets('özel yazılmış ödüllü posta kendi başlığıyla görünür', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    MailService.debugSet([
      MailItem(
        id: 1,
        kind: MailKind.system,
        data: const {
          'note': {
            'title': {'tr': 'Deneme', 'en': 'Test'},
            'body': {'tr': 'Merhaba.', 'en': 'Hello.'},
          },
          'prize': {'crystals': 10},
        },
        at: DateTime(2026, 12, 25),
      ),
    ]);
    await tester.pumpWidget(_wrap(const MailScreen()));
    await tester.pump();
    expect(find.text('Deneme'), findsOneWidget);
    expect(find.text('Merhaba. Ödülün: 10 kristal.'), findsOneWidget);
  });
}
