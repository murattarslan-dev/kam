/// Test ekranının Türkçe etiketleri.
library;

import 'package:flutter/material.dart';
import 'package:kam_engine/kam_engine.dart';

import '../app/heroes/hero_catalog.dart'
    show
        HeroEntry,
        elementLabel,
        isBurn,
        passiveLabel,
        roleLabel,
        teamLabel,
        tozDescription,
        tozLabel;
import '../app/l10n/tx.dart';
import '../app/theme.dart';
import 'battle_cues.dart';
import 'heroes.dart';
import 'arena/arena_fx.dart' show arenaMe;

String teamName(Team t) => appIsTurkish ? _teamNameTr(t) : teamLabel(appL, t);

String _teamNameTr(Team t) => switch (t) {
  Team.gok => 'Gök',
  Team.yer => 'Yer',
  Team.yeralti => 'Yeraltı',
};

Color teamColor(Team t) => switch (t) {
  Team.gok => const Color(0xFF4A90C2),
  Team.yer => const Color(0xFF8DA24A),
  Team.yeralti => const Color(0xFFC0392B),
};

String elementName(HeroElement e) =>
    appIsTurkish ? _elementNameTr(e) : elementLabel(appL, e);

String _elementNameTr(HeroElement e) => switch (e) {
  HeroElement.od => 'Od',
  HeroElement.sub => 'Sub',
  HeroElement.toprak => 'Toprak',
  HeroElement.agac => 'Ağaç',
  HeroElement.temur => 'Temür',
  HeroElement.yel => 'Yel',
};

/// Kök boya tonları (kilim): Od kızıl (kökboya + cehri), Sub çivit,
/// Toprak ceviz kabuğu, Ağaç kilim yeşili (çivit + cehri), Temür kara yün,
/// Yel cehri sarısı.
Color elementColor(HeroElement e) => switch (e) {
  HeroElement.od => const Color(0xFFB8402A),
  HeroElement.sub => const Color(0xFF2F4F86),
  HeroElement.toprak => const Color(0xFF8A5A2E),
  HeroElement.agac => const Color(0xFF4F6E34),
  HeroElement.temur => const Color(0xFF4A4540),
  HeroElement.yel => const Color(0xFFC9962E),
};

String roleName(Role r) => appIsTurkish ? _roleNameTr(r) : roleLabel(appL, r);

String _roleNameTr(Role r) => switch (r) {
  Role.onder => 'Önder',
  Role.vurucu => 'Vurucu',
  Role.kalkan => 'Kalkan',
  Role.yardimci => 'Yardımcı',
};

const tierRoman = ['I', 'II', 'III'];

String miracleName(MiracleId m) => switch (m) {
  _ when !appIsTurkish => _miracleNameEn(m),
  MiracleId.kargasa => 'Kargaşa',
  MiracleId.olumCagrisi => 'Ölüm Çağrısı',
  MiracleId.kanBedeli => 'Kan Bedeli',
  MiracleId.akSu => 'Ak Su',
  MiracleId.akOrtu => 'Ak Örtü',
  MiracleId.yazgiBukumu => 'Yazgı Bükümü',
  MiracleId.toprakMuhru => 'Toprak Mührü',
  MiracleId.susturanToprak => 'Susturan Toprak',
  MiracleId.kokBagi => 'Kök Bağı',
};

String _miracleNameEn(MiracleId m) => switch (m) {
  MiracleId.kargasa => 'Chaos',
  MiracleId.olumCagrisi => 'Call of Death',
  MiracleId.kanBedeli => 'Blood Price',
  MiracleId.akSu => 'White Water',
  MiracleId.akOrtu => 'White Veil',
  MiracleId.yazgiBukumu => 'Twist of Fate',
  MiracleId.toprakMuhru => 'Earth Seal',
  MiracleId.susturanToprak => 'Silencing Earth',
  MiracleId.kokBagi => 'Root Bind',
};

String miracleDesc(MiracleId m) =>
    appIsTurkish ? _miracleDescTr(m) : _miracleDescEn(m);

String _miracleDescEn(MiracleId m) => switch (m) {
  MiracleId.kargasa =>
    'The rival\'s heroes on the field attack each other until one is left. Price: '
        'your own Töz/talisman effects are wiped and your passives go dark.',
  MiracleId.olumCagrisi =>
    'Every rival hero below ${(MiracleRules.olumCagrisiThreshold * 100).round()}% health dies. Price: for each death, '
        'your heroes on the field lose 10% of their health.',
  MiracleId.kanBedeli =>
    'Sacrifice your own hero; allies heal by its health and their '
        'attack rises by ${(MiracleRules.kanBedeliAttackShare * 100).round()}% of its attack.',
  MiracleId.akSu =>
    'All allies heal ${(MiracleRules.akSuHeal * 100).round()}% and negative effects are removed.',
  MiracleId.akOrtu =>
    'For the rival\'s next ${MiracleRules.akOrtuSira} turns allies take '
        '${(MiracleRules.akOrtuReduction * 100).round()}% less damage.',
  MiracleId.yazgiBukumu => 'Your team returns to 3 rounds ago; the dead rise.',
  MiracleId.toprakMuhru => 'For 5 rounds the rival\'s first miracle is wasted.',
  MiracleId.susturanToprak =>
    'The rival cannot use Töz for ${MiracleRules.susturanToprakRounds} rounds.',
  MiracleId.kokBagi =>
    'The chosen enemy cannot attack, use Töz or withdraw for ${MiracleRules.kokBagiRounds} rounds.',
};

String _miracleDescTr(MiracleId m) => switch (m) {
  MiracleId.kargasa =>
    'Rakibin sahadakileri birbirine saldırır, biri kalana dek. Bedel: '
        'kendi Töz/tılsım etkilerin silinir, pasiflerin söner.',
  MiracleId.olumCagrisi =>
    'Rakipte canı %${(MiracleRules.olumCagrisiThreshold * 100).round()} altındaki herkes ölür. Bedel: her ölü için kendi '
        'sahandakiler canının %10\'unu kaybeder.',
  MiracleId.kanBedeli =>
    'Kendi kahramanını kurban et; dostlar onun canı kadar iyileşir, '
        'saldırıları onun saldırısının %${(MiracleRules.kanBedeliAttackShare * 100).round()}\'i kadar artar.',
  MiracleId.akSu =>
    'Tüm dostlar %${(MiracleRules.akSuHeal * 100).round()} iyileşir, olumsuz etkiler silinir.',
  MiracleId.akOrtu =>
    'Rakibin ${MiracleRules.akOrtuSira} sırası boyunca dostlar '
        '%${(MiracleRules.akOrtuReduction * 100).round()} az hasar alır.',
  MiracleId.yazgiBukumu => 'Kendi takımın 3 tur önceye döner, ölüler dirilir.',
  MiracleId.toprakMuhru => '5 tur boyunca rakibin ilk mucizesi boşa düşer.',
  MiracleId.susturanToprak =>
    'Rakip ${MiracleRules.susturanToprakRounds} tur Töz kullanamaz.',
  MiracleId.kokBagi =>
    'Seçilen düşman ${MiracleRules.kokBagiRounds} tur saldıramaz, Töz kullanamaz, çekilemez.',
};

String tengriName(Tengri t) => switch (t) {
  Tengri.erlik => 'Erlik',
  Tengri.ulgen => 'Ülgen',
  Tengri.kayra => 'Kayra',
};

String tozName(String id) => appIsTurkish ? tozNameTr(id) : _tozNameEn(id);

String _tozNameEn(String id) {
  final p = passiveLabel(appL, id);
  if (p != id) return p;
  return switch (id) {
    'gear_toprak_sesi' => appL.gearToprakSesi,
    'gear_gok_oku' => appL.gearGokOku,
    'gear_kara_su' => appL.gearKaraSu,
    'gecici_cagri' => 'Call',
    Battle.powerStrikeCause => 'Power Strike',
    Battle.guardSource => 'Guard',
    Battle.heavyCause => 'Heavy Blow',
    'karaZincir' => 'Black Chain',
    'karaKazan' => 'Black Cauldron',
    'kargasaGolgesi' => 'Shadow of Chaos',
    'olumCagrisiErlik' => 'Call of Death',
    'burayaInen' => 'All Who Descend Are Mine',
    'buzGibiEl' => 'Icy Hand',
    'karabasan' => 'Nightmare',
    'gokPencesi' => 'Sky Talon',
    'gokGurlemesi' => 'Sky Thunder',
    'kayaPrangasi' => 'Rock Shackle',
    'yerSarsintisi' => 'Earthquake',
    'aybukeDirenir' => 'Aybüke Resists',
    // Hikayede kaynağı ayrıca adlandırılmamış etki (Önsöz'deki sürü).
    'senaryo' => 'Last Stand',
    'mergenOku' => 'Mergen\'s Arrow',
    'kutUyanir' => 'Kut Awakened',
    'okYarasi' => 'Arrow Wound',
    'dirilis' => 'Revival',
    'gecici_onderDarbesi' => 'Leader\'s Blow',
    'gecici_agirVurus' => 'Heavy Strike',
    'gecici_yokEden' => 'Annihilator',
    'gecici_siper' => 'Cover',
    'gecici_karsiVurus' => 'Counterstrike',
    'gecici_sifa' => 'Healing',
    'gecici_cosku' => 'Fervor',
    _ => tozLabel(appL, id),
  };
}

/// Türkçe Töz adı (hero_catalog'un bilinmeyen Töz yedeği de bunu kullanır).
String tozNameTr(String id) => switch (id) {
  'gear_toprak_sesi' => 'Toprağın Sesi',
  'gear_gok_oku' => 'Gök Oku',
  'gear_kara_su' => 'Kara Su',
  Battle.powerStrikeCause => 'Güçlü Vuruş',
  Battle.guardSource => 'Siper',
  Battle.heavyCause => 'Ağır Darbe',
  'uluma' => 'Uluma',
  'karaZincir' => 'Kara Zincir',
  'karaKazan' => 'Kara Kazan',
  'kargasaGolgesi' => 'Kargaşa\'nın Gölgesi',
  'olumCagrisiErlik' => 'Ölüm Çağrısı',
  'burayaInen' => 'Buraya İnen Benimdir',
  'buzGibiEl' => 'Buz Gibi El',
  'karabasan' => 'Karabasan',
  'gokPencesi' => 'Gök Pençesi',
  'gokGurlemesi' => 'Gök Gürlemesi',
  'kayaPrangasi' => 'Kaya Prangası',
  'yerSarsintisi' => 'Yer Sarsıntısı',
  'aybukeDirenir' => 'Aybüke Direniyor',
  // Hikayede kaynağı ayrıca adlandırılmamış etki (Önsöz'deki sürü).
  'senaryo' => 'Son Direniş',
  'mergenOku' => 'Mergen\'in Oku',
  'kutUyanir' => 'Kut Uyandı',
  'okYarasi' => 'Ok Yarası',
  'dirilis' => 'Diriliş',
  'boru_yuregi' => 'Börü Yüreği',
  'harac' => 'Haraç',
  'cig' => 'Çığ',
  'ilkSu' => 'İlk Su',
  'yolSasirtma' => 'Yol Şaşırtma',
  'kutTasiyan' => 'Kut Taşıyan',
  'karanliktaKanat' => 'Karanlıkta Kanat',
  'binicisiniKurtarir' => 'Binicisini Kurtarır',
  'gorunmezKanat' => 'Görünmez Kanat',
  'disGecirme' => 'Diş Geçirme',
  'kuruk' => 'Kuruk',
  'yilkiAkini' => 'Yılkı Akını',
  'yilkiPiri' => 'Yılkı Piri',
  'suruSaldirisi' => 'Sürü Saldırısı',
  'suru' => 'Sürü',
  'cigerCalma' => 'Ciğer Çalma',
  'geceBinisi' => 'Gece Binişi',
  'alBasmasi' => 'Al Basması',
  'hilalBoynuz' => 'Hilal Boynuz',
  'ayIsigi' => 'Ay Işığı',
  'dolunay' => 'Dolunay',
  'alevKanat' => 'Alev Kanat',
  'yeraltindanTasima' => 'Yeraltından Taşıma',
  'kullerindenDogus' => 'Küllerinden Doğuş',
  'yediAgiz' => 'Yedi Ağız',
  'yenidenBitenBas' => 'Yeniden Biten Baş',
  'kesilenBas' => 'Kesilen Baş',
  'birLokma' => 'Bir Lokma',
  'gunTutulmasi' => 'Gün Tutulması',
  'doymayanAgiz' => 'Doymayan Ağız',
  'gelgit' => 'Gelgit',
  'kabaranDeniz' => 'Kabaran Deniz',
  'dalgaYatistiran' => 'Dalga Yatıştıran',
  'girdap' => 'Girdap',
  'dipAkintisi' => 'Dip Akıntısı',
  'derinSu' => 'Derin Su',
  'kirkGun' => 'Kırk Gün',
  'basaKonanGolge' => 'Başa Konan Gölge',
  'devletGolgesi' => 'Devlet Gölgesi',
  'goktenDalis' => 'Gökten Dalış',
  'goguHabercisi' => 'Göğün Habercisi',
  'avIzi' => 'Av İzi',
  'sonOk' => 'Son Ok',
  'avinPayi' => 'Avın Payı',
  'gidiklama' => 'Gıdıklama',
  'agacBoyu' => 'Ağaç Boyu',
  'ikinciSu' => 'İkinci Su',
  'otlarinDili' => 'Otların Dili',
  'daginSiginagi' => 'Dağın Sığınağı',
  'yolcuTasi' => 'Yolcu Taşı',
  'magaraAgzi' => 'Mağara Ağzı',
  'periYuzugu' => 'Peri Yüzüğü',
  'disineKanDegen' => 'Dişine Kan Değen',
  'gecici_cagri' => 'Çağrı',
  'gecici_onderDarbesi' => 'Önder Darbesi',
  'gecici_agirVurus' => 'Ağır Vuruş',
  'gecici_yokEden' => 'Yok Eden',
  'gecici_siper' => 'Siper',
  'gecici_karsiVurus' => 'Karşı Vuruş',
  'gecici_sifa' => 'Şifa',
  'gecici_cosku' => 'Coşku',
  _ => id,
};

String tozDesc(TozDef t) =>
    appIsTurkish ? _tozDescTr(t) : tozDescription(appL, t);

String _tozDescTr(TozDef t) {
  final parts = <String>[];
  for (final e in t.effects) {
    switch (e) {
      case TozDamage d:
        parts.add(
          'Düşmana ×${d.multiplier} hasar'
          '${d.ignoreDefense ? ' (savunma yok sayılır)' : ''}',
        );
      case TozTeamAttackBuff b:
        parts.add(
          'Dostlara ${b.sira} sıra +%${(b.percent * 100).round()} saldırı',
        );
      case TozTeamHeal h:
        parts.add('Dostlar %${(h.percent * 100).round()} iyileşir');
      case TozSelfHeal h:
        parts.add('Kendisi %${(h.percent * 100).round()} iyileşir');
      case TozStealKut k:
        parts.add(
          'Rakipten ${k.amount} Kut alır; rakipte Kut yoksa düşmana ×${k.fallbackMultiplier} hasar',
        );
      case TozMark k:
        parts.add(
          'Düşmanı işaretler: ${k.sira} sıra boyunca dostlar ona +%${(k.bonus * 100).round()} vurur',
        );
      case TozExecute x:
        parts.add(
          'Düşmana ×${x.multiplier}; canı %${(x.threshold * 100).round()} altındaysa ×${x.lowMultiplier}',
        );
      case TozTakeFlight f:
        parts.add(
          'Göğe yükselir: rakibin ${f.enemySira} sırası hedef alınamaz, inişte ilk saldırı +%${(f.nextAttackBonus * 100).round()}',
        );
      case TozDeathWard w:
        parts.add(
          'Seçilen dost rakibin ${w.enemySira} sırası boyunca ölümcül vuruşu bir kez 1 canla atlatır',
        );
      case TozCurse c:
        parts.add(
          'Rakibin ${c.enemySira} sırası boyunca onu vuran düşman lanetlenir: ${c.curseSira} sıra saldırısı −%${(c.attackDown * 100).round()}',
        );
      case TozSureCrit c:
        parts.add(
          'Seçilen dostun sonraki ${c.hits} isabetli vuruşu kesin kritik',
        );
      case TozResetCooldowns _:
        parts.add('Seçilen dostun Töz bekleme süreleri sıfırlanır');
      case TozRoot r:
        parts.add(
          'Seçilen düşman ${r.sira} sırası boyunca saldıramaz, Töz kullanamaz, çekilemez',
        );
      case TozPullBack _:
        parts.add(
          'Rakibin kenardaki kahramanını sahaya geri çeker; saha doluysa en son sürülen yedeğe döner',
        );
      case TozTransfuse x:
        parts.add(
          'Maks canının %${(x.give * 100).round()}\'ini seçilen dosta verir, dost ${x.ratio}× iyileşir (canı %${(x.minHp * 100).round()} altındaysa olmaz)',
        );
      case TozTeamReflect r:
        parts.add(
          'Rakibin ${r.enemySira} sırası boyunca tüm dostlar vuruşun %${(r.percent * 100).round()}\'ini yansıtır',
        );
      case TozDevour d:
        parts.add(
          'Seçilen düşmanın olumlu etkilerini yutar, ×${d.multiplier} vurur',
        );
      case TozEclipse e:
        parts.add(
          'Rakibin ${e.enemySira} sırası boyunca düşman saldırıları %${(e.missChance * 100).round()} ıskalar',
        );
      case TozCounter c:
        parts.add(
          'Rakibin ${c.enemySira} sırası boyunca dostları vurana ×${c.multiplier} karşı vuruş',
        );
      case TozCarry c:
        parts.add(
          'Seçilen dostu taşır: olumsuz etkiler silinir, %${(c.heal * 100).round()} şifa, rakibin ${c.enemySira} sırası hedef alınamaz',
        );
      case TozArmorBreak a:
        parts.add(
          'Hedefin savunması ${a.sira} sıra %${(a.percent * 100).round()} düşer',
        );
      case TozRegen r:
        parts.add(
          'Tüm dostlar ${r.sira} sıra başında %${(r.percent * 100).round()} iyileşir',
        );
      case TozDrain d:
        parts.add(
          'Düşmandan maks canının %${(d.percent * 100).round()}\'ini söker, en zayıf dosta verir',
        );
      case TozExhaust x:
        parts.add(
          'Düşmanın Töz beklemeleri +${x.cooldownAdd}, ${x.sira} sıra saldırısı −%${(x.attackDown * 100).round()}',
        );
      case TozLasso l:
        parts.add(
          'Düşman ${l.sira} sıra yalnız kullananı hedefleyebilir (sahadayken)',
        );
      case TozAreaWeaken w:
        parts.add(
          'Tüm düşmanların saldırısı ${w.sira} sıra −%${(w.attackDown * 100).round()}',
        );
      case TozHold h:
        parts.add('Hedef ${h.sira} sıra kenara çekilemez, takas edilemez');
      case TozPackAttack p:
        parts.add(
          'Tüm dostlar hedefe ×${p.multiplier} vurur (saldırı hakkı harcanmaz)',
        );
      case TozConfuse _:
        parts.add(
          'Düşmanın sonraki sırasındaki ilk saldırısı rastgele bir dostuna gider',
        );
      case TozMultiHit h:
        parts.add('Düşmana art arda ${h.hits} kez ×${h.multiplier} hasar');
      case TozPoison p:
        parts.add(
          'Düşman ${p.sira} sıra boyunca her sırası başında canının %${(p.percent * 100).round()}\'i kadar ${isBurn(StatusKind.poison, t.id) ? 'yanık' : 'zehir'} hasarı alır',
        );
      case TozAllyHeal h:
        parts.add('Seçilen dost %${(h.percent * 100).round()} iyileşir');
      case TozAllyGuard g:
        parts.add(
          'Seçilen dosta rakibin ${g.enemySira} sırası boyunca hasar −%${(g.reduction * 100).round()}',
        );
      case TozAreaDamage d:
        parts.add('Tüm düşmanlara ×${d.multiplier} hasar');
      case TozTeamGuard g:
        parts.add(
          'Rakibin ${g.enemySira} sırası boyunca dostlara gelen hasar −%${(g.reduction * 100).round()}',
        );
      case TozCoverAllies c:
        parts.add(
          'Rakibin ${c.enemySira} sırası boyunca dostlara gelen hasarın '
          '%${(c.share * 100).round()}\'ini üstlenir, savunması +%${(c.defenseBonus * 100).round()}',
        );
      case TozSelfGuard g:
        parts.add(
          'Rakibin ${g.enemySira} sırası boyunca alınan hasar '
          '−%${(g.reduction * 100).round()}, vurana %${(g.reflect * 100).round()} yansır'
          '${g.taunt ? ', düşman yalnız onu hedefleyebilir' : ''}',
        );
    }
  }
  return parts.join(', ');
}

/// Engelleyen etki kaynağının adı (Töz ya da mucize).
String sourceName(String source) {
  for (final m in MiracleId.values) {
    if (m.name == source) return miracleName(m);
  }
  return tozName(source);
}

String rejectionText(Rejection r) => switch (r.code) {
  RejectionCode.battleOver => tx('Savaş bitti.', 'The battle is over.'),
  RejectionCode.notYourTurn => tx('Sıra sende değil.', 'It is not your turn.'),
  RejectionCode.unknownUnit => tx('Kahraman bulunamadı.', 'Hero not found.'),
  RejectionCode.notOnField => tx(
    'Kahraman sahada değil.',
    'The hero is not on the field.',
  ),
  RejectionCode.notOnBench => tx(
    'Kahraman yedekte değil.',
    'The hero is not on the bench.',
  ),
  RejectionCode.slotOccupied => tx('Yuva dolu.', 'The slot is taken.'),
  RejectionCode.invalidSlot => tx('Geçersiz yuva.', 'Invalid slot.'),
  RejectionCode.alreadyActed => tx(
    'Bu kahraman bu sıra saldırdı.',
    'This hero already attacked this turn.',
  ),
  RejectionCode.justDeployed => tx(
    'Ağırkanlı: Yer kahramanı sahaya sürüldüğü sıra saldıramaz.',
    'Slow-blooded: an Earth hero cannot attack on the turn it is deployed.',
  ),
  RejectionCode.invalidTarget => tx('Geçersiz hedef.', 'Invalid target.'),
  RejectionCode.resting => tx(
    'Kenara çekilen kahraman dinleniyor, henüz sahaya dönemez.',
    'The withdrawn hero is resting and cannot return to the field yet.',
  ),
  RejectionCode.withdrawLimit => tx(
    'Bu sırada zaten bir kahraman kenara çekildi.',
    'A hero was already withdrawn this turn.',
  ),
  RejectionCode.retreatPending => tx(
    'Çekilme isteği cevap bekliyor.',
    'The retreat request is awaiting an answer.',
  ),
  RejectionCode.noRetreatToAnswer => tx(
    'Cevaplanacak çekilme isteği yok.',
    'There is no retreat request to answer.',
  ),
  RejectionCode.mustTargetTaunt => tx(
    'Önce düşmanı üstüne çeken kahramanı hedeflemelisin.',
    'You must first target the hero that is drawing your attacks.',
  ),
  RejectionCode.notEnoughKut => tx('Yeterli Kut yok.', 'Not enough Kut.'),
  RejectionCode.tacticsOff => tx(
    'Bu hamle bu savaşta kullanılamaz.',
    'This move cannot be used in this battle.',
  ),
  RejectionCode.onCooldown => tx(
    'Töz bekleme süresinde.',
    'The Töz is on cooldown.',
  ),
  RejectionCode.tozNotUnlocked => tx(
    'Bu Töz için kahramanın o kademeye sahip olması gerek.',
    'The hero must have reached that tier for this Töz.',
  ),
  RejectionCode.maxTier => tx(
    'Daha fazla evrimleşemez.',
    'It cannot evolve further.',
  ),
  RejectionCode.miracleUnavailable => tx(
    'Bu mucize kullanılamaz.',
    'This miracle cannot be used.',
  ),
  RejectionCode.miracleAlreadyUsed => tx(
    'Bu mucize bu savaşta kullanıldı.',
    'This miracle was already used in this battle.',
  ),
  RejectionCode.miracleLocked => tx(
    'Bu mucizenin vakti henüz gelmedi.',
    'The time for this miracle has not come yet.',
  ),
  RejectionCode.needsTwoEnemies => tx(
    'Rakip sahada en az iki kahraman olmalı.',
    'The rival needs at least two heroes on the field.',
  ),
  RejectionCode.needsAnotherAlly => tx(
    'Sahada başka bir dost olmalı.',
    'There must be another ally on the field.',
  ),
  RejectionCode.hpTooLow => tx(
    'Canı bu Töz için çok düşük.',
    'Its health is too low for this Töz.',
  ),
  RejectionCode.wouldEmptyField => tx(
    'Saha boş kalamaz.',
    'The field cannot be left empty.',
  ),
  RejectionCode.locked => tx(
    'Engellendi: ${r.source == null ? 'rakibin etkisi' : sourceName(r.source!)}',
    'Blocked: ${r.source == null ? 'rival\'s effect' : sourceName(r.source!)}',
  ),
};

/// Kahramanın uygulama dilindeki adı (İngilizcede ARB adı: Grey Wolf...).
String heroDisplayName(String id) {
  if (id == 'erlik') return tx('Erlik', 'Erlik Khan');
  final h = heroById[id];
  if (h == null) return id;
  return appIsTurkish ? h.name : HeroEntry(h).name(appL);
}

String unitName(BattleState s, String id) {
  final u = s.unitById(id);
  if (u == null) return id;
  final name = heroDisplayName(u.def.id);
  return tx(
    '$name (${u.side == arenaMe ? 'sen' : 'rakip'})',
    '$name (${u.side == arenaMe ? 'you' : 'rival'})',
  );
}

/// Halkada tutturulan kritik çarpanı: " ×2,3"; halkasız kritikte boş.
String critTimes(int? percent) => percent == null
    ? ''
    : ' ×${(percent / 100).toStringAsFixed(1).replaceAll('.', tx(',', '.'))}';

String? eventText(BattleState s, BattleEvent e) => switch (e) {
  SiraStarted(:final side, :final sira, :final round) => tx(
    '— Tur $round, sıra $sira: ${side == arenaMe ? 'Sen' : 'Rakip'} —',
    '— Round $round, turn $sira: ${side == arenaMe ? 'You' : 'Rival'} —',
  ),
  DamageDealt d =>
    d.miss
        ? tx(
            '${unitName(s, d.sourceId)} ıskaladı',
            '${unitName(s, d.sourceId)} missed',
          )
        : tx(
            '${unitName(s, d.sourceId)} › ${unitName(s, d.targetId)}: '
                '${kamNum(d.amount)}${d.crit ? ' KRİTİK${critTimes(d.critPercent)}' : ''}'
                '${d.redirected ? ' (öfke körlüğü, dostuna!)' : ''}'
                '${d.cause == null ? '' : ' [${sourceName(d.cause!)}]'}',
            '${unitName(s, d.sourceId)} › ${unitName(s, d.targetId)}: '
                '${kamNum(d.amount)}${d.crit ? ' CRIT${critTimes(d.critPercent)}' : ''}'
                '${d.redirected ? ' (blind rage, hit an ally!)' : ''}'
                '${d.cause == null ? '' : ' [${sourceName(d.cause!)}]'}',
          ),
  UnitDied u => tx(
    '${unitName(s, u.unitId)} ${u.sacrificed ? 'kurban edildi' : 'öldü'}',
    '${unitName(s, u.unitId)} ${u.sacrificed ? 'was sacrificed' : 'died'}',
  ),
  UnitHealed h => tx(
    '${unitName(s, h.unitId)} +${kamNum(h.amount)} can',
    '${unitName(s, h.unitId)} +${kamNum(h.amount)} health',
  ),
  HpLost h => tx(
    '${unitName(s, h.unitId)} −${kamNum(h.amount)} can (${sourceName(h.cause)})',
    '${unitName(s, h.unitId)} −${kamNum(h.amount)} health (${sourceName(h.cause)})',
  ),
  KutChanged k when k.delta > 1 => tx(
    '${k.side == arenaMe ? 'Sen' : 'Rakip'} +${k.delta} Kut',
    '${k.side == arenaMe ? 'You' : 'Rival'} +${k.delta} Kut',
  ),
  KutChanged _ => null,
  UnitEvolved u => tx(
    '${unitName(s, u.unitId)} evrimleşti: ${tierRoman[u.tier - 1]}. kademe',
    '${unitName(s, u.unitId)} evolved: tier ${tierRoman[u.tier - 1]}',
  ),
  UnitDeployed u => tx(
    '${unitName(s, u.unitId)} sahaya sürüldü',
    '${unitName(s, u.unitId)} was deployed',
  ),
  UnitWithdrawn u => tx(
    '${unitName(s, u.unitId)} kenara çekildi',
    '${unitName(s, u.unitId)} was withdrawn',
  ),
  TozUsed t => '${unitName(s, t.unitId)} Töz: ${tozName(t.tozId)}',
  MiracleCast m => tx(
    '${m.side == arenaMe ? 'Sen' : 'Rakip'} mucize: ${miracleName(m.miracle)}'
        '${m.wasSealed ? ' — Toprak Mührü\'ne çarptı, boşa düştü!' : ''}',
    '${m.side == arenaMe ? 'You' : 'Rival'} miracle: ${miracleName(m.miracle)}'
        '${m.wasSealed ? ' — hit the Earth Seal and was wasted!' : ''}',
  ),
  StatusApplied st => switch (st.kind) {
    StatusKind.attackBuff => tx(
      '${unitName(s, st.unitId)} saldırı artışı',
      '${unitName(s, st.unitId)} attack up',
    ),
    StatusKind.damageReduction => tx(
      '${unitName(s, st.unitId)} hasar azaltma',
      '${unitName(s, st.unitId)} damage reduction',
    ),
    StatusKind.rooted => tx(
      '${unitName(s, st.unitId)} köke bağlandı',
      '${unitName(s, st.unitId)} is rooted',
    ),
    StatusKind.taunt => tx(
      '${unitName(s, st.unitId)} düşmanı üstüne çekti',
      '${unitName(s, st.unitId)} draws enemy attacks',
    ),
    StatusKind.reflect => tx(
      '${unitName(s, st.unitId)} hasar yansıtıyor',
      '${unitName(s, st.unitId)} reflects damage',
    ),
    StatusKind.cover => tx(
      '${unitName(s, st.unitId)} dostlarını sırtlandı',
      '${unitName(s, st.unitId)} shields its allies',
    ),
    StatusKind.defenseBuff => tx(
      '${unitName(s, st.unitId)} savunma artışı',
      '${unitName(s, st.unitId)} defense up',
    ),
    StatusKind.poison when isBurn(st.kind, st.source) => tx(
      '${unitName(s, st.unitId)} alev aldı',
      '${unitName(s, st.unitId)} is burning',
    ),
    StatusKind.poison => tx(
      '${unitName(s, st.unitId)} zehirlendi',
      '${unitName(s, st.unitId)} is poisoned',
    ),
    StatusKind.confused => tx(
      '${unitName(s, st.unitId)} yolunu şaşırdı',
      '${unitName(s, st.unitId)} lost its way',
    ),
    StatusKind.marked => tx(
      '${unitName(s, st.unitId)} av izine düştü',
      '${unitName(s, st.unitId)} is marked as prey',
    ),
    StatusKind.untargetable => tx(
      '${unitName(s, st.unitId)} göğe yükseldi',
      '${unitName(s, st.unitId)} rose into the sky',
    ),
    StatusKind.empowered => tx(
      '${unitName(s, st.unitId)} güçlendi',
      '${unitName(s, st.unitId)} is empowered',
    ),
    StatusKind.deathWard => tx(
      '${unitName(s, st.unitId)} korunuyor',
      '${unitName(s, st.unitId)} is warded',
    ),
    StatusKind.curseAura => tx(
      '${unitName(s, st.unitId)} Kırk Gün lanetini taşıyor',
      '${unitName(s, st.unitId)} carries the Forty Days curse',
    ),
    StatusKind.cursed => tx(
      '${unitName(s, st.unitId)} lanetlendi',
      '${unitName(s, st.unitId)} is cursed',
    ),
    StatusKind.shadowed => tx(
      'Devlet Gölgesi ${unitName(s, st.unitId)} üstüne düştü',
      'The Shadow of Fortune fell on ${unitName(s, st.unitId)}',
    ),
    StatusKind.sureCrit => tx(
      '${unitName(s, st.unitId)} bahtlı: kesin kritik',
      '${unitName(s, st.unitId)} is blessed: sure critical',
    ),
    StatusKind.defenseDown => tx(
      '${unitName(s, st.unitId)} savunması kırıldı',
      '${unitName(s, st.unitId)} defense broken',
    ),
    StatusKind.regen => tx(
      '${unitName(s, st.unitId)} ay ışığında',
      '${unitName(s, st.unitId)} is in the moonlight',
    ),
    StatusKind.held => tx(
      '${unitName(s, st.unitId)} dişe geçirildi',
      '${unitName(s, st.unitId)} is caught in the jaws',
    ),
    StatusKind.lassoed => tx(
      '${unitName(s, st.unitId)} kuruklandı',
      '${unitName(s, st.unitId)} is lassoed',
    ),
    StatusKind.counter => tx(
      '${unitName(s, st.unitId)} başlarını uzattı',
      '${unitName(s, st.unitId)} stretched out its heads',
    ),
    StatusKind.blinded => tx(
      '${unitName(s, st.unitId)} karanlıkta kaldı',
      '${unitName(s, st.unitId)} is left in the dark',
    ),
  },
  SideEffectApplied se =>
    '${se.side == arenaMe ? tx('Sen', 'You') : tx('Rakip', 'Rival')}: ${switch (se.kind) {
      SideEffectKind.tozLock => tx('Töz kilitlendi', 'Töz locked'),
      SideEffectKind.sealed => tx('mühürlendi', 'sealed'),
    }} (${sourceName(se.source)})',
  BuffsWiped b => tx(
    '${b.side == arenaMe ? 'Senin' : 'Rakibin'} geçici etkileri silindi, pasifler söndü',
    '${b.side == arenaMe ? 'Your' : 'The rival\'s'} temporary effects were wiped, passives went dark',
  ),
  SideRewound r => tx(
    '${r.side == arenaMe ? 'Senin' : 'Rakibin'} takımın sıra ${r.toSira}\'e geri sarıldı',
    '${r.side == arenaMe ? 'Your' : 'The rival\'s'} team was rewound to turn ${r.toSira}',
  ),
  ContributionEarned() => null,
  RuleTriggered() => switch (cueFor(s, e)) {
    final c? => '${c.title}: ${c.body}',
    null => null,
  },
  ScenarioFired f => f.dialogue == null ? null : scenarioLine(f.dialogue!),
  BossTelegraph t => bossWarning(s, t),
  HeavyPrepared h => tx(
    '${unitName(s, h.unitId)} ağır darbe hazırlıyor, hedefi '
        '${unitName(s, h.targetId)} (bozmak için ${kamNum(h.need)} hasar)',
    '${unitName(s, h.unitId)} readies a heavy blow at '
        '${unitName(s, h.targetId)} (${kamNum(h.need)} damage breaks it)',
  ),
  HeavyBroken h => tx(
    '${unitName(s, h.unitId)}: ağır darbesi bozuldu',
    '${unitName(s, h.unitId)}: its heavy blow was broken',
  ),
  RetreatRequested r => tx(
    '${r.side == arenaMe ? 'Sen' : 'Rakip'} kılıcını indirdi, çekilmek istiyor',
    '${r.side == arenaMe ? 'You' : 'The rival'} lowered the sword and wants to retreat',
  ),
  UnitDisobeyed d => tx(
    '${unitName(s, d.unitId)} emri dinlemedi (uyumu düşük), saldırı boşa gitti',
    '${unitName(s, d.unitId)} disobeyed (low harmony), the attack was wasted',
  ),
  RetreatDenied(:final side, keptUnitId: final kept?) => tx(
    '${side == arenaMe ? 'Sen' : 'Rakip'} töreye aykırı saldırdı, '
        'töre cezalandırdı: yalnız ${unitName(s, kept)} kaldı, %3 canla',
    '${side == arenaMe ? 'You' : 'The rival'} attacked against the töre, '
        'and the töre punished it: only ${unitName(s, kept)} remains, at 3% health',
  ),
  RetreatDenied(:final side, exempt: true) => tx(
    '${side == arenaMe ? 'Sen' : 'Rakip'} çekilene izin vermedi; '
        'son 24 saatte onu bağışladığı için töre ses çıkarmadı, savaş sürüyor',
    '${side == arenaMe ? 'You' : 'The rival'} refused the retreat; '
        'having spared them in the last 24 hours, the töre stayed silent and the battle goes on',
  ),
  RetreatDenied r => tx(
    '${r.side == arenaMe ? 'Sen' : 'Rakip'} töreye aykırı saldırdı; '
        'töre göz yumdu, savaş sürüyor',
    '${r.side == arenaMe ? 'You' : 'The rival'} attacked against the töre; '
        'the töre looked away and the battle goes on',
  ),
  BattleEnded b => outcomeText(b.outcome),
};

String outcomeText(BattleOutcome o) {
  final who = o.winner == null
      ? tx('Berabere', 'Draw')
      : (o.winner == arenaMe
            ? tx('Kazandın!', 'You won!')
            : tx('Kaybettin', 'You lost'));
  final why = switch (o.reason) {
    OutcomeReason.fieldCleared => tx('saha boşaldı', 'field cleared'),
    OutcomeReason.roundLimit => tx(
      '${Rules.maxRounds} tur doldu, can yüzdeleri',
      '${Rules.maxRounds} rounds passed, health percentages',
    ),
    OutcomeReason.timeout => tx('süre', 'time'),
    // Hikaye savaşı sözüyle biter; sebep yazılırsa hak edilmemiş görünür.
    OutcomeReason.scenario => null,
    OutcomeReason.retreated => tx('savaştan çekilme', 'retreat'),
  };
  return why == null ? who : '$who ($why)';
}

/// Boss yeteneği bir sonraki sırada geliyor (rakip ekranında uyarı).
String bossWarning(BattleState s, BossTelegraph t) {
  final name = heroDisplayName(s.unitById(t.unitId)?.def.id ?? t.unitId);
  return switch (t.skillId) {
    'karaKazan' => tx(
      '$name kara kazanı kaynatıyor...',
      '$name is boiling the black cauldron...',
    ),
    _ => tx(
      '$name ${tozName(t.skillId)} hazırlıyor...',
      '$name is preparing ${tozName(t.skillId)}...',
    ),
  };
}

/// Sunucudaki senaryo sözlerinin (Türkçe) uygulama dilindeki karşılığı.
String scenarioLine(String tr) => appIsTurkish
    ? tr
    : switch (tr) {
        'Gökten bir ok indi' => 'An arrow fell from the sky',
        'Erlik geri çekildi' => 'Erlik withdrew',
        'Şahmeran kuyruğunu savurdu; kimse onun karşısında ayakta duramadı' =>
          'Shahmaran swung her tail; no one could stand against her',
        'Sürüdeki itbarak kuyruğunu kıstırıp karanlığa kaçtı; yaralı olan '
            'yere yattı, boynunu uzattı' =>
          'One itbarak tucked its tail and fled into the dark; the wounded '
              'one lay down and bared its neck',
        'Hüma düştü' => 'Hüma has fallen',
        'Abra pınarın dibine çekilir' =>
          'Abra sinks to the bottom of the spring',
        'Şahmeran yere yığıldı' => 'Shahmaran collapsed',
        'Aybüke: Yanıyorum!' => 'Aybüke: I\'m burning!',
        'Aybüke: Bırak beni!' => 'Aybüke: Let me go!',
        'Tarkan\'ın son darbesi ıskaladı; dağ çöktü' =>
          'Tarkan\'s final blow missed; the mountain fell',
        'Delikanlının Kut\'u tam uyandı' => 'The young man\'s Kut fully awoke',
        'Dağ iyesi düştü, sınır kalmadı' =>
          'Mountain Spirit fell; the border is gone',
        'Bayanay yayını indirir' => 'Bayanay lowers her bow',
        'Tulpar yarın kıyısında durur' =>
          'Tulpar stops at the edge of the cliff',
        'Talay Han elini indirir, dalga çekilir' =>
          'Talay Khan lowers his hand and the wave draws back',
        'Yankı ormanda dağılır' => 'The echo fades into the forest',
        'Yutpa yuttuğu suyu tutamaz' =>
          'Yutpa can no longer hold the water it swallowed',
        'Kardeş kuyruğunu kıstırıp karanlığa kaçtı' =>
          'The brother tucked his tail and fled into the dark',
        'Köz hâlâ sıcak: Merküt Semruk\'a yaklaşamıyor' =>
          'The ember is still hot: Merküt cannot get near Semruk',
        'Semruk\'un közü söndü' => 'Semruk\'s ember has gone out',
        'Merküt dala geri çekilir' => 'Merküt draws back to the branch',
        'Tepegöz düştü' => 'Tepegöz has fallen',
        'Dağ iyesi düştü' => 'Mountain Spirit has fallen',
        'Kalan itbaraklar ormana kaçar' =>
          'The last itbaraks flee into the forest',
        'Yelbeğen karın altında kaldı' => 'Yelbegen is buried under the snow',
        'Merküt düştü' => 'Merküt has fallen',
        'Yutpa\'nın içindeki ateş sönmüyor' =>
          'The fire inside Yutpa will not go out',
        'İki atın da örgüsü çözüldü' => 'Both horses are free of their braids',
        'Bir atın örgüsü çözüldü, savaşı bıraktı' =>
          'One horse is free of its braids and leaves the fight',
        'Kambar düştü, kemend çözüldü' =>
          'Kambar has fallen and the lasso came loose',
        'Yelbeğen göle doğru geriler' => 'Yelbegen backs away toward the lake',
        'Talay Han düştü' => 'Talay Khan has fallen',
        'Kısrak yorulur, kıyıya yığılır' =>
          'The mare tires and sinks down on the shore',
        'Yaşlı arçura gülmekten yere oturdu' =>
          'The old archura sat down laughing',
        'Bekçi kalkanını bırakıp kaçtı' =>
          'The guard dropped his shield and fled',
        'Kör ejder karanlığa çekildi' =>
          'The blind dragon withdrew into the dark',
        'Yangın geri çekilir' => 'The fire draws back',
        'Tulpar düştü' => 'Tulpar has fallen',
        'Pehlivan soluk soluğa yere oturdu' => 'The champion sat down, gasping',
        'Ejder yarıldı, yağmur boşaldı' =>
          'The dragon split open and the rain poured out',
        'Tepegöz düştü, mağaranın ağzı açıldı' =>
          'Tepegöz has fallen; the mouth of the cave is open',
        'Boran devi kara dağıldı' => 'The Blizzard Giant crumbled into snow',
        'Dağ Hanı çöktü' => 'Dağ Hanı has given way',
        'Son baş da kapandı' => 'The last head has closed its eyes',
        'Al Karısı düştü, ciğer suya değdi' =>
          'Al Karısı has fallen; the liver touched the water',
        'Son muska da koptu' => 'The last charm has come off',
        'Muskalar parlıyor: aygır sert vuruyor, az yaralanıyor' =>
          'The charms flare: the stallion strikes harder and is hurt less',
        'Devin feneri kuma düştü' => 'The giant\'s lantern fell on the sand',
        'Gömleğin içindeki deniz boşaldı' =>
          'The sea inside the skin has drained away',
        'Dağın kabuğu yarıldı' => 'The mountain\'s shell has split',
        'Demir yerinden çıktı, dev duruldu' =>
          'The iron came loose; the giant grew calm',
        'Şahmeran düştü' => 'Shahmaran has fallen',
        'Kurt düştü' => 'The wolf has fallen',
        'Yelbeğen\'in son başı da düştü' => 'Yelbegen\'s last head has fallen',
        'Boyalı göz aktı, sahte dev küçülüyor' =>
          'The painted eye has run; the false giant is shrinking',
        'Kardeş sırtüstü yıkıldı' => 'The brother is down on its back',
        'Yutpa düştü, ışık boğazında kaldı' =>
          'Yutpa has fallen with the light still in its throat',
        'Ay doldu, Yutpa ışıktan kaçınır' =>
          'The moon is full; Yutpa shrinks from the light',
        'Yalçuk düştü, ay karardı' => 'Yalchuk has fallen; the moon goes dark',
        'Yelbeğen obadan uzaklaşır' => 'Yelbegen moves away from the camp',
        'Al Karısı düştü, kesilen başlar yeniden bitiyor' =>
          'Al Karısı has fallen; the severed heads are growing back',
        _ => tr,
      };
