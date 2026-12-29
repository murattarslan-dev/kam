/// Görünüş (Murat 29 Ara): avatar çerçevesi ve unvan plakası. Katalog ve
/// sahiplik kam_core'da (looks.dart); seçme penceresi profilden açılır.
library;

import 'package:flutter/material.dart';
import 'package:kam_core/kam_core.dart' show Look, LookKind, lookById, looks;

import '../economy/wallet.dart';
import '../l10n/tx.dart';
import '../server/game_server.dart';
import '../theme.dart';
import '../ui_assets.dart';
import '../widgets/kam_widgets.dart';
import '../widgets/parchment.dart';
import 'player_avatar.dart';

String lookName(Look l) => switch (l.id) {
  'frame_geyik' => tx('Altın Geyik', 'Golden Deer'),
  'frame_davul' => tx('Kam Davulu', 'Shaman Drum'),
  'frame_kece' => tx('Keçe', 'Felt'),
  'frame_ejder' => tx('Evren', 'Dragon'),
  'frame_tuy' => tx('Kartal', 'Eagle'),
  'frame_ayaz' => tx('Ayaz', 'Frost'),
  'frame_tamag' => tx('Tamag', 'Tamag'),
  'frame_agac' => tx('Hayat Ağacı', 'Tree of Life'),
  'title_kurt' => tx('Bozkır Kurdu', 'Steppe Wolf'),
  'title_altin' => tx('Altın Kağan', 'Golden Khagan'),
  'title_kilim' => tx('Toy Beyi', 'Feast Lord'),
  'title_kemik' => tx('Sürek Avcısı', 'Great Hunter'),
  'title_demir' => tx('Demirci', 'Blacksmith'),
  'title_tuy' => tx('Gök Eri', 'Sky Warrior'),
  _ => l.name,
};

String _eventName(String event) => switch (event) {
  'erlik' => tx('Erlik\'in Kapısı', 'Erlik\'s Gate'),
  'hidirellez' => tx('Hıdırellez', 'Hıdırellez'),
  _ => event,
};

/// Takılı görselin yolu; bilinmeyen ya da pakette olmayan kimlikte null.
String? lookPath(String? id, LookKind kind) {
  if (lookById[id]?.kind != kind) return null;
  final p = 'assets/ui/look/$id.webp';
  return UiAssets.instance.hasPath(p) ? p : null;
}

/// Unvan plakası. Bilinmeyen kimlikte hiçbir şey çizmez.
class TitlePlate extends StatelessWidget {
  const TitlePlate(this.id, {super.key, this.width = 170});

  final String? id;
  final double width;

  @override
  Widget build(BuildContext context) {
    final path = lookPath(id, LookKind.title);
    if (path == null) return const SizedBox.shrink();
    final name = lookName(lookById[id]!);
    return Semantics(
      label: name,
      excludeSemantics: true,
      child: SizedBox(
        width: width,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Image.asset(path, width: width),
            SizedBox(
              width: width * 0.62,
              height: width * 0.12,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  name,
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                    fontFamily: KamFonts.title,
                    fontWeight: FontWeight.w700,
                    fontSize: width * 0.068,
                    color: KamColors.bone,
                    shadows: const [Shadow(color: Colors.black, blurRadius: 3)],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bir oyuncunun taktığı unvan; yoksa yer kaplamaz.
class PlayerTitle extends StatelessWidget {
  const PlayerTitle({
    super.key,
    required this.playerId,
    this.width = 170,
    this.padding = EdgeInsets.zero,
  });

  final String? playerId;
  final double width;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: PlayerAvatars.looksChanged,
    builder: (_, _) {
      final id = PlayerAvatars.lookOf(playerId).title;
      if (lookPath(id, LookKind.title) == null) return const SizedBox.shrink();
      return Padding(
        padding: padding,
        child: TitlePlate(id, width: width),
      );
    },
  );
}

/// Çerçeve ve unvan seçme penceresi: sahip olunan takılır, olmayan
/// kristalle alınır, etkinliğe özel olanın nereden geldiği yazar.
Future<void> showLookPicker(BuildContext context, String name) =>
    showParchmentSheet<void>(
      context,
      title: tx('Çerçeve ve unvan', 'Frame and title'),
      builder: (_) => _LookPicker(name),
    );

class _LookPicker extends StatefulWidget {
  const _LookPicker(this.name);

  final String name;

  @override
  State<_LookPicker> createState() => _LookPickerState();
}

class _LookPickerState extends State<_LookPicker> {
  bool _busy = false;

  Future<void> _tap(LookKind kind, Look? look) async {
    if (_busy) return;
    final server = GameServer.instance;
    final owned = look == null || server.data.looks.contains(look.id);
    if (!owned) {
      if (look.event case final event?) {
        await showParchmentDialog<void>(
          context,
          title: lookName(look),
          message: tx(
            '${_eventName(event)} etkinliğinde kazanılır.',
            'Earned in the ${_eventName(event)} event.',
          ),
        );
        return;
      }
      if (Wallet.instance.crystals < look.price) {
        await showParchmentDialog<void>(
          context,
          title: lookName(look),
          message: tx(
            'Yeterli kristalin yok (${look.price} gerekli).',
            'Not enough crystals (${look.price} needed).',
          ),
        );
        return;
      }
      final ok = await showParchmentDialog<bool>(
        context,
        title: lookName(look),
        message: tx(
          '${look.price} kristale alıp takmak ister misin?',
          'Buy and wear it for ${look.price} crystals?',
        ),
        actions: [
          ParchmentAction(tx('Vazgeç', 'Cancel'), false),
          ParchmentAction(tx('Onayla', 'Confirm'), true, primary: true),
        ],
      );
      if (ok != true || !mounted) return;
    }
    setState(() => _busy = true);
    final r = owned
        ? await server.call('look_wear', {'kind': kind.name, 'look': look?.id})
        : await server.call('look_buy', {'look': look.id});
    if (!mounted) return;
    setState(() => _busy = false);
    if (!r.ok) {
      showParchmentNote(
        context,
        tx('Olmadı, yeniden dene.', 'That did not work, try again.'),
      );
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([GameServer.instance, PlayerAvatars.known]),
    builder: (context, _) {
      final d = GameServer.instance.data;
      Widget head(String text) => Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 8),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontFamily: KamFonts.title,
            fontWeight: FontWeight.w700,
            fontSize: 16,
          ),
        ),
      );
      Widget tile(LookKind kind, Look? look, double width, Widget art) {
        final worn = look?.id == d.worn[kind];
        final owned = look == null || d.looks.contains(look.id);
        final label = look == null ? tx('Sade', 'Plain') : lookName(look);
        return Semantics(
          button: true,
          selected: worn,
          label: owned ? label : '$label ${look.price}',
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _tap(kind, look),
            child: Container(
              width: width,
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                color: worn ? const Color(0x33B5541C) : Colors.transparent,
                border: Border.all(
                  color: worn ? KamColors.ember : Colors.transparent,
                  width: 2,
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  art,
                  const SizedBox(height: 4),
                  if (kind == LookKind.frame || look == null)
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(label, style: const TextStyle(fontSize: 12)),
                    ),
                  if (worn)
                    Text(
                      tx('Takılı', 'Worn'),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    )
                  else if (!owned && look.event != null)
                    Text(
                      tx('Etkinlik ödülü', 'Event reward'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 11,
                        fontStyle: FontStyle.italic,
                      ),
                    )
                  else if (!owned)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '${look.price}',
                          style: const TextStyle(
                            fontFamily: KamFonts.title,
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(width: 3),
                        const SlotIcon(
                          UiAsset.iconCrystal,
                          Icons.diamond,
                          size: 18,
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        );
      }

      Widget face(String? frame) => Padding(
        padding: const EdgeInsets.all(8),
        child: PlayerAvatars.avatar(
          PlayerAvatars.mine,
          name: widget.name,
          size: 72,
          frame: frame,
        ),
      );
      return Opacity(
        opacity: _busy ? 0.6 : 1,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              head(tx('Çerçeveler', 'Frames')),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 4,
                runSpacing: 4,
                children: [
                  tile(LookKind.frame, null, 104, face(null)),
                  for (final l in looks)
                    if (l.kind == LookKind.frame)
                      tile(l.kind, l, 104, face(l.id)),
                ],
              ),
              head(tx('Unvanlar', 'Titles')),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 4,
                runSpacing: 4,
                children: [
                  for (final l in looks)
                    if (l.kind == LookKind.title)
                      tile(l.kind, l, 214, TitlePlate(l.id, width: 200)),
                  tile(LookKind.title, null, 214, const SizedBox(height: 4)),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}
