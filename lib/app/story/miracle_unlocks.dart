import 'package:kam_engine/kam_engine.dart';

import 'story_map_data.dart';
import 'story_progress.dart';

/// Oyuncunun hikayede açtığı mucizeler.
///
/// Mucizeler tengrilerden gelir ve hikayede kitap kitap açılır: 1. kitabın
/// sonunda Erlik'in, 2. kitabın sonunda Ülgen'in, 3. kitabın sonunda
/// Kayra'nın üç mucizesi (sıralama 13 Ara önerisi; hikaye yazıldıkça
/// kesinleşecek). Açılmamış mucize savaş ekranında hiç görünmez
/// (Murat 20 Ara: spoiler olmasın).
const Map<Tengri, String> miracleUnlockChapter = {
  Tengri.erlik: 'b1_9',
  Tengri.ulgen: 'b2_9',
  Tengri.kayra: 'b3_5',
};

/// [done] tamamlanan ana bölüm sayısı (varsayılan: kayıtlı ilerleme).
Set<MiracleId> unlockedMiracles([int? done]) {
  final n = done ?? StoryProgress.instance.done;
  bool open(Tengri t) {
    final i = storyChapters.indexWhere((c) => c.id == miracleUnlockChapter[t]);
    return i >= 0 && n > i;
  }

  return {
    for (final d in miracleDefs.values)
      if (open(d.tengri)) d.id,
  };
}
