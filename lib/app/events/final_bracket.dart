import 'package:flutter/material.dart';

import '../profile/player_avatar.dart';
import '../theme.dart';
import '../widgets/kam_widgets.dart';
import 'event_service.dart';
import '../l10n/tx.dart';

/// Türkçe kısa gün + saat: "Cmt 10:00".
String legTimeText(DateTime? t) {
  if (t == null) return '—';
  final days = appIsTurkish
      ? const ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz']
      : const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  String two(int n) => n.toString().padLeft(2, '0');
  return '${days[t.weekday - 1]} ${t.day}.${two(t.month)} ${two(t.hour)}:${two(t.minute)}';
}

String roundName(int r) => switch (r) {
  1 => tx('ÇEYREK FİNAL', 'QUARTERFINAL'),
  2 => tx('YARI FİNAL', 'SEMIFINAL'),
  _ => tx('BÜYÜK FİNAL', 'GRAND FINAL'),
};

/// Rövanşlı eleme ağacı: turlar alt alta, her eşleşmede iki oyuncu ve
/// maç (ayak) sonuçları. Lig bitmeden takvim ve ligin şu anki ilk 8'i.
class FinalBracketView extends StatelessWidget {
  const FinalBracketView({
    super.key,
    required this.event,
    required this.bracket,
    required this.preview,
    this.myId,
    this.onWatch,
  });

  /// Maça dokununca (izle / tekrar).
  final void Function(BracketLeg leg)? onWatch;

  final KamEvent event;
  final Bracket? bracket;

  /// Lig sürerken ligin ilk 8'i (sıralı).
  final List<TournamentEntry> preview;
  final String? myId;

  static const _pairs = [(1, 8), (4, 5), (2, 7), (3, 6)];

  @override
  Widget build(BuildContext context) {
    final b = bracket;
    final built = b != null && b.legs.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _schedule(),
        const SizedBox(height: 14),
        for (final r in const [1, 2, 3]) ...[
          KamPanel(
            padding: const EdgeInsets.fromLTRB(12, 14, 12, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SectionTitle(roundName(r)),
                _grid([
                  for (var s = 1; s <= _slots(r); s++)
                    built ? _tie(b, r, s) : _previewTie(r, s),
                ]),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],
      ],
    );
  }

  static int _slots(int round) => switch (round) {
    1 => 4,
    2 => 2,
    _ => 1,
  };

  /// Geniş alanda eşleşmeler iki sütun, dar alanda alt alta.
  Widget _grid(List<Widget> ties) {
    if (ties.length < 2) return Column(children: ties);
    return LayoutBuilder(
      builder: (context, box) {
        if (box.maxWidth < 520) return Column(children: ties);
        return Column(
          children: [
            for (var i = 0; i < ties.length; i += 2)
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: ties[i]),
                    const SizedBox(width: 8),
                    Expanded(
                      child: i + 1 < ties.length
                          ? ties[i + 1]
                          : const SizedBox(),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _schedule() {
    Widget line(String label, String value) => Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontSize: 13, color: KamColors.bone),
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontFamily: KamFonts.title,
              fontWeight: FontWeight.w700,
              fontSize: 13,
              color: KamColors.gold,
            ),
          ),
        ],
      ),
    );
    final e = event;
    return KamPanel(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(tx('TAKVİM', 'SCHEDULE')),
          line(tx('Lig biter', 'League ends'), legTimeText(e.leagueEnds)),
          line(
            tx('Çeyrek final 1. maç', 'Quarterfinal 1st leg'),
            legTimeText(e.legOpens(1, 1)),
          ),
          line(
            tx('Çeyrek final rövanş', 'Quarterfinal return leg'),
            legTimeText(e.legOpens(1, 2)),
          ),
          line(
            tx('Yarı final 1. maç', 'Semifinal 1st leg'),
            legTimeText(e.legOpens(2, 1)),
          ),
          line(
            tx('Yarı final rövanş', 'Semifinal return leg'),
            legTimeText(e.legOpens(2, 2)),
          ),
          line(tx('Büyük final', 'Grand final'), legTimeText(e.legOpens(3, 1))),
          const SizedBox(height: 4),
          Text(
            tx(
              'Ligin ilk 8\'i çeyrek finale çıkar. Her maçın ${e.windowMin} '
                  'dakikalık penceresi var. Turu daha çok maç kazanan geçer, '
                  'eşitlikte ligi üstte bitiren.',
              'The league\'s top 8 advance to the quarterfinals. Each match has a '
                  '${e.windowMin}-minute window. Whoever wins more matches advances; '
                  'on a tie, whoever finished higher in the league.',
            ),
            style: const TextStyle(fontSize: 12, color: KamColors.boneDim),
          ),
        ],
      ),
    );
  }

  Widget _previewTie(int r, int s) {
    if (r > 1) {
      return _TieCard(
        a: null,
        b: null,
        aName: '—',
        bName: '—',
        legs: const [],
        legCount: r == 3 ? 1 : 2,
        event: event,
        round: r,
      );
    }
    final (sa, sb) = _pairs[s - 1];
    TournamentEntry? at(int seed) =>
        seed <= preview.length ? preview[seed - 1] : null;
    final a = at(sa);
    final b = at(sb);
    return _TieCard(
      a: a?.playerId,
      b: b?.playerId,
      aName: a?.name ?? '—',
      bName: b?.name ?? '—',
      seedA: sa,
      seedB: sb,
      legs: const [],
      legCount: 2,
      event: event,
      round: r,
      myId: myId,
    );
  }

  Widget _tie(Bracket b, int r, int s) {
    final legs = b.tie(r, s);
    final first = legs.isEmpty ? null : legs.first;
    return _TieCard(
      a: first?.playerA,
      b: first?.playerB,
      aName: first?.ready == true ? b.nameOf(first?.playerA) : '—',
      bName: first?.ready == true ? b.nameOf(first?.playerB) : '—',
      seedA: first?.seedA,
      seedB: first?.seedB,
      legs: legs,
      legCount: r == 3 ? 1 : 2,
      event: event,
      round: r,
      myId: myId,
      onWatch: onWatch,
    );
  }
}

class _TieCard extends StatelessWidget {
  const _TieCard({
    required this.a,
    required this.b,
    required this.aName,
    required this.bName,
    required this.legs,
    required this.legCount,
    required this.event,
    required this.round,
    this.seedA,
    this.seedB,
    this.myId,
    this.onWatch,
  });

  final void Function(BracketLeg leg)? onWatch;
  final String? a;
  final String? b;
  final String aName;
  final String bName;
  final int? seedA;
  final int? seedB;
  final List<BracketLeg> legs;
  final int legCount;
  final KamEvent event;
  final int round;
  final String? myId;

  @override
  Widget build(BuildContext context) {
    final winsA = legs.where((l) => l.winner != null && l.winner == a).length;
    final winsB = legs.where((l) => l.winner != null && l.winner == b).length;
    final done = legs.length == legCount && legs.every((l) => l.decided);
    String? through;
    if (done) {
      if (a == null || b == null) {
        through = a ?? b;
      } else if (winsA != winsB) {
        through = winsA > winsB ? a : b;
      } else {
        through = (seedA ?? 99) <= (seedB ?? 99) ? a : b;
      }
    }
    final mine = myId != null && (a == myId || b == myId);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
      decoration: BoxDecoration(
        color: mine ? const Color(0x33E2B84A) : const Color(0x22000000),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: mine
              ? KamColors.gold.withValues(alpha: 0.7)
              : KamColors.bronze.withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        children: [
          _player(a, aName, seedA, winsA, through, done),
          const SizedBox(height: 4),
          _player(b, bName, seedB, winsB, through, done),
          const SizedBox(height: 4),
          Row(
            children: [
              for (var i = 1; i <= legCount; i++) ...[
                if (i > 1) const SizedBox(width: 8),
                Expanded(child: _legChip(context, i)),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _player(
    String? id,
    String name,
    int? seed,
    int wins,
    String? through,
    bool done,
  ) {
    final out = done && through != null && id != through;
    final isMe = id != null && id == myId;
    return Opacity(
      opacity: out ? 0.45 : 1,
      child: Row(
        children: [
          SizedBox(
            width: 22,
            child: Text(
              seed == null ? '' : '$seed',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11, color: KamColors.boneDim),
            ),
          ),
          if (id != null)
            PlayerAvatar(playerId: id, name: name, size: 26)
          else
            const SizedBox(width: 26, height: 26),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: KamFonts.title,
                fontWeight: FontWeight.w700,
                fontSize: 14,
                color: isMe ? KamColors.gold : KamColors.bone,
              ),
            ),
          ),
          if (done && through != null && id == through)
            const Padding(
              padding: EdgeInsets.only(right: 6),
              child: Icon(Icons.arrow_upward, size: 16, color: KamColors.jade),
            ),
          if (legs.any((l) => l.decided))
            Text(
              '$wins',
              style: const TextStyle(
                fontFamily: KamFonts.title,
                fontWeight: FontWeight.w900,
                fontSize: 16,
                color: KamColors.gold,
              ),
            ),
        ],
      ),
    );
  }

  Widget _legChip(BuildContext context, int leg) {
    final l = legs.where((x) => x.leg == leg).firstOrNull;
    final label = legCount == 1
        ? tx('Maç', 'Match')
        : (leg == 1 ? tx('1. maç', '1st leg') : tx('Rövanş', 'Return'));
    String status;
    Color color = KamColors.boneDim;
    if (l == null || !l.decided) {
      final opens = event.legOpens(round, leg);
      final closes = event.legCloses(round, leg);
      final now = DateTime.now();
      if (opens != null &&
          closes != null &&
          now.isAfter(opens) &&
          now.isBefore(closes)) {
        status = tx('şimdi', 'now');
        color = KamColors.ember;
      } else {
        status = legTimeText(opens);
      }
    } else {
      final w = l.winner;
      status = switch (l.decidedBy) {
        'berabere' => tx('berabere', 'draw'),
        'bay' => tx('bay', 'bye'),
        _ => w == a ? '1-0' : '0-1',
      };
      if (l.decidedBy == 'kopya') status += ' · bot';
      color = KamColors.bone;
    }
    final watch = l != null && l.watchable && onWatch != null;
    final live = l != null && l.battlePhase == 'savas';
    final statusColor = live
        ? KamColors.ember
        : (watch ? KamColors.gold : color);
    // İki satır: maç adı ve durumu; izlenebilen maç parıltılı çerçeve.
    return KamFrame(
      selected: watch,
      semanticLabel: watch
          ? tx('$label izle', 'Watch $label')
          : '$label $status',
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      onTap: watch ? () => onWatch!(l) : null,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (watch) ...[
            Icon(
              live ? Icons.visibility : Icons.play_arrow_rounded,
              size: 16,
              color: statusColor,
            ),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  kamUpper(context, label),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: KamFonts.title,
                    fontWeight: FontWeight.w700,
                    fontSize: 10,
                    letterSpacing: 1,
                    color: KamColors.boneDim,
                  ),
                ),
                Text(
                  live ? tx('CANLI', 'LIVE') : status,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: KamFonts.title,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                    color: statusColor,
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
