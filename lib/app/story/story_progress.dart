import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart';
import 'package:kam_core/kam_core.dart' as core;

import '../server/game_server.dart';
import 'story_map_data.dart';

export 'package:kam_core/kam_core.dart' show SideStoryState;

/// Hikaye ilerlemesi: kaç bölüm geçildi, hangi yan hikayeler bitti.
///
/// Veri sunucuda (player_state); bölüm bitişini ve ödülünü sunucu yazar.
class StoryProgress extends ChangeNotifier {
  StoryProgress._() {
    GameServer.instance.addListener(notifyListeners);
  }

  static final StoryProgress instance = StoryProgress._();

  static GameServer get _s => GameServer.instance;

  /// Geçilen ana hikaye bölümü sayısı (0..[storyChapters.length]).
  int get done => _s.data.storyDone.clamp(0, total);
  int get total => storyChapters.length;
  bool get finished => done >= total;

  /// Sohbet, boylar ve sıralama bundan sonra açılır (Murat 25 Ara).
  bool get prologueDone => done >= core.prologueChapters;

  /// Sıradaki bölüm; hikaye bittiyse null.
  StoryChapter? get current => finished ? null : storyChapters[done];

  bool isDone(int chapterIndex) => chapterIndex < done;

  int sideDone(SideStory s) => _s.data.sideDone(s.id);

  core.SideStoryState sideState(SideStory s) => _s.data.sideState(s.def);

  bool sidePlayable(SideStory s) => _s.data.sidePlayable(s.def);

  /// Sıradaki yan hikaye bölümünün pini. Hiç yazılmamış yan hikayenin pini
  /// durur ("yakında"); başlamış hikayenin sonraki bölümü yazılana dek pin
  /// yok. Tamag ve Ergenekon sürerken oynanabilecekler kilitli durur
  /// ([sideLocked]).
  Offset? sidePin(SideStory s) =>
      sidePlayable(s) ||
          sideLocked(s) ||
          !s.def.ready &&
              sideState(s) == core.SideStoryState.open &&
              !core.sideStoriesPaused(done)
      ? s.episodes[sideDone(s)]
      : null;

  /// Açık ve yazılmış ama ana hikaye kapalı bir yayda (Tamag, Ergenekon):
  /// pin soluk ve kilitli durur (Murat 25 Ara).
  bool sideLocked(SideStory s) =>
      core.sideStoriesPaused(done) &&
      sideState(s) == core.SideStoryState.open &&
      sideDone(s) < s.def.written;

  Future<void> load() async {}

  /// [index]. ana bölüm bitti (sıradaki bölümse ilerler, ilk bitiriş
  /// ganimetini sunucu verir). Yazılamadıysa `ok` false.
  Future<({bool ok, core.ChapterReward? reward})> finishChapter(
    int index,
  ) async {
    final r = await _s.call('chapter_done', {'index': index});
    return (
      ok: r.ok,
      reward: r.ok ? core.ChapterReward.fromJson(r.result) : null,
    );
  }

  /// Reklam izlendi: bölümün ganimeti bir kez daha verilir; olmazsa null.
  Future<core.ChapterReward?> doubleChapter(int index) async {
    final r = await _s.call('chapter_double', {'index': index});
    return r.ok ? core.ChapterReward.fromJson(r.result) : null;
  }

  /// Yan hikayenin [episode]. bölümü bitti; ganimeti sunucu verir.
  Future<({bool ok, core.ChapterReward? reward})> finishSideEpisode(
    SideStory s,
    int episode,
  ) async {
    final r = await _s.call('side_done', {'side': s.id, 'episode': episode});
    return (
      ok: r.ok,
      reward: r.ok ? core.ChapterReward.fromJson(r.result) : null,
    );
  }
}
