import 'package:flutter/material.dart';

import '../audio/music.dart';
import '../audio/sfx.dart';
import '../l10n/gen/app_localizations.dart';
import '../session.dart';
import '../theme.dart';
import '../ui_assets.dart';
import '../widgets/kam_widgets.dart';

/// Ayarlar: dil, müzik ve ses efektleri.
Future<void> showSettingsSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (_) => const _SettingsSheet(),
  );
}

class _SettingsSheet extends StatelessWidget {
  const _SettingsSheet();

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: KamPanel(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionTitle(l.settingsTitle),
              const LanguagePicker(),
              const SizedBox(height: 12),
              const MusicToggle(),
              const SfxToggle(),
              const SizedBox(height: 12),
              const CreditsLink(),
            ],
          ),
        ),
      ),
    );
  }
}

/// Türkçe / English seçimi; seçim telefonda saklanır.
class LanguagePicker extends StatelessWidget {
  const LanguagePicker({super.key});

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final session = AppScope.of(context);
    final current = Localizations.localeOf(context).languageCode;
    Widget option(String code, String label) {
      final selected = current == code;
      return Expanded(
        child: GestureDetector(
          onTap: () => session.setLocale(Locale(code)),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? KamColors.emberDark : KamColors.leatherDeep,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(
                color: selected ? KamColors.gold : KamColors.bronzeDark,
                width: selected ? 2 : 1,
              ),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontFamily: KamFonts.title,
                fontWeight: FontWeight.w700,
                color: selected ? KamColors.bone : KamColors.boneDim,
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        const SlotIcon(UiAsset.iconLanguage, Icons.language, size: 22),
        const SizedBox(width: 10),
        Text(
          l.languageHeader,
          style: const TextStyle(
            fontFamily: KamFonts.title,
            fontWeight: FontWeight.w700,
            fontSize: 15,
          ),
        ),
        const SizedBox(width: 16),
        option('tr', l.languageTr),
        const SizedBox(width: 8),
        option('en', l.languageEn),
      ],
    );
  }
}

/// Müzik aç/kapa; seçim telefonda saklanır.
class MusicToggle extends StatelessWidget {
  const MusicToggle({super.key});

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final music = Music.instance;
    return ListenableBuilder(
      listenable: music,
      builder: (context, _) => Row(
        children: [
          const Icon(Icons.music_note, size: 22, color: KamColors.gold),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              l.musicHeader,
              style: const TextStyle(
                fontFamily: KamFonts.title,
                fontWeight: FontWeight.w700,
                fontSize: 15,
              ),
            ),
          ),
          Switch(
            value: music.enabled,
            activeThumbColor: KamColors.gold,
            onChanged: music.setEnabled,
          ),
        ],
      ),
    );
  }
}

/// Ses efektleri aç/kapa; seçim telefonda saklanır.
class SfxToggle extends StatelessWidget {
  const SfxToggle({super.key});

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final sfx = Sfx.instance;
    return ListenableBuilder(
      listenable: sfx,
      builder: (context, _) => Row(
        children: [
          const Icon(Icons.volume_up, size: 22, color: KamColors.gold),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              l.sfxHeader,
              style: const TextStyle(
                fontFamily: KamFonts.title,
                fontWeight: FontWeight.w700,
                fontSize: 15,
              ),
            ),
          ),
          Switch(
            value: sfx.enabled,
            activeThumbColor: KamColors.gold,
            onChanged: sfx.setEnabled,
          ),
        ],
      ),
    );
  }
}

/// Atıf satırı ve lisanslar sayfası. game-icons.net ikonları CC BY 3.0
/// olduğu için atıf görünür olmalı.
class CreditsLink extends StatelessWidget {
  const CreditsLink({super.key});

  static const iconCredit =
      'Icons by Lorc and Delapouite, game-icons.net, CC BY 3.0';

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    return Column(
      children: [
        TextButton(
          onPressed: () =>
              showLicensePage(context: context, applicationName: l.appTitle),
          child: Text(l.licenses),
        ),
        const Text(
          iconCredit,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11, color: KamColors.boneDim),
        ),
      ],
    );
  }
}
