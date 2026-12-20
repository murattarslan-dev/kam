import '../l10n/gen/app_localizations.dart';
import '../screens/market_panel.dart' show tradeItemName;
import '../theme.dart';
import 'oba_service.dart';
import '../l10n/tx.dart';

/// Oba postasının başlığı ve metni (satırda yalnız olay ve veri durur).
/// Olaylar: posta (lider/yardımcı yazdı), davet, basvuru_kabul,
/// basvuru_red, atildi, dagildi, satis (oba pazarında teklifin satıldı).
(String, String) obaMailText(L l, Map<String, dynamic> d) {
  final oba = (d['oba_name'] as String?) ?? tx('Oba', 'Clan');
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
          : tx('$oba obasından', 'From $oba'),
      '${d['body'] ?? ''}\n\n— ${d['sender_name'] ?? ''}, $oba',
    ),
    'davet' => (
      tx('$oba seni çağırıyor', '$oba is calling you'),
      tx(
        '$oba obası seni aralarına davet etti. Oba ekranındaki davetlerden '
            'katılabilirsin.',
        '$oba invited you to join them. You can join from the invites '
            'on the Clan screen.',
      ),
    ),
    'basvuru_kabul' => (
      tx('$oba seni kabul etti', '$oba accepted you'),
      tx(
        'Başvurun kabul edildi; artık $oba obasındasın.',
        'Your request was accepted; you are now in $oba.',
      ),
    ),
    'basvuru_red' => (
      tx('$oba başvurunu geri çevirdi', '$oba declined your request'),
      tx(
        'Başvurun kabul edilmedi. Başka bir obaya başvurabilirsin.',
        'Your request was not accepted. You can apply to another clan.',
      ),
    ),
    'atildi' => (
      tx('$oba obasından çıkarıldın', 'You were removed from $oba'),
      tx('Açık tekliflerin sana döndü.', 'Your open offers came back to you.'),
    ),
    'dagildi' => (
      tx('$oba dağıldı', '$oba disbanded'),
      tx(
        'Oba lideri obayı dağıttı. Açık tekliflerin sana döndü.',
        'The clan leader disbanded the clan. Your open offers came back to you.',
      ),
    ),
    'satis' => (
      tx('Teklifin satıldı', 'Your offer sold'),
      tx(
        '${d['buyer_name'] ?? ''}, ${qty('give')} karşılığında sana '
            '${qty('want')} verdi.',
        '${d['buyer_name'] ?? ''} gave you ${qty('want')} '
            'for ${qty('give')}.',
      ),
    ),
    _ => (
      (d['title'] as String?) ?? l.mailObaTitle,
      (d['body'] as String?) ?? '',
    ),
  };
}
