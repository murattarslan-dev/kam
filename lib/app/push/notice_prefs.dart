import '../l10n/tx.dart';
import '../server/game_server.dart';

/// Telefona gelen bildirim türleri (Murat 24 Ara). [key] sunucudaki
/// supabase/functions/game/push.ts türleriyle aynıdır. Genel sohbetin
/// telefon bildirimi yoktur, yalnız rozeti vardır.
enum PushKind {
  challenge(
    'meydan',
    ('Savaş çağrıları', 'Challenges'),
    ('Meydan okuma ve dostluk maçı.', 'Challenges and friendly matches.'),
  ),
  tournament(
    'turnuva',
    ('Turnuva', 'Tournament'),
    (
      'Final maçından 1 saat önce ve maç başlayınca.',
      '1 hour before your final match and when it opens.',
    ),
  ),
  friends(
    'arkadas',
    ('Arkadaşlık', 'Friends'),
    ('Gelen ve kabul edilen istekler.', 'New and accepted requests.'),
  ),
  clanNews(
    'boy_haber',
    ('Boy haberleri', 'Clan news'),
    (
      'Davet, başvuru, boy postası ve pazar.',
      'Invites, requests, clan mail and market.',
    ),
  ),
  clanChat(
    'boy_sohbet',
    ('Boy sohbeti', 'Clan chat'),
    ('En çok 10 dakikada bir.', 'At most once every 10 minutes.'),
  ),
  private(
    'ozel',
    ('Özel mesajlar', 'Private messages'),
    ('Sana yazan oyuncular.', 'Players who write to you.'),
  );

  const PushKind(this.key, this._label, this._hint);

  final String key;
  final (String, String) _label;
  final (String, String) _hint;

  String get label => tx(_label.$1, _label.$2);
  String get hint => tx(_hint.$1, _hint.$2);
}

/// Oyun içinde okunmamış sayısı gösteren sohbetler.
enum ChatBadge {
  general('genel', ('Genel sohbet', 'General chat')),
  clan('boy', ('Boy sohbeti', 'Clan chat')),
  private('ozel', ('Özel mesajlar', 'Private messages'));

  const ChatBadge(this.key, this._label);

  final String key;
  final (String, String) _label;

  String get label => tx(_label.$1, _label.$2);
}

/// Bildirim ve rozet tercihleri: sunucudaki ayarlarda, varsayılan açık.
abstract final class NoticePrefs {
  static bool _on(String key) => GameServer.instance.setting(key) != false;

  static bool push(PushKind k) => _on('push_${k.key}');
  static bool badge(ChatBadge b) => _on('badge_${b.key}');

  static Future<void> setPush(PushKind k, bool on) =>
      GameServer.instance.saveSetting('push_${k.key}', on);
  static Future<void> setBadge(ChatBadge b, bool on) =>
      GameServer.instance.saveSetting('badge_${b.key}', on);
}
