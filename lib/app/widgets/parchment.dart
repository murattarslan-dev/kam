import 'package:flutter/material.dart';

import '../audio/tap_sound.dart';
import '../theme.dart';
import '../ui_assets.dart';
import 'kam_widgets.dart';
import 'nine_slice.dart';
import '../l10n/tx.dart';

/// Murat'ın parşömeni (hikaye kutusuyla aynı görsel): uyarılar, onaylar,
/// "yakında" bildirimleri ve savaş içi diyaloglar hep bunun üstünde
/// gösterilir (Murat 17 Ara). Metin koyu mürekkep renginde yazılır.
class ParchmentBox extends StatelessWidget {
  const ParchmentBox({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(40, 40, 40, 36),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final content = DefaultTextStyle.merge(
      style: const TextStyle(
        fontFamily: KamFonts.body,
        color: KamColors.ink,
        fontSize: 15,
        height: 1.35,
      ),
      child: IconTheme.merge(
        data: const IconThemeData(color: KamColors.ink),
        child: Theme(
          data: _inkFields(Theme.of(context)),
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
    if (!UiAssets.instance.has(UiAsset.dialogBox)) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xFFE9D9B4),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: KamColors.bronzeDark, width: 3),
        ),
        child: content,
      );
    }
    return NineSlice(UiAsset.dialogBox, child: content);
  }

  /// Uygulama teması koyu zemine göre açık yazılıdır; açık renkli parşömende
  /// yazı alanının metni, imleci, ipucu ve sayacı mürekkep olur (geri
  /// bildirim kutusu beyaz üstüne beyaz yazıyordu, 22 Ara).
  static ThemeData _inkFields(ThemeData t) {
    const dim = TextStyle(color: KamColors.inkDim);
    OutlineInputBorder border(Color c, [double w = 1.2]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: BorderSide(color: c, width: w),
    );
    return t.copyWith(
      textTheme: t.textTheme.copyWith(
        bodyLarge: t.textTheme.bodyLarge?.copyWith(color: KamColors.ink),
      ),
      textSelectionTheme: const TextSelectionThemeData(
        cursorColor: KamColors.emberDark,
        selectionColor: Color(0x559C4416),
        selectionHandleColor: KamColors.emberDark,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0x55FFF6DC),
        hintStyle: dim,
        labelStyle: dim,
        floatingLabelStyle: dim,
        helperStyle: dim,
        counterStyle: dim,
        errorStyle: const TextStyle(color: KamColors.kilimRed),
        enabledBorder: border(KamColors.inkDim),
        focusedBorder: border(KamColors.ink, 2),
        errorBorder: border(KamColors.kilimRed),
        focusedErrorBorder: border(KamColors.kilimRed, 2),
      ),
    );
  }
}

/// Parşömen başlığı: kazınmış serif, mürekkep.
class ParchmentTitle extends StatelessWidget {
  const ParchmentTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: TextAlign.center,
    style: const TextStyle(
      fontFamily: KamFonts.title,
      fontWeight: FontWeight.w900,
      fontSize: 19,
      letterSpacing: 1,
      color: KamColors.ink,
    ),
  );
}

/// Parşömen üstünde düğme: birincil seçim Kam düğmesi, diğerleri mürekkep
/// renkli yazı düğmesi.
class ParchmentAction {
  const ParchmentAction(this.label, this.value, {this.primary = false});

  final String label;
  final Object? value;
  final bool primary;
}

/// Ekranın ortasında parşömen diyalog. [actions] verilmezse yalnız "Tamam";
/// boş liste düğmesizdir (içerik kendi kapanır, ör. PvP savaş başı).
Future<T?> showParchmentDialog<T>(
  BuildContext context, {
  String? title,
  String? message,
  Widget? content,
  List<ParchmentAction>? actions,
  bool barrierDismissible = true,
}) {
  return showDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierColor: Colors.black54,
    builder: (ctx) => PopScope(
      canPop: barrierDismissible,
      child: ParchmentDialog(
        title: title,
        message: message,
        content: content,
        actions: [
          for (final a
              in actions ??
                  [ParchmentAction(tx('Tamam', 'OK'), null, primary: true)])
            a.primary
                ? KamButton(
                    label: a.label,
                    onPressed: () => Navigator.of(ctx).pop(a.value),
                  )
                : KamButton(
                    label: a.label,
                    kind: KamButtonKind.secondary,
                    onPressed: () => Navigator.of(ctx).pop(a.value),
                  ),
        ],
      ),
    ),
  );
}

/// Parşömen diyaloğun gövdesi; kendi düğmelerini veren diyaloglar
/// (ör. ad değiştirme) bunu doğrudan kullanır.
class ParchmentDialog extends StatelessWidget {
  const ParchmentDialog({
    super.key,
    this.title,
    this.message,
    this.content,
    this.actions = const [],
  });

  final String? title;
  final String? message;
  final Widget? content;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: const RoundedRectangleBorder(),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: ParchmentBox(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (title != null) ParchmentTitle(title!),
                if (title != null && (message != null || content != null))
                  const SizedBox(height: 10),
                if (message != null)
                  Text(message!, textAlign: TextAlign.center),
                if (message != null && content != null)
                  const SizedBox(height: 10),
                ?content,
                if (actions.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      for (final a in actions)
                        a is KamButton ? SizedBox(width: 170, child: a) : a,
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Kısa bildirim ("yakında", "kaydedildi", kural uyarısı): ekranın altında
/// küçük parşömen. [warn] kırmızı mürekkep.
SnackBar parchmentSnack(
  String text, {
  bool warn = false,
  Duration duration = const Duration(milliseconds: 2200),
}) {
  return SnackBar(
    backgroundColor: Colors.transparent,
    elevation: 0,
    padding: EdgeInsets.zero,
    behavior: SnackBarBehavior.floating,
    duration: duration,
    content: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: ParchmentBox(
          padding: const EdgeInsets.fromLTRB(44, 38, 44, 36),
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: warn ? KamColors.kilimRed : KamColors.ink,
            ),
          ),
        ),
      ),
    ),
  );
}

void showParchmentNote(
  BuildContext context,
  String text, {
  bool warn = false,
  Duration duration = const Duration(milliseconds: 2200),
}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(parchmentSnack(text, warn: warn, duration: duration));
}

/// Alttan açılan parşömen pencere (mucize seçimi, kahraman ayrıntısı,
/// günlük, savaş menüsü). Malzeme alt sayfası yerine şeffaf zemin üstünde
/// parşömen kutusu; [title] verilirse üstte kazınmış başlık.
Future<T?> showParchmentSheet<T>(
  BuildContext context, {
  String? title,
  required WidgetBuilder builder,
  double maxHeightFactor = 0.8,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    elevation: 0,
    barrierColor: Colors.black54,
    // Parşömenin dışındaki boş alan da perde sayılır: dokununca kapanır
    // (sayfa tam ekran olduğundan modalın kendi perdesine dokunulamıyordu).
    builder: (ctx) => GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => Navigator.of(ctx).maybePop(),
      // Yazı alanı olan sayfa klavyenin üstünde kalır.
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: SafeArea(
          child: Align(
            alignment: Alignment.bottomCenter,
            // Parşömenin içine dokunmak kapatmaz ve ses vermez.
            child: QuietTap(
              child: GestureDetector(
                onTap: () {},
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: 520,
                    maxHeight: MediaQuery.of(ctx).size.height * maxHeightFactor,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                    child: Stack(
                      children: [
                        ParchmentBox(
                          // Üst/alt pay kilim şeridini aşar; yazı şeride değmesin.
                          padding: const EdgeInsets.fromLTRB(36, 40, 36, 42),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (title != null) ...[
                                ParchmentTitle(title),
                                const SizedBox(height: 4),
                                const OrhunStrip(
                                  size: 12,
                                  color: KamColors.inkDim,
                                  opacity: 0.55,
                                ),
                                const SizedBox(height: 8),
                              ],
                              Flexible(child: builder(ctx)),
                            ],
                          ),
                        ),
                        Positioned(
                          top: 10,
                          right: 12,
                          child: ParchmentCloseButton(
                            onPressed: () => Navigator.of(ctx).maybePop(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Parşömenin köşesindeki kapat düğmesi: Murat'ın kılıçlı mum mührü
/// (görsel yoksa kilim kırmızısı yuvarlak üstünde çarpı).
class ParchmentCloseButton extends StatelessWidget {
  const ParchmentCloseButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final seal = UiAssets.instance.has(UiAsset.parchmentClose)
        ? Image.asset(
            UiAsset.parchmentClose.path,
            cacheWidth: 120,
            filterQuality: FilterQuality.medium,
          )
        : null;
    return Semantics(
      button: true,
      label: MaterialLocalizations.of(context).closeButtonLabel,
      child: GestureDetector(
        onTap: onPressed,
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsets.all(2),
          child: SizedBox(
            width: 38,
            height: 38,
            child:
                seal ??
                Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: KamColors.kilimRed,
                    border: Border.all(color: KamColors.inkDim, width: 1.4),
                    boxShadow: const [
                      BoxShadow(color: Color(0x66000000), blurRadius: 4),
                    ],
                  ),
                  child: const Icon(
                    Icons.close,
                    size: 20,
                    color: KamColors.bone,
                  ),
                ),
          ),
        ),
      ),
    );
  }
}

/// Parşömen üstünde dokunulan satır (menü maddesi, mucize): solda simge,
/// mürekkep yazı, altında ince ayraç. [enabled] değilse soluk.
class ParchmentRow extends StatelessWidget {
  const ParchmentRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.enabled = true,
    this.danger = false,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool enabled;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final color = danger ? KamColors.kilimRed : KamColors.ink;
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(6),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: KamColors.inkDim.withValues(alpha: 0.25),
              ),
            ),
          ),
          child: Row(
            children: [
              if (leading != null) ...[
                SizedBox.square(dimension: 30, child: leading),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontFamily: KamFonts.title,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                        color: color,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: KamColors.inkDim,
                        ),
                      ),
                  ],
                ),
              ),
              ?trailing,
            ],
          ),
        ),
      ),
    );
  }
}
