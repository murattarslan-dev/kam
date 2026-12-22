/// Etki ikonlarının tek kaynağı: simge, renk, ad, açıklama. Arena can
/// çubuğu, seçili kahraman paneli, ilk görüş ipucu ve "İşaretler" sözlüğü
/// hep buradan okur (Murat 18 Ara: oyuncuya ikonları öğreten bir yer).
library;

import 'package:flutter/material.dart';
import 'package:kam_engine/kam_engine.dart';

import '../app/server/game_server.dart';
import '../app/theme.dart';
import '../app/widgets/parchment.dart';
import '../app/heroes/hero_catalog.dart';
import 'badges.dart';
import 'battle_cues.dart';
import 'texts.dart';
import '../app/l10n/tx.dart';

IconData statusIcon(StatusKind k) => switch (k) {
  StatusKind.attackBuff => Icons.arrow_upward,
  StatusKind.damageReduction => Icons.shield,
  StatusKind.rooted => Icons.grass,
  StatusKind.taunt => Icons.campaign,
  StatusKind.reflect => Icons.flip,
  StatusKind.cover => Icons.security,
  StatusKind.defenseBuff => Icons.shield_outlined,
  StatusKind.poison => Icons.science,
  StatusKind.confused => Icons.help_outline,
  StatusKind.marked => Icons.gps_fixed,
  StatusKind.untargetable => Icons.cloud,
  StatusKind.empowered => Icons.keyboard_double_arrow_up,
  StatusKind.deathWard => Icons.favorite_border,
  StatusKind.curseAura => Icons.hourglass_bottom,
  StatusKind.cursed => Icons.heart_broken,
  StatusKind.shadowed => Icons.wb_twilight,
  StatusKind.sureCrit => Icons.flare,
  StatusKind.blinded => Icons.dark_mode,
  StatusKind.counter => Icons.reply_all,
  StatusKind.held => Icons.link,
  StatusKind.lassoed => Icons.gesture,
  StatusKind.defenseDown => Icons.broken_image,
  StatusKind.regen => Icons.nightlight_round,
};

Color statusColor(StatusKind k) => switch (k) {
  StatusKind.rooted => Colors.brown.shade200,
  StatusKind.poison => Colors.lightGreenAccent,
  _ => Colors.lightBlueAccent,
};

/// Olumsuz (düşmana konan) etkiler; motorun Status.isPositive'iyle aynı.
bool statusIsBad(StatusKind k) => switch (k) {
  StatusKind.rooted ||
  StatusKind.poison ||
  StatusKind.confused ||
  StatusKind.marked ||
  StatusKind.cursed ||
  StatusKind.blinded ||
  StatusKind.defenseDown ||
  StatusKind.held ||
  StatusKind.lassoed => true,
  _ => false,
};

String statusName(StatusKind k) => switch (k) {
  StatusKind.attackBuff => tx('Saldırı artışı', 'Attack up'),
  StatusKind.damageReduction => tx('Hasar azaltma', 'Damage reduction'),
  StatusKind.rooted => tx('Kök', 'Root'),
  StatusKind.taunt => tx('Kışkırtma', 'Taunt'),
  StatusKind.reflect => tx('Yansıtma', 'Reflect'),
  StatusKind.cover => tx('Siper', 'Cover'),
  StatusKind.defenseBuff => tx('Savunma artışı', 'Defense up'),
  StatusKind.poison => tx('Zehir', 'Poison'),
  StatusKind.confused => tx('Şaşkınlık', 'Confusion'),
  StatusKind.marked => tx('Av izi', 'Prey mark'),
  StatusKind.untargetable => tx('Gökte', 'In the sky'),
  StatusKind.empowered => tx('Güçlenme', 'Empowered'),
  StatusKind.deathWard => tx('Ölümden koruma', 'Death ward'),
  StatusKind.curseAura => tx('Lanet gölgesi', 'Curse shadow'),
  StatusKind.cursed => tx('Zayıflık', 'Weakness'),
  StatusKind.shadowed => tx('Devlet gölgesi', 'Shadow of fortune'),
  StatusKind.sureCrit => tx('Baht', 'Fortune'),
  StatusKind.blinded => tx('Karanlık', 'Darkness'),
  StatusKind.counter => tx('Karşı vuruş', 'Counter'),
  StatusKind.held => tx('Diş', 'Jaws'),
  StatusKind.lassoed => tx('Kuruk', 'Lasso'),
  StatusKind.defenseDown => tx('Kırık savunma', 'Broken defense'),
  StatusKind.regen => tx('Ay ışığı', 'Moonlight'),
};

String statusDesc(StatusKind k) => switch (k) {
  StatusKind.attackBuff => tx('Saldırısı artar.', 'Its attack rises.'),
  StatusKind.damageReduction => tx(
    'Aldığı hasar azalır.',
    'It takes less damage.',
  ),
  StatusKind.rooted => tx(
    'Yere çivilenir, saldıramaz.',
    'Pinned to the ground, it cannot attack.',
  ),
  StatusKind.taunt => tx(
    'Düşman saldırıları ve Töz\'leri yalnız onu hedefler.',
    'Enemy attacks and Töz can only target it.',
  ),
  StatusKind.reflect => tx(
    'Vurana aldığı hasarın bir kısmını geri yansıtır.',
    'Reflects part of the damage it takes back at the attacker.',
  ),
  StatusKind.cover => tx(
    'Dostlarına gelen saldırıların yarısını üstlenir.',
    'Takes on half of the attacks aimed at its allies.',
  ),
  StatusKind.defenseBuff => tx('Savunması artar.', 'Its defense rises.'),
  StatusKind.poison => tx(
    'Her sıra canının bir yüzdesini kaybeder (zehir, yanık).',
    'Loses a percentage of its health every turn (poison, burn).',
  ),
  StatusKind.confused => tx(
    'Sonraki ilk saldırısı kendi dostuna gider.',
    'Its next attack hits one of its own allies.',
  ),
  StatusKind.marked => tx(
    'İşaretlidir: ona vuran dostlar daha çok hasar verir.',
    'Marked: allies hitting it deal more damage.',
  ),
  StatusKind.untargetable => tx('Hedef alınamaz.', 'Cannot be targeted.'),
  StatusKind.empowered => tx(
    'Sonraki ilk saldırısı daha güçlü vurur.',
    'Its next attack hits harder.',
  ),
  StatusKind.deathWard => tx(
    'Ölümcül bir vuruşu 1 canla atlatır.',
    'Survives one deadly hit with 1 health.',
  ),
  StatusKind.curseAura => tx(
    'Onu vuran düşman lanetlenir, saldırısı düşer.',
    'An enemy that hits it is cursed and its attack drops.',
  ),
  StatusKind.cursed => tx('Saldırısı azalır.', 'Its attack drops.'),
  StatusKind.shadowed => tx(
    'Bu sıra kritik vuruş şansı artar.',
    'Its critical chance rises this turn.',
  ),
  StatusKind.sureCrit => tx(
    'Sonraki isabetli vuruşları kesin kritik olur.',
    'Its next hits that land are sure criticals.',
  ),
  StatusKind.blinded => tx(
    'Saldırılarının ıskalama şansı artar.',
    'Its attacks are more likely to miss.',
  ),
  StatusKind.counter => tx(
    'Kendisine saldırana karşılık verir.',
    'Strikes back at whoever attacks it.',
  ),
  StatusKind.held => tx(
    'Sahadan çekilemez, takas edilemez.',
    'Cannot be withdrawn or swapped.',
  ),
  StatusKind.lassoed => tx(
    'Yalnız onu kurukla tutanı hedefleyebilir.',
    'Can only target the one holding it with the lasso.',
  ),
  StatusKind.defenseDown => tx('Savunması düşer.', 'Its defense drops.'),
  StatusKind.regen => tx(
    'Her sıra biraz iyileşir.',
    'Heals a little every turn.',
  ),
};

String roleDesc(Role r) => switch (r) {
  Role.onder => tx(
    'Takımın başı; pasifi dostları güçlendirir.',
    'Head of the team; its passive strengthens allies.',
  ),
  Role.vurucu => tx(
    'Yüksek saldırı, düşük can: hasar verir.',
    'High attack, low health: deals damage.',
  ),
  Role.kalkan => tx(
    'Yüksek can ve savunma: dostlarını korur.',
    'High health and defense: protects allies.',
  ),
  Role.yardimci => tx(
    'İyileştirir, güçlendirir, düşmanı zayıflatır.',
    'Heals, strengthens, weakens the enemy.',
  ),
};

/// Element döngüsü: kime üstün, kime zayıf, kimi besler.
String elementDesc(HeroElement e) {
  String n(HeroElement x) => elementName(x);
  String dat(HeroElement x) {
    final w = n(x);
    final v = RegExp('[aeıioöuü]').allMatches(w.toLowerCase()).last.group(0)!;
    return "$w'${'eiöü'.contains(v) ? 'e' : 'a'}";
  }

  final weakTo = elementBeats.entries
      .where((m) => m.value == e)
      .map((m) => m.key);
  final fedBy = elementFeeds.entries
      .where((m) => m.value == e)
      .map((m) => m.key);
  if (!appIsTurkish) {
    return [
      if (elementBeats[e] case final b?) 'Strong against ${n(b)} (×1.5).',
      for (final w in weakTo) '${n(w)} is strong against it.',
      if (elementFeeds[e] case final f?)
        'Feeds a ${n(f)} ally on the field or bench (+20% attack).',
      for (final f in fedBy) 'A ${n(f)} ally feeds it.',
    ].join(' ');
  }
  return [
    if (elementBeats[e] case final b?) '${dat(b)} üstün (×1,5).',
    for (final w in weakTo) '${n(w)} ona üstün.',
    if (elementFeeds[e] case final f?)
      'Sahada ya da yedekte ${n(f)} dostunu besler (+%20 saldırı).',
    for (final f in fedBy) '${n(f)} dostu onu besler.',
  ].join(' ');
}

/// Küçük, dokunulabilir etki rozeti (seçili kahraman paneli, hedef şeridi).
class StatusChip extends StatelessWidget {
  const StatusChip(this.status, {super.key, this.size = 20});

  final Status status;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: statusName(status.kind),
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => showStatusInfo(context, status),
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: Colors.black45,
            shape: BoxShape.circle,
            border: Border.all(
              color: statusIsBad(status.kind)
                  ? const Color(0xFFD9442F)
                  : const Color(0xFF6CC24A),
              width: 1.2,
            ),
          ),
          child: Icon(
            statusIcon(status.kind),
            size: size * 0.62,
            color: statusColor(status.kind),
          ),
        ),
      ),
    ),
  );
}

Widget _infoRow(Widget leading, String title, String body, {String? note}) =>
    Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 30, child: Center(heightFactor: 1, child: leading)),
          const SizedBox(width: 10),
          Expanded(
            // En az yer: yoksa parşömen boşlukla tam boya uzar.
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontFamily: KamFonts.title,
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                    color: KamColors.ink,
                  ),
                ),
                Text(
                  body,
                  style: const TextStyle(fontSize: 12.5, color: KamColors.ink),
                ),
                if (note != null)
                  Text(
                    note,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: KamColors.kilimRed,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );

Widget statusGlyph(StatusKind k, {double size = 26}) => Container(
  width: size,
  height: size,
  decoration: BoxDecoration(
    color: const Color(0xFF3A2A1C),
    shape: BoxShape.circle,
    border: Border.all(
      color: statusIsBad(k) ? const Color(0xFFD9442F) : const Color(0xFF6CC24A),
      width: 1.4,
    ),
  ),
  child: Icon(statusIcon(k), size: size * 0.6, color: statusColor(k)),
);

/// Etkiye dokununca: adı, ne yaptığı, kaynağı ve kalan süresi.
Future<void> showStatusInfo(
  BuildContext context,
  Status st,
) => showParchmentSheet<void>(
  context,
  builder: (_) => _infoRow(
    statusGlyph(st.kind),
    statusName(st.kind),
    statusDesc(st.kind),
    note:
        '${sourceName(st.source)}'
        '${_statusAmount(st)}'
        '${st.ticksLeft > 0 ? tx(' · kalan ${st.ticksLeft} sıra', ' · ${st.ticksLeft} turns left') : ''}',
  ),
);

/// Oranlı etkinin miktarı (" · %20"); sayısı olmayanda boş.
String _statusAmount(Status st) => switch (st.kind) {
  StatusKind.attackBuff ||
  StatusKind.damageReduction ||
  StatusKind.defenseBuff ||
  StatusKind.defenseDown ||
  StatusKind.reflect ||
  StatusKind.poison ||
  StatusKind.marked ||
  StatusKind.empowered ||
  StatusKind.cursed ||
  StatusKind.shadowed ||
  StatusKind.blinded ||
  StatusKind.regen => ' · ${cuePct(st.value)}',
  _ => '',
};

/// "İşaretler" sözlüğü: etkiler, elementler, roller, savaş kuralları.
class GlossaryView extends StatelessWidget {
  const GlossaryView({super.key});

  @override
  Widget build(BuildContext context) {
    Widget head(String t) => Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 2),
      child: Text(
        t,
        style: const TextStyle(
          fontFamily: 'Cinzel',
          fontWeight: FontWeight.w900,
          fontSize: 13,
          color: KamColors.kilimRed,
        ),
      ),
    );
    final good = StatusKind.values.where((k) => !statusIsBad(k));
    final bad = StatusKind.values.where(statusIsBad);
    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.only(bottom: 8),
      children: [
        Text(
          tx(
            'Can çubuğunun üstündeki ikonlar kahramanın üstündeki etkilerdir. '
                'Seçtiğin kahramanın ve hedefin etkilerine dokunarak da bakabilirsin.',
            'The icons above the health bar are the effects on the hero. '
                'You can also tap the effects of your selected hero and target to see them.',
          ),
          style: TextStyle(fontSize: 12, color: KamColors.ink),
        ),
        head(tx('İYİ ETKİLER', 'GOOD EFFECTS')),
        for (final k in good)
          _infoRow(statusGlyph(k), statusName(k), statusDesc(k)),
        head(tx('KÖTÜ ETKİLER', 'BAD EFFECTS')),
        for (final k in bad)
          _infoRow(statusGlyph(k), statusName(k), statusDesc(k)),
        head(
          tx(
            'ELEMENTLER · can çubuğunun solunda',
            'ELEMENTS · left of the health bar',
          ),
        ),
        for (final e in HeroElement.values)
          _infoRow(ElementBadge(e, size: 26), elementName(e), elementDesc(e)),
        head(
          tx(
            'ROLLER · can çubuğunun sağında',
            'ROLES · right of the health bar',
          ),
        ),
        for (final r in Role.values)
          _infoRow(RoleBadge(r, size: 26), roleName(r), roleDesc(r)),
        head(tx('TAKIM HUYLARI', 'TEAM TRAITS')),
        for (final t in Team.values)
          for (final (name, desc) in _traits(t))
            _infoRow(
              Icon(Icons.flag, size: 22, color: teamColor(t)),
              '${teamName(t)} · $name',
              desc,
            ),
        head('KUT'),
        for (final (r, body) in _kutRules)
          _infoRow(
            Icon(ruleIcon(r), size: 24, color: KamColors.kilimRed),
            ruleTitle(r),
            body,
          ),
      ],
    );
  }
}

List<(String, String)> _traits(Team t) {
  final x = teamTraits(appL, t);
  return [(x.virtue, x.virtueDesc), (x.flaw, x.flawDesc)];
}

List<(BattleRule, String)> get _kutRules => [
  (
    BattleRule.kutPower,
    tx(
      'Elde tutulan her Kut takımın verdiği hasarı ${cuePct(Rules.kutPowerPerKut)} artırır, aldığını ${cuePct(Rules.kutPowerPerKut)} azaltır.',
      'Every Kut held raises the team\'s damage by ${cuePct(Rules.kutPowerPerKut)} and lowers the damage it takes by ${cuePct(Rules.kutPowerPerKut)}.',
    ),
  ),
  (
    BattleRule.kutInterest,
    tx(
      'Sıraya ${Rules.kutInterestThreshold} ya da fazla Kut ile başlayan +${Rules.kutInterest} Kut daha kazanır.',
      'Starting a turn with ${Rules.kutInterestThreshold} or more Kut earns +${Rules.kutInterest} extra Kut.',
    ),
  ),
  (
    BattleRule.kutFull,
    tx(
      'En çok ${Rules.kutCap} Kut taşınır; fazlası boşa gider.',
      'You can hold ${Rules.kutCap} Kut at most; the rest is wasted.',
    ),
  ),
];

/// Oyuncunun daha önce gördüğü etkiler; yeni olanı ilk kez çıkınca ipucu.
class SeenStatuses {
  SeenStatuses._();
  static const _key = 'seen_status';
  static Set<String>? _seen;

  static Future<void> load() async {
    final raw = GameServer.instance.setting(_key);
    _seen = {
      if (raw is List)
        for (final k in raw) '$k',
    };
  }

  /// Yeni görüldüyse true döner ve kaydeder. Yüklenmediyse ipucu verilmez.
  static bool markSeen(StatusKind k) {
    final s = _seen;
    if (s == null || !s.add(k.name)) return false;
    GameServer.instance.saveSetting(_key, [...s]);
    return true;
  }

  @visibleForTesting
  static void debugSet(Set<String>? v) => _seen = v;
}
