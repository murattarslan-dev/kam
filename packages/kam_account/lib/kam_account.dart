/// Kam oyuncu hesabı.
///
/// Oyun ilk açılışta kendiliğinden bir hesap açar (Supabase anonim giriş).
/// Oyuncu sonra Google ya da Apple hesabını bağlar. Bağlanmak istenen hesap
/// başka bir oyun hesabına aitse oyuncuya sorulur; geçerse bu cihazdaki
/// ilerleme birleştirilmez.
library;

export 'src/account_config.dart';
export 'src/account_service.dart';
export 'src/display_name.dart';
export 'src/link_result.dart';
export 'src/server_clock.dart';
export 'src/switch_account_dialog.dart';
