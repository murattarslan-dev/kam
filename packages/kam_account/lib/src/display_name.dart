/// Oyuncu adı kuralları. Ad serbesttir ve benzersiz değildir; oyuncuları
/// arka plandaki hesap kimliği ayırır. Sınırlar veritabanıyla aynıdır.
class DisplayName {
  static const int maxLength = 24;

  /// Baştaki/sondaki boşlukları atar, aradaki çoklu boşlukları teke indirir.
  /// Geçersizse `null` döner.
  static String? normalize(String input) {
    final name = input.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (name.isEmpty || name.runes.length > maxLength) return null;
    return name;
  }
}
