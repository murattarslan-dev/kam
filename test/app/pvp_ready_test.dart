import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kam/app/pvp/pvp_lobby.dart';
import 'package:kam/app/server/game_server.dart';
import 'package:kam/app/ui_assets.dart';
import 'package:kam/app/widgets/parchment.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// PvP savaş başı penceresi ("Rakip hazır"): savaş başlamadan kapanırsa
/// oyuncu savaşın dışında kalır (30 Ara).
void main() {
  Map<String, Object?> row = const {};
  var offline = false;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await UiAssets.load();
    await Supabase.initialize(
      url: 'http://localhost',
      publishableKey: 'test',
      debug: false,
      authOptions: const FlutterAuthClientOptions(
        localStorage: EmptyLocalStorage(),
        pkceAsyncStorage: _NoStorage(),
        detectSessionInUri: false,
        autoRefreshToken: false,
      ),
      httpClient: MockClient((request) async {
        if (offline) throw http.ClientException('bağlantı yok');
        final battles = request.url.path.endsWith('/battles');
        return http.Response(
          jsonEncode(battles ? [row] : <Object>[]),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
          request: request,
        );
      }),
    );
  });

  setUp(() async {
    offline = false;
    row = {
      'id': 'b1',
      'player_a': 'ben',
      'player_b': 'rakip',
      'phase': 'hazirlik',
      'status': 'suruyor',
    };
    await GameServer.instance.attach(_BeginBackend());
  });

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => PvpLobby.ready(context, 'b1'),
              child: const Text('başla'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('başla'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Rakip hazır'), findsOneWidget);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 60));
  }

  testWidgets('yalnız sırayı verme düğmesi var; geri ve dışı kapatmaz', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('TAMAM'), findsNothing);
    expect(find.textContaining('SIRAYI RAK'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tapAt(const Offset(5, 5));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Rakip hazır'), findsOneWidget);
    await close(tester);
  });

  testWidgets('süre bitince pencere kapanır ve savaş açılır', (tester) async {
    await open(tester);
    offline = true;
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    // Bağlantı yokken pencere açık kalır, yeniden dener.
    expect(find.text('Rakip hazır'), findsOneWidget);
    offline = false;
    // Kurulum bilerek bozuk: PvpLobby.play'e ulaşıldığı uyarısından anlaşılır.
    row = {...row, 'phase': 'savas', 'setup': <String, Object?>{}};
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Rakip hazır'), findsNothing);
    expect(find.textContaining('Savaş açılamadı'), findsOneWidget);
    await close(tester);
  });

  testWidgets('rakip vazgeçerse pencere kapanır ve söylenir', (tester) async {
    await open(tester);
    row = {...row, 'phase': null, 'status': 'iptal'};
    for (var i = 0; i < 11; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(find.text('Rakip hazır'), findsNothing);
    expect(find.text('Savaş iptal edildi.'), findsOneWidget);
    await close(tester);
  });

  testWidgets('düğme verilmeyen diyalogda Tamam kalır', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showParchmentDialog<void>(context, title: 'Bilgi'),
            child: const Text('aç'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('aç'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('TAMAM'), findsOneWidget);
  });
}

/// Savaşı başlatma isteğine boş cevap veren sunucu.
class _BeginBackend implements GameBackend {
  @override
  Future<Map<String, Object?>> send(
    String action,
    Map<String, Object?> args,
  ) async => {'result': <String, Object?>{}};
}

class _NoStorage extends GotrueAsyncStorage {
  const _NoStorage();

  @override
  Future<String?> getItem({required String key}) async => null;

  @override
  Future<void> setItem({required String key, required String value}) async {}

  @override
  Future<void> removeItem({required String key}) async {}
}
