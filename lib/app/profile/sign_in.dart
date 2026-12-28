/// Google/Apple hesabıyla giriş pencereleri.
library;

import 'package:flutter/material.dart';
import 'package:kam_account/kam_account.dart';

import '../l10n/gen/app_localizations.dart';
import '../l10n/tx.dart';
import '../screens/splash_screen.dart';
import '../server/game_server.dart';
import '../session.dart';
import '../widgets/parchment.dart';
import '../analytics/play_log.dart';

/// İlk açılıştaki "Hesabım var": telefon değiştiren oyuncu ilk bölümü
/// beklemeden kendi oyununa girer. Girince açılış baştan çalışır; o hesap da
/// ilk bölümü bitirmediyse bölüm yine açılır.
///
/// Seçilen hesabın kayıtlı oyunu yoksa şimdiki (yeni) oyun ona bağlanır ve
/// bölüm sürer.
Future<void> signInToExisting(BuildContext context) async {
  final session = AppScope.read(context);
  final navigator = Navigator.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final provider = await _pickProvider(context, session);
  if (provider == null || !context.mounted) return;
  final before = session.account?.playerId;
  String? note;
  try {
    final result = await session.link(
      provider,
      // Oyuncu zaten kendi hesabına girmek istedi; yeni oyunda kaybedecek
      // ilerlemesi yok.
      () async => true,
      googlePrompt: (button, done) => googlePrompt(
        context,
        button,
        done,
        title: tx('Hesabım var', 'Sign in'),
      ),
    );
    if (result is Linked) {
      note = tx(
        'Bu hesapta kayıtlı oyun yok. Şimdiki oyunun bu hesaba bağlandı.',
        'No saved game on this account. Your current game is now linked to it.',
      );
    }
  } catch (e) {
    debugPrint('Hesaba giriş hatası: $e');
    note = tx(
      'Giriş yapılamadı. Yeniden dene.',
      'Could not sign in. Try again.',
    );
  }
  if (!navigator.mounted) return;
  // Hesap değişti ya da geçiş yarıda kaldı: açılış hesabı yeniden yükler.
  if (session.account?.playerId != before || !GameServer.instance.ready) {
    navigator.pushAndRemoveUntil(
      MaterialPageRoute<void>(
        settings: const Seen('acilis'),
        builder: (_) => const SplashScreen(),
      ),
      (_) => false,
    );
  }
  if (note != null) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(parchmentSnack(note));
  }
}

/// Bu cihazda giriş yapılabiliyor mu.
bool canSignIn(AppSession session) =>
    session.canLinkGoogle || session.canLinkApple;

/// Tek seçenek varsa sormaz.
Future<LinkProvider?> _pickProvider(
  BuildContext context,
  AppSession session,
) async {
  if (!session.canLinkApple) return LinkProvider.google;
  if (!session.canLinkGoogle) return LinkProvider.apple;
  return showParchmentDialog<LinkProvider>(
    context,
    title: tx('Hesabım var', 'Sign in'),
    message: tx(
      'Oyununu hangi hesaba bağlamıştın?',
      'Which account is your game linked to?',
    ),
    actions: const [
      ParchmentAction('Google', LinkProvider.google, primary: true),
      ParchmentAction('Apple', LinkProvider.apple, primary: true),
    ],
  );
}

/// Web'de Google düğmesini gösterir; hesap seçilince kendiliğinden kapanır.
Future<void> googlePrompt(
  BuildContext context,
  Widget button,
  Future<void> done, {
  String? title,
}) {
  return showParchmentDialog<void>(
    context,
    title: title ?? L.of(context).linkGoogle,
    message: context.tx('Google hesabını seç.', 'Choose your Google account.'),
    content: _CloseWhenDone(done: done, child: button),
    actions: [ParchmentAction(L.of(context).cancel, null)],
  );
}

class _CloseWhenDone extends StatefulWidget {
  const _CloseWhenDone({required this.done, required this.child});

  final Future<void> done;
  final Widget child;

  @override
  State<_CloseWhenDone> createState() => _CloseWhenDoneState();
}

class _CloseWhenDoneState extends State<_CloseWhenDone> {
  @override
  void initState() {
    super.initState();
    widget.done.then((_) {
      if (mounted) Navigator.of(context).pop();
    });
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16),
    // Google düğmesi kendi alanında ortalanır; alan sabit olmazsa daralıyor.
    child: SizedBox(width: 240, height: 48, child: widget.child),
  );
}
