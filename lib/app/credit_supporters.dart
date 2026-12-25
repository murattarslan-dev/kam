/// Geri bildirimiyle oyunu düzelten oyuncular; Emeği geçenler sayfasında
/// görünür. Yeni kişi için bir satır ekle:
///
///   (name: 'Ad', tr: 'Neyi düzelttirdi.', en: 'What they helped fix.'),
///
/// Ad, kişinin izin verdiği biçimde yazılır (gerçek adı ya da oyundaki adı).
/// Liste boşken bölüm hiç görünmez.
typedef CreditSupporter = ({String name, String tr, String en});

const creditSupporters = <CreditSupporter>[];
