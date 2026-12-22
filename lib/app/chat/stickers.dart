import 'package:flutter/material.dart';
import 'package:kam_core/kam_core.dart';

import '../l10n/tx.dart';
import '../server/game_server.dart';
import '../theme.dart';
import '../ui_assets.dart';
import '../widgets/kam_widgets.dart';
import '../widgets/nine_slice.dart';
import '../widgets/parchment.dart';

/// Sohbet çıkartmaları (Murat 20-21 Ara). Katalog ve kurallar
/// packages/kam_core/lib/src/stickers.dart'ta; görseller
/// assets/stickers/KİMLİK.webp (512×512, saydam).

/// Çıkartmanın görsel yolu.
String stickerAsset(String id) => 'assets/stickers/$id.webp';

/// Mesajın tek satırlık önizlemesi (ana sayfa şeridi, özel sohbet listesi,
/// şikâyet penceresi): çıkartma ise yazıyla anılır.
String chatPreview(String body) =>
    stickerOf(body) == null ? body : tx('[Çıkartma]', '[Sticker]');

/// Setin görünen adı.
String stickerSetName(StickerSet s) => switch (s.id) {
  'insan' => tx('Yol Arkadaşları', 'Companions'),
  'nevruz' => tx('Nevruz', 'Nowruz'),
  'nardugan' => tx('Nardugan', 'Nardugan'),
  'tepegoz' => tx('Tepegöz', 'Tepegöz'),
  'sahmeran' => tx('Şahmeran', 'Shahmaran'),
  'alkarisi' => tx('Al Karısı', 'Al Karısı'),
  _ => s.id,
};

/// Kilitli setin nasıl açılacağı.
String stickerSetHow(StickerSet s) => switch (s.unlock) {
  StickerUnlock.varsayilan => '',
  StickerUnlock.etkinlik when s.id == 'nardugan' => tx(
    'Yeni Yıl Turnuvası ödülüyle açılır.',
    'Earned as a New Year Tournament reward.',
  ),
  StickerUnlock.etkinlik => tx(
    '${stickerSetName(s)} etkinliğinde görevlerle kazanılır.',
    'Earned through quests in the ${stickerSetName(s)} event.',
  ),
  StickerUnlock.satin => tx(
    '${s.price} kristalle açılır, kalıcıdır.',
    'Unlocks for ${s.price} crystals, forever.',
  ),
};

/// Sohbette çizilen çıkartma (balonsuz).
class StickerImage extends StatelessWidget {
  const StickerImage(this.id, {super.key, this.size = 128});

  final String id;
  final double size;

  @override
  Widget build(BuildContext context) => Image.asset(
    stickerAsset(id),
    width: size,
    height: size,
    fit: BoxFit.contain,
    filterQuality: FilterQuality.medium,
    errorBuilder: (_, _, _) => SizedBox.square(
      dimension: size,
      child: const Icon(
        Icons.emoji_emotions_outlined,
        color: KamColors.boneDim,
      ),
    ),
  );
}

/// Çıkartma seçme penceresi; seçilen çıkartmanın kimliğini döndürür.
/// Zemin parşömen değil, savaş ekranının deri ve kilimli paneli (Murat 21 Ara).
Future<String?> showStickerPicker(BuildContext context) =>
    showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      elevation: 0,
      barrierColor: Colors.black54,
      builder: (ctx) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => Navigator.of(ctx).maybePop(),
        child: SafeArea(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: GestureDetector(
              onTap: () {},
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: 520,
                  maxHeight: MediaQuery.of(ctx).size.height * 0.8,
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                  child: Stack(
                    children: [
                      _LeatherPanel(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              kamUpper(ctx, tx('Çıkartmalar', 'Stickers')),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontFamily: KamFonts.title,
                                fontWeight: FontWeight.w900,
                                fontSize: 18,
                                letterSpacing: 1,
                                color: KamColors.gold,
                              ),
                            ),
                            const SizedBox(height: 6),
                            const Flexible(child: _StickerPicker()),
                          ],
                        ),
                      ),
                      Positioned(
                        top: 4,
                        right: 6,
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
    );

/// Deri zemin, üstte kilim şeridi, bronz perçinli çerçeve (battlePanel);
/// görsel yoksa koyu deri kutu.
class _LeatherPanel extends StatelessWidget {
  const _LeatherPanel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!UiAssets.instance.has(UiAsset.battlePanel)) {
      return Container(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
        decoration: BoxDecoration(
          color: KamColors.leather,
          border: Border.all(color: KamColors.bronze, width: 2),
          borderRadius: BorderRadius.circular(10),
        ),
        child: child,
      );
    }
    return NineSlice(
      UiAsset.battlePanel,
      scale: 3.5,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(34, 46, 34, 34),
        child: child,
      ),
    );
  }
}

class _StickerPicker extends StatefulWidget {
  const _StickerPicker();

  @override
  State<_StickerPicker> createState() => _StickerPickerState();
}

class _StickerPickerState extends State<_StickerPicker> {
  String _set = stickerSets.first.id;
  bool _buying = false;

  Future<void> _buy(StickerSet s) async {
    if (_buying) return;
    final server = GameServer.instance;
    if (server.data.crystals < s.price) {
      showParchmentNote(
        context,
        tx(
          'Yeterli kristalin yok (${s.price} gerekli).',
          'Not enough crystals (${s.price} needed).',
        ),
        warn: true,
      );
      return;
    }
    final ok = await showParchmentDialog<bool>(
      context,
      title: stickerSetName(s),
      message: tx(
        '${s.price} kristale bu seti al?',
        'Buy this set for ${s.price} crystals?',
      ),
      actions: [
        ParchmentAction(tx('Vazgeç', 'Cancel'), false),
        ParchmentAction(tx('Al', 'Buy'), true, primary: true),
      ],
    );
    if (ok != true || !mounted) return;
    setState(() => _buying = true);
    final r = await server.call('sticker_buy', {'set': s.id});
    if (!mounted) return;
    setState(() => _buying = false);
    if (!r.ok) {
      showParchmentNote(
        context,
        tx('Satın alınamadı.', 'Purchase failed.'),
        warn: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: GameServer.instance,
    builder: (context, _) {
      final data = GameServer.instance.data;
      final set = stickerSetById[_set]!;
      final owned = data.ownsStickerSet(set.id);
      // Kısa ekranda (yatay telefon) pencere kayar.
      return SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Set sekmeleri: her setin ilk çıkartması; kilitliler soluk.
            SizedBox(
              height: 56,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  for (final s in stickerSets)
                    _SetTab(
                      set: s,
                      selected: s.id == _set,
                      locked: !data.ownsStickerSet(s.id),
                      onTap: () => setState(() => _set = s.id),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Text(
              stickerSetName(set),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: KamFonts.title,
                fontWeight: FontWeight.w700,
                fontSize: 15,
                color: KamColors.gold,
              ),
            ),
            if (!owned) ...[
              const SizedBox(height: 2),
              Text(
                stickerSetHow(set),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: KamColors.boneDim),
              ),
            ],
            const SizedBox(height: 6),
            GridView.count(
              crossAxisCount: 4,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 4,
              crossAxisSpacing: 4,
              children: [
                for (final id in set.stickers)
                  Semantics(
                    button: owned,
                    label: tx('Çıkartma', 'Sticker'),
                    child: GestureDetector(
                      onTap: owned ? () => Navigator.of(context).pop(id) : null,
                      child: Opacity(
                        opacity: owned ? 1 : 0.4,
                        child: StickerImage(id),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            if (!owned && set.unlock == StickerUnlock.satin) ...[
              const SizedBox(height: 8),
              Center(
                child: KamButton(
                  label: tx('${set.price} kristale al', 'Buy for ${set.price}'),
                  onPressed: _buying ? null : () => _buy(set),
                ),
              ),
            ],
          ],
        ),
      );
    },
  );
}

class _SetTab extends StatelessWidget {
  const _SetTab({
    required this.set,
    required this.selected,
    required this.locked,
    required this.onTap,
  });

  final StickerSet set;
  final bool selected;
  final bool locked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: stickerSetName(set),
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        width: 56,
        margin: const EdgeInsets.symmetric(horizontal: 3),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected ? KamColors.ember : Colors.transparent,
            width: 2,
          ),
          color: selected ? const Color(0x33000000) : null,
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Opacity(
              opacity: locked ? 0.4 : 1,
              child: StickerImage(set.stickers.first, size: 46),
            ),
            if (locked)
              const Positioned(
                right: 2,
                bottom: 2,
                child: Icon(Icons.lock, size: 16, color: KamColors.bone),
              ),
            if (locked && set.unlock == StickerUnlock.satin)
              const Positioned(
                left: 2,
                top: 2,
                child: SlotIcon(UiAsset.iconCrystal, Icons.diamond, size: 14),
              ),
          ],
        ),
      ),
    ),
  );
}
