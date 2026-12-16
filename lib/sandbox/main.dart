/// Motor test uygulaması: açılışta takım seçimi, sonra yeni savaş motoruyla
/// savaş. Eski uygulamadan (lib/main.dart) bağımsız, hesapsız ve çevrimdışı.
///
/// Çalıştırma: flutter run -t lib/sandbox/main.dart
library;

import 'package:flutter/material.dart';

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
      home: const SetupScreen(),
    );
  }
}

/// Motor testinin teması. Yeni uygulamanın Savaş sekmesi de bunu kullanır.
ThemeData sandboxTheme() => ThemeData(
  brightness: Brightness.dark,
  colorScheme: ColorScheme.fromSeed(
    seedColor: const Color(0xFFC8963E),
    brightness: Brightness.dark,
  ),
  scaffoldBackgroundColor: const Color(0xFF1B140F),
  useMaterial3: true,
);
