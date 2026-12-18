/// Hazırlık maçı rakibinin kişiliği: hazır kişiliklerin adları ve
/// açıklamaları, son seçimin saklanması ve ayar penceresi.
library;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:kam_engine/kam_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app/theme.dart';
import '../app/widgets/parchment.dart';

String presetName(BotPreset p) => switch (p) {
  BotPreset.bilge => 'Bilge',
  BotPreset.akinci => 'Akıncı',
  BotPreset.avci => 'Avcı',
  BotPreset.temkinli => 'Temkinli',
  BotPreset.evrimci => 'Evrimci',
  BotPreset.biriktirici => 'Kut Biriktiren',
  BotPreset.tozcu => 'Tözcü',
  BotPreset.mucizeci => 'Mucizeci',
};

String presetBlurb(BotPreset p) => switch (p) {
  BotPreset.bilge => 'Dengeli: hiçbir yöne yaslanmaz.',
  BotPreset.akinci =>
    'Önce saldırır, Kut\'u hemen evrime ve Töz\'e döker, yaralısını geri çekmez.',
  BotPreset.avci => 'Zayıfı avlar, hedefi ham hasara göre seçer.',
  BotPreset.temkinli =>
    'Önce iyileşir ve korunur, yaralıyı dinlendirir, en güçlüyü indirir.',
  BotPreset.evrimci => 'Kut\'u hemen evrime harcar.',
  BotPreset.biriktirici =>
    'Kut\'u biriktirir, evrimi erteler; Töz ve mucize için saklar.',
  BotPreset.tozcu => 'Kut\'unu Töz\'lere harcar.',
  BotPreset.mucizeci => 'Kut\'u biriktirip büyük mucizenin vaktini bekler.',
};

String difficultyName(BotDifficulty d) => switch (d) {
  BotDifficulty.acemi => 'Acemi',
  BotDifficulty.orta => 'Orta',
  BotDifficulty.usta => 'Usta',
};

/// Seçili rakip kişiliği: hazır biri ya da oyuncunun ayarladığı özel.
class BotChoice {
  const BotChoice(
    this.personality, {
    this.preset,
    this.difficulty = BotDifficulty.usta,
  });

  final BotPersonality personality;

  /// Null ise özel ayar.
  final BotPreset? preset;

  /// Aynı tarzı ne kadar iyi uyguladığı.
  final BotDifficulty difficulty;

  String get name => preset == null ? 'Özel' : presetName(preset!);

  BotChoice withDifficulty(BotDifficulty d) =>
      BotChoice(personality, preset: preset, difficulty: d);

  /// Varsayılan rakip: Usta Bilge.
  static const fallback = BotChoice(BotPersonality(), preset: BotPreset.bilge);

  static const _key = 'practice.bot.v3';

  static Future<BotChoice> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null) return fallback;
      final j = jsonDecode(raw) as Map<String, Object?>;
      final difficulty =
          BotDifficulty.values
              .where((d) => d.name == j['difficulty'])
              .firstOrNull ??
          BotDifficulty.usta;
      final preset = BotPreset.values
          .where((p) => p.name == j['preset'])
          .firstOrNull;
      if (preset != null) {
        return BotChoice(
          preset.personality,
          preset: preset,
          difficulty: difficulty,
        );
      }
      return BotChoice(
        BotPersonality.fromJson(j['custom']! as Map<String, Object?>),
        difficulty: difficulty,
      );
    } catch (_) {
      return fallback;
    }
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key,
      jsonEncode({
        'preset': preset?.name,
        'difficulty': difficulty.name,
        if (preset == null) 'custom': personality.toJson(),
      }),
    );
  }
}

/// Kişilik penceresi: hazır kişilikler ve ince ayar. Seçimi döndürür.
Future<BotChoice?> showBotPicker(BuildContext context, BotChoice current) =>
    showParchmentSheet<BotChoice>(
      context,
      title: 'Rakibin kişiliği',
      maxHeightFactor: 0.9,
      builder: (ctx) => _BotPicker(current: current),
    );

class _BotPicker extends StatefulWidget {
  const _BotPicker({required this.current});

  final BotChoice current;

  @override
  State<_BotPicker> createState() => _BotPickerState();
}

class _BotPickerState extends State<_BotPicker> {
  late BotChoice _c = widget.current;

  void _set(BotPersonality p) {
    // Hazır kişiliğe denk geliyorsa onun adıyla, değilse özel.
    final preset = BotPreset.values
        .where((x) => x.personality == p)
        .firstOrNull;
    setState(
      () => _c = BotChoice(p, preset: preset, difficulty: _c.difficulty),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = _c.personality;
    // İki kutuplu kaydırıcı: sol uç ↔ sağ uç, orta dengeli.
    Widget slider(
      String left,
      String right,
      String hint,
      double value,
      BotPersonality Function(double) apply,
    ) {
      final pct = (value * 100).round();
      final lean = pct == 0
          ? 'dengeli'
          : (pct < 0 ? '$left ${-pct}' : '$right $pct');
      TextStyle end(bool on) => TextStyle(
        fontFamily: KamFonts.title,
        fontWeight: on ? FontWeight.w900 : FontWeight.w700,
        fontSize: 13,
        color: on ? KamColors.ember : KamColors.ink,
      );
      return Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text(left, style: end(pct < 0)),
                const Spacer(),
                Text(right, style: end(pct > 0)),
              ],
            ),
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                activeTrackColor: KamColors.inkDim.withValues(alpha: 0.3),
                inactiveTrackColor: KamColors.inkDim.withValues(alpha: 0.3),
                thumbColor: KamColors.ember,
                overlayShape: SliderComponentShape.noOverlay,
                tickMarkShape: SliderTickMarkShape.noTickMark,
                trackHeight: 3,
              ),
              child: Slider(
                min: -1,
                max: 1,
                value: value.clamp(-1.0, 1.0),
                divisions: 20,
                onChanged: (v) =>
                    _set(apply(double.parse(v.toStringAsFixed(1)))),
              ),
            ),
            Row(
              children: [
                Expanded(child: Text(hint, style: _hint)),
                Text(lean, style: _hint),
              ],
            ),
          ],
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Flexible(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final preset in BotPreset.values)
                      _Chip(
                        label: presetName(preset),
                        on: _c.preset == preset,
                        onTap: () => setState(
                          () => _c = BotChoice(
                            preset.personality,
                            preset: preset,
                            difficulty: _c.difficulty,
                          ),
                        ),
                      ),
                    _Chip(label: 'Özel', on: _c.preset == null, onTap: null),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  _c.preset == null
                      ? 'Kendi ayarladığın tarz. Her çubuğun ortası dengeli, '
                            'bir uca yaklaştıkça öbür uçtan vazgeçer.'
                      : presetBlurb(_c.preset!),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13,
                    fontStyle: FontStyle.italic,
                    color: KamColors.ink,
                  ),
                ),
                const SizedBox(height: 10),
                slider(
                  'Evrimci',
                  'Biriktiren',
                  'Kut\'u hemen evrime mi harcar, Töz ve mucize için mi biriktirir',
                  p.evolveVsSave,
                  (v) => p.copyWith(evolveVsSave: v),
                ),
                slider(
                  'Tözcü',
                  'Mucizeci',
                  'Biriktirdiğini Töz\'e mi, mucizeye mi harcar',
                  p.tozVsMiracle,
                  (v) => p.copyWith(tozVsMiracle: v),
                ),
                slider(
                  'Zayıfı avlar',
                  'Güçlüyü indirir',
                  'Kimi hedef alır',
                  p.prey,
                  (v) => p.copyWith(prey: v),
                ),
                slider(
                  'Elemente bakar',
                  'Statlara bakar',
                  'Hedefi neye göre seçer',
                  p.basis,
                  (v) => p.copyWith(basis: v),
                ),
                slider(
                  'Önce iyileşir',
                  'Önce saldırır',
                  'Şifa/kalkan mı, hasar mı önde',
                  p.healVsAttack,
                  (v) => p.copyWith(healVsAttack: v),
                ),
                slider(
                  'Direnir',
                  'Dinlendirir',
                  'Yaralıyı sahada mı tutar, kenara mı çeker',
                  p.endureVsRest,
                  (v) => p.copyWith(endureVsRest: v),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Zorluk: aynı tarzı ne kadar iyi uygular',
                  style: TextStyle(
                    fontFamily: KamFonts.title,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: KamColors.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final d in BotDifficulty.values)
                      _Chip(
                        label: difficultyName(d),
                        on: _c.difficulty == d,
                        onTap: () => setState(() => _c = _c.withDifficulty(d)),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Center(
          child: FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: KamColors.ember),
            onPressed: () => Navigator.of(context).pop(_c),
            icon: const Icon(Icons.check),
            label: Text('Rakip: ${_c.name} · ${difficultyName(_c.difficulty)}'),
          ),
        ),
      ],
    );
  }
}

const _hint = TextStyle(fontSize: 10.5, color: KamColors.inkDim);

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.on, required this.onTap});

  final String label;
  final bool on;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: on ? KamColors.ember : Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: on ? KamColors.ember : KamColors.inkDim,
          width: 1.5,
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: KamFonts.title,
          fontWeight: FontWeight.w700,
          fontSize: 12.5,
          color: on ? KamColors.bone : KamColors.ink,
        ),
      ),
    ),
  );
}
