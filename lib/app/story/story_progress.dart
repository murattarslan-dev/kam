import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'story_map_data.dart';

/// Test aracı açık mı: geliştirme derlemesi ya da test APK'sı
/// (--dart-define=KAM_DEBUG=true). Mağaza derlemesinde kapalı.
const bool kamDebugTools = kDebugMode || bool.fromEnvironment('KAM_DEBUG');

enum SideStoryState { hidden, open, done }

/// Hikaye ilerlemesi: kaç bölüm geçildi, hangi yan hikayeler bitti.
///
/// Şimdilik telefonda tutulur; gerçek ilerleme hikaye ekranı ve Supabase
/// kaydı gelince oradan dolacak. Test aracı bu değerleri değiştirir.
class StoryProgress extends ChangeNotifier {
  StoryProgress._();

  static final StoryProgress instance = StoryProgress._();

  static const _doneKey = 'story_done';
  static const _sideKey = 'side_episodes';

  int _done = 0;

  /// Yan hikaye başına geçilen bölüm sayısı.
  final Map<String, int> _side = {};

  /// Geçilen ana hikaye bölümü sayısı (0..[storyChapters.length]).
  int get done => _done;
  int get total => storyChapters.length;
  bool get finished => _done >= total;

  /// Sıradaki bölüm; hikaye bittiyse null.
  StoryChapter? get current => finished ? null : storyChapters[_done];

  bool isDone(int chapterIndex) => chapterIndex < _done;

  int sideDone(SideStory s) => _side[s.id] ?? 0;

  SideStoryState sideState(SideStory s) {
    final a = s.anchorIndex;
    if (a < 0 || !isDone(a)) return SideStoryState.hidden;
    if (sideDone(s) >= s.episodes.length) return SideStoryState.done;
    return SideStoryState.open;
  }

  /// Sıradaki yan hikaye bölümünün konumu; açık değilse null.
  Offset? sidePin(SideStory s) =>
      sideState(s) == SideStoryState.open ? s.episodes[sideDone(s)] : null;

  bool _loaded = false;

  /// Telefondaki kaydı bir kez okur.
  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    final SharedPreferences prefs;
    try {
      prefs = await SharedPreferences.getInstance();
    } catch (_) {
      return;
    }
    _done = (prefs.getInt(_doneKey) ?? 0).clamp(0, total);
    _side.clear();
    for (final e in prefs.getStringList(_sideKey) ?? const <String>[]) {
      final parts = e.split(':');
      final n = parts.length == 2 ? int.tryParse(parts[1]) : null;
      if (n != null) _side[parts[0]] = n;
    }
    notifyListeners();
  }

  Future<void> setDone(int value) async {
    _done = value.clamp(0, total);
    // Çıpası geçilmemiş yan hikayenin ilerlemesi olmaz.
    for (final s in sideStories) {
      if (!isDone(s.anchorIndex)) _side.remove(s.id);
    }
    notifyListeners();
    await _save();
  }

  Future<void> setSideDone(SideStory s, int value) async {
    if (!isDone(s.anchorIndex)) return;
    _side[s.id] = value.clamp(0, s.episodes.length);
    notifyListeners();
    await _save();
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_doneKey, _done);
      await prefs.setStringList(_sideKey, [
        for (final e in _side.entries) '${e.key}:${e.value}',
      ]);
    } catch (_) {
      // Kayıt yapılamazsa yalnız bu oturumda geçerli kalır.
    }
  }
}
