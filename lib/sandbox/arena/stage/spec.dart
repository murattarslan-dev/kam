/// Savaşçının 3D hareket bilgisi (`assets/models/{id}_{kademe}.json`).
///
/// Dosyayı anim/hat üretir; süreler, vuruş anı, sokulma yolu ve efekt
/// çizelgeleri modelle birlikte gelir. Alan adları dosyadaki gibi Türkçedir.
library;

/// `[[an, değer, ...], ...]` biçiminde çizelge.
class Track {
  const Track(this.keys);

  static Track? from(Object? json) => json == null
      ? null
      : Track([
          for (final k in json as List)
            [for (final v in k as List) (v as num).toDouble()],
        ]);

  final List<List<double>> keys;

  /// [t] anındaki değer; uçların dışında uç değer.
  double at(double t, [int j = 1]) {
    final i = keys.indexWhere((k) => k[0] >= t);
    if (i < 0) return keys.last[j];
    if (i == 0) return keys.first[j];
    final a = keys[i - 1], b = keys[i];
    return a[j] + (b[j] - a[j]) * (t - a[0]) / (b[0] - a[0]);
  }

  /// Sütun yoksa ya da çizelge bittiyse 0.
  double orZero(double t, int j) =>
      t > keys.last[0] || keys.first.length <= j ? 0 : at(t, j);
}

/// Saldırırken rakibe nasıl sokulduğu.
enum Approach {
  /// Yerinden kıpırdamaz; saldırısını yollar.
  stay,

  /// Koşup vuruş yerine varır, saldırır, geri döner.
  run,

  /// Uçar ya da dörtnala gider: yolu ([ModelSpec.path]) gerçek uzaklığa uzar.
  stretch,

  /// Rakibin önündeki yere koşar; adımları saldırı hareketinin içindedir.
  runThenStep,
}

class ModelSpec {
  ModelSpec(this.key, this.json)
    : durations = {
        for (final e in (json['sure'] as Map<String, dynamic>).entries)
          e.key: (e.value as num).toDouble(),
      };

  /// `{id}_{kademe}`.
  final String key;
  final Map<String, dynamic> json;

  /// Hareketlerin süresi (saniye).
  final Map<String, double> durations;

  String get heroId => key.substring(0, key.lastIndexOf('_'));

  bool has(String field) => json[field] != null;

  /// Bir efektin alanları (yoksa null).
  Map<String, dynamic>? effect(String field) =>
      json[field] as Map<String, dynamic>?;

  /// [field] efektinin [motion] hareketindeki çizelgesi.
  Track? track(String field, String motion) => curve('$field/$motion');

  /// Alan adları `/` ile ayrılmış yoldaki çizelge.
  Track? curve(String path) => _tracks.putIfAbsent(path, () {
    Object? v = json;
    for (final k in path.split('/')) {
      v = v is Map<String, dynamic> ? v[k] : null;
    }
    return v is List ? Track.from(v) : null;
  });
  final _tracks = <String, Track?>{};

  /// Vuruşun saldırı içindeki anı.
  late final double hitAt = (json['vurus'] as num).toDouble();

  /// Savunan kalkanını kaldırabilsin diye darbenin başladığı erken pay.
  late final double guard = (json['siper'] as num?)?.toDouble() ?? 0;

  /// Bedenin öbür savaşçılara göre büyüklüğü.
  late final double scale = (json['olcek'] as num?)?.toDouble() ?? 1;

  late final Map<String, dynamic> _way =
      json['yol'] as Map<String, dynamic>? ?? const {};

  double _num(String field) => (_way[field] as num?)?.toDouble() ?? 0.42;

  /// Koşunun gidiş ve dönüş süresi (sayfadaki uzaklıkta).
  late final double goTime = _num('git'), backTime = _num('don');

  /// Sayfadaki uzaklığın ne kadarını gövdesiyle aldığı.
  late final double reach = _num('yaklas');

  /// Saldırı hareketinin yolu: `[an, pay, yana kayma, dönüş]`.
  late final Track? path = Track.from(_way['iz']);

  /// Nereden belirirse belirsin rakibe döner (Al Karısı).
  late final bool facesFoe = _way['bak'] == true;

  /// Yerine dönerken arkasını dönüp koşar (öbürleri geri geri çekilir).
  late final bool turnsBack =
      approach == Approach.runThenStep ||
      _way['donus'] == 'kac' ||
      _way['donus'] == 'sirt';

  /// Dönüşte oynayan hareket.
  late final String backMotion = durations.containsKey('geri')
      ? 'geri'
      : 'kosu';

  int get tier => int.parse(key.substring(key.lastIndexOf('_') + 1));

  /// Vuruşun değdiği anı saldırı hareketi değil, fırlattığı parça belirler.
  late final bool launches = const [
    'kaya',
    'su',
    'ok',
    'tuyok',
    'alev',
    'ay',
    'duman',
  ].any(has);

  /// Rakibine sokulmadan, yerinden saldırır.
  late final bool ranged =
      launches ||
      has('girdap') ||
      has('yilki') ||
      effect('deniz')?['at'] != null;

  late final Approach approach = path == null
      ? (ranged ? Approach.stay : Approach.run)
      : switch (heroId) {
          'itbarak' || 'kambar' || 'yelbegen' => Approach.runThenStep,
          'huma' => Approach.stay,
          _ => Approach.stretch,
        };
}
