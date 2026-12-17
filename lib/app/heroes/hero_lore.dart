/// Kahraman detayındaki "Hakkında" metinleri: yaratığın mitolojideki gerçek
/// hikayesi (Türkçe + İngilizce). Kaynakça oyunda gösterilmez; her metnin
/// kaynağı yanındaki yorumda durur.
///
/// Metinler Murat onayladıkça eklenir; metni olmayan kahramanda bölüm
/// görünmez.
library;

import '../l10n/gen/app_localizations.dart';

/// Kahramanın "Hakkında" metni; yoksa null.
String? heroLore(L l, String id) {
  final texts = l.localeName.startsWith('tr') ? _tr : _en;
  return texts[id] ?? _tr[id];
}

const Map<String, String> _tr = {};

const Map<String, String> _en = {};
