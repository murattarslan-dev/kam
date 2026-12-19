import 'package:flutter/material.dart';
import 'package:kam_engine/kam_engine.dart';

import '../economy/wallet.dart';
import '../heroes/hero_catalog.dart';
import '../heroes/hero_collection.dart';
import '../heroes/hero_shards.dart';
import '../heroes/hero_xp.dart';
import '../heroes/kam_level.dart';
import '../l10n/gen/app_localizations.dart';
import '../theme.dart';
import '../widgets/kam_widgets.dart';
import 'story_map_data.dart';
import 'story_progress.dart';

/// Test aracı: haritaya uzun basınca açılır (yalnız test derlemesinde).
/// Kaç bölümün geçildiğini ve yan hikayelerin bitip bitmediğini değiştirir;
/// harita anında güncellenir.
Future<void> showStoryDebugSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (_) => const _StoryDebugSheet(),
  );
}

class _StoryDebugSheet extends StatelessWidget {
  const _StoryDebugSheet();

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final p = StoryProgress.instance;
    return ListenableBuilder(
      listenable: p,
      builder: (context, _) {
        final cur = p.current;
        Widget step(IconData icon, int delta) => IconButton(
          onPressed: () => p.setDone(p.done + delta),
          icon: Icon(icon, color: KamColors.gold),
        );
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: KamPanel(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SectionTitle(l.debugTitle),
                    Text(
                      l.debugHint,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: KamColors.boneDim,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      l.debugChaptersDone(p.done, p.total),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      cur == null
                          ? l.debugAllDone
                          : l.debugNext('${cur.badge(l)} ${cur.title(l)}'),
                      style: const TextStyle(color: KamColors.gold),
                    ),
                    Row(
                      children: [
                        step(Icons.remove, -1),
                        Expanded(
                          child: Slider(
                            value: p.done.toDouble(),
                            max: p.total.toDouble(),
                            divisions: p.total,
                            activeColor: KamColors.ember,
                            onChanged: (v) => p.setDone(v.round()),
                          ),
                        ),
                        step(Icons.add, 1),
                      ],
                    ),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      alignment: WrapAlignment.center,
                      children: [
                        for (final (label, value) in [
                          (l.bookPrologue, 0),
                          (l.book1, 5),
                          (l.book2, 14),
                          (l.book3, 23),
                          (l.debugAll, p.total),
                        ])
                          ActionChip(
                            label: Text(label),
                            onPressed: () => p.setDone(value),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    for (final s in sideStories)
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(l.sideStoryOf(s.hero(l))),
                                Text(
                                  p.isDone(s.anchorIndex)
                                      ? l.debugSideEpisodes(
                                          p.sideDone(s),
                                          s.episodes.length,
                                        )
                                      : l.debugSideLocked,
                                  style: const TextStyle(
                                    color: KamColors.boneDim,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (p.isDone(s.anchorIndex)) ...[
                            IconButton(
                              onPressed: () =>
                                  p.setSideDone(s, p.sideDone(s) - 1),
                              icon: const Icon(
                                Icons.remove,
                                color: KamColors.gold,
                              ),
                            ),
                            IconButton(
                              onPressed: () =>
                                  p.setSideDone(s, p.sideDone(s) + 1),
                              icon: const Icon(
                                Icons.add,
                                color: KamColors.gold,
                              ),
                            ),
                          ],
                        ],
                      ),
                    const SizedBox(height: 6),
                    ListenableBuilder(
                      listenable: HeroCollection.instance,
                      builder: (context, _) {
                        final all = HeroCollection.instance.debugAll;
                        return KamButton(
                          label: all ? l.debugRevokeHeroes : l.debugGrantHeroes,
                          kind: KamButtonKind.secondary,
                          onPressed: () =>
                              HeroCollection.instance.setDebugAll(!all),
                        );
                      },
                    ),
                    const SizedBox(height: 6),
                    KamButton(
                      label: l.debugGrantLoot,
                      kind: KamButtonKind.secondary,
                      onPressed: () {
                        Wallet.instance.addAkce(5000);
                        // Töz üretimini denemek için her cevherden 50.
                        Wallet.instance.addOre({
                          for (final e in HeroElement.values) e: 50,
                        });
                        HeroShards.instance.add({
                          for (final h in heroCatalog) h.id: 30,
                        }, owned: HeroCollection.instance.owns);
                      },
                    ),
                    const SizedBox(height: 6),
                    KamButton(
                      label: l.debugMaxLevels,
                      kind: KamButtonKind.secondary,
                      onPressed: () {
                        final top = xpForLevel(XpRules.maxLevel);
                        HeroXp.instance.add({
                          for (final h in heroCatalog)
                            h.id: XpGain(
                              equal: top - HeroXp.instance.xpOf(h.id),
                              contribution: 0,
                              catchUp: 0,
                            ),
                        });
                        final kam = kamXpForLevel(50);
                        final now = KamProgress.instance.xp;
                        if (kam > now) KamProgress.instance.add(kam - now);
                      },
                    ),
                    const SizedBox(height: 6),
                    KamButton(
                      label: l.debugReset,
                      kind: KamButtonKind.secondary,
                      onPressed: () => p.setDone(0),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
