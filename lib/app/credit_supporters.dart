/// Emeği geçenler sayfasındaki "Davulu akort edenler".
///
/// Murat 25 Ara: gerçek geri bildirim gelene kadar satırlarda oyunun gezgin
/// kamları (ArenaRules.npcNames) durur; yazılan işlerin hepsi gerçekten
/// yapıldı. Yeni kişi için bir satır ekle:
///
///   (name: 'Ad', tr: 'Neyi düzelttirdi.', en: 'What they helped fix.'),
///
/// Gerçek kişinin adı, izin verdiği biçimde yazılır. Liste boşsa bölüm
/// görünmez.
typedef CreditSupporter = ({String name, String tr, String en});

const creditSupporters = <CreditSupporter>[
  (
    name: 'Alp Boran',
    tr: 'Bağlantı kopunca savaşın başa sardığını fark etti.',
    en: 'Noticed battles starting over after a lost connection.',
  ),
  (
    name: 'Çolpan',
    tr: 'Öğreticinin Uluma\'dan sonra takıldığını buldu.',
    en: 'Found the tutorial getting stuck after the Howl.',
  ),
  (
    name: 'Kara Tigin',
    tr: 'Rastgele takımın, sahip olmadığı kahramanları da seçtiğini yakaladı.',
    en: 'Caught the random team picking heroes they did not own.',
  ),
  (
    name: 'Ay Sungur',
    tr: 'Ana sayfadaki düğmelerin harita pinlerine karıştığını söyledi.',
    en: 'Pointed out the home buttons getting mixed up with the map pins.',
  ),
  (
    name: 'Sartuk',
    tr: 'İlk Şahmeran savaşının uzadığını söyledi, savaş 5 tura indi.',
    en: 'Said the first Şahmeran battle dragged on. It now ends in 5 rounds.',
  ),
  (
    name: 'Erke Toyun',
    tr: 'Savaş raporunda unuttuğumuz "senaryo" yazısını gördü.',
    en: 'Spotted a stray "scenario" label we left in the battle report.',
  ),
  (
    name: 'Bögü Alp',
    tr: 'Savaşlar hep aynı geçiyor dedi; Güçlü vuruş, Siper ve ağır darbe geldi.',
    en: 'Said every battle felt the same. Power strike, Guard and heavy blows followed.',
  ),
  (
    name: 'Tuna Bike',
    tr: 'Boylar da yarışsın dedi, boy sıralaması eklendi.',
    en: 'Wanted the clans to compete too, so clan rankings were added.',
  ),
  (
    name: 'Buğra',
    tr: 'Dostluk maçında tam gelişmiş kahramanla oynamak istedi, eklendi.',
    en: 'Asked for fully developed heroes in friendly matches, and got them.',
  ),
];
