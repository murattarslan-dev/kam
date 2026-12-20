import '../l10n/gen/app_localizations.dart';
import '../screens/market_panel.dart' show tradeItemName;
import '../theme.dart';
import 'oba_service.dart';

/// Oba postasının başlığı ve metni (satırda yalnız olay ve veri durur).
/// Olaylar: posta (lider/yardımcı yazdı), davet, basvuru_kabul,
/// basvuru_red, atildi, dagildi, satis (oba pazarında teklifin satıldı).
(String, String) obaMailText(L l, Map<String, dynamic> d) {
  final oba = (d['oba_name'] as String?) ?? 'Oba';
  String qty(String side) {
    final item = tradeItemFromKey(
      d['${side}_kind'] as String?,
      d['${side}_id'] as String?,
    );
    final n = (d['${side}_qty'] as num?)?.toInt() ?? 0;
    return item == null ? '$n' : '${kamNum(n)} ${tradeItemName(l, item)}';
  }

  return switch (d['event']) {
    'posta' => (
      (d['title'] as String?)?.isNotEmpty == true
          ? d['title'] as String
          : '$oba obasından',
      '${d['body'] ?? ''}\n\n— ${d['sender_name'] ?? ''}, $oba',
    ),
    'davet' => (
      '$oba seni çağırıyor',
      '$oba obası seni aralarına davet etti. Oba ekranındaki davetlerden '
          'katılabilirsin.',
    ),
    'basvuru_kabul' => (
      '$oba seni kabul etti',
      'Başvurun kabul edildi; artık $oba obasındasın.',
    ),
    'basvuru_red' => (
      '$oba başvurunu geri çevirdi',
      'Başvurun kabul edilmedi. Başka bir obaya başvurabilirsin.',
    ),
    'atildi' => ('$oba obasından çıkarıldın', 'Açık tekliflerin sana döndü.'),
    'dagildi' => (
      '$oba dağıldı',
      'Oba lideri obayı dağıttı. Açık tekliflerin sana döndü.',
    ),
    'satis' => (
      'Teklifin satıldı',
      '${d['buyer_name'] ?? ''}, ${qty('give')} karşılığında sana '
          '${qty('want')} verdi.',
    ),
    _ => (
      (d['title'] as String?) ?? l.mailObaTitle,
      (d['body'] as String?) ?? '',
    ),
  };
}
