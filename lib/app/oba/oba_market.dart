import 'package:flutter/material.dart';

import '../economy/market.dart';
import '../economy/wallet.dart';
import '../heroes/hero_progress.dart';
import '../l10n/gen/app_localizations.dart';
import '../screens/market_panel.dart'
    show
        TradeAmountRow,
        TradeItemBox,
        TradeItemIcon,
        TradeItemPicker,
        tradeItemName;
import '../theme.dart';
import '../ui_assets.dart';
import '../widgets/kam_tabs.dart';
import '../widgets/kam_widgets.dart';
import '../widgets/nine_slice.dart';
import '../widgets/parchment.dart';
import '../widgets/prologue_lock.dart';
import '../story/story_progress.dart';
import 'oba_screen.dart';
import 'oba_service.dart';
import '../l10n/tx.dart';

const _shade = [Shadow(color: Colors.black, blurRadius: 6)];

/// Pazar'ın Oba sekmesi (Murat 20 Ara): oba üyelerinin teklifleri. Üye
/// elindeki bir malı istediği karşılıkla, kendi koyduğu miktarlarla
/// satışa koyar; mal sunucuda emanete alınır, biri alınca karşılık
/// satıcıya, mal alıcıya geçer (Pazar bedeli yok). En çok
/// [ObaService.maxOffers] açık teklif.
class ObaMarketView extends StatefulWidget {
  const ObaMarketView({super.key});

  @override
  State<ObaMarketView> createState() => _ObaMarketViewState();
}

class _ObaMarketViewState extends State<ObaMarketView> {
  int? _busy;

  @override
  void initState() {
    super.initState();
    ObaService.refreshOffers();
  }

  void _note(String? err, String ok) {
    if (!mounted) return;
    showParchmentNote(context, err ?? ok, warn: err != null);
  }

  Future<void> _buy(ObaOffer o) async {
    final l = L.of(context);
    final sure = await showParchmentDialog<bool>(
      context,
      title: tx('Takas', 'Trade'),
      message: tx(
        '${kamNum(o.wantQty)} ${tradeItemName(l, o.want)} verip '
            '${kamNum(o.giveQty)} ${tradeItemName(l, o.give)} alacaksın.',
        'You will give ${kamNum(o.wantQty)} ${tradeItemName(l, o.want)} and '
            'get ${kamNum(o.giveQty)} ${tradeItemName(l, o.give)}.',
      ),
      actions: [
        ParchmentAction(tx('Vazgeç', 'Cancel'), false),
        ParchmentAction(tx('Al', 'Buy'), true, primary: true),
      ],
    );
    if (sure != true) return;
    setState(() => _busy = o.id);
    final err = await ObaService.buyOffer(o);
    if (!mounted) return;
    setState(() => _busy = null);
    _note(
      err,
      tx(
        'Takas tamam: ${o.sellerName} ile anlaştın.',
        'Trade done: you made a deal with ${o.sellerName}.',
      ),
    );
  }

  Future<void> _cancel(ObaOffer o) async {
    setState(() => _busy = o.id);
    final err = await ObaService.cancelOffer(o);
    if (!mounted) return;
    setState(() => _busy = null);
    _note(
      err,
      tx(
        'Teklif kaldırıldı, malın geri döndü.',
        'Offer removed, your goods came back.',
      ),
    );
  }

  Future<void> _new() async {
    final ok = await showDialog<bool>(
      context: context,
      barrierColor: Colors.black54,
      builder: (_) => const _OfferDialog(),
    );
    if (ok == true && mounted) {
      showParchmentNote(
        context,
        tx('Teklifin boyun pazarında.', 'Your offer is in the clan market.'),
      );
    }
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<ObaState>(
    valueListenable: ObaService.state,
    builder: (context, st, _) => ListenableBuilder(
      listenable: Listenable.merge([Wallet.instance, HeroProgress.listenable]),
      builder: (context, _) {
        if (!StoryProgress.instance.prologueDone) {
          return const Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(16),
              child: PrologueLockNote(),
            ),
          );
        }
        final oba = st.oba;
        if (oba == null) return _noOba(context, st.loaded);
        final me = ObaService.myId;
        final mine = [
          for (final o in st.offers)
            if (o.sellerId == me) o,
        ];
        final others = [
          for (final o in st.offers)
            if (o.sellerId != me) o,
        ];
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 16),
              children: [
                SectionTitle(tx('${oba.name} pazarı', '${oba.name} market')),
                Text(
                  tx(
                    'Üyeler birbirine kendi koydukları bedelle satar. '
                        'Pazar bedeli yok.',
                    'Members sell to each other at prices they set. '
                        'No market fee.',
                  ),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    color: KamColors.bone,
                    shadows: _shade,
                  ),
                ),
                const SizedBox(height: 10),
                Center(
                  child: KamSmallButton(
                    label: tx(
                      'Teklif koy (${mine.length}/${ObaService.maxOffers})',
                      'Post offer (${mine.length}/${ObaService.maxOffers})',
                    ),
                    icon: Icons.add,
                    onTap: mine.length < ObaService.maxOffers ? _new : null,
                  ),
                ),
                const SizedBox(height: 12),
                if (mine.isNotEmpty) ...[
                  _Heading(tx('Tekliflerin', 'Your offers')),
                  for (final o in mine)
                    _OfferCard(
                      offer: o,
                      busy: _busy == o.id,
                      mine: true,
                      onTap: () => _cancel(o),
                    ),
                  const SizedBox(height: 8),
                ],
                _Heading(tx('Boydaki teklifler', 'Clan offers')),
                if (others.isEmpty)
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: 18),
                    child: Text(
                      tx(
                        'Şimdilik teklif yok. İlk teklifi sen koy.',
                        'No offers yet. Post the first one.',
                      ),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: KamColors.boneDim,
                        shadows: _shade,
                      ),
                    ),
                  ),
                for (final o in others)
                  _OfferCard(
                    offer: o,
                    busy: _busy == o.id,
                    mine: false,
                    staffCancel: st.isStaff ? () => _cancel(o) : null,
                    onTap: () => _buy(o),
                  ),
              ],
            ),
          ),
        );
      },
    ),
  );

  Widget _noOba(BuildContext context, bool loaded) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SlotIcon(UiAsset.iconOba, Icons.groups, size: 72),
          const SizedBox(height: 10),
          Text(
            loaded
                ? tx(
                    'Boy pazarı boy üyelerine açık. Bir boya katıl ya da '
                        'kendi boyunu kur; üyeler birbirine istediği malı '
                        'istediği bedelle satar.',
                    'The clan market is open to clan members. Join a clan or '
                        'found your own; members sell any goods to each other '
                        'at any price.',
                  )
                : tx('Yükleniyor…', 'Loading…'),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
              color: KamColors.bone,
              shadows: _shade,
            ),
          ),
          const SizedBox(height: 14),
          if (loaded)
            KamSmallButton(
              label: tx('Boylar', 'Clans'),
              icon: Icons.groups,
              onTap: () => ObaScreen.open(context),
            ),
        ],
      ),
    ),
  );
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(
      kamUpper(context, text),
      style: const TextStyle(
        fontFamily: KamFonts.title,
        fontWeight: FontWeight.w700,
        fontSize: 13,
        letterSpacing: 1,
        color: KamColors.gold,
        shadows: _shade,
      ),
    ),
  );
}

/// Bir teklif: solda satılan mal, ortada satıcı, sağda bedel düğmesi
/// (kendi teklifinde "Kaldır").
class _OfferCard extends StatelessWidget {
  const _OfferCard({
    required this.offer,
    required this.busy,
    required this.mine,
    required this.onTap,
    this.staffCancel,
  });

  final ObaOffer offer;
  final bool busy;
  final bool mine;
  final VoidCallback onTap;
  final VoidCallback? staffCancel;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final o = offer;
    final afford = o.want.owned >= o.wantQty;
    final Widget action;
    if (busy) {
      action = const Padding(
        padding: EdgeInsets.all(8),
        child: SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: KamColors.gold,
          ),
        ),
      );
    } else if (mine) {
      action = KamSmallButton(
        label: tx('Kaldır', 'Remove'),
        primary: false,
        onTap: onTap,
      );
    } else {
      action = KamFrame(
        onTap: afford ? onTap : null,
        enabled: afford,
        selected: afford,
        semanticLabel: tx(
          'Al: ${kamNum(o.wantQty)} ${tradeItemName(l, o.want)}',
          'Buy: ${kamNum(o.wantQty)} ${tradeItemName(l, o.want)}',
        ),
        padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              kamNum(o.wantQty),
              style: TextStyle(
                fontFamily: KamFonts.title,
                fontWeight: FontWeight.w700,
                fontSize: 15,
                color: afford ? KamColors.bone : const Color(0xFFE5534B),
              ),
            ),
            const SizedBox(width: 4),
            TradeItemIcon(o.want, size: 24),
          ],
        ),
      );
    }
    final content = Row(
      children: [
        TradeItemIcon(o.give, size: 46),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${kamNum(o.giveQty)} × ${tradeItemName(l, o.give)}',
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
                mine
                    ? tx(
                        'Karşılığı: ${kamNum(o.wantQty)} ${tradeItemName(l, o.want)}',
                        'Price: ${kamNum(o.wantQty)} ${tradeItemName(l, o.want)}',
                      )
                    : o.sellerName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11, color: KamColors.boneDim),
              ),
              if (staffCancel != null && !busy)
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: staffCancel,
                  child: Padding(
                    padding: EdgeInsets.only(top: 2),
                    child: Text(
                      tx('Kaldır (yönetici)', 'Remove (officer)'),
                      style: TextStyle(
                        fontSize: 11,
                        decoration: TextDecoration.underline,
                        color: KamColors.boneDim,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 6),
        action,
      ],
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: UiAssets.instance.has(UiAsset.battlePanel)
          ? NineSlice(
              UiAsset.battlePanel,
              scale: 8,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 14, 12),
                child: content,
              ),
            )
          : DecoratedBox(
              decoration: BoxDecoration(
                color: const Color(0xE61B140F),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: KamColors.bronze),
              ),
              child: Padding(padding: const EdgeInsets.all(10), child: content),
            ),
    );
  }
}

/// Yeni teklif: "Veriyorum" ve "İstiyorum" kutuları, iki miktar.
class _OfferDialog extends StatefulWidget {
  const _OfferDialog();

  @override
  State<_OfferDialog> createState() => _OfferDialogState();
}

class _OfferDialogState extends State<_OfferDialog> {
  TradeItem? _give;
  TradeItem _want = const TradeItem.akce();
  int _giveQty = 1;
  int _wantQty = 1;
  bool _busy = false;
  String? _error;

  Future<void> _pick({required bool give}) async {
    final picked = await showModalBottomSheet<TradeItem>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      elevation: 0,
      builder: (_) =>
          TradeItemPicker(give: give, exclude: give ? _want : _give),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (give) {
        _give = picked;
        _giveQty = 1;
      } else {
        _want = picked;
      }
    });
  }

  Future<void> _save() async {
    final give = _give;
    if (give == null) {
      setState(
        () => _error = tx('Ne vereceğini seç.', 'Choose what you give.'),
      );
      return;
    }
    if (give == _want) {
      setState(
        () => _error = tx(
          'Aynı malı takas edemezsin.',
          'You cannot trade an item for itself.',
        ),
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final err = await ObaService.createOffer(give, _giveQty, _want, _wantQty);
    if (!mounted) return;
    if (err != null) {
      setState(() {
        _busy = false;
        _error = err;
      });
      return;
    }
    Navigator.of(context).pop(true);
  }

  Widget _label(String t) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 6),
    child: Text(
      kamUpper(context, t),
      textAlign: TextAlign.center,
      style: const TextStyle(
        fontFamily: KamFonts.title,
        fontWeight: FontWeight.w700,
        fontSize: 12,
        letterSpacing: 1,
        color: KamColors.gold,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final give = _give;
    final have = give?.owned ?? 0;
    final enough = give != null && have >= _giveQty && give != _want;
    final body = Padding(
      padding: const EdgeInsets.fromLTRB(18, 22, 18, 18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: SectionTitle(tx('Teklif koy', 'Post offer'))),
              KamCloseButton(
                size: 34,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TradeItemBox(
                          label: tx('Veriyorum', 'I give'),
                          item: give,
                          onTap: () => _pick(give: true),
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 6),
                        child: SlotIcon(
                          UiAsset.battleIconSwap,
                          Icons.swap_horiz,
                          size: 40,
                        ),
                      ),
                      Expanded(
                        child: TradeItemBox(
                          label: tx('İstiyorum', 'I want'),
                          item: _want,
                          onTap: () => _pick(give: false),
                        ),
                      ),
                    ],
                  ),
                  if (give != null) ...[
                    _label(
                      tx(
                        'Kaç ${tradeItemName(l, give)} veriyorsun',
                        'How many ${tradeItemName(l, give)} you give',
                      ),
                    ),
                    TradeAmountRow(
                      amount: _giveQty,
                      max: have,
                      maxLabel: l.marketMax,
                      onChanged: (n) => setState(
                        () => _giveQty = n.clamp(1, have < 1 ? 1 : have),
                      ),
                    ),
                  ],
                  _label(
                    tx(
                      'Karşılığında kaç ${tradeItemName(l, _want)}',
                      'How many ${tradeItemName(l, _want)} in return',
                    ),
                  ),
                  // "×10" düğmesi miktarı on katına çıkarır (büyük bedeller
                  // için tek tek basmak gerekmesin).
                  TradeAmountRow(
                    amount: _wantQty,
                    max: (_wantQty * 10).clamp(1, 1000000),
                    maxLabel: '×10',
                    onChanged: (n) =>
                        setState(() => _wantQty = n.clamp(1, 1000000)),
                  ),
                  if (give != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      tx(
                        'Pazar değeriyle: verdiğin ${kamNum(give.value * _giveQty)}, '
                            'istediğin ${kamNum(_want.value * _wantQty)} akçe eder.',
                        'At market value: what you give is worth ${kamNum(give.value * _giveQty)} akçe, '
                            'what you want ${kamNum(_want.value * _wantQty)} akçe.',
                      ),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12,
                        color: KamColors.boneDim,
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Text(
                    tx(
                      'Koyduğun mal teklif kalkana ya da satılana dek '
                          'emanette durur.',
                      'Your goods are held in escrow until the offer is removed '
                          'or sold.',
                    ),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11,
                      fontStyle: FontStyle.italic,
                      color: KamColors.boneDim,
                    ),
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Color(0xFFE5534B)),
                      ),
                    ),
                  const SizedBox(height: 12),
                  Center(
                    child: KamButton(
                      label: tx('Satışa koy', 'Put on sale'),
                      icon: Icons.handshake,
                      busy: _busy,
                      onPressed: enough ? _save : null,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: UiAssets.instance.has(UiAsset.dialogPanel)
            ? NineSlice(UiAsset.dialogPanel, scale: 5, child: body)
            : DecoratedBox(
                decoration: BoxDecoration(
                  color: KamColors.leather,
                  border: Border.all(color: KamColors.bronze, width: 2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: body,
              ),
      ),
    );
  }
}
