// Uygulama şu an material kullanıyor; material_ui geçişi uygulamayla birlikte yapılır.
// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

/// Bağlanmak istenen hesap zaten başka bir oyun hesabına aitse gösterilir.
/// `true`: o hesaba geç (bu cihazdaki ilerleme kaybolur), `false`: bununla
/// devam et.
Future<bool> confirmSwitchAccount(BuildContext context) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Bu hesabın zaten bir oyunu var'),
      content: const Text(
        'O hesaba geçersen bu cihazdaki ilerleme kaybolacak. '
        'İki ilerleme birleştirilmez.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Bununla devam et'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('O hesaba geç'),
        ),
      ],
    ),
  );
  return result ?? false;
}
