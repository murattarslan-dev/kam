/// Savaşın tek rastgelelik kaynağı.
///
/// PvP'de iki telefon aynı tohumla başlar ve aynı hamleleri aynı sırayla
/// uygular; bu yüzden ikisi de aynı sonuçları bulur. Dart'ın `Random` sınıfı
/// platformlar arasında aynı diziyi garanti etmediği için kendi üretecimizi
/// kullanıyoruz (mulberry32, 32 bit).
class BattleRng {
  BattleRng(int seed) : _state = seed & 0xFFFFFFFF;

  int _state;

  int get state => _state;

  BattleRng copy() => BattleRng(_state);

  int _next32() {
    _state = (_state + 0x6D2B79F5) & 0xFFFFFFFF;
    var t = _state;
    t = mul32(t ^ (t >> 15), t | 1);
    t ^= t + mul32(t ^ (t >> 7), t | 61);
    t &= 0xFFFFFFFF;
    return (t ^ (t >> 14)) & 0xFFFFFFFF;
  }

  /// [0, 1) aralığında sayı.
  double nextDouble() => _next32() / 4294967296.0;

  /// [0, max) aralığında tam sayı.
  int nextInt(int max) {
    if (max <= 0) throw ArgumentError.value(max, 'max');
    return (nextDouble() * max).floor();
  }

  /// [chance] olasılıkla true.
  bool chance(double chance) => nextDouble() < chance;

  /// 32 bitlik çarpım; 16 bitlik parçalarla yapılır ki web derlemesinde
  /// (JS sayıları) de aynı sonucu versin.
  static int mul32(int a, int b) {
    final aHi = (a >> 16) & 0xFFFF;
    final aLo = a & 0xFFFF;
    final bHi = (b >> 16) & 0xFFFF;
    final bLo = b & 0xFFFF;
    final mid = ((aHi * bLo + aLo * bHi) & 0xFFFF) << 16;
    return (aLo * bLo + mid) & 0xFFFFFFFF;
  }
}
