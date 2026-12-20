import 'package:flutter/material.dart';

import 'widgets/kam_widgets.dart' show kamActionIconTheme;

/// Kam paleti: koyu deri zemin, eski altın/bronz, köz turuncu, kemik metin,
/// kilim kırmızısı; ikincil buton yeşil (karar: 11 Aralık, arayüz tasarımı).
abstract final class KamColors {
  static const leatherDeep = Color(0xFF120D09);
  static const leather = Color(0xFF1B140F);
  static const leatherLight = Color(0xFF2A1E15);
  static const bronze = Color(0xFFA87A3D);
  static const bronzeDark = Color(0xFF6B4A22);
  static const gold = Color(0xFFD9B26A);
  static const ember = Color(0xFFE0702A);
  static const emberDark = Color(0xFF9C4416);
  static const bone = Color(0xFFEFE3C8);
  static const boneDim = Color(0xFFB9AC92);
  // Parşömen üstünde metin: koyu mürekkep.
  static const ink = Color(0xFF2B1B11);
  static const inkDim = Color(0xFF5E4630);
  static const kilimRed = Color(0xFF9E2B25);
  static const ochre = Color(0xFFC08A2E);
  static const jade = Color(0xFF3E7C5A);
}

/// Yazı aileleri: başlık kazınmış serif (Cinzel), metin okunaklı sans
/// (Noto Sans), Orhun şeritleri Noto Sans Old Turkic.
abstract final class KamFonts {
  static const title = 'Cinzel';
  static const body = 'NotoSans';
  static const runic = 'NotoSansOldTurkic';
}

ThemeData buildKamTheme() {
  final base = ThemeData(
    brightness: Brightness.dark,
    useMaterial3: true,
    fontFamily: KamFonts.body,
    colorScheme: const ColorScheme.dark(
      primary: KamColors.ember,
      onPrimary: KamColors.bone,
      secondary: KamColors.bronze,
      onSecondary: KamColors.bone,
      tertiary: KamColors.gold,
      surface: KamColors.leatherLight,
      onSurface: KamColors.bone,
      error: KamColors.kilimRed,
      outline: KamColors.bronze,
    ),
    scaffoldBackgroundColor: KamColors.leather,
  );
  final text = base.textTheme.apply(
    bodyColor: KamColors.bone,
    displayColor: KamColors.gold,
  );
  TextStyle? titleFont(TextStyle? s) =>
      s?.copyWith(fontFamily: KamFonts.title, fontWeight: FontWeight.w700);
  return base.copyWith(
    textTheme: text.copyWith(
      displayLarge: titleFont(text.displayLarge),
      displayMedium: titleFont(text.displayMedium),
      displaySmall: titleFont(text.displaySmall),
      headlineLarge: titleFont(text.headlineLarge),
      headlineMedium: titleFont(text.headlineMedium),
      headlineSmall: titleFont(text.headlineSmall),
      titleLarge: titleFont(text.titleLarge),
      // Kısa başlık/etiket/buton yazıları da kazınmış serif; uzun metin
      // (body*) okunaklı sans kalır.
      titleMedium: titleFont(text.titleMedium),
      titleSmall: titleFont(text.titleSmall),
      labelLarge: titleFont(text.labelLarge),
      labelMedium: titleFont(text.labelMedium),
      labelSmall: titleFont(text.labelSmall),
    ),
    actionIconTheme: kamActionIconTheme(),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      centerTitle: true,
      foregroundColor: KamColors.gold,
      titleTextStyle: TextStyle(
        fontFamily: KamFonts.title,
        fontWeight: FontWeight.w700,
        fontSize: 20,
        letterSpacing: 2,
        color: KamColors.gold,
      ),
    ),
    dialogTheme: const DialogThemeData(
      backgroundColor: KamColors.leatherLight,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(6)),
        side: BorderSide(color: KamColors.bronze, width: 2),
      ),
      titleTextStyle: TextStyle(
        fontFamily: KamFonts.title,
        fontWeight: FontWeight.w700,
        fontSize: 18,
        color: KamColors.gold,
      ),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: KamColors.leatherLight,
      contentTextStyle: TextStyle(
        fontFamily: KamFonts.title,
        fontWeight: FontWeight.w700,
        color: KamColors.bone,
      ),
      behavior: SnackBarBehavior.floating,
    ),
    inputDecorationTheme: const InputDecorationTheme(
      enabledBorder: UnderlineInputBorder(
        borderSide: BorderSide(color: KamColors.bronze),
      ),
      focusedBorder: UnderlineInputBorder(
        borderSide: BorderSide(color: KamColors.gold, width: 2),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: KamColors.gold),
    ),
  );
}

/// Dile göre büyük harf: Türkçede i → İ, ı → I (Dart'ın toUpperCase'i
/// "ile"yi "ILE" yapar).
String kamUpper(BuildContext context, String text) {
  final lang = Localizations.maybeLocaleOf(context)?.languageCode;
  if (lang == 'tr') {
    text = text.replaceAll('i', 'İ').replaceAll('ı', 'I');
  }
  return text.toUpperCase();
}

/// Büyük sayıları binlik ayraçla yazar: 110000 → "110.000".
String kamNum(num value) {
  final v = value.round();
  final digits = v.abs().toString();
  final buf = StringBuffer(v < 0 ? '-' : '');
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buf.write('.');
    buf.write(digits[i]);
  }
  return buf.toString();
}
