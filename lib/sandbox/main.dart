/// Motor test uygulaması: açılışta takım seçimi, sonra yeni savaş motoruyla
/// savaş. Eski uygulamadan (lib/main.dart) bağımsız, hesapsız ve çevrimdışı.
///
/// Çalıştırma: flutter run -t lib/sandbox/main.dart
library;

import 'package:flutter/material.dart';

import '../app/audio/tap_sound.dart';
import '../app/theme.dart';
import 'setup_screen.dart';

void main() => runApp(const SandboxApp());

class SandboxApp extends StatelessWidget {
  const SandboxApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Kam — Motor Testi',
      debugShowCheckedModeBanner: false,
      theme: sandboxTheme(),
      builder: (context, child) => TapSounds(child: child!),
      home: const SetupScreen(),
    );
  }
}

/// Motor testinin teması. Yeni uygulamanın Savaş sekmesi de bunu kullanır;
/// oyunun kendi temasıyla aynı (deri, bronz, Cinzel/Noto Sans).
ThemeData sandboxTheme() => buildKamTheme();
