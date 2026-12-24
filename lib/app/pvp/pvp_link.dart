import 'package:kam_engine/kam_engine.dart';

/// Savaş ekranının çevrimiçi rakiple konuştuğu bağlantı (lockstep): ekran
/// yerel hamleleri [send] ile yollar, rakibin hamleleri [listen]'e gelir.
/// Her hamleden sonra [BattleState.hash] sunucununkiyle karşılaştırılır.
abstract class PvpLink {
  /// Bu cihazdaki oyuncunun tarafı.
  Side get me;

  /// Rakibin savaşta görünen adı.
  String get rivalName;

  /// Ganimetli mi (Murat 19 Ara): ganimetli savaş kalan canla girer, can,
  /// XP ve ganimet yazar; ganimetsiz (dostluk) hiçbirine dokunmaz.
  bool get rewards;

  /// Yeniden bağlanınca: sunucudaki günlükte önceden yazılmış hamleler,
  /// sırayla (hamle, sonrasındaki özet).
  List<(BattleAction, int)> get history;

  /// Rakibin hamlelerini dinlemeye başlar. [onMove] hamleleri sırayla,
  /// her biri bir kez gelir; [moveNo] 1'den başlar.
  void listen(void Function(BattleAction action, int hash, int moveNo) onMove);

  /// Yerel hamleyi yazar ve rakibe yollar. [moveNo] günlükteki sırası.
  void send(BattleAction action, int moveNo, int hash);

  /// Sunucudaki günlüğün tamamı, ilk hamleden sona: ekran sunucudan
  /// ayrışınca savaş bundan yeniden kurulur. Okunamazsa null.
  Future<List<(BattleAction, int)>?> fetchLog();

  /// Sunucu yerel bir hamleyi kabul etmedi (ör. bağlantı yokken sıra süresi
  /// doldu): ekran günlükten yeniden kurulmalı.
  set onRejected(void Function() callback);

  /// Sıra rakipteyken true: bağlantı kaçan hamleyi sunucudan da yoklar.
  set waitingForRival(bool value);

  /// Savaş bitti: sonucu sunucuya bildirir. Dönen değer Şan değişimi
  /// (ganimetsiz maçta ya da rapor uyuşmazsa null).
  Future<int?> finish(Side? winner, int hash, int moves);

  /// Ekran kapanınca kanalları kapatır.
  void close();
}
