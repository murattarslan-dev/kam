/// Pazar sekmesi (Murat 20 Ara): üç bölüm. Raflar (bizim günlük sattığımız
/// mallar), Oba (oba içi oyuncu teklifleri; obalar gelince) ve Takas (her
/// şeyi her şeyle, bedelli; oyuncu ilk ikisinde bulamadığını buradan alır).
///
/// Takas: üstte "Ver" ve "Al" kutuları (dokununca seçim listesi), ortada
/// alınacak miktar, altta verilecek miktar ve Pazar bedeli.
library;

import 'package:flutter/material.dart';
import 'package:kam_core/kam_core.dart' show EconomyRules, coreHeroById;
import 'package:kam_engine/kam_engine.dart';

import '../analytics/play_log.dart';
import '../ads/ads.dart';
import '../ads/watch_ad.dart';
import '../economy/chests.dart';
import '../economy/crystal_store.dart';
import '../economy/market.dart';
import '../economy/shelves.dart';
import '../economy/wallet.dart';
import '../heroes/hero_catalog.dart';
import '../heroes/hero_progress.dart';
import '../l10n/gen/app_localizations.dart';
import '../l10n/tx.dart';
import '../oba/oba_market.dart';
import '../theme.dart';
import '../ui_assets.dart';
import '../widgets/kam_widgets.dart';
import '../widgets/nine_slice.dart';
import '../widgets/parchment.dart';
import '../../sandbox/badges.dart' show RoleBadge;
import '../../sandbox/battle_hud.dart';
import '../../sandbox/texts.dart' show roleName, teamName;
import 'chest_open.dart';
import 'crystal_market.dart';
import 'crystal_shop.dart';
import 'inventory_panel.dart' show oreIconPath;

/// Takas kaleminin adı.
String tradeItemName(L l, TradeItem item) => switch (item.kind) {
  TradeKind.akce => l.resAkce,
  TradeKind.ore => l.oreOf(elementLabel(l, item.element!)),
  TradeKind.shard => l.marketShardOf(item.hero?.name(l) ?? item.heroId!),
  TradeKind.crystal => l.resCrystal,
  TradeKind.chest => chestName(l, item.chest!),
};

String chestName(L l, ChestKind k) => switch (k) {
  ChestKind.daily => l.chestDaily,
  ChestKind.valuable => l.chestValuable,
  ChestKind.event => l.chestEvent,
};

UiAsset chestAsset(ChestKind k) => switch (k) {
  ChestKind.daily => UiAsset.chestDaily,
  ChestKind.valuable => UiAsset.chestValuable,
  ChestKind.event => UiAsset.chestEvent,
};

/// Takas kaleminin ikonu: akçe, cevher ya da kahramanın portresi.
class TradeItemIcon extends StatelessWidget {
  const TradeItemIcon(this.item, {super.key, this.size = 40});

  final TradeItem item;
  final double size;

  @override
  Widget build(BuildContext context) {
    switch (item.kind) {
      case TradeKind.akce:
        return SlotIcon(UiAsset.iconAkce, Icons.toll, size: size);
      case TradeKind.crystal:
        return SlotIcon(UiAsset.iconCrystal, Icons.diamond, size: size);
      case TradeKind.chest:
        return SlotIcon(chestAsset(item.chest!), Icons.inventory_2, size: size);
      case TradeKind.ore:
        final e = item.element!;
        final path = oreIconPath(e) ?? elementIconPath(e);
        return SizedBox(
          width: size,
          height: size,
          child: path == null
              ? Icon(elementIcon(e), color: elementTint(e), size: size * 0.8)
              : Image.asset(path, fit: BoxFit.contain),
        );
      case TradeKind.shard:
        final h = item.hero;
        final owned = h != null && HeroProgress.owns(h.id);
        final art = h?.art(owned ? HeroProgress.ownedTier(h.id) : 1);
        return SizedBox(
          width: size,
          height: size,
          child: Stack(
            fit: StackFit.expand,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: KamColors.leatherDeep,
                  border: Border.all(
                    color: h == null ? KamColors.bronze : teamTint(h.team),
                    width: 1.5,
                  ),
                ),
                child: ClipOval(
                  child: art == null
                      ? const Icon(Icons.pets, color: KamColors.boneDim)
                      : FocusedArt(
                          art,
                          focus: art == h!.art(1) ? h.cardFocus : null,
                          cache: 160,
                        ),
                ),
              ),
              if (UiAssets.instance.has(UiAsset.iconShard))
                Align(
                  alignment: Alignment.bottomRight,
                  child: SizedBox(
                    width: size * 0.32,
                    height: size * 0.32,
                    child: const AssetOr(
                      UiAsset.iconShard,
                      fit: BoxFit.contain,
                      fallback: SizedBox.shrink(),
                    ),
                  ),
                ),
            ],
          ),
        );
    }
  }
}

class TradePanel extends StatefulWidget {
  const TradePanel({super.key});

  @override
  State<TradePanel> createState() => _TradePanelState();
}

class _TradePanelState extends State<TradePanel> {
  TradeItem _give = const TradeItem.akce();
  TradeItem? _take;
  int _amount = 1;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    // Varsayılan: akçeyle, elde en az olan cevher.
    var e = HeroElement.values.first;
    for (final x in HeroElement.values) {
      if (Wallet.instance.oreOf(x) < Wallet.instance.oreOf(e)) e = x;
    }
    _take = TradeItem.ore(e);
  }

  Future<void> _pick({required bool give}) async {
    final picked = await showModalBottomSheet<TradeItem>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      elevation: 0,
      builder: (_) =>
          TradeItemPicker(give: give, exclude: give ? _take : _give),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (give) {
        _give = picked;
      } else {
        _take = picked;
      }
      _amount = 1;
    });
  }

  void _swap() {
    final t = _take;
    if (t == null) return;
    setState(() {
      _take = _give;
      _give = t;
      _amount = 1;
    });
  }

  void _snack(String text, {bool warn = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(parchmentSnack(text, warn: warn));
  }

  Future<void> _trade() async {
    final take = _take;
    if (take == null || _busy) return;
    final l = L.of(context);
    setState(() => _busy = true);
    final opened = <String>{};
    final r = await Market.trade(_give, take, _amount, opened: opened);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _amount = 1;
    });
    switch (r) {
      case TradeResult.ok:
        _snack(
          heroUnlockNote(l, opened: opened, gained: [?take.heroId]) ??
              l.marketDone,
        );
      case TradeResult.same:
        _snack(l.marketSame, warn: true);
      case TradeResult.nothing:
      case TradeResult.notEnough:
        _snack(l.marketNotEnough, warn: true);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([Wallet.instance, HeroProgress.listenable]),
    builder: (context, _) => _build(context),
  );

  Widget _build(BuildContext context) {
    final l = L.of(context);
    final take = _take;
    final maxN = take == null ? 0 : Market.maxFor(_give, take);
    final cost = take == null ? 0 : Market.costFor(_give, take, _amount);
    final enough = take != null && cost <= _give.owned && _give != take;
    void setAmount(int n) => setState(() => _amount = n < 1 ? 1 : n);
    final feePct = (Market.fee * 100).round();
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
          children: [
            SectionTitle(l.marketTrade),
            Text(
              l.marketIntro,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                color: KamColors.bone,
                shadows: _shade,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: TradeItemBox(
                    label: l.marketGive,
                    item: _give,
                    onTap: () => _pick(give: true),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Semantics(
                    button: true,
                    label: l.marketSwap,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: take == null ? null : _swap,
                      child: const SlotIcon(
                        UiAsset.battleIconSwap,
                        Icons.swap_horiz,
                        size: 46,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: TradeItemBox(
                    label: l.marketTake,
                    item: take,
                    onTap: () => _pick(give: false),
                  ),
                ),
              ],
            ),
            if (take != null) ...[
              const SizedBox(height: 10),
              Text(
                l.marketRate(
                  tradeItemName(l, take),
                  _rateText(
                    Market.costFor(_give, take, 1) == 0
                        ? 0
                        : take.value / ((1 - Market.fee) * _give.value),
                  ),
                  tradeItemName(l, _give),
                ),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  color: KamColors.bone,
                  shadows: _shade,
                ),
              ),
              const SizedBox(height: 14),
              TradeAmountRow(
                amount: _amount,
                max: maxN,
                onChanged: setAmount,
                maxLabel: l.marketMax,
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    l.marketCost(kamNum(cost)),
                    style: TextStyle(
                      shadows: _shade,
                      fontFamily: KamFonts.title,
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                      color: enough ? KamColors.bone : KamColors.kilimRed,
                    ),
                  ),
                  const SizedBox(width: 6),
                  TradeItemIcon(_give, size: 22),
                ],
              ),
              const SizedBox(height: 12),
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 280),
                  child: KamButton(
                    label: l.marketDo,
                    icon: Icons.handshake,
                    asset: UiAsset.iconTrade,
                    busy: _busy,
                    onPressed: enough ? _trade : null,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 18),
            Text(
              '${l.marketFee(feePct)} · ${l.marketFeeResearch}\n'
              '${l.marketCrystalNote}',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                fontStyle: FontStyle.italic,
                color: KamColors.boneDim,
                shadows: _shade,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Oran metni: tam sayıysa tam, değilse bir basamak.
  static String _rateText(double v) {
    if ((v - v.round()).abs() < 0.05) return kamNum(v.round());
    return v.toStringAsFixed(v < 1 ? 2 : 1).replaceAll('.', ',');
  }
}

/// Arka plan görselinin üstündeki serbest yazılar okunsun diye gölge.
const _shade = [Shadow(color: Colors.black, blurRadius: 6)];

/// "Ver" / "Al" kutusu: başlık, ikon, ad, eldeki miktar.
class TradeItemBox extends StatelessWidget {
  const TradeItemBox({
    super.key,
    required this.label,
    required this.item,
    required this.onTap,
  });

  final String label;
  final TradeItem? item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final it = item;
    return KamFrame(
      onTap: onTap,
      semanticLabel: it == null ? label : '$label: ${tradeItemName(l, it)}',
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            kamUpper(context, label),
            style: const TextStyle(
              fontFamily: KamFonts.title,
              fontWeight: FontWeight.w700,
              fontSize: 13,
              color: KamColors.gold,
            ),
          ),
          const SizedBox(height: 6),
          if (it == null)
            const Icon(
              Icons.add_circle_outline,
              color: KamColors.boneDim,
              size: 44,
            )
          else
            TradeItemIcon(it, size: 48),
          const SizedBox(height: 4),
          SizedBox(
            height: 32,
            child: Center(
              child: Text(
                it == null ? l.marketPick : tradeItemName(l, it),
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, color: KamColors.bone),
              ),
            ),
          ),
          if (it != null)
            Text(
              l.marketHave(kamNum(it.owned)),
              style: const TextStyle(fontSize: 11, color: KamColors.boneDim),
            ),
        ],
      ),
    );
  }
}

/// Alınacak miktar: −10, −1, sayı, +1, +10, En çok.
class TradeAmountRow extends StatelessWidget {
  const TradeAmountRow({
    super.key,
    required this.amount,
    required this.max,
    required this.onChanged,
    required this.maxLabel,
  });

  final int amount;
  final int max;
  final ValueChanged<int> onChanged;
  final String maxLabel;

  @override
  Widget build(BuildContext context) {
    Widget step(String text, int delta) =>
        _StepButton(text: text, onTap: () => onChanged(amount + delta));
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 6,
      runSpacing: 6,
      children: [
        step('−10', -10),
        step('−1', -1),
        _AmountBox(
          child: Text(
            kamNum(amount),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: KamFonts.title,
              fontWeight: FontWeight.w700,
              fontSize: 24,
              color: KamColors.bone,
            ),
          ),
        ),
        step('+1', 1),
        step('+10', 10),
        _StepButton(
          text: maxLabel,
          onTap: max > 0 ? () => onChanged(max) : null,
        ),
      ],
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({required this.text, required this.onTap});

  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => KamFrame(
    onTap: onTap,
    enabled: onTap != null,
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    child: Text(
      text,
      style: const TextStyle(
        fontFamily: KamFonts.title,
        fontWeight: FontWeight.w700,
        fontSize: 14,
        color: KamColors.bone,
      ),
    ),
  );
}

/// Seçim listesi: akçe, altı cevher, bütün kahramanların parçaları.
/// Verirken elde olmayan soluk ve seçilemez.
class TradeItemPicker extends StatelessWidget {
  const TradeItemPicker({super.key, required this.give, required this.exclude});

  final bool give;
  final TradeItem? exclude;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    Widget tile(TradeItem item) {
      final have = item.owned;
      final enabled = item != exclude && (!give || have > 0);
      return SizedBox(
        width: 84,
        child: KamFrame(
          enabled: enabled,
          onTap: enabled ? () => Navigator.of(context).pop(item) : null,
          semanticLabel: tradeItemName(l, item),
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          child: Opacity(
            opacity: enabled ? 1 : 0.4,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TradeItemIcon(item, size: 38),
                const SizedBox(height: 2),
                Text(
                  kamNum(have),
                  style: const TextStyle(
                    fontFamily: KamFonts.title,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: KamColors.bone,
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    switch (item.kind) {
                      TradeKind.akce => l.resAkce,
                      TradeKind.ore => elementLabel(l, item.element!),
                      TradeKind.shard => item.hero?.name(l) ?? '',
                      _ => tradeItemName(l, item),
                    },
                    style: const TextStyle(
                      fontSize: 10,
                      color: KamColors.boneDim,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // Parçalar: elde olanlar önce, sonra katalog sırası.
    final heroes = [...heroCatalog];
    if (give) {
      heroes.sort(
        (a, b) =>
            TradeItem.shard(b.id).owned.compareTo(TradeItem.shard(a.id).owned),
      );
    }
    Widget wrap(List<TradeItem> items) => Wrap(
      alignment: WrapAlignment.center,
      spacing: 6,
      runSpacing: 6,
      children: [for (final i in items) tile(i)],
    );
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 0.95,
      builder: (context, scroll) => _PickerFrame(
        child: ListView(
          controller: scroll,
          padding: const EdgeInsets.fromLTRB(14, 22, 14, 22),
          children: [
            SectionTitle(give ? l.marketPickGive : l.marketPickTake),
            wrap([
              const TradeItem.akce(),
              for (final e in HeroElement.values) TradeItem.ore(e),
            ]),
            const SizedBox(height: 14),
            SectionTitle(l.invShards),
            wrap([for (final h in heroes) TradeItem.shard(h.id)]),
          ],
        ),
      ),
    );
  }
}

/// Seçim penceresinin çerçevesi: bronz perçinli panel (dialogPanel); görsel
/// yoksa koyu deri kutu.
class _PickerFrame extends StatelessWidget {
  const _PickerFrame({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 560),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(6, 0, 6, 6),
        child: UiAssets.instance.has(UiAsset.dialogPanel)
            ? NineSlice(UiAsset.dialogPanel, scale: 5, child: child)
            : DecoratedBox(
                decoration: BoxDecoration(
                  color: KamColors.leather,
                  border: Border.all(color: KamColors.bronze, width: 2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: child,
              ),
      ),
    ),
  );
}

/// Miktar sayısının yuvası: yazı alanı çerçevesi (textField).
class _AmountBox extends StatelessWidget {
  const _AmountBox({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final inner = Container(
      constraints: const BoxConstraints(minWidth: 76),
      height: 46,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      alignment: Alignment.center,
      child: child,
    );
    if (!UiAssets.instance.has(UiAsset.textField)) return inner;
    return IntrinsicWidth(child: NineSlice(UiAsset.textField, child: inner));
  }
}

/// Kristal bölümü yalnız satış açıkken görünür ([CrystalStore.open]), Mağaza
/// sunucu açık tutarken ([Shelves.shopOpen]).
enum MarketTab {
  shelves('pazar'),
  oba('pazar/boy'),
  trade('pazar/takas'),
  shop('pazar/magaza'),
  crystals('pazar/kristal');

  const MarketTab(this.seen);

  /// Ekran kaydındaki adı (analytics/play_log.dart).
  final String seen;
}

/// Pazar: üstte terazi ve üç sekme, altında seçili bölüm.
class MarketPanel extends StatefulWidget {
  const MarketPanel({super.key, this.initial = MarketTab.shelves});

  final MarketTab initial;

  @override
  State<MarketPanel> createState() => _MarketPanelState();
}

class _MarketPanelState extends State<MarketPanel> {
  late MarketTab _tab = widget.initial;

  @override
  void initState() {
    super.initState();
    Shelves.instance.load();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([CrystalStore.instance, Shelves.instance]),
    builder: (context, _) => _build(context),
  );

  Widget _build(BuildContext context) {
    final l = L.of(context);
    bool shown(MarketTab t) => switch (t) {
      MarketTab.crystals => CrystalStore.instance.open,
      MarketTab.shop => Shelves.instance.shopOpen,
      _ => true,
    };
    final tab = shown(_tab) ? _tab : MarketTab.shelves;
    String label(MarketTab t) => switch (t) {
      MarketTab.shelves => l.marketShelves,
      MarketTab.oba => l.marketOba,
      MarketTab.trade => l.marketTrade,
      MarketTab.shop => tx('Mağaza', 'Store'),
      MarketTab.crystals => l.resCrystal,
    };
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (UiAssets.instance.has(UiAsset.iconMarket))
                const Padding(
                  padding: EdgeInsets.only(right: 8),
                  child: SlotIcon(
                    UiAsset.iconMarket,
                    Icons.storefront,
                    size: 44,
                  ),
                ),
              for (final t in MarketTab.values)
                if (shown(t))
                  Flexible(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: KamFrame(
                        selected: t == tab,
                        semanticLabel: label(t),
                        padding: const EdgeInsets.fromLTRB(10, 7, 10, 7),
                        onTap: () {
                          PlayLog.instance.tab(context, t.seen);
                          setState(() => _tab = t);
                        },
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            label(t),
                            style: TextStyle(
                              fontFamily: KamFonts.title,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                              color: t == tab ? KamColors.gold : KamColors.bone,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
            ],
          ),
        ),
        Expanded(
          child: switch (tab) {
            MarketTab.shelves => const _ShelvesView(),
            MarketTab.oba => const ObaMarketView(),
            MarketTab.trade => const TradePanel(),
            MarketTab.shop => const CrystalMarketView(),
            MarketTab.crystals => const CrystalShopView(),
          },
        ),
      ],
    );
  }
}

/// Raflar: günün malları, her birinde günlük kalan hak ve fiyat düğmesi.
class _ShelvesView extends StatefulWidget {
  const _ShelvesView();

  @override
  State<_ShelvesView> createState() => _ShelvesViewState();
}

class _ShelvesViewState extends State<_ShelvesView> {
  String? _busy;

  /// Günlük sandık alındıysa bir tane daha, reklam izleyerek.
  Future<void> _adChest() async {
    if (_busy != null) return;
    setState(() => _busy = 'ad');
    final ok =
        await watchRewardedAd(context) && await Chests.instance.takeAdChest();
    if (!mounted) return;
    setState(() => _busy = null);
    if (ok) await openChestFlow(context, ChestKind.daily);
  }

  void _note(String text, {bool warn = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(parchmentSnack(text, warn: warn));
  }

  Future<bool> _confirmCrystals(int price, String title, String text) =>
      confirmCrystals(context, price, title, text);

  Future<void> _refresh() async {
    if (_busy != null) return;
    const price = EconomyRules.crystalShelfRefresh;
    final ok = await _confirmCrystals(
      price,
      tx('Rafları yenile', 'Refresh the shelves'),
      tx(
        '$price kristale kahraman, cevher, takas ve kese rafları değişsin mi? '
            'Sandıklar aynı kalır. Yeni gelenler rastgeledir; bir raftaki '
            'her çeşidin gelme olasılığı eşittir.',
        'Change the hero, ore, exchange and pouch shelves for $price '
            'crystals? Chests stay the same. New offers are random, and every '
            'kind on a shelf is equally likely.',
      ),
    );
    if (!ok || _busy != null) return;
    setState(() => _busy = 'refresh');
    final r = await Shelves.instance.refresh();
    if (!mounted) return;
    setState(() => _busy = null);
    _note(switch (r) {
      ShelfResult.ok => tx('Raflar yenilendi.', 'Shelves refreshed.'),
      ShelfResult.soldOut => L.of(context).marketSoldOut,
      ShelfResult.notEnough => L.of(context).marketNotEnough,
    }, warn: r != ShelfResult.ok);
  }

  Future<void> _pouch(PouchKind kind) async {
    if (_busy != null) return;
    final l = L.of(context);
    final id = await showParchmentSheet<String>(
      context,
      title: tx('Hangi kahraman?', 'Which hero?'),
      builder: (_) => _PouchPicker(kind),
    );
    if (id == null || !mounted) return;
    final hero = coreHeroById[id]!;
    final n = kind.shardsOf(hero);
    const price = EconomyRules.crystalPouch;
    final name = TradeItem.shard(id).hero?.name(l) ?? id;
    final ok = await _confirmCrystals(
      price,
      pouchName(kind),
      tx(
        '$price kristale $n parça: $name.',
        '$n shards for $price crystals: $name.',
      ),
    );
    if (!ok || _busy != null) return;
    setState(() => _busy = kind.name);
    final opened = <String>{};
    final r = await Shelves.instance.buyPouch(kind, id, opened: opened);
    if (!mounted) return;
    setState(() => _busy = null);
    _note(switch (r) {
      ShelfResult.ok =>
        heroUnlockNote(l, opened: opened, gained: [id]) ?? l.marketBought,
      ShelfResult.soldOut => l.marketSoldOut,
      ShelfResult.notEnough => l.marketNotEnough,
    }, warn: r != ShelfResult.ok);
  }

  Future<void> _buy(ShelfOffer o) async {
    final l = L.of(context);
    setState(() => _busy = o.id);
    final opened = <String>{};
    final r = await Shelves.instance.buy(o, opened: opened);
    if (!mounted) return;
    setState(() => _busy = null);
    // Sandık alınınca hemen açılış ekranı (açmazsa Envanter'de kalır).
    if (r == ShelfResult.ok && o.item.kind == TradeKind.chest) {
      await openChestFlow(context, o.item.chest!);
      return;
    }
    final text = switch (r) {
      ShelfResult.ok =>
        heroUnlockNote(l, opened: opened, gained: [?o.item.heroId]) ??
            l.marketBought,
      ShelfResult.soldOut => l.marketSoldOut,
      ShelfResult.notEnough => l.marketNotEnough,
    };
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(parchmentSnack(text, warn: r != ShelfResult.ok));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      Shelves.instance,
      Wallet.instance,
      HeroProgress.listenable,
      Ads.instance,
    ]),
    builder: (context, _) {
      final l = L.of(context);
      final left = Shelves.untilRefresh();
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 16),
            children: [
              SectionTitle(l.marketShelvesTitle),
              Text(
                l.marketRefreshIn(left.inHours, left.inMinutes % 60),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  color: KamColors.bone,
                  shadows: _shade,
                ),
              ),
              const SizedBox(height: 8),
              Center(
                child: CrystalButton(
                  label: tx('Rafları yenile', 'Refresh shelves'),
                  price: EconomyRules.crystalShelfRefresh,
                  onTap: _busy == null ? _refresh : null,
                ),
              ),
              const SizedBox(height: 10),
              for (final o in Shelves.instance.today)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _ShelfCard(
                    offer: o,
                    left: Shelves.instance.leftOf(o),
                    busy: _busy == o.id,
                    onBuy: () => _buy(o),
                    onAd:
                        o.item.chest == ChestKind.daily &&
                            Shelves.instance.leftOf(o) == 0 &&
                            Chests.instance.adLeft > 0 &&
                            Ads.instance.ready
                        ? _adChest
                        : null,
                  ),
                ),
              for (final k in Shelves.instance.pouches)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _PouchCard(
                    kind: k,
                    available: !Shelves.instance.pouchSold(k),
                    onTap: _busy == null ? () => _pouch(k) : null,
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
}

class _ShelfCard extends StatelessWidget {
  const _ShelfCard({
    required this.offer,
    required this.left,
    required this.busy,
    required this.onBuy,
    this.onAd,
  });

  final ShelfOffer offer;
  final int left;
  final bool busy;
  final VoidCallback onBuy;

  /// Verilirse fiyat yerine "reklamla bir tane daha" düğmesi çıkar.
  final VoidCallback? onAd;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final o = offer;
    final afford = o.price.owned >= o.priceAmount;
    final can = left > 0 && afford && !busy;
    final content = Row(
      children: [
        TradeItemIcon(o.item, size: 46),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${kamNum(o.amount)} × ${tradeItemName(l, o.item)}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: KamFonts.title,
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  color: KamColors.bone,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                left > 0 ? l.marketLeftToday(left, o.limit) : l.marketSoldOut,
                style: TextStyle(
                  fontSize: 11,
                  color: left > 0 ? KamColors.boneDim : KamColors.kilimRed,
                ),
              ),
              if (o.item.chest case final chest?)
                Semantics(
                  button: true,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => showChestOdds(context, chest),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Text(
                        tx('İçerik ve olasılıklar', 'Contents and odds'),
                        style: const TextStyle(
                          fontSize: 12,
                          color: KamColors.gold,
                          decoration: TextDecoration.underline,
                          decorationColor: KamColors.gold,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 6),
        if (onAd != null)
          KamFrame(
            onTap: onAd,
            semanticLabel: tx(
              'Reklam izle, bir sandık daha al',
              'Watch an ad for one more chest',
            ),
            padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.ondemand_video,
                  size: 18,
                  color: KamColors.gold,
                ),
                const SizedBox(width: 5),
                Text(
                  tx('REKLAMLA +1', 'AD: +1'),
                  style: const TextStyle(
                    fontFamily: KamFonts.title,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                    color: KamColors.gold,
                  ),
                ),
              ],
            ),
          )
        else
          KamFrame(
            enabled: left > 0,
            onTap: can ? onBuy : null,
            semanticLabel: '${l.marketBuy} ${kamNum(o.priceAmount)}',
            padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
            // Alınamazken de fiyat okunur kalır; yetmeyen fiyat kırmızı.
            child: Opacity(
              opacity: can ? 1 : 0.85,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (o.priceAmount == 0)
                    Text(
                      kamUpper(context, l.marketFree),
                      style: const TextStyle(
                        fontFamily: KamFonts.title,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: KamColors.gold,
                      ),
                    )
                  else ...[
                    Text(
                      kamNum(o.priceAmount),
                      style: TextStyle(
                        fontFamily: KamFonts.title,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                        color: afford
                            ? KamColors.bone
                            : const Color(0xFFE5534B),
                      ),
                    ),
                    const SizedBox(width: 4),
                    TradeItemIcon(o.price, size: 22),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
    return ShelfFrame(child: content);
  }
}

/// Kristal harcamadan önce sorar; yetmiyorsa söyler.
Future<bool> confirmCrystals(
  BuildContext context,
  int price,
  String title,
  String text,
) async {
  if (Wallet.instance.crystals < price) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        parchmentSnack(
          tx(
            'Yeterli kristalin yok ($price gerekli).',
            'Not enough crystals ($price needed).',
          ),
          warn: true,
        ),
      );
    return false;
  }
  final ok = await showParchmentDialog<bool>(
    context,
    title: title,
    message: text,
    actions: [
      ParchmentAction(tx('Vazgeç', 'Cancel'), false),
      ParchmentAction(tx('Onayla', 'Confirm'), true, primary: true),
    ],
  );
  return ok == true && context.mounted;
}

/// Raf kartının çerçevesi.
class ShelfFrame extends StatelessWidget {
  const ShelfFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      UiAssets.instance.has(UiAsset.battlePanel)
      ? NineSlice(
          UiAsset.battlePanel,
          scale: 8,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 14, 12),
            child: child,
          ),
        )
      : DecoratedBox(
          decoration: BoxDecoration(
            color: const Color(0xE61B140F),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: KamColors.bronze),
          ),
          child: Padding(padding: const EdgeInsets.all(10), child: child),
        );
}

/// Kristal bedelli düğme: (varsa) yazı, bedel ve kristal ikonu.
class CrystalButton extends StatelessWidget {
  const CrystalButton({super.key, required this.price, this.label, this.onTap});

  final String? label;
  final int price;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final afford = Wallet.instance.crystals >= price;
    const style = TextStyle(
      fontFamily: KamFonts.title,
      fontWeight: FontWeight.w700,
      fontSize: 15,
      color: KamColors.bone,
    );
    return KamFrame(
      onTap: onTap,
      semanticLabel:
          '${label ?? tx('Satın al', 'Buy')} $price ${L.of(context).resCrystal}',
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (label != null) ...[
            Flexible(child: Text(label!, style: style.copyWith(fontSize: 13))),
            const SizedBox(width: 8),
          ],
          Text(
            kamNum(price),
            style: afford
                ? style
                : style.copyWith(color: const Color(0xFFE5534B)),
          ),
          const SizedBox(width: 4),
          const TradeItemIcon(TradeItem.crystal(), size: 22),
        ],
      ),
    );
  }
}

/// Kesenin adı.
String pouchName(PouchKind k) => switch (k) {
  PouchKind.any => tx('Parça kesesi', 'Shard pouch'),
  PouchKind.gok => tx('Gök kesesi', 'Sky pouch'),
  PouchKind.yer => tx('Yer kesesi', 'Earth pouch'),
  PouchKind.yeralti => tx('Yeraltı kesesi', 'Underworld pouch'),
  PouchKind.onder => tx('Önder kesesi', 'Leader pouch'),
  PouchKind.vurucu => tx('Vurucu kesesi', 'Striker pouch'),
  PouchKind.kalkan => tx('Kalkan kesesi', 'Shield pouch'),
  PouchKind.yardimci => tx('Yardımcı kesesi', 'Support pouch'),
};

/// Kesenin içeriği: hangi kahramanlardan kaç parça.
String _pouchInfo(PouchKind k) {
  const g = EconomyRules.groupPouchShards;
  const go = EconomyRules.groupPouchOnderShards;
  final team = k.team, role = k.role;
  if (team != null) {
    return tx(
      '${teamName(team)} takımından seçtiğin kahramana $g parça (Önder $go).',
      '$g shards of a ${teamName(team)} hero you pick (Leader $go).',
    );
  }
  if (role != null) {
    final n = role == Role.onder ? go : g;
    return tx(
      'Seçtiğin ${roleName(role)} kahramana $n parça.',
      '$n shards of a ${roleName(role)} hero you pick.',
    );
  }
  return tx(
    'Seçtiğin kahramana ${EconomyRules.pouchShards} parça '
        '(Önder ${EconomyRules.pouchOnderShards}).',
    '${EconomyRules.pouchShards} shards of any hero you pick '
        '(Leader ${EconomyRules.pouchOnderShards}).',
  );
}

/// Raftaki parça kesesi (Murat 29 Ara): kapsamındaki bir kahraman seçilir.
class _PouchCard extends StatelessWidget {
  const _PouchCard({
    required this.kind,
    required this.available,
    required this.onTap,
  });

  final PouchKind kind;
  final bool available;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => ShelfFrame(
    child: Row(
      children: [
        _PouchIcon(kind),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  pouchName(kind),
                  style: const TextStyle(
                    fontFamily: KamFonts.title,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: KamColors.bone,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                available ? _pouchInfo(kind) : L.of(context).marketSoldOut,
                style: TextStyle(
                  fontSize: 11,
                  color: available ? KamColors.boneDim : KamColors.kilimRed,
                ),
              ),
            ],
          ),
        ),
        if (available) ...[
          const SizedBox(width: 6),
          CrystalButton(price: EconomyRules.crystalPouch, onTap: onTap),
        ],
      ],
    ),
  );
}

/// Kesenin ikonu: takım amblemi ya da sınıf ikonu, köşesinde parça.
class _PouchIcon extends StatelessWidget {
  const _PouchIcon(this.kind);

  final PouchKind kind;

  @override
  Widget build(BuildContext context) {
    const shard = SlotIcon(UiAsset.iconShard, Icons.extension, size: 46);
    final team = kind.team, role = kind.role;
    if (team == null && role == null) return shard;
    return SizedBox.square(
      dimension: 46,
      child: Stack(
        children: [
          Center(
            child: team != null
                ? SlotIcon(teamEmblemAsset(team), Icons.groups, size: 44)
                : RoleBadge(role!, size: 40),
          ),
          const Align(
            alignment: Alignment.bottomRight,
            child: SlotIcon(UiAsset.iconShard, Icons.extension, size: 18),
          ),
        ],
      ),
    );
  }
}

/// Kesenin kahramanı: yalnız tanınan kahramanlar.
class _PouchPicker extends StatelessWidget {
  const _PouchPicker(this.kind);

  final PouchKind kind;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    return SingleChildScrollView(
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 6,
        runSpacing: 10,
        children: [
          for (final h in heroCatalog)
            if (Shelves.instance.pouchAllows(kind, h.id))
              Semantics(
                button: true,
                label: h.name(l),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => Navigator.of(context).pop(h.id),
                  child: SizedBox(
                    width: 84,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TradeItemIcon(TradeItem.shard(h.id), size: 52),
                        const SizedBox(height: 3),
                        Text(
                          h.name(l),
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12),
                        ),
                        Text(
                          '+${kind.shardsOf(h.def)}',
                          style: const TextStyle(
                            fontFamily: KamFonts.title,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}
