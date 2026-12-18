/// Etki ikonlarının tek kaynağı: simge, renk, ad, açıklama. Arena can
/// çubuğu, seçili kahraman paneli, ilk görüş ipucu ve "İşaretler" sözlüğü
/// hep buradan okur (Murat 18 Ara: oyuncuya ikonları öğreten bir yer).
library;

import 'package:flutter/material.dart';
import 'package:kam_engine/kam_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app/theme.dart';
import '../app/widgets/parchment.dart';
import 'badges.dart';
import 'texts.dart';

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
  StatusKind.attackBuff => 'Saldırı artışı',
  StatusKind.damageReduction => 'Hasar azaltma',
  StatusKind.rooted => 'Kök',
  StatusKind.taunt => 'Kışkırtma',
  StatusKind.reflect => 'Yansıtma',
  StatusKind.cover => 'Siper',
  StatusKind.defenseBuff => 'Savunma artışı',
  StatusKind.poison => 'Zehir',
  StatusKind.confused => 'Şaşkınlık',
  StatusKind.marked => 'Av izi',
  StatusKind.untargetable => 'Gökte',
  StatusKind.empowered => 'Güçlenme',
  StatusKind.deathWard => 'Ölümden koruma',
  StatusKind.curseAura => 'Lanet gölgesi',
  StatusKind.cursed => 'Zayıflık',
  StatusKind.shadowed => 'Devlet gölgesi',
  StatusKind.sureCrit => 'Baht',
  StatusKind.blinded => 'Karanlık',
  StatusKind.counter => 'Karşı vuruş',
  StatusKind.held => 'Diş',
  StatusKind.lassoed => 'Kuruk',
  StatusKind.defenseDown => 'Kırık savunma',
  StatusKind.regen => 'Ay ışığı',
};

String statusDesc(StatusKind k) => switch (k) {
  StatusKind.attackBuff => 'Saldırısı artar.',
  StatusKind.damageReduction => 'Aldığı hasar azalır.',
  StatusKind.rooted => 'Yere çivilenir, saldıramaz.',
  StatusKind.taunt => 'Düşman saldırıları ve Töz\'leri yalnız onu hedefler.',
  StatusKind.reflect => 'Vurana aldığı hasarın bir kısmını geri yansıtır.',
  StatusKind.cover => 'Dostlarına gelen saldırıların yarısını üstlenir.',
  StatusKind.defenseBuff => 'Savunması artar.',
  StatusKind.poison =>
    'Her sıra canının bir yüzdesini kaybeder (zehir, yanık).',
  StatusKind.confused => 'Sonraki ilk saldırısı kendi dostuna gider.',
  StatusKind.marked => 'İşaretlidir: ona vuran dostlar daha çok hasar verir.',
  StatusKind.untargetable => 'Hedef alınamaz.',
  StatusKind.empowered => 'Sonraki ilk saldırısı daha güçlü vurur.',
  StatusKind.deathWard => 'Ölümcül bir vuruşu 1 canla atlatır.',
  StatusKind.curseAura => 'Onu vuran düşman lanetlenir, saldırısı düşer.',
  StatusKind.cursed => 'Saldırısı azalır.',
  StatusKind.shadowed => 'Bu sıra kritik vuruş şansı artar.',
  StatusKind.sureCrit => 'Sonraki isabetli vuruşları kesin kritik olur.',
  StatusKind.blinded => 'Saldırılarının ıskalama şansı artar.',
  StatusKind.counter => 'Kendisine saldırana karşılık verir.',
  StatusKind.held => 'Sahadan çekilemez, takas edilemez.',
  StatusKind.lassoed => 'Yalnız onu kurukla tutanı hedefleyebilir.',
  StatusKind.defenseDown => 'Savunması düşer.',
  StatusKind.regen => 'Her sıra biraz iyileşir.',
};

String roleDesc(Role r) => switch (r) {
  Role.onder => 'Takımın başı; pasifi dostları güçlendirir.',
  Role.vurucu => 'Yüksek saldırı, düşük can: hasar verir.',
  Role.kalkan => 'Yüksek can ve savunma: dostlarını korur.',
  Role.yardimci => 'İyileştirir, güçlendirir, düşmanı zayıflatır.',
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
          SizedBox(width: 30, child: Center(child: leading)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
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
Future<void> showStatusInfo(BuildContext context, Status st) =>
    showParchmentSheet<void>(
      context,
      builder: (_) => _infoRow(
        statusGlyph(st.kind),
        statusName(st.kind),
        statusDesc(st.kind),
        note:
            '${sourceName(st.source)}'
            '${st.ticksLeft > 0 ? ' · kalan ${st.ticksLeft} sıra' : ''}',
      ),
    );

/// "İşaretler" sözlüğü: etkiler, elementler, roller.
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
        const Text(
          'Can çubuğunun üstündeki ikonlar kahramanın üstündeki etkilerdir. '
          'Seçtiğin kahramanın ve hedefin etkilerine dokunarak da bakabilirsin.',
          style: TextStyle(fontSize: 12, color: KamColors.ink),
        ),
        head('İYİ ETKİLER'),
        for (final k in good)
          _infoRow(statusGlyph(k), statusName(k), statusDesc(k)),
        head('KÖTÜ ETKİLER'),
        for (final k in bad)
          _infoRow(statusGlyph(k), statusName(k), statusDesc(k)),
        head('ELEMENTLER · can çubuğunun solunda'),
        for (final e in HeroElement.values)
          _infoRow(ElementBadge(e, size: 26), elementName(e), elementDesc(e)),
        head('ROLLER · can çubuğunun sağında'),
        for (final r in Role.values)
          _infoRow(RoleBadge(r, size: 26), roleName(r), roleDesc(r)),
      ],
    );
  }
}

/// Oyuncunun daha önce gördüğü etkiler; yeni olanı ilk kez çıkınca ipucu.
class SeenStatuses {
  SeenStatuses._();
  static const _key = 'seen_status_kinds.v1';
  static Set<String>? _seen;

  static Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    _seen = (p.getStringList(_key) ?? const []).toSet();
  }

  /// Yeni görüldüyse true döner ve kaydeder. Yüklenmediyse ipucu verilmez.
  static bool markSeen(StatusKind k) {
    final s = _seen;
    if (s == null || !s.add(k.name)) return false;
    SharedPreferences.getInstance().then((p) => p.setStringList(_key, [...s]));
    return true;
  }

  @visibleForTesting
  static void debugSet(Set<String>? v) => _seen = v;
}
