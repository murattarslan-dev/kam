/// Emeği geçenler sayfasındaki "Davulu akort edenler".
///
/// Murat 25 Ara: gerçek testçiler başta, ardından oyunun gezgin kamları
/// (ArenaRules.npcNames) durur; yazılan işlerin hepsi gerçekten yapıldı.
/// Gerçek kişinin adı, izin verdiği biçimde yazılır. Liste boşsa bölüm
/// görünmez.
class CreditSupporter {
  const CreditSupporter({
    required this.name,
    this.playerId,
    required this.tr,
    required this.en,
  });

  /// Görünen ad. [playerId] varsa yalnız oyuncunun güncel adı okunamazsa
  /// (bağlantı yok, hesap silinmiş) görünür.
  final String name;

  /// Oyuncunun kimliği (profiles.id); adını değiştirirse sayfa da değişir.
  final String? playerId;

  /// Neyi düzelttirdiği.
  final String tr;
  final String en;
}

const creditSupporters = <CreditSupporter>[
  CreditSupporter(
    name: 'Akıncı',
    playerId: '658d3fd5-d26e-4873-8011-e67edaae92c3',
    tr: 'Oyun açılınca telefonda çalan müziğin kesildiğini fark etti.',
    en: 'Noticed the game cutting off music already playing on the phone.',
  ),
  CreditSupporter(
    name: 'Alp Boran',
    tr: 'Bağlantı kopunca savaşın başa sardığını fark etti.',
    en: 'Noticed battles starting over after a lost connection.',
  ),
  CreditSupporter(
    name: 'Çolpan',
    tr: 'Öğreticinin Uluma\'dan sonra takıldığını buldu.',
    en: 'Found the tutorial getting stuck after the Howl.',
  ),
  CreditSupporter(
    name: 'Kara Tigin',
    tr: 'Rastgele takımın, sahip olmadığı kahramanları da seçtiğini yakaladı.',
    en: 'Caught the random team picking heroes they did not own.',
  ),
  CreditSupporter(
    name: 'Ay Sungur',
    tr: 'Ana sayfadaki düğmelerin harita pinlerine karıştığını söyledi.',
    en: 'Pointed out the home buttons getting mixed up with the map pins.',
  ),
  CreditSupporter(
    name: 'Sartuk',
    tr: 'İlk Şahmeran savaşının uzadığını söyledi, savaş 5 tura indi.',
    en: 'Said the first Şahmeran battle dragged on. It now ends in 5 rounds.',
  ),
  CreditSupporter(
    name: 'Erke Toyun',
    tr: 'Savaş raporunda unuttuğumuz "senaryo" yazısını gördü.',
    en: 'Spotted a stray "scenario" label we left in the battle report.',
  ),
  CreditSupporter(
    name: 'Bögü Alp',
    tr: 'Savaşlar hep aynı geçiyor dedi; Güçlü vuruş, Siper ve ağır darbe geldi.',
    en: 'Said every battle felt the same. Power strike, Guard and heavy blows followed.',
  ),
  CreditSupporter(
    name: 'Tuna Bike',
    tr: 'Boylar da yarışsın dedi, boy sıralaması eklendi.',
    en: 'Wanted the clans to compete too, so clan rankings were added.',
  ),
  CreditSupporter(
    name: 'Buğra',
    tr: 'Dostluk maçında tam gelişmiş kahramanla oynamak istedi, eklendi.',
    en: 'Asked for fully developed heroes in friendly matches, and got them.',
  ),
];
