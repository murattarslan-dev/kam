/// Arkadaş daveti: oyuncunun kodu, davet ettikleri ve basamak ödülleri.
/// Bütün kurallar sunucuda (supabase/functions/game/invites.ts); hangi
/// basamağın alındığı oyuncu verisindedir (PlayerData.inviteClaimed).
library;

import 'package:kam_core/kam_core.dart'
    show TourPrize, inviteChaptersNeeded, inviteWindowDays;

import '../l10n/tx.dart';
import '../server/game_server.dart';

/// Davet edilen bir oyuncu ve sayılması için kalanlar.
class InvitedPlayer {
  const InvitedPlayer({
    required this.id,
    required this.name,
    required this.chapters,
    required this.linked,
  });

  final String id;
  final String name;

  /// Bitirdiği önsöz bölümü (en çok [inviteChaptersNeeded]).
  final int chapters;
  final bool linked;

  bool get counted => linked && chapters >= inviteChaptersNeeded;
}

class InviteInfo {
  const InviteInfo({
    required this.code,
    this.count = 0,
    this.inviter,
    this.canUse = false,
    this.invited = const [],
  });

  factory InviteInfo.fromJson(Map<String, Object?> j) => InviteInfo(
    code: '${j['code'] ?? ''}',
    count: (j['count'] as num?)?.toInt() ?? 0,
    inviter: j['inviter'] as String?,
    canUse: j['can_use'] == true,
    invited: [
      for (final p in j['invited'] as List? ?? const [])
        if (p is Map)
          InvitedPlayer(
            id: '${p['id']}',
            name: '${p['name'] ?? '?'}',
            chapters: (p['chapters'] as num?)?.toInt() ?? 0,
            linked: p['linked'] == true,
          ),
    ],
  );

  final String code;

  /// Sayılan davet.
  final int count;

  /// Bu oyuncuyu davet edenin adı.
  final String? inviter;

  /// Oyuncu hâlâ bir davet kodu girebilir mi (yeni hesap).
  final bool canUse;
  final List<InvitedPlayer> invited;
}

abstract final class InviteService {
  static const site = 'https://kam.murattarslan.com';

  static GameServer get _s => GameServer.instance;

  /// Okunamazsa null.
  static Future<InviteInfo?> load() async {
    final r = await _s.call('invite_info');
    return r.ok ? InviteInfo.fromJson(r.result) : null;
  }

  /// Davet kodunu girer; hata varsa ikinci değer oyuncuya gösterilecek metin.
  static Future<(InviteInfo?, String?)> use(String code) async {
    final r = await _s.call('invite_use', {'code': code.trim()});
    return r.ok
        ? (InviteInfo.fromJson(r.result), null)
        : (null, errorText(r.error));
  }

  static Future<(TourPrize?, String?)> claim(int step) =>
      _prize('invite_claim', {'step': step});

  /// Davet edilenin yoldaş hediyesi.
  static Future<(TourPrize?, String?)> gift() => _prize('invite_gift');

  static Future<(TourPrize?, String?)> _prize(
    String action, [
    Map<String, Object?> args = const {},
  ]) async {
    final r = await _s.call(action, args);
    if (!r.ok) return (null, errorText(r.error));
    final prize = (r.result['prize'] as Map).cast<String, Object?>();
    return (TourPrize.fromJson(prize), null);
  }

  static String shareText(String code) => tx(
    'Kam: Kut\'un Doğuşu oynuyorum, sen de gel! Davet kodum: $code\n'
        'Oyunda Arkadaşlar > Arkadaş davet et ekranına yaz, önsözü '
        'bitirince istediğin bir kahramanı aç.\n$site',
    'I\'m playing Kam: Kut\'un Doğuşu, come join me! My invite code: $code\n'
        'Enter it in the game under Friends > Invite friends and unlock a '
        'hero of your choice after the prologue.\n$site',
  );

  static String errorText(String? code) => switch (code) {
    'bad_code' => tx(
      'Bu kodla bir oyuncu bulunamadı.',
      'No player found with this code.',
    ),
    'own_code' => tx(
      'Kendi kodunu giremezsin.',
      'You can\'t enter your own code.',
    ),
    'used' => tx(
      'Daha önce bir davet kodu girdin.',
      'You have already entered an invite code.',
    ),
    'not_new' => tx(
      'Davet kodu ilk $inviteWindowDays gün içinde ve senden önce başlamış '
          'bir oyuncudan girilebilir.',
      'An invite code must be entered in your first $inviteWindowDays days '
          'and come from a player who started before you.',
    ),
    'claimed' => tx(
      'Bu ödülü daha önce aldın.',
      'You have already claimed this reward.',
    ),
    'not_reached' => tx(
      'Bu ödül için daha çok arkadaşın sayılmalı.',
      'More of your friends must count for this reward.',
    ),
    _ => tx('Bağlantı kurulamadı.', 'Could not connect.'),
  };
}
