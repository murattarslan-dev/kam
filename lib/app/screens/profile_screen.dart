import 'package:flutter/material.dart';
import 'package:kam_account/kam_account.dart';

import '../heroes/kam_level.dart';
import '../l10n/gen/app_localizations.dart';
import '../session.dart';
import '../theme.dart';
import '../ui_assets.dart';
import '../widgets/kam_widgets.dart';
import '../widgets/nine_slice.dart';
import 'settings_sheet.dart';
import '../widgets/parchment.dart';

/// Profil: avatar, ad, kam istatistikleri, hesap bağlama, dil.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final session = AppScope.of(context);
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(kamUpper(context, l.profileTitle)),
        leading: Padding(
          padding: const EdgeInsets.all(8),
          child: KamIconButton(
            asset: UiAsset.iconBack,
            icon: Icons.arrow_back,
            tooltip: l.back,
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ),
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          const KamBackdrop(
            asset: UiAsset.profileBackground,
            glow: Alignment(0, 0.9),
          ),
          SafeArea(
            child: ListView(
              // Tablette içerik ortada ve en fazla 560 nokta genişlikte.
              padding: EdgeInsets.fromLTRB(
                16 + _sideGap(context),
                8,
                16 + _sideGap(context),
                32,
              ),
              children: [
                const SizedBox(height: 8),
                Center(child: _BigAvatar(name: session.displayName)),
                const SizedBox(height: 12),
                _NameRow(name: session.displayName),
                const SizedBox(height: 20),
                KamPanel(
                  child: Column(
                    children: [
                      SectionTitle(l.statsHeader),
                      ListenableBuilder(
                        listenable: KamProgress.instance..load(),
                        builder: (context, _) {
                          final k = KamProgress.instance;
                          final stars = k.stars;
                          return _StatRow(
                            asset: UiAsset.iconPower,
                            icon: Icons.auto_awesome,
                            label: l.kamLevel,
                            value: l.kamLevelValue(
                              k.level,
                              '${k.mertebe.name}${stars > 0 ? ' ${'★' * stars}' : ''}',
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 8),
                      _StatRow(
                        asset: UiAsset.iconPower,
                        icon: Icons.shield_moon,
                        label: l.warPower,
                        value: '${session.warPower}',
                      ),
                      const SizedBox(height: 8),
                      _StatRow(
                        asset: UiAsset.iconHeroCount,
                        icon: Icons.pets,
                        label: l.heroCount,
                        value: '${session.heroCount}',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                const _AccountPanel(),
                const SizedBox(height: 16),
                KamPanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SectionTitle(l.settingsTitle),
                      const LanguagePicker(),
                      const SizedBox(height: 12),
                      const CreditsLink(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

double _sideGap(BuildContext context) {
  final w = MediaQuery.sizeOf(context).width;
  return w > 592 ? (w - 592) / 2 : 0;
}

class _BigAvatar extends StatelessWidget {
  const _BigAvatar({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    if (!UiAssets.instance.has(UiAsset.avatarFrameLarge)) {
      return KamAvatar(name: name, size: 140);
    }
    return SizedBox.square(
      dimension: 150,
      child: Stack(
        alignment: Alignment.center,
        children: [
          KamAvatar(name: name, size: 104),
          Image.asset(UiAsset.avatarFrameLarge.path, fit: BoxFit.contain),
        ],
      ),
    );
  }
}

class _NameRow extends StatelessWidget {
  const _NameRow({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const SizedBox(width: 40),
        Flexible(
          child: Text(
            name,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: KamFonts.title,
              fontWeight: FontWeight.w700,
              fontSize: 24,
              color: KamColors.gold,
            ),
          ),
        ),
        const SizedBox(width: 8),
        KamIconButton(
          asset: UiAsset.iconEdit,
          icon: Icons.edit,
          tooltip: l.rename,
          size: 32,
          onPressed: () => _showRenameDialog(context, name),
        ),
      ],
    );
  }
}

Future<void> _showRenameDialog(BuildContext context, String current) async {
  final l = L.of(context);
  final session = AppScope.read(context);
  final messenger = ScaffoldMessenger.of(context);
  final saved = await showDialog<bool>(
    context: context,
    builder: (_) => _RenameDialog(session: session, current: current),
  );
  if (saved == true) {
    messenger.showSnackBar(parchmentSnack(l.saved));
  }
}

class _RenameDialog extends StatefulWidget {
  const _RenameDialog({required this.session, required this.current});

  final AppSession session;
  final String current;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final _controller = TextEditingController(text: widget.current);
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final l = L.of(context);
    if (DisplayName.normalize(_controller.text) == null) {
      setState(() => _error = l.renameInvalid);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.session.rename(_controller.text);
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = l.saveFailed;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    const ink = KamColors.ink;
    return ParchmentDialog(
      title: l.rename,
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: DisplayName.maxLength,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _save(),
        style: const TextStyle(color: ink, fontSize: 16),
        cursorColor: KamColors.emberDark,
        decoration: InputDecoration(
          labelText: l.playerName,
          hintText: l.renameHint,
          errorText: _error,
          filled: false,
          labelStyle: const TextStyle(color: KamColors.inkDim),
          floatingLabelStyle: const TextStyle(color: KamColors.inkDim),
          hintStyle: const TextStyle(color: KamColors.inkDim),
          counterStyle: const TextStyle(color: KamColors.inkDim),
          errorStyle: const TextStyle(color: KamColors.kilimRed),
          enabledBorder: const UnderlineInputBorder(
            borderSide: BorderSide(color: KamColors.inkDim),
          ),
          focusedBorder: const UnderlineInputBorder(
            borderSide: BorderSide(color: ink, width: 2),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          style: TextButton.styleFrom(foregroundColor: KamColors.inkDim),
          child: Text(l.cancel),
        ),
        SizedBox(
          width: 140,
          child: KamButton(label: l.save, busy: _busy, onPressed: _save),
        ),
      ],
    );
  }
}

class _StatRow extends StatelessWidget {
  const _StatRow({
    required this.asset,
    required this.icon,
    required this.label,
    required this.value,
  });

  final UiAsset asset;
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final row = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          SlotIcon(asset, icon, size: 26),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontFamily: KamFonts.title,
                fontWeight: FontWeight.w700,
                fontSize: 15,
              ),
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontFamily: KamFonts.title,
              fontWeight: FontWeight.w700,
              fontSize: 17,
              color: KamColors.gold,
            ),
          ),
        ],
      ),
    );
    if (UiAssets.instance.has(UiAsset.statRow)) {
      // Görselde ikon yuvası solda, yüksekliğin ortasında.
      final inSocket = Padding(
        padding: const EdgeInsets.only(left: 13, right: 16),
        child: Row(
          children: [
            SlotIcon(asset, icon, size: 26),
            const SizedBox(width: 32),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontFamily: KamFonts.title,
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
            ),
            Text(
              value,
              style: const TextStyle(
                fontFamily: KamFonts.title,
                fontWeight: FontWeight.w700,
                fontSize: 17,
                color: KamColors.gold,
              ),
            ),
          ],
        ),
      );
      return SizedBox(
        height: 52,
        child: NineSlice(UiAsset.statRow, child: inSocket),
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0x66000000),
        borderRadius: BorderRadius.circular(4),
        border: const Border(
          bottom: BorderSide(color: KamColors.kilimRed, width: 2),
        ),
      ),
      child: row,
    );
  }
}

class _AccountPanel extends StatefulWidget {
  const _AccountPanel();

  @override
  State<_AccountPanel> createState() => _AccountPanelState();
}

class _AccountPanelState extends State<_AccountPanel> {
  LinkProvider? _busy;

  Future<void> _link(LinkProvider provider) async {
    final l = L.of(context);
    final session = AppScope.read(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = provider);
    try {
      final result = await session.link(
        provider,
        () => _confirmSwitch(context),
      );
      if (result is Linked) {
        messenger.showSnackBar(parchmentSnack(l.linkDone));
      }
    } catch (e) {
      debugPrint('Hesap bağlama hatası: $e');
      messenger.showSnackBar(parchmentSnack(l.linkFailed));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final session = AppScope.of(context);
    final linked = session.linkedProviders;

    Widget providerButton(
      LinkProvider p,
      String linkLabel,
      String linkedLabel,
      IconData icon,
      bool available,
    ) {
      if (linked.contains(p)) {
        return Row(
          children: [
            const Icon(Icons.check_circle, color: KamColors.jade),
            const SizedBox(width: 8),
            Text(linkedLabel),
          ],
        );
      }
      return KamButton(
        label: linkLabel,
        icon: icon,
        kind: KamButtonKind.secondary,
        busy: _busy == p,
        onPressed: available && _busy == null ? () => _link(p) : null,
      );
    }

    return KamPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(l.accountHeader),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SlotIcon(
                UiAsset.iconLink,
                session.isGuest
                    ? Icons.warning_amber_rounded
                    : Icons.verified_user,
                size: 24,
                color: session.isGuest ? KamColors.ember : KamColors.jade,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  session.isGuest ? l.guestWarning : l.accountSafe,
                  style: const TextStyle(fontSize: 14, height: 1.35),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // Not: mağaza için Google/Apple butonları resmi marka görselleriyle
          // değiştirilecek (bkz. v3 prompt dosyası, 1.6 notu).
          providerButton(
            LinkProvider.google,
            l.linkGoogle,
            l.linkedGoogle,
            Icons.g_mobiledata,
            session.canLinkGoogle,
          ),
          if (session.canLinkApple) ...[
            const SizedBox(height: 10),
            providerButton(
              LinkProvider.apple,
              l.linkApple,
              l.linkedApple,
              Icons.apple,
              true,
            ),
          ],
          if (!session.canLinkGoogle &&
              !linked.contains(LinkProvider.google)) ...[
            const SizedBox(height: 8),
            Text(
              l.linkUnavailable,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: KamColors.boneDim),
            ),
          ],
        ],
      ),
    );
  }
}

/// Bağlanmak istenen hesabın zaten oyunu varsa sorulur.
Future<bool> _confirmSwitch(BuildContext context) async {
  final l = L.of(context);
  final go = await showParchmentDialog<bool>(
    context,
    title: l.switchTitle,
    message: l.switchBody,
    actions: [
      ParchmentAction(l.switchStay, false, primary: true),
      ParchmentAction(l.switchGo, true),
    ],
  );
  return go ?? false;
}
