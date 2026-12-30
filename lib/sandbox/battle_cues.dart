/// Savaşta işleyen kuralların oyuncuya söylenişi (Murat 22 Ara: "savaşta
/// olan her şeyi oyuncuya söylemeliyiz"). Bütün bildirim, rozet ve hasar
/// dökümü metinleri burada; sayılar motordan gelir.
library;

import 'package:flutter/material.dart';
import 'package:kam_engine/kam_engine.dart';

import '../app/l10n/tx.dart';
import '../app/theme.dart';
import 'arena/arena_fx.dart' show arenaMe;
import 'status_info.dart';
import 'texts.dart';

/// Bildirimin ne sıklıkla tam yazılacağı.
enum CueLevel {
  /// Oyuncunun bilmesi gereken an: her seferinde tam yazılır.
  always,

  /// İlkinde tam yazılır, sonrakilerde kahramanın üstünde yalnız adı çıkar.
  label,

  /// İlkinde tam yazılır, sonrakiler yalnız günlükte.
  once,
}

/// Arenanın üstünde kısa süre görünen bildirim.
class BattleCue {
  const BattleCue({
    required this.key,
    required this.title,
    required this.body,
    required this.icon,
    required this.level,
    this.side,
    this.unitId,
  });

  /// Aynı anahtarlı bildirim savaşta bir kez tam yazılır ([CueLevel]).
  final String key;
  final String title;
  final String body;
  final IconData icon;
  final CueLevel level;

  /// Kimin yararına/kuralı: çerçeve rengi (bizim altın, rakip kızıl).
  final Side? side;

  /// Yüzü gösterilecek kahraman; takım kurallarında null.
  final String? unitId;

  bool get mine => side == arenaMe;
}

String cuePct(double v) {
  final n = (v.abs() * 100).toStringAsFixed(1).replaceAll('.0', '');
  return appIsTurkish ? '%${n.replaceAll('.', ',')}' : '$n%';
}

String ruleTitle(BattleRule r) => switch (r) {
  BattleRule.bloodFang => sourceName('disineKanDegen'),
  BattleRule.firstHit => sourceName('periYuzugu'),
  BattleRule.defenseAura => sourceName('yolcuTasi'),
  BattleRule.healLowest => sourceName('otlarinDili'),
  BattleRule.treeTall || BattleRule.barkSkin => sourceName('agacBoyu'),
  BattleRule.killReward => sourceName('avinPayi'),
  BattleRule.attackAura => sourceName('goguHabercisi'),
  BattleRule.evade => sourceName('gorunmezKanat'),
  BattleRule.critAura => sourceName('devletGolgesi'),
  BattleRule.regenLost => sourceName('derinSu'),
  BattleRule.critDampen => sourceName('dalgaYatistiran'),
  BattleRule.killStack => sourceName('doymayanAgiz'),
  BattleRule.headLost => sourceName('kesilenBas'),
  BattleRule.emberLeft || BattleRule.reborn => sourceName('kullerindenDogus'),
  BattleRule.fullMoon => sourceName('dolunay'),
  BattleRule.healCut => sourceName('alBasmasi'),
  BattleRule.packHunt => sourceName('suru'),
  BattleRule.guardLowest => sourceName('yilkiPiri'),
  BattleRule.soulHarvest => sourceName(Roster.erlik.passive!.id),
  BattleRule.tevazu => appL.virtueTevazu,
  BattleRule.agirkanli => appL.flawAgirkanli,
  BattleRule.kibir => appL.flawKibir,
  BattleRule.gozuKara => appL.virtueGozuKara,
  BattleRule.blindRage => appL.flawOfkeKorlugu,
  BattleRule.lostWay => tx('Yolunu şaşırdı', 'Lost its way'),
  BattleRule.blindMiss => tx('Karanlıkta', 'In the dark'),
  BattleRule.gearEvade => tx('Savuşturdu', 'Dodged'),
  BattleRule.deathWard => tx('Ölümden döndü', 'Back from death'),
  BattleRule.cover => tx('Araya girdi', 'Took the blow'),
  BattleRule.counter => tx('Karşı vuruş', 'Counter'),
  BattleRule.reflect => tx('Yansıma', 'Reflection'),
  BattleRule.feed => tx('Öz beslemesi', 'Essence bond'),
  BattleRule.rested => tx('Dinlendi', 'Rested'),
  BattleRule.kutInterest => tx('Kut bereketi', 'Kut bounty'),
  BattleRule.kutPower => tx('Kut gücü', 'Kut power'),
  BattleRule.kutFull => tx('Kut doldu', 'Kut is full'),
  BattleRule.miraclesOpen => tx('Mucize vakti', 'Time for miracles'),
  BattleRule.lastRounds => tx('Son turlar', 'Final rounds'),
};

IconData ruleIcon(BattleRule r) => switch (r) {
  BattleRule.bloodFang => Icons.replay,
  BattleRule.firstHit => Icons.brightness_7,
  BattleRule.defenseAura => Icons.landscape,
  BattleRule.healLowest => Icons.spa,
  BattleRule.treeTall => Icons.park,
  BattleRule.barkSkin => Icons.shield,
  BattleRule.killReward => Icons.restaurant,
  BattleRule.attackAura => Icons.campaign,
  BattleRule.evade || BattleRule.gearEvade => Icons.air,
  BattleRule.critAura => Icons.wb_twilight,
  BattleRule.regenLost => Icons.water_drop,
  BattleRule.critDampen => Icons.waves,
  BattleRule.killStack => Icons.keyboard_double_arrow_up,
  BattleRule.headLost => Icons.whatshot,
  BattleRule.emberLeft => Icons.local_fire_department,
  BattleRule.reborn => Icons.flare,
  BattleRule.fullMoon => Icons.nightlight_round,
  BattleRule.healCut => Icons.heart_broken,
  BattleRule.packHunt => Icons.groups,
  BattleRule.guardLowest => Icons.shield,
  BattleRule.soulHarvest => Icons.hourglass_bottom,
  BattleRule.tevazu => Icons.terrain,
  BattleRule.agirkanli => Icons.hourglass_top,
  BattleRule.kibir => Icons.trending_down,
  BattleRule.gozuKara => Icons.local_fire_department,
  BattleRule.blindRage => Icons.warning_amber,
  BattleRule.lostWay => Icons.help_outline,
  BattleRule.blindMiss => Icons.dark_mode,
  BattleRule.deathWard => Icons.favorite,
  BattleRule.cover => Icons.security,
  BattleRule.counter => Icons.reply_all,
  BattleRule.reflect => Icons.flip,
  BattleRule.feed => Icons.link,
  BattleRule.rested => Icons.bedtime,
  BattleRule.kutInterest ||
  BattleRule.kutPower ||
  BattleRule.kutFull => Icons.blur_on,
  BattleRule.miraclesOpen => Icons.auto_awesome,
  BattleRule.lastRounds => Icons.timer,
};

CueLevel ruleLevel(BattleRule r) => switch (r) {
  BattleRule.bloodFang ||
  BattleRule.barkSkin ||
  BattleRule.headLost ||
  BattleRule.emberLeft ||
  BattleRule.reborn ||
  BattleRule.fullMoon ||
  BattleRule.soulHarvest ||
  BattleRule.killStack ||
  BattleRule.gozuKara ||
  BattleRule.blindRage ||
  BattleRule.lostWay ||
  BattleRule.deathWard ||
  BattleRule.kutPower ||
  BattleRule.kutFull ||
  BattleRule.miraclesOpen ||
  BattleRule.lastRounds ||
  BattleRule.rested => CueLevel.always,
  BattleRule.firstHit ||
  BattleRule.healLowest ||
  BattleRule.killReward ||
  BattleRule.evade ||
  BattleRule.critAura ||
  BattleRule.regenLost ||
  BattleRule.critDampen ||
  BattleRule.packHunt ||
  BattleRule.guardLowest ||
  BattleRule.blindMiss ||
  BattleRule.gearEvade ||
  BattleRule.cover ||
  BattleRule.counter ||
  BattleRule.reflect => CueLevel.label,
  BattleRule.treeTall ||
  BattleRule.defenseAura ||
  BattleRule.attackAura ||
  BattleRule.feed ||
  BattleRule.healCut ||
  BattleRule.tevazu ||
  BattleRule.agirkanli ||
  BattleRule.kibir ||
  BattleRule.kutInterest => CueLevel.once,
};

/// Olayın cümlesi. [name] kahramanın ekrandaki adını verir.
/// [miracles]: bu turda açılan mucizelerin adları.
String ruleText(
  RuleTriggered e,
  String Function(String id) name, {
  String miracles = '',
}) {
  final u = e.unitId == null ? '' : name(e.unitId!);
  final t = e.targetId == null ? '' : name(e.targetId!);
  final p = cuePct(e.value);
  final n = e.count;
  final mine = e.side == arenaMe;
  if (e.ended) {
    return switch (e.rule) {
      BattleRule.attackAura => tx(
        '$u sahadan ayrıldı: dostlarının saldırısı eski gücüne döndü.',
        '$u left the field: its allies\' attack is back to normal.',
      ),
      BattleRule.defenseAura => tx(
        '$u sahadan ayrıldı: dostlarının savunması eski gücüne döndü.',
        '$u left the field: its allies\' defense is back to normal.',
      ),
      BattleRule.feed => tx(
        '$u artık beslenmiyor: $p saldırı artışı gitti.',
        '$u is no longer fed: its $p attack bonus is gone.',
      ),
      _ => tx(
        '$u kendine geldi: saldırısı eski gücüne döndü.',
        '$u calmed down: its attack is back to normal.',
      ),
    };
  }
  return switch (e.rule) {
    BattleRule.bloodFang => tx(
      'Kurdun dişine kan değdi: bu sıra yeniden saldırabilir'
          '${e.value > 0 ? ', hasarı $p fazla' : ''}.',
      'The wolf has tasted blood: it can attack again this turn'
          '${e.value > 0 ? ', with $p more damage' : ''}.',
    ),
    BattleRule.firstHit => tx(
      'Peri yüzüğü parladı: bu sıranın ilk darbesi $p hafifledi.',
      'The fairy ring flashed: the first blow of this turn was softened by $p.',
    ),
    BattleRule.defenseAura => tx(
      'Yolcu taşı dikildi: $u sahada durdukça takımının savunması $p fazla.',
      'The wayfarer\'s stone stands: while $u is on the field, its team has $p more defense.',
    ),
    BattleRule.healLowest => tx(
      '$u otların diliyle fısıldadı: en yaralı dostu $t canının ${appIsTurkish ? '$p kadarını' : p} geri aldı.',
      '$u whispered to the herbs: $t, its most wounded ally, regained $p of its health.',
    ),
    BattleRule.treeTall => tx(
      '$u ağaç boyunda: canı yarının üstündeyken saldırısı $p fazla.',
      '$u stands tree-tall: its attack is $p higher while above half health.',
    ),
    BattleRule.barkSkin => tx(
      '$u ot boyuna indi, ona vurmak zorlaştı: artık $p az hasar alıyor.',
      '$u shrank to the size of grass and is harder to hit: it now takes $p less damage.',
    ),
    BattleRule.killReward => tx(
      '$u avın payını aldı: takımına +$n Kut'
          '${e.value > 0 ? ', kendisi $p iyileşti' : ''}.',
      '$u took its share of the hunt: +$n Kut for its team'
          '${e.value > 0 ? ' and it healed $p' : ''}.',
    ),
    BattleRule.attackAura => tx(
      '$u gökten haber getirdi: sahada durdukça dostlarının saldırısı $p fazla.',
      '$u brings word from the sky: while it is on the field, its allies attack $p harder.',
    ),
    BattleRule.evade => tx(
      '$u görünmez kanadını açtı: darbe boşa gitti.',
      '$u spread its unseen wing: the blow missed.',
    ),
    BattleRule.critAura => tx(
      'Devlet kuşunun gölgesi $t üstüne düştü: bu sıra kritik şansı +$p.',
      'The shadow of fortune fell on $t: +$p critical chance this turn.',
    ),
    BattleRule.regenLost => tx(
      'Derin su yarayı kapattı: $u, rakip sırasında yitirdiği canın ${appIsTurkish ? '$p kadarını' : p} geri aldı.',
      'Deep water closed the wound: $u regained $p of the health it lost on the rival\'s turn.',
    ),
    BattleRule.critDampen => tx(
      '$u dalgayı yatıştırdı: kritik darbenin ek hasarı $p azaldı.',
      '$u calmed the wave: the critical blow lost $p of its extra damage.',
    ),
    BattleRule.killStack => tx(
      '$u bir can daha yuttu, doymadı: saldırısı savaş sonuna dek $p fazla'
          '${n >= Rules.killStackMax ? ' (en fazlası)' : ''}.',
      '$u swallowed another life and hungers still: its attack is $p higher until the battle ends'
          '${n >= Rules.killStackMax ? ' (maximum)' : ''}.',
    ),
    BattleRule.headLost => tx(
      '$u bir başını yitirdi, ötekiler kudurdu: dostlarının saldırısı savaş sonuna dek +$p.',
      '$u lost a head and the others rage: its allies gain +$p attack until the battle ends.',
    ),
    BattleRule.emberLeft => tx(
      '$u düştü ama külünde köz kaldı: sırası gelince $p canla yeniden doğacak.',
      '$u fell, but an ember glows in its ashes: it will be reborn with $p health on its next turn.',
    ),
    BattleRule.reborn => tx(
      '$u küllerinden doğdu: $p canla geri döndü. Bu yalnız bir kez olur.',
      '$u rose from its ashes with $p health. This happens only once.',
    ),
    BattleRule.fullMoon => tx(
      'Dolunay çıktı: bu tur $u ve dostları $p az hasar alır.',
      'The full moon is up: this round $u and its allies take $p less damage.',
    ),
    BattleRule.healCut => tx(
      '$t üstüne $u çöktü: $p az şifa aldı.',
      '$u weighed down on $t: it received $p less healing.',
    ),
    BattleRule.packHunt => tx(
      'Sürü aynı ava çullandı: $u $p fazla vurdu.',
      'The pack fell on the same prey: $u hit $p harder.',
    ),
    BattleRule.guardLowest => tx(
      '$u en yaralı dostunu kolluyor: $t rakibin sırasında $p az hasar alacak.',
      '$u watches over its most wounded ally: $t will take $p less damage on the rival\'s turn.',
    ),
    BattleRule.soulHarvest => tx(
      'Buraya inen onundur: $u düşenin canını topladı, sonraki vuruşu $p güçlü.',
      'All who descend are his: $u gathered the fallen life and his next blow is $p stronger.',
    ),
    BattleRule.tevazu => tx(
      '$u darbeyi toprağa verdi: Yer yaratıkları $p az hasar alır.',
      '$u gave the blow to the earth: creatures of Earth take $p less damage.',
    ),
    BattleRule.agirkanli => tx(
      '$u ağırdan alır: sahaya çıktığı sıra saldıramaz.',
      '$u is slow to stir: it cannot attack on the turn it enters.',
    ),
    BattleRule.kibir => tx(
      '$u canı daha az olan düşmanı küçümsedi: ona karşı savunması $p düşük.',
      '$u looked down on a foe with less health: its defense against it is $p lower.',
    ),
    BattleRule.gozuKara => tx(
      '$u yarı canının altında, gözü karardı: saldırısı +$p, ama öfkeyle dostuna da vurabilir.',
      '$u is below half health and reckless: +$p attack, but in its rage it may strike an ally.',
    ),
    BattleRule.blindRage => tx(
      'Öfke $u için dostu düşmanı bir etti: kendi dostu $t hedef oldu.',
      'Rage blinded $u to friend and foe: it turned on its own ally $t.',
    ),
    BattleRule.lostWay => tx(
      '$u yolunu şaşırdı: kendi dostu $t hedef oldu.',
      '$u lost its way: it turned on its own ally $t.',
    ),
    BattleRule.blindMiss => tx(
      '$u karanlıkta göremedi: vuruşu boşa gitti.',
      '$u could not see in the dark: its blow missed.',
    ),
    BattleRule.gearEvade => tx(
      '$u takılı Töz\'ünün gücüyle darbeyi savuşturdu.',
      '$u dodged the blow with the power of its fitted Töz.',
    ),
    BattleRule.deathWard => tx(
      '$u ölümün eşiğinden döndü: 1 canla ayakta.',
      '$u came back from the brink of death: it stands with 1 health.',
    ),
    BattleRule.cover => tx(
      '$u araya girdi: $t için gelen darbenin yarısını üstlendi.',
      '$u stepped in and took half of the blow aimed at $t.',
    ),
    BattleRule.counter => tx(
      '$u kendisine ya da dostuna vurana karşılık verdi.',
      '$u struck back at the attacker.',
    ),
    BattleRule.reflect => tx(
      '$u darbenin $p kadarını vurana geri çevirdi.',
      '$u turned $p of the blow back on the attacker.',
    ),
    BattleRule.feed => tx(
      '$u, $t özüyle besleniyor: saldırısı $p fazla.',
      '$t feeds $u with its essence: its attack is $p higher.',
    ),
    BattleRule.rested => tx(
      '$u dinlendi: yeniden sahaya sürülebilir.',
      '$u is rested and can be deployed again.',
    ),
    BattleRule.kutInterest => tx(
      '${mine ? 'Elinde' : 'Rakibin elinde'} ${Rules.kutInterestThreshold} ya da fazla Kut var: her sıra +$n Kut daha gelir.',
      '${mine ? 'You hold' : 'The rival holds'} ${Rules.kutInterestThreshold} or more Kut: +$n extra Kut every turn.',
    ),
    BattleRule.kutPower =>
      mine
          ? tx(
              '$n Kut biriktirdin: takımın $p fazla vuruyor, $p az hasar alıyor.',
              'You hold $n Kut: your team hits $p harder and takes $p less damage.',
            )
          : tx(
              'Rakip $n Kut biriktirdi: takımı $p fazla vuruyor, $p az hasar alıyor.',
              'The rival holds $n Kut: its team hits $p harder and takes $p less damage.',
            ),
    BattleRule.kutFull =>
      mine
          ? tx(
              '$n Kut\'tan fazlası taşar: yeni gelen Kut boşa gider, harcama vakti.',
              'Kut above $n overflows: new Kut is wasted, time to spend it.',
            )
          : tx(
              'Rakibin Kut\'u ağzına kadar doldu ($n).',
              'The rival\'s Kut is full to the brim ($n).',
            ),
    BattleRule.miraclesOpen => tx(
      '$n. tur geldi: $miracles artık çağrılabilir.',
      'Round $n: $miracles can now be cast.',
    ),
    BattleRule.lastRounds => tx(
      'Son $n tur: süre dolunca sahadakilerin can yüzdesi yüksek olan kazanır.',
      '$n rounds left: when time runs out, the side with the higher health percentage wins.',
    ),
  };
}

/// Olayın bildirimi; söylenecek bir şey yoksa null.
BattleCue? cueFor(BattleState s, BattleEvent e) {
  String name(String id) => heroDisplayName(s.unitById(id)?.def.id ?? id);
  switch (e) {
    case RuleTriggered r:
      // Rakibin mucize vakti ve dinlenmesi söylenmez: açılmamış mucizeler
      // görünmez, yedekleri kendi şeridinde durur.
      if (r.side != arenaMe &&
          (r.rule == BattleRule.miraclesOpen || r.rule == BattleRule.rested)) {
        return null;
      }
      return BattleCue(
        key: '${r.rule.name}/${r.side.name}${r.ended ? '/end' : ''}',
        title: ruleTitle(r.rule),
        body: ruleText(
          r,
          name,
          miracles: [
            for (final m in s.sideOf(r.side).availableMiracles)
              if (miracleDefs[m]!.unlockAfterRound + 1 == r.count)
                miracleName(m),
          ].join(', '),
        ),
        icon: ruleIcon(r.rule),
        level: r.ended ? CueLevel.always : ruleLevel(r.rule),
        side: r.side,
        unitId: r.unitId,
      );
    case MiracleCast m when !m.wasSealed:
      return BattleCue(
        key: 'miracle/${m.miracle.name}/${m.side.name}',
        title: miracleName(m.miracle),
        body: m.side == arenaMe
            ? miracleCueText(m.miracle)
            : tx(
                'Rakip mucize çağırdı. ${miracleCueText(m.miracle)}',
                'The rival cast a miracle. ${miracleCueText(m.miracle)}',
              ),
        icon: Icons.auto_awesome,
        level: CueLevel.always,
        side: m.side,
      );
    case MiracleCast m:
      return BattleCue(
        key: 'sealed/${m.side.name}',
        title: miracleName(MiracleId.toprakMuhru),
        body: tx(
          '${miracleName(m.miracle)} mühre çarptı: mucize boşa gitti, Kut\'u da yandı.',
          '${miracleName(m.miracle)} hit the seal: the miracle and its Kut were wasted.',
        ),
        icon: Icons.block,
        level: CueLevel.always,
        side: m.side.other,
      );
    case BuffsWiped b:
      return BattleCue(
        key: 'wiped/${b.side.name}',
        title: tx('Kargaşa\'nın bedeli', 'The price of Chaos'),
        body: b.side == arenaMe
            ? tx(
                'Takımının geçici etkileri silindi, pasifleri savaş sonuna dek söndü.',
                'Your team\'s temporary effects were wiped and its passives are dark until the battle ends.',
              )
            : tx(
                'Rakibin geçici etkileri silindi, pasifleri savaş sonuna dek söndü.',
                'The rival\'s temporary effects were wiped and its passives are dark until the battle ends.',
              ),
        icon: Icons.nights_stay,
        level: CueLevel.always,
        side: b.side,
      );
    case TozUsed t:
      // Kendi Töz'ünü oyuncu düğmede okuyup basar; rakibinki ilkinde
      // açıklanır.
      final u = s.unitById(t.unitId);
      if (u == null || u.side == arenaMe) return null;
      final toz = [
        u.def.toz1,
        u.def.toz2,
        u.gear.manual,
      ].where((x) => x?.id == t.tozId).firstOrNull;
      final body = toz != null ? tozDesc(toz) : bossSkillText(u, t.tozId);
      if (body == null) return null;
      return BattleCue(
        key: 'toz/${t.tozId}',
        title: '${name(u.id)} · ${tozName(t.tozId)}',
        body: body,
        icon: Icons.auto_awesome,
        level: CueLevel.once,
        side: u.side,
        unitId: u.id,
      );
    case HeavyBroken h:
      return BattleCue(
        key: 'heavyBroken',
        title: tx('Ağır darbe bozuldu', 'Heavy blow broken'),
        body: tx(
          '${name(h.unitId)} sendeledi: darbesi inmeyecek, bu tur saldıramayacak.',
          '${name(h.unitId)} staggered: the blow will not land and it cannot attack this round.',
        ),
        icon: Icons.shield_moon,
        level: CueLevel.always,
        side: s.unitById(h.unitId)?.side.other,
      );
    case UnitDisobeyed d:
      return BattleCue(
        key: 'disobey',
        title: tx('Söz dinlemedi', 'Disobeyed'),
        body: tx(
          '${name(d.unitId)} seninle uyumlu değil: emri dinlemedi, saldırı hakkı yandı.',
          '${name(d.unitId)} is not in harmony with you: it ignored the order and lost its attack.',
        ),
        icon: Icons.heart_broken,
        level: CueLevel.always,
        side: s.unitById(d.unitId)?.side,
        unitId: d.unitId,
      );
    default:
      return null;
  }
}

/// Mucizenin işlediği andaki kısa cümlesi.
String miracleCueText(MiracleId m) {
  final heal = cuePct(MiracleRules.akSuHeal);
  final veil = cuePct(MiracleRules.akOrtuReduction);
  final low = cuePct(MiracleRules.olumCagrisiThreshold);
  return switch (m) {
    MiracleId.kargasa => tx(
      'Karşı takım birbirine girdi: tek kişi kalana dek dövüşecekler.',
      'The other team turned on itself: they fight until one is left.',
    ),
    MiracleId.olumCagrisi => tx(
      'Canı $low altında olan her düşman düştü; her ölüm çağıranın takımından can aldı.',
      'Every enemy below $low health fell; each death cost the caller\'s team some health.',
    ),
    MiracleId.kanBedeli => tx(
      'Kurbanın canı ve gücü dostlarına geçti: iyileştiler, saldırıları savaş sonuna dek arttı.',
      'The sacrifice\'s life and strength passed to its allies: they healed and attack harder until the end.',
    ),
    MiracleId.akSu => tx(
      'Bütün takım $heal iyileşti, üstündeki kötü etkiler silindi.',
      'The whole team healed $heal and its bad effects were washed away.',
    ),
    MiracleId.akOrtu => tx(
      'Takım ${MiracleRules.akOrtuSira} düşman sırası boyunca $veil az hasar alacak.',
      'The team takes $veil less damage for the next ${MiracleRules.akOrtuSira} enemy turns.',
    ),
    MiracleId.yazgiBukumu => tx(
      'Takım 3 tur önceki hâline döndü, ölüleri dirildi.',
      'The team returned to 3 rounds ago and its dead rose.',
    ),
    MiracleId.toprakMuhru => tx(
      '5 tur boyunca karşı tarafın ilk mucizesi boşa düşecek.',
      'For 5 rounds the other side\'s first miracle will be wasted.',
    ),
    MiracleId.susturanToprak => tx(
      'Karşı taraf ${MiracleRules.susturanToprakRounds} tur Töz kullanamayacak.',
      'The other side cannot use Töz for ${MiracleRules.susturanToprakRounds} rounds.',
    ),
    MiracleId.kokBagi => tx(
      'Kökler hedefi ${MiracleRules.kokBagiRounds} tur bağladı: saldıramaz, Töz kullanamaz, çekilemez.',
      'Roots bind the target for ${MiracleRules.kokBagiRounds} rounds: it cannot attack, use Töz or withdraw.',
    ),
  };
}

/// Boss'un kendiliğinden gelen yeteneği (sayılar tanımından).
String? bossSkillText(Unit boss, String id) {
  final k = boss.def.boss?.skills.where((x) => x.id == id).firstOrNull;
  if (k == null) return null;
  return switch (k.kind) {
    BossSkillKind.chain => tx(
      'En canlı kahramanını bağladı: çekilemez, savunması ${cuePct(k.values[0])} düştü.',
      'Bound your healthiest hero: it cannot withdraw and its defense fell by ${cuePct(k.values[0])}.',
    ),
    BossSkillKind.cauldron => tx(
      'Bütün takımına birden vurdu: yaralar ${k.ticks} sıra daha can götürecek.',
      'Struck your whole team at once: the wounds drain health for ${k.ticks} more turns.',
    ),
    BossSkillKind.chaosShadow => tx(
      'Kargaşa\'nın gölgesi çöktü: kahramanların birbirine vurdu.',
      'The shadow of Chaos fell: your heroes struck each other.',
    ),
    BossSkillKind.deathCall => tx(
      'Canı ${cuePct(k.values[0])} altında olan herkesi çağırdı.',
      'He called everyone below ${cuePct(k.values[0])} health.',
    ),
  };
}

// -----------------------------------------------------------------------
// Süren kuralların rozeti

/// Rozete dokununca okunan açıklama.
String activeRuleText(BattleState s, Unit u, ActiveRule r) {
  final n = heroDisplayName(u.def.id);
  final by = heroDisplayName(s.unitById(r.sourceId)?.def.id ?? r.sourceId);
  final p = cuePct(r.value);
  return switch (r.rule) {
    BattleRule.treeTall => tx(
      'Canı ${cuePct(Rules.sizeShiftThreshold)} üstünde: saldırısı $p fazla. Altına inince saldırısı düşer ama daha az hasar alır.',
      'Above ${cuePct(Rules.sizeShiftThreshold)} health: its attack is $p higher. Below it, the attack drops but it takes less damage.',
    ),
    BattleRule.barkSkin => tx(
      'Canı ${cuePct(Rules.sizeShiftThreshold)} altında: $p az hasar alıyor.',
      'Below ${cuePct(Rules.sizeShiftThreshold)} health: it takes $p less damage.',
    ),
    BattleRule.killStack => tx(
      'Yuttuğu canlarla saldırısı savaş sonuna dek $p fazla.',
      'The lives it swallowed raise its attack by $p until the battle ends.',
    ),
    BattleRule.attackAura => tx(
      '$by sahada: saldırısı $p fazla.',
      '$by is on the field: its attack is $p higher.',
    ),
    BattleRule.defenseAura => tx(
      '$by sahada: savunması $p fazla.',
      '$by is on the field: its defense is $p higher.',
    ),
    BattleRule.fullMoon => tx(
      'Dolunay: bu tur $p az hasar alıyor.',
      'Full moon: it takes $p less damage this round.',
    ),
    BattleRule.gozuKara => tx(
      'Canı yarının altında: saldırısı $p fazla, ama ${cuePct(Rules.yeraltiOfkeChance)} olasılıkla dostuna vurabilir.',
      'Below half health: its attack is $p higher, but it has a ${cuePct(Rules.yeraltiOfkeChance)} chance to strike an ally.',
    ),
    BattleRule.feed => tx(
      '$by özüyle besliyor: saldırısı $p fazla.',
      '$by feeds it with its essence: its attack is $p higher.',
    ),
    BattleRule.tevazu => tx(
      'Yer yaratığı: her darbeden $p az hasar alır.',
      'A creature of Earth: it takes $p less damage from every blow.',
    ),
    BattleRule.agirkanli => tx(
      'Sahaya yeni çıktı: bu sıra saldıramaz.',
      'It has just entered: it cannot attack this turn.',
    ),
    _ => n,
  };
}

/// Arenada can çubuğunun üstünde gösterilecek kadar önemli olanlar: hep
/// süren tevazu ve takım halesi yalnız kahraman panelinde görünür.
bool ruleOnArena(BattleRule r) => switch (r) {
  BattleRule.tevazu || BattleRule.attackAura || BattleRule.defenseAura => false,
  _ => true,
};

Color ruleColor(BattleRule r) => switch (r) {
  BattleRule.agirkanli => const Color(0xFFB0A89A),
  BattleRule.gozuKara => const Color(0xFFFF8A6A),
  BattleRule.fullMoon => const Color(0xFFCFE4FF),
  BattleRule.treeTall ||
  BattleRule.barkSkin ||
  BattleRule.tevazu => const Color(0xFFA9D47A),
  _ => const Color(0xFFF0C674),
};

// -----------------------------------------------------------------------
// Hasar dökümü

/// Bir döküm satırı: ad, değer, hasarı artırıyor mu (null: nötr).
typedef DamageLine = ({String label, String value, bool? up});

List<DamageLine> damageLines(List<DamageFactor> trace) {
  String signed(double v) => '${v < 0 ? '−' : '+'}${cuePct(v)}';
  String why(DamageFactor f) {
    if (f.rule case final r?) return ruleTitle(r);
    final src = f.source;
    final by = src == null || sourceName(src) == src ? null : sourceName(src);
    final what = statusName(f.status!, source: src);
    return by == null ? what : '$by · $what';
  }

  DamageLine line(String label, double change) =>
      (label: label, value: signed(change), up: change > 0);

  return [
    for (final f in trace)
      switch (f.kind) {
        DamageFactorKind.attack => (
          label: tx('Saldırı', 'Attack'),
          value: kamNum(f.amount),
          up: null,
        ),
        // Güçlü vuruş bir etki değil, hamlenin kendisi.
        DamageFactorKind.attackBonus when f.status == null && f.rule == null =>
          line(sourceName(f.source!), f.value),
        DamageFactorKind.attackBonus => line(why(f), f.value),
        DamageFactorKind.defense => line(
          tx(
            'Hedefin savunması (${f.amount.round()})',
            'Target\'s defense (${f.amount.round()})',
          ),
          f.value - 1,
        ),
        DamageFactorKind.defenseNote => (
          label: tx(
            '${why(f)}: savunması düşük sayıldı',
            '${why(f)}: its defense counted lower',
          ),
          value: '✓',
          up: true,
        ),
        DamageFactorKind.element => line(
          f.value > 1
              ? tx('Öz üstünlüğü', 'Essence advantage')
              : tx('Öz zayıflığı', 'Essence weakness'),
          f.value - 1,
        ),
        DamageFactorKind.attackerKut => line(
          tx(
            'Saldıranın Kut\'u (${f.amount.round()})',
            'Attacker\'s Kut (${f.amount.round()})',
          ),
          f.value - 1,
        ),
        DamageFactorKind.targetKut => line(
          tx(
            'Hedefin Kut\'u (${f.amount.round()})',
            'Target\'s Kut (${f.amount.round()})',
          ),
          f.value - 1,
        ),
        DamageFactorKind.gear => line(
          tx('Hedefin takılı Töz\'ü', 'Target\'s fitted Töz'),
          f.value - 1,
        ),
        DamageFactorKind.rule ||
        DamageFactorKind.status => line(why(f), f.value - 1),
      },
  ];
}
