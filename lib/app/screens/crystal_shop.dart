/// Pazar'ın Kristal bölümü (Murat 22 Ara: gerçek parayla yalnız kristal) ve
/// kristalle alınan sandıkların olasılık penceresi.
library;

import 'package:flutter/material.dart';
import 'package:kam_core/kam_core.dart';
import 'package:kam_engine/kam_engine.dart';

import '../../sandbox/texts.dart' show roleName;
import '../economy/crystal_store.dart';
import '../heroes/hero_catalog.dart';
import '../l10n/gen/app_localizations.dart';
import '../l10n/tx.dart';
import '../theme.dart';
import '../ui_assets.dart';
import '../widgets/kam_widgets.dart';
import '../widgets/nine_slice.dart';
import '../widgets/parchment.dart';

String crystalPackName(CrystalPack p) => switch (p.id) {
  'kristal_1' => tx('Bir avuç kristal', 'Handful of crystals'),
  'kristal_2' => tx('Kristal kesesi', 'Pouch of crystals'),
  'kristal_3' => tx('Kristal heybesi', 'Saddlebag of crystals'),
  _ => tx('Kristal hazinesi', 'Hoard of crystals'),
};

/// Mağaza haberini ekranın altında gösterir.
void showCrystalNews(BuildContext context, (CrystalNews, int) news) {
  final (kind, n) = news;
  final text = switch (kind) {
    CrystalNews.received => tx(
      '${kamNum(n)} kristal hesabına eklendi.',
      '${kamNum(n)} crystals added to your account.',
    ),
    CrystalNews.pending => tx(
      'Ödemen bekliyor. Tamamlanınca kristaller hesabına eklenecek.',
      'Your payment is pending. Crystals arrive once it completes.',
    ),
    CrystalNews.failed => tx(
      'Satın alma tamamlanamadı. Ödeme alındıysa oyunu yeniden açınca '
          'kristaller gelir.',
      'The purchase could not be completed. If you were charged, reopen the '
          'game to receive your crystals.',
    ),
  };
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(parchmentSnack(text, warn: kind == CrystalNews.failed));
}

class CrystalShopView extends StatelessWidget {
  const CrystalShopView({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: CrystalStore.instance,
    builder: (context, _) {
      final store = CrystalStore.instance;
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 16),
            children: [
              SectionTitle(tx('Kristal al', 'Buy crystals')),
              for (final o in store.offers)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _PackCard(offer: o, store: store),
                ),
              const SizedBox(height: 6),
              if (store.offers.any((o) => o.preview)) ...[
                Text(
                  tx(
                    'Satış henüz açılmadı, fiyatlar örnektir.',
                    'Not on sale yet. Prices are examples.',
                  ),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: KamColors.gold,
                    shadows: [Shadow(color: Colors.black, blurRadius: 6)],
                  ),
                ),
                const SizedBox(height: 6),
              ],
              Text(
                tx(
                  'Kristalle kadronun canını doldurabilir, değerli sandık ve '
                      'çıkartma seti alabilirsin. Ödeme ${store.storeName} '
                      'üzerinden yapılır.',
                  'Use crystals to heal your squad, buy valuable chests and '
                      'sticker sets. Payment is handled by '
                      '${store.storeName}.',
                ),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  color: KamColors.bone,
                  shadows: [Shadow(color: Colors.black, blurRadius: 6)],
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Deneme sürümünde satın alma düğmesi: ödeme açılmaz, kristal verilmez.
void _notOnSale(BuildContext context) => showParchmentDialog<void>(
  context,
  title: tx('Satış henüz açılmadı', 'Not on sale yet'),
  message: tx(
    'Bu bir önizleme. Ödeme alınmadı ve kristal eklenmedi. Paketler Google '
        "Play'de satışa açılınca buradan alabileceksin.",
    'This is a preview. You were not charged and no crystals were added. '
        'Packs can be bought here once they go on sale on Google Play.',
  ),
);

class _PackCard extends StatelessWidget {
  const _PackCard({required this.offer, required this.store});

  final CrystalOffer offer;
  final CrystalStore store;

  @override
  Widget build(BuildContext context) {
    final p = offer.pack;
    final can = store.buying == null;
    return NineSlice(
      UiAsset.battlePanel,
      scale: 8,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 14, 12),
        child: Row(
          children: [
            const SlotIcon(UiAsset.iconCrystal, Icons.diamond, size: 44),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    tx(
                      '${kamNum(p.crystals)} kristal',
                      '${kamNum(p.crystals)} crystals',
                    ),
                    style: const TextStyle(
                      fontFamily: KamFonts.title,
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                      color: KamColors.bone,
                    ),
                  ),
                  Text(
                    crystalPackName(p),
                    style: const TextStyle(
                      fontSize: 12,
                      color: KamColors.boneDim,
                    ),
                  ),
                  if (p.bonus > 0)
                    Text(
                      tx(
                        '${kamNum(p.bonus)} bonus içinde',
                        'includes ${kamNum(p.bonus)} bonus',
                      ),
                      style: const TextStyle(
                        fontSize: 12,
                        color: KamColors.gold,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            KamFrame(
              enabled: can,
              onTap: !can
                  ? null
                  : offer.preview
                  ? () => _notOnSale(context)
                  : () => store.buy(offer),
              semanticLabel: tx(
                'Satın al ${offer.price}',
                'Buy ${offer.price}',
              ),
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: store.buying == p.id
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: KamColors.gold,
                      ),
                    )
                  : ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 110),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          offer.price,
                          // Para simgeleri (₺) cihazın yazı tipinden gelir; Cinzel'in
                          // yanında sırıtmasın diye fiyat düz yazıyla.
                          style: const TextStyle(
                            fontFamily: KamFonts.body,
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                            color: KamColors.gold,
                          ),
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

/// Yüzde, bir basamakla: %5,6 / 5.6%.
String _pct(double v) {
  final s = (v * 100).toStringAsFixed(1);
  return tx('%${s.replaceAll('.', ',')}', '$s%');
}

/// Sandıktan ne, hangi olasılıkla çıkar (Google Play ve App Store kuralı: rastgele içerik
/// satın almadan önce açıkça gösterilir). Oranlar çekilişin kendi
/// kuralından hesaplanır.
Future<void> showChestOdds(BuildContext context, ChestKind kind) {
  final l = L.of(context);
  final spec = ChestSpec.of(kind);
  final odds = shardOdds(coreHeroes);
  const ink = TextStyle(fontSize: 13, color: KamColors.ink);
  final bold = ink.copyWith(fontWeight: FontWeight.w700);
  Widget row(String a, String b, TextStyle s) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 1.5),
    child: Row(
      children: [
        Expanded(child: Text(a, style: s)),
        const SizedBox(width: 8),
        Text(b, style: s),
      ],
    ),
  );
  return showParchmentDialog<void>(
    context,
    title: tx('Sandık olasılıkları', 'Chest odds'),
    content: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          tx('Her sandıkta kesin çıkar:', 'Every chest contains:'),
          style: bold,
        ),
        row(l.resAkce, kamNum(spec.akce), ink),
        row(
          tx('Seçtiğin kahramanın parçası', 'Shards of a hero you choose'),
          '${spec.choiceShards}',
          ink,
        ),
        row(
          tx('Rastgele kahraman parçası', 'Random hero shards'),
          '${spec.shards}',
          ink,
        ),
        if (spec.ore > 0)
          row(
            tx(
              'Rastgele cevher (6 tür, her biri ${_pct(1 / 6)})',
              'Random ore (6 kinds, ${_pct(1 / 6)} each)',
            ),
            '${spec.ore}',
            ink,
          ),
        const SizedBox(height: 10),
        Text(
          tx(
            'Her rastgele parçanın kahramanı ayrı çekilir:',
            'The hero of each random shard is drawn separately:',
          ),
          style: bold,
        ),
        for (final role in Role.values) ...[
          const SizedBox(height: 6),
          row(
            roleName(role),
            _pct(
              odds.entries
                  .where((e) => e.key.role == role)
                  .fold(0, (s, e) => s + e.value),
            ),
            bold,
          ),
          for (final h in heroCatalog)
            if (odds.keys
                    .where((d) => d.id == h.id && d.role == role)
                    .firstOrNull
                case final d?)
              row('   ${h.name(l)}', _pct(odds[d]!), ink),
        ],
      ],
    ),
  );
}
