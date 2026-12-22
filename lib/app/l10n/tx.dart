/// Kısa iki dilli metin: Türkçe ve İngilizce yan yana yazılır.
///
/// Sabit arayüz etiketleri `L` (ARB) üzerinden gelir; ekran ve servis
/// içindeki cümleler (hata metinleri, değişkenli cümleler, enum etiketleri)
/// için bu yardımcı kullanılır. Yeni metin eklerken İngilizcesini de yaz.
library;

import 'package:flutter/widgets.dart';

import 'gen/app_localizations.dart';

String _lang = 'tr';

/// Uygulamanın o anki dili; [KamApp] her yeniden çizimde günceller.
void setAppLanguage(String code) => _lang = code == 'tr' ? 'tr' : 'en';

/// Uygulama dili Türkçe mi.
bool get appIsTurkish => _lang == 'tr';

/// Bağlamsız yerler (servisler, enum etiketleri) için iki dilli metin.
String tx(String tr, String en) => _lang == 'tr' ? tr : en;

/// Yüzde: Türkçede %45, İngilizcede 45%.
String percentText(num n) => tx('%$n', '$n%');

extension TxContext on BuildContext {
  /// Widget içinde iki dilli metin; dil değişince widget yeniden çizilir.
  String tx(String tr, String en) =>
      Localizations.localeOf(this).languageCode == 'tr' ? tr : en;
}

/// Bağlamsız yerler için uygulama dilindeki ARB metinleri.
L get appL => lookupL(Locale(_lang));
