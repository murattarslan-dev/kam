/// Test ekranının Türkçe etiketleri.
library;

import 'package:flutter/material.dart';
import 'package:kam_engine/kam_engine.dart';

import '../app/theme.dart';
import 'heroes.dart';
import 'arena/arena_fx.dart' show arenaMe;

String teamName(Team t) => switch (t) {
  Team.gok => 'Gök',
  Team.yer => 'Yer',
  Team.yeralti => 'Yeraltı',
};

Color teamColor(Team t) => switch (t) {
  Team.gok => const Color(0xFF4A90C2),
  Team.yer => const Color(0xFF8DA24A),
  Team.yeralti => const Color(0xFFC0392B),
};

String elementName(HeroElement e) => switch (e) {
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

String roleName(Role r) => switch (r) {
  Role.onder => 'Önder',
  Role.vurucu => 'Vurucu',
  Role.kalkan => 'Kalkan',
  Role.yardimci => 'Yardımcı',
};

const tierRoman = ['I', 'II', 'III'];

String miracleName(MiracleId m) => switch (m) {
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

String miracleDesc(MiracleId m) => switch (m) {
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

String tozName(String id) => switch (id) {
  'gear_toprak_sesi' => 'Toprağın Sesi',
  'gear_gok_oku' => 'Gök Oku',
  'gear_kara_su' => 'Kara Su',
  'uluma' => 'Uluma',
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

String tozDesc(TozDef t) {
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
          'Düşman ${p.sira} sıra boyunca her sırası başında canının %${(p.percent * 100).round()}\'i kadar zehir hasarı alır',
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
  RejectionCode.battleOver => 'Savaş bitti.',
  RejectionCode.notYourTurn => 'Sıra sende değil.',
  RejectionCode.unknownUnit => 'Kahraman bulunamadı.',
  RejectionCode.notOnField => 'Kahraman sahada değil.',
  RejectionCode.notOnBench => 'Kahraman yedekte değil.',
  RejectionCode.slotOccupied => 'Yuva dolu.',
  RejectionCode.invalidSlot => 'Geçersiz yuva.',
  RejectionCode.alreadyActed => 'Bu kahraman bu sıra saldırdı.',
  RejectionCode.justDeployed =>
    'Ağırkanlı: Yer kahramanı sahaya sürüldüğü sıra saldıramaz.',
  RejectionCode.invalidTarget => 'Geçersiz hedef.',
  RejectionCode.resting =>
    'Kenara çekilen kahraman dinleniyor, henüz sahaya dönemez.',
  RejectionCode.withdrawLimit => 'Bu sırada zaten bir kahraman kenara çekildi.',
  RejectionCode.retreatPending => 'Çekilme isteği cevap bekliyor.',
  RejectionCode.noRetreatToAnswer => 'Cevaplanacak çekilme isteği yok.',
  RejectionCode.mustTargetTaunt =>
    'Önce düşmanı üstüne çeken kahramanı hedeflemelisin.',
  RejectionCode.notEnoughKut => 'Yeterli Kut yok.',
  RejectionCode.onCooldown => 'Töz bekleme süresinde.',
  RejectionCode.tozNotUnlocked =>
    'Bu Töz için kahramanın o kademeye sahip olması gerek.',
  RejectionCode.maxTier => 'Daha fazla evrimleşemez.',
  RejectionCode.miracleUnavailable => 'Bu mucize kullanılamaz.',
  RejectionCode.miracleAlreadyUsed => 'Bu mucize bu savaşta kullanıldı.',
  RejectionCode.miracleLocked => 'Bu mucizenin vakti henüz gelmedi.',
  RejectionCode.needsTwoEnemies => 'Rakip sahada en az iki kahraman olmalı.',
  RejectionCode.needsAnotherAlly => 'Sahada başka bir dost olmalı.',
  RejectionCode.hpTooLow => 'Canı bu Töz için çok düşük.',
  RejectionCode.wouldEmptyField => 'Saha boş kalamaz.',
  RejectionCode.locked =>
    'Engellendi: ${r.source == null ? 'rakibin etkisi' : sourceName(r.source!)}',
};

String unitName(BattleState s, String id) {
  final u = s.unitById(id);
  if (u == null) return id;
  final name = heroById[u.def.id]?.name ?? u.def.id;
  return '$name (${u.side == arenaMe ? 'sen' : 'rakip'})';
}

String? eventText(BattleState s, BattleEvent e) => switch (e) {
  SiraStarted(:final side, :final sira, :final round) =>
    '— Tur $round, sıra $sira: ${side == arenaMe ? 'Sen' : 'Rakip'} —',
  DamageDealt d =>
    d.miss
        ? '${unitName(s, d.sourceId)} ıskaladı'
        : '${unitName(s, d.sourceId)} › ${unitName(s, d.targetId)}: '
              '${kamNum(d.amount)}${d.crit ? ' KRİTİK' : ''}'
              '${d.redirected ? ' (öfke körlüğü, dostuna!)' : ''}'
              '${d.cause == null ? '' : ' [${sourceName(d.cause!)}]'}',
  UnitDied u =>
    '${unitName(s, u.unitId)} ${u.sacrificed ? 'kurban edildi' : 'öldü'}',
  UnitHealed h => '${unitName(s, h.unitId)} +${kamNum(h.amount)} can',
  HpLost h =>
    '${unitName(s, h.unitId)} −${kamNum(h.amount)} can (${sourceName(h.cause)})',
  KutChanged k when k.delta > 1 =>
    '${k.side == arenaMe ? 'Sen' : 'Rakip'} +${k.delta} Kut',
  KutChanged _ => null,
  UnitEvolved u =>
    '${unitName(s, u.unitId)} evrimleşti: ${tierRoman[u.tier - 1]}. kademe',
  UnitDeployed u => '${unitName(s, u.unitId)} sahaya sürüldü',
  UnitWithdrawn u => '${unitName(s, u.unitId)} kenara çekildi',
  TozUsed t => '${unitName(s, t.unitId)} Töz: ${tozName(t.tozId)}',
  MiracleCast m =>
    '${m.side == arenaMe ? 'Sen' : 'Rakip'} mucize: ${miracleName(m.miracle)}'
        '${m.wasSealed ? ' — Toprak Mührü\'ne çarptı, boşa düştü!' : ''}',
  StatusApplied st => switch (st.kind) {
    StatusKind.attackBuff => '${unitName(s, st.unitId)} saldırı artışı',
    StatusKind.damageReduction => '${unitName(s, st.unitId)} hasar azaltma',
    StatusKind.rooted => '${unitName(s, st.unitId)} köke bağlandı',
    StatusKind.taunt => '${unitName(s, st.unitId)} düşmanı üstüne çekti',
    StatusKind.reflect => '${unitName(s, st.unitId)} hasar yansıtıyor',
    StatusKind.cover => '${unitName(s, st.unitId)} dostlarını sırtlandı',
    StatusKind.defenseBuff => '${unitName(s, st.unitId)} savunma artışı',
    StatusKind.poison => '${unitName(s, st.unitId)} zehirlendi',
    StatusKind.confused => '${unitName(s, st.unitId)} yolunu şaşırdı',
    StatusKind.marked => '${unitName(s, st.unitId)} av izine düştü',
    StatusKind.untargetable => '${unitName(s, st.unitId)} göğe yükseldi',
    StatusKind.empowered => '${unitName(s, st.unitId)} güçlendi',
    StatusKind.deathWard => '${unitName(s, st.unitId)} korunuyor',
    StatusKind.curseAura =>
      '${unitName(s, st.unitId)} Kırk Gün lanetini taşıyor',
    StatusKind.cursed => '${unitName(s, st.unitId)} lanetlendi',
    StatusKind.shadowed =>
      'Devlet Gölgesi ${unitName(s, st.unitId)} üstüne düştü',
    StatusKind.sureCrit => '${unitName(s, st.unitId)} bahtlı: kesin kritik',
    StatusKind.defenseDown => '${unitName(s, st.unitId)} savunması kırıldı',
    StatusKind.regen => '${unitName(s, st.unitId)} ay ışığında',
    StatusKind.held => '${unitName(s, st.unitId)} dişe geçirildi',
    StatusKind.lassoed => '${unitName(s, st.unitId)} kuruklandı',
    StatusKind.counter => '${unitName(s, st.unitId)} başlarını uzattı',
    StatusKind.blinded => '${unitName(s, st.unitId)} karanlıkta kaldı',
  },
  SideEffectApplied se =>
    '${se.side == arenaMe ? 'Sen' : 'Rakip'}: ${switch (se.kind) {
      SideEffectKind.tozLock => 'Töz kilitlendi',
      SideEffectKind.sealed => 'mühürlendi',
    }} (${sourceName(se.source)})',
  BuffsWiped b =>
    '${b.side == arenaMe ? 'Senin' : 'Rakibin'} geçici etkileri silindi, pasifler söndü',
  SideRewound r =>
    '${r.side == arenaMe ? 'Senin' : 'Rakibin'} takımın sıra ${r.toSira}\'e geri sarıldı',
  ContributionEarned() => null,
  ScenarioFired f => f.dialogue,
  RetreatRequested r =>
    '${r.side == arenaMe ? 'Sen' : 'Rakip'} kılıcını indirdi, çekilmek istiyor',
  UnitDisobeyed d =>
    '${unitName(s, d.unitId)} emri dinlemedi (uyumu düşük), saldırı boşa gitti',
  RetreatDenied(:final side, keptUnitId: final kept?) =>
    '${side == arenaMe ? 'Sen' : 'Rakip'} töreye aykırı saldırdı, '
        'töre cezalandırdı: yalnız ${unitName(s, kept)} kaldı, %3 canla',
  RetreatDenied(:final side, exempt: true) =>
    '${side == arenaMe ? 'Sen' : 'Rakip'} çekilene izin vermedi; '
        'son 24 saatte onu bağışladığı için töre ses çıkarmadı, savaş sürüyor',
  RetreatDenied r =>
    '${r.side == arenaMe ? 'Sen' : 'Rakip'} töreye aykırı saldırdı; '
        'töre bu sefer göz yumdu, savaş sürüyor',
  BattleEnded b => outcomeText(b.outcome),
};

String outcomeText(BattleOutcome o) {
  final who = o.winner == null
      ? 'Berabere'
      : (o.winner == arenaMe ? 'Kazandın!' : 'Kaybettin');
  final why = switch (o.reason) {
    OutcomeReason.fieldCleared => 'saha boşaldı',
    OutcomeReason.roundLimit => '${Rules.maxRounds} tur doldu, can yüzdeleri',
    OutcomeReason.timeout => 'süre',
    OutcomeReason.scenario => 'senaryo',
    OutcomeReason.retreated => 'savaştan çekilme',
  };
  return '$who ($why)';
}
