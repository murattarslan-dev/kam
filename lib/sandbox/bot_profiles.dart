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
  BotPreset.biriktirici => 'Kut Biriktiren',
  BotPreset.temkinli => 'Temkinli',
  BotPreset.acemi => 'Acemi',
};

String presetBlurb(BotPreset p) => switch (p) {
  BotPreset.bilge =>
    'Dengeli ve usta. Element üstünlüğünü kollar, Kut\'u yerinde harcar.',
  BotPreset.akinci =>
    'Hep saldırır. Kut\'u hemen Töz\'e ve evrime döker, asla geri çekilmez.',
  BotPreset.avci => 'Zayıfı avlar. Önce bitirebileceği kahramanı vurur.',
  BotPreset.biriktirici =>
    'Sabırlı. Kut biriktirir, büyük mucizenin vaktini bekler.',
  BotPreset.temkinli =>
    'Korunur, iyileşir, yaralıyı dinlendirir; en tehlikeli düşmanı vurur.',
  BotPreset.acemi => 'Kararsız, sık şaşırır. Isınmak için.',
};

String targetingName(BotTargeting t) => switch (t) {
  BotTargeting.finisher => 'Zayıfı bitir',
  BotTargeting.threat => 'Tehlikeliyi vur',
  BotTargeting.advantage => 'Element üstünlüğü',
  BotTargeting.balanced => 'Dengeli',
};

/// Seçili rakip kişiliği: hazır biri ya da oyuncunun ayarladığı özel.
class BotChoice {
  const BotChoice(this.personality, {this.preset});

  final BotPersonality personality;

  /// Null ise özel ayar.
  final BotPreset? preset;

  String get name => preset == null ? 'Özel' : presetName(preset!);

  /// Varsayılan rakip: Bilge.
  static final fallback = BotChoice(
    BotPreset.bilge.personality,
    preset: BotPreset.bilge,
  );

  static const _key = 'practice.bot.v1';

  static Future<BotChoice> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null) return fallback;
      final j = jsonDecode(raw) as Map<String, Object?>;
      final preset = BotPreset.values
          .where((p) => p.name == j['preset'])
          .firstOrNull;
      if (preset != null) return BotChoice(preset.personality, preset: preset);
      return BotChoice(
        BotPersonality.fromJson(j['custom']! as Map<String, Object?>),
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
    setState(() => _c = BotChoice(p, preset: preset));
  }

  @override
  Widget build(BuildContext context) {
    final p = _c.personality;
    Widget slider(
      String label,
      String low,
      String high,
      double value,
      BotPersonality Function(double) apply,
    ) => Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontFamily: KamFonts.title,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: KamColors.ink,
                  ),
                ),
              ),
              Text(
                '${(value * 100).round()}',
                style: const TextStyle(
                  fontFamily: KamFonts.title,
                  fontWeight: FontWeight.w900,
                  fontSize: 13,
                  color: KamColors.ink,
                ),
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: KamColors.ember,
              inactiveTrackColor: KamColors.inkDim.withValues(alpha: 0.3),
              thumbColor: KamColors.ember,
              overlayShape: SliderComponentShape.noOverlay,
              trackHeight: 3,
            ),
            child: Slider(
              value: value,
              divisions: 20,
              onChanged: (v) => _set(apply(v)),
            ),
          ),
          Row(
            children: [
              Text(low, style: _hint),
              const Spacer(),
              Text(high, style: _hint),
            ],
          ),
        ],
      ),
    );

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
                          ),
                        ),
                      ),
                    _Chip(label: 'Özel', on: _c.preset == null, onTap: null),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  _c.preset == null
                      ? 'Kendi ayarladığın rakip. Bir hazır kişilikten başlayıp '
                            'çubuklarla değiştirebilirsin.'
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
                  'Saldırganlık',
                  'önce korunur',
                  'önce vurur',
                  p.aggression,
                  (v) => p.copyWith(aggression: v),
                ),
                slider(
                  'Kut biriktirme',
                  'hemen harcar',
                  'mucizeye saklar',
                  p.kutSaving,
                  (v) => p.copyWith(kutSaving: v),
                ),
                slider(
                  'Evrim isteği',
                  'geç evrimleşir',
                  'ilk fırsatta',
                  p.evolve,
                  (v) => p.copyWith(evolve: v),
                ),
                slider(
                  'Töz isteği',
                  'idareli',
                  'bekleme biter bitmez',
                  p.toz,
                  (v) => p.copyWith(toz: v),
                ),
                slider(
                  'Mucize isteği',
                  'hiç kullanmaz',
                  'ilk fırsatta',
                  p.miracle,
                  (v) => p.copyWith(miracle: v),
                ),
                slider(
                  'Kenara çekme',
                  'hiç çekmez',
                  'yaralıyı dinlendirir',
                  p.withdraw,
                  (v) => p.copyWith(withdraw: v),
                ),
                slider(
                  'Ustalık',
                  'sık şaşırır',
                  'hatasız',
                  p.skill,
                  (v) => p.copyWith(skill: v),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Hedef seçimi',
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
                    for (final t in BotTargeting.values)
                      _Chip(
                        label: targetingName(t),
                        on: p.targeting == t,
                        onTap: () => _set(p.copyWith(targeting: t)),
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
            label: Text('Rakip: ${_c.name}'),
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
