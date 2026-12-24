import 'package:flutter/foundation.dart';

import 'server/game_server.dart';

/// Savaş alanındaki 3D kahramanların görüntü kalitesi.
enum QualityLevel {
  /// Gölgesiz ve daha seyrek çizilir.
  low(resolution: 0.65, shadows: false, sharp: false),
  medium(resolution: 0.85, shadows: true, sharp: false),
  high(resolution: 1, shadows: true, sharp: true);

  const QualityLevel({
    required this.resolution,
    required this.shadows,
    required this.sharp,
  });

  /// Ekran çözünürlüğüne oranı.
  final double resolution;

  /// Beden biçimindeki gölge; yoksa ayak altındaki leke yerini tutar.
  final bool shadows;

  /// Dokuyu keskinleştirme.
  final bool sharp;
}

/// Oyuncu seçmediyse yüksekle başlar ve cihaz yetişemezse kademe kademe iner;
/// seçtiyse yalnız onun seçimi geçerlidir.
class StageQuality extends ChangeNotifier {
  StageQuality._();

  static final instance = StageQuality._();

  static const _key = 'stageQuality';

  QualityLevel? _chosen;
  QualityLevel _fitting = QualityLevel.high;

  QualityLevel get level => _chosen ?? _fitting;

  /// Oyuncunun kendi seçimi var mı?
  bool get chosen => _chosen != null;

  /// Sunucudaki oyuncu ayarını uygular (açılışta veri gelince).
  void applyServerSettings() {
    _chosen = QualityLevel.values
        .asNameMap()[GameServer.instance.setting(_key)];
    notifyListeners();
  }

  Future<void> choose(QualityLevel level) async {
    _chosen = level;
    notifyListeners();
    await GameServer.instance.saveSetting(_key, level.name);
  }

  /// Cihaz bu düzeyde yavaş kaldı; oyuncunun seçimine dokunulmaz.
  void lower() {
    if (chosen || _fitting == QualityLevel.low) return;
    _fitting = QualityLevel.values[_fitting.index - 1];
    notifyListeners();
  }

  @visibleForTesting
  void reset() {
    _chosen = null;
    _fitting = QualityLevel.high;
  }
}
