import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../ads/ads.dart';
import '../audio/music.dart';
import '../audio/sfx.dart';
import '../l10n/gen/app_localizations.dart';
import '../l10n/tx.dart';
import '../push/notice_settings.dart';
import '../reports.dart';
import '../session.dart';
import '../stage_quality.dart';
import '../theme.dart';
import '../ui_assets.dart';
import '../widgets/kam_widgets.dart';
import '../widgets/parchment.dart';
import 'credits_screen.dart';
import 'splash_screen.dart';
import '../analytics/play_log.dart';

/// Ayarlar (profilin sağ üstündeki çarktan açılır): ses, görüntü, dil, hakkında.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    return KamPage(
      title: l.settingsTitle,
      maxWidth: 560,
      children: [
        KamPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionTitle(l.settingsSound),
              ListenableBuilder(
                listenable: Music.instance,
                builder: (context, _) => _AudioSetting(
                  asset: UiAsset.iconMusic,
                  icon: Icons.music_note,
                  label: l.musicHeader,
                  levelLabel: l.musicLevel,
                  enabled: Music.instance.enabled,
                  level: Music.instance.level,
                  onEnabled: Music.instance.setEnabled,
                  onLevel: (v, save) => Music.instance.setLevel(v, save: save),
                ),
              ),
              const SizedBox(height: 14),
              ListenableBuilder(
                listenable: Sfx.instance,
                builder: (context, _) => _AudioSetting(
                  asset: UiAsset.iconSfx,
                  icon: Icons.volume_up,
                  label: l.sfxHeader,
                  levelLabel: l.sfxLevel,
                  enabled: Sfx.instance.enabled,
                  level: Sfx.instance.level,
                  onEnabled: Sfx.instance.setEnabled,
                  onLevel: (v, save) async {
                    await Sfx.instance.setLevel(v, save: save);
                    // Bırakınca örnek ses: düzey kulakla seçilsin.
                    if (save) Sfx.instance.play(SfxSound.tiklama);
                  },
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        KamPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionTitle(tx('Bildirimler', 'Notifications')),
              _LinkRow(
                asset: UiAsset.iconAnnounce,
                icon: Icons.notifications_none,
                label: tx('Bildirim ve rozetler', 'Alerts and badges'),
                onTap: () => NoticeSettingsScreen.open(context),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        KamPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionTitle(tx('Görüntü kalitesi', 'Graphics quality')),
              const QualityPicker(),
            ],
          ),
        ),
        const SizedBox(height: 16),
        KamPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [SectionTitle(l.languageHeader), const LanguagePicker()],
          ),
        ),
        const SizedBox(height: 16),
        KamPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionTitle(l.settingsAbout),
              _LinkRow(
                asset: UiAsset.iconAnnounce,
                icon: Icons.campaign_outlined,
                label: tx('Geri bildirim gönder', 'Send feedback'),
                onTap: () => _sendFeedback(context),
              ),
              if (Ads.instance.hasPrivacyOptions) ...[
                const SizedBox(height: 10),
                _LinkRow(
                  asset: UiAsset.iconSettings,
                  icon: Icons.privacy_tip_outlined,
                  label: tx('Reklam izinleri', 'Ad privacy choices'),
                  onTap: Ads.instance.showPrivacyOptions,
                ),
              ],
              const SizedBox(height: 10),
              _LinkRow(
                asset: UiAsset.iconAbout,
                icon: Icons.history_edu,
                label: l.licenses,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    settings: const Seen('lisanslar'),
                    builder: (_) => const LicensesScreen(),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              _LinkRow(
                asset: UiAsset.iconFriends,
                icon: Icons.groups_outlined,
                label: tx('Emeği geçenler', 'Credits'),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    settings: const Seen('emegi_gecenler'),
                    builder: (_) => const CreditsScreen(),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                tx('Sürüm $kamVersion', 'Version $kamVersion'),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: KamColors.boneDim),
              ),
              const SizedBox(height: 4),
              const Text(
                iconCredit,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11.5, color: KamColors.boneDim),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const _DeleteAccount(),
      ],
    );
  }
}

/// Oyuncunun yazdığı not sürüm ve cihaz türüyle birlikte bize ulaşır.
Future<void> _sendFeedback(BuildContext context) async {
  final ctrl = TextEditingController();
  final send = await showParchmentDialog<bool>(
    context,
    title: tx('Geri bildirim', 'Feedback'),
    message: tx(
      'Gördüğün hatayı ya da aklındaki öneriyi yaz.',
      'Tell us about a bug you saw or an idea you have.',
    ),
    content: TextField(
      controller: ctrl,
      autofocus: true,
      maxLength: 1000,
      minLines: 4,
      maxLines: 8,
      textCapitalization: TextCapitalization.sentences,
    ),
    actions: [
      ParchmentAction(tx('Vazgeç', 'Cancel'), false),
      ParchmentAction(tx('Gönder', 'Send'), true, primary: true),
    ],
  );
  final text = ctrl.text.trim();
  if (send != true || text.isEmpty) return;
  final ok = await Reports.feedback(text);
  if (!context.mounted) return;
  showParchmentNote(
    context,
    ok
        ? tx('Teşekkürler, bize ulaştı.', 'Thank you, we got it.')
        : tx(
            'Gönderilemedi, birazdan yeniden dene.',
            'Could not send it. Try again shortly.',
          ),
    warn: !ok,
  );
}

/// Hesap silme, sayfanın en altında sönük bir satır (Murat 30 Ara: göz önünde
/// durmasın). KALDIRMA ve adını değiştirme: App Store ve Google Play, hesabın
/// oyunun içinden silinebilmesini zorunlu tutuyor. Yolu değişirse
/// site/hesap-silme/index.html de güncellenir.
class _DeleteAccount extends StatefulWidget {
  const _DeleteAccount();

  @override
  State<_DeleteAccount> createState() => _DeleteAccountState();
}

class _DeleteAccountState extends State<_DeleteAccount> {
  bool _deleting = false;

  Future<void> _delete() async {
    final session = AppScope.read(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final failed = context.tx(
      'Hesap silinemedi. İnternetini kontrol edip yeniden dene.',
      "Your account couldn't be deleted. Check your connection and try again.",
    );
    final sure = await showParchmentDialog<bool>(
      context,
      title: context.tx('Hesabını sil', 'Delete account'),
      message: context.tx(
        'Kahramanların, ilerlemen, mesajların ve arkadaşların kalıcı olarak '
            'silinir. Bu işlem geri alınamaz.',
        'Your heroes, progress, messages and friends will be permanently '
            'deleted. This cannot be undone.',
      ),
      actions: [
        ParchmentAction(L.of(context).cancel, false, primary: true),
        ParchmentAction(context.tx('Hesabı sil', 'Delete'), true),
      ],
    );
    if (sure != true || !mounted) return;
    setState(() => _deleting = true);
    try {
      await session.deleteAccount();
      navigator.pushAndRemoveUntil(
        MaterialPageRoute<void>(
          settings: const Seen('acilis'),
          builder: (_) => const SplashScreen(),
        ),
        (_) => false,
      );
    } catch (e) {
      debugPrint('Hesap silme hatası: $e');
      messenger.showSnackBar(parchmentSnack(failed));
      if (mounted) setState(() => _deleting = false);
    }
  }

  @override
  Widget build(BuildContext context) => Center(
    child: TextButton(
      onPressed: _deleting ? null : _delete,
      style: TextButton.styleFrom(foregroundColor: KamColors.boneDim),
      child: Text(
        _deleting
            ? context.tx('Siliniyor...', 'Deleting...')
            : context.tx('Hesabı sil', 'Delete account'),
        style: const TextStyle(fontSize: 13),
      ),
    ),
  );
}

/// Ayarlardaki satır düğmesi: simge, ad, ok.
class _LinkRow extends StatelessWidget {
  const _LinkRow({
    required this.asset,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final UiAsset asset;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => KamFrame(
    semanticLabel: label,
    padding: const EdgeInsets.fromLTRB(16, 12, 14, 12),
    onTap: onTap,
    child: Row(
      children: [
        SlotIcon(asset, icon, size: 32),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              fontFamily: KamFonts.title,
              fontWeight: FontWeight.w700,
              fontSize: 15,
              color: KamColors.bone,
            ),
          ),
        ),
        const Text(
          '›',
          style: TextStyle(
            fontFamily: KamFonts.title,
            fontSize: 26,
            height: 1,
            color: KamColors.gold,
          ),
        ),
      ],
    ),
  );
}

/// game-icons.net ikonları CC BY 3.0: atıf görünür olmalı.
const iconCredit = 'Some icons by Lorc, game-icons.net, CC BY 3.0 (recolored)';

/// Tam ekran temalı sayfa iskeleti (profil, ayarlar, lisanslar): profil
/// arka planı, geri düğmesi, büyük harf altın başlık, ortalanmış ve en çok
/// [maxWidth] genişlikte kaydırılan içerik. [actions] sağ üstte.
class KamPage extends StatelessWidget {
  const KamPage({
    super.key,
    required this.title,
    required this.children,
    this.actions = const [],
    this.maxWidth = 560,
    this.background = UiAsset.profileBackground,
    this.controller,
  });

  /// İçeriği dışarıdan kaydırmak için (Emeği geçenler jenerik gibi akar).
  final ScrollController? controller;

  /// Arka plan yuvası (varsayılan: Murat'ın kam yurdu görseli).
  final UiAsset background;
  final String title;
  final List<Widget> children;
  final List<Widget> actions;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        // Uzun başlık (İngilizce turnuva adı) kesilmesin, küçülsün.
        title: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(kamUpper(context, title)),
        ),
        leading: Padding(
          padding: const EdgeInsets.all(8),
          child: const KamBackButton(),
        ),
        actions: [
          for (final a in actions)
            Padding(padding: const EdgeInsets.only(right: 8), child: a),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          KamBackdrop(asset: background, glow: const Alignment(0, 0.9)),
          // İçerik arka planın üstünde okunsun: aşağı doğru koyulaşan perde.
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x000A0705), Color(0x990A0705)],
                stops: [0.25, 0.7],
              ),
            ),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, box) {
                final side = box.maxWidth > maxWidth + 32
                    ? (box.maxWidth - maxWidth) / 2
                    : 16.0;
                return ListView(
                  controller: controller,
                  padding: EdgeInsets.fromLTRB(side, 12, side, 32),
                  children: children,
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Bir ses ayarı: başlık + aç/kapa, altında düzey kaydırıcısı ve yüzde.
class _AudioSetting extends StatelessWidget {
  const _AudioSetting({
    required this.asset,
    required this.icon,
    required this.label,
    required this.levelLabel,
    required this.enabled,
    required this.level,
    required this.onEnabled,
    required this.onLevel,
  });

  final UiAsset asset;
  final IconData icon;
  final String label;
  final String levelLabel;
  final bool enabled;
  final double level;
  final ValueChanged<bool> onEnabled;
  final void Function(double value, bool save) onLevel;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            SlotIcon(asset, icon, size: 34),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontFamily: KamFonts.title,
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                  color: KamColors.bone,
                ),
              ),
            ),
            KamToggle(
              value: enabled,
              onChanged: onEnabled,
              onLabel: L.of(context).toggleOn,
              offLabel: L.of(context).toggleOff,
              semanticLabel: label,
            ),
          ],
        ),
        Row(
          children: [
            const SizedBox(width: 30),
            Expanded(
              child: KamSlider(
                value: level,
                enabled: enabled,
                semanticLabel: levelLabel,
                onChanged: (v) => onLevel(v, false),
                onChangeEnd: (v) => onLevel(v, true),
              ),
            ),
            SizedBox(
              width: 52,
              child: Text(
                '${(level * 100).round()}%',
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontFamily: KamFonts.title,
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  color: enabled ? KamColors.gold : KamColors.boneDim,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Türkçe / English seçimi; seçim telefonda saklanır.
class LanguagePicker extends StatelessWidget {
  const LanguagePicker({super.key});

  @override
  Widget build(BuildContext context) {
    final session = AppScope.of(context);
    final l = L.of(context);
    final current = Localizations.localeOf(context).languageCode;
    Widget option(String code, String label) => _Option(
      label: label,
      selected: current == code,
      onTap: () => session.setLocale(Locale(code)),
    );

    return Row(
      children: [
        const SlotIcon(UiAsset.iconLanguage, Icons.language, size: 26),
        const SizedBox(width: 12),
        option('tr', l.languageTr),
        const SizedBox(width: 10),
        option('en', l.languageEn),
      ],
    );
  }
}

/// Savaş alanının görüntü kalitesi: yüksek, orta, düşük.
class QualityPicker extends StatelessWidget {
  const QualityPicker({super.key});

  static String _name(QualityLevel q) => switch (q) {
    QualityLevel.high => tx('Yüksek', 'High'),
    QualityLevel.medium => tx('Orta', 'Medium'),
    QualityLevel.low => tx('Düşük', 'Low'),
  };

  static String _about(QualityLevel q) => switch (q) {
    QualityLevel.high => tx(
      'En keskin ayrıntı ve gerçek gölgeler.',
      'Sharpest detail and real shadows.',
    ),
    QualityLevel.medium => tx(
      'Gerçek gölgeler, daha akıcı savaş.',
      'Real shadows, smoother battles.',
    ),
    QualityLevel.low => tx(
      'En akıcı savaş, sade gölgeler. Pili de daha az harcar.',
      'Smoothest battles, simple shadows. Easier on the battery.',
    ),
  };

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: StageQuality.instance,
    builder: (context, _) {
      final quality = StageQuality.instance;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              for (final q in QualityLevel.values.reversed) ...[
                if (q != QualityLevel.high) const SizedBox(width: 10),
                _Option(
                  label: _name(q),
                  selected: quality.level == q,
                  onTap: () => quality.choose(q),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Text(
            _about(quality.level),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: KamColors.boneDim),
          ),
        ],
      );
    },
  );
}

/// Yan yana seçeneklerden biri.
class _Option extends StatelessWidget {
  const _Option({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Expanded(
    child: KamFrame(
      selected: selected,
      semanticLabel: label,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
      onTap: onTap,
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            maxLines: 1,
            style: TextStyle(
              fontFamily: KamFonts.title,
              fontWeight: FontWeight.w700,
              fontSize: 16,
              color: selected ? KamColors.gold : KamColors.boneDim,
            ),
          ),
        ),
      ),
    ),
  );
}

/// Lisanslar: Flutter'ın lisans kaydındaki paketler temalı listede, metin
/// parşömende (Malzeme LicensePage yerine).
class LicensesScreen extends StatefulWidget {
  const LicensesScreen({super.key});

  @override
  State<LicensesScreen> createState() => _LicensesScreenState();
}

class _LicensesScreenState extends State<LicensesScreen> {
  /// Paket → lisans paragrafları.
  Map<String, List<String>>? _byPackage;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final map = <String, List<String>>{};
    await for (final entry in LicenseRegistry.licenses) {
      final text = entry.paragraphs.map((p) => p.text).join('\n\n');
      for (final pkg in entry.packages) {
        (map[pkg] ??= []).add(text);
      }
    }
    if (!mounted) return;
    final keys = map.keys.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    setState(() => _byPackage = {for (final k in keys) k: map[k]!});
  }

  void _open(String pkg, List<String> texts) {
    showParchmentSheet<void>(
      context,
      title: pkg,
      builder: (_) => SingleChildScrollView(
        child: Text(
          texts.join('\n\n— — —\n\n'),
          style: const TextStyle(fontSize: 12.5, height: 1.4),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final data = _byPackage;
    return KamPage(
      title: l.licenses,
      maxWidth: 640,
      children: [
        Text(
          l.licensesIntro,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 14, color: KamColors.boneDim),
        ),
        const SizedBox(height: 10),
        const Text(
          iconCredit,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: KamColors.gold),
        ),
        const SizedBox(height: 16),
        if (data == null)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              l.licensesLoading,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: KamFonts.title,
                color: KamColors.boneDim,
              ),
            ),
          )
        else
          for (final e in data.entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: KamFrame(
                semanticLabel: e.key,
                padding: const EdgeInsets.fromLTRB(16, 10, 14, 10),
                onTap: () => _open(e.key, e.value),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        e.key,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: KamFonts.title,
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                          color: KamColors.bone,
                        ),
                      ),
                    ),
                    Text(
                      '${e.value.length}',
                      style: const TextStyle(
                        fontFamily: KamFonts.title,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: KamColors.boneDim,
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Text(
                      '›',
                      style: TextStyle(
                        fontFamily: KamFonts.title,
                        fontSize: 24,
                        height: 1,
                        color: KamColors.gold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
      ],
    );
  }
}
