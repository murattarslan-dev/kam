import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kam/app/events/event_service.dart';
import 'package:kam/app/events/events_screen.dart';
import 'package:kam/app/events/final_bracket.dart';
import 'package:kam/app/events/tournament_screen.dart';
import 'package:kam/app/theme.dart';

void main() {
  final event = KamEvent(
    id: 'yeni_yil_2027',
    kind: 'turnuva',
    startsAt: DateTime(2026, 12, 20),
    endsAt: DateTime(2027, 1, 3, 23, 59),
    leagueEnds: DateTime(2027, 1, 1, 23, 59),
    legs: {
      '1-1': DateTime(2027, 1, 2, 10),
      '1-2': DateTime(2027, 1, 2, 20),
      '2-1': DateTime(2027, 1, 3, 10),
      '2-2': DateTime(2027, 1, 3, 14),
      '3-1': DateTime(2027, 1, 3, 21),
    },
  );
  final names = {for (var i = 1; i <= 8; i++) 'p$i': 'Çok Uzun Oyuncu Adı $i'};
  final legs = <BracketLeg>[
    for (final (s, a, b) in [(1, 1, 8), (2, 4, 5), (3, 2, 7), (4, 3, 6)])
      for (final leg in [1, 2])
        BracketLeg(
          round: 1,
          slot: s,
          leg: leg,
          ready: true,
          playerA: 'p$a',
          playerB: 'p$b',
          seedA: a,
          seedB: b,
          winner: leg == 1 ? 'p$a' : null,
          decidedBy: leg == 1 ? 'canli' : null,
        ),
    for (final s in [1, 2])
      for (final leg in [1, 2])
        BracketLeg(round: 2, slot: s, leg: leg, ready: false),
    const BracketLeg(round: 3, slot: 1, leg: 1, ready: false),
  ];

  for (final size in const [Size(320, 568), Size(430, 932)]) {
    testWidgets('turnuva parçaları taşmadan çizilir $size', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildKamTheme(),
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  EventCard(event: event),
                  FinalBracketView(
                    event: event,
                    bracket: Bracket(legs, names),
                    preview: const [],
                    myId: 'p1',
                    onWatch: (_) {},
                  ),
                  const TournamentRewards(),
                  TournamentRules(event: event),
                ],
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('ÇEYREK FİNAL'), findsOneWidget);
    });
  }
}
