/// Kam seviyesi ve mertebeler (Murat 17 Ara).
///
/// Kam seviyesinin sonu yoktur. Kam her savaş sonunda, takımın XP
/// havuzunun beşte biri kadar puan alır (her savaşa giren bir kahramanın
/// ortalama payı). Basamaklar doğrusal büyür: 1→2 3000, sonra her basamak
/// +600 (sonsuz seviyede üstel eğri tıkanırdı). Ölçüm (her savaşa aynı
/// takımla): kam 20 ~105, kam 50 ~330 savaş; sahadaki kahraman 20. seviyeye
/// ~120 savaşta vardığı için kam kapısı normal oyunda takılmaz.
///
/// Kademe kapısı: kahraman seviyesi eşiğinin yanında kam seviyesi de
/// aranır (2. kademe kam 20, 3. kademe kam 50). Normal oyunda kam önde
/// gider; kapı yalnız kristalle XP alıp kahramanı hızla şişirmeyi durdurur.
///
/// Sıralama için mertebeler kam seviyesinden okunur; son mertebeden sonra
/// her [KamRules.starEvery] seviye bir yıldız eklenir.
///
/// Kurallar sunucu ile ortak pakette (packages/kam_core); kam XP sunucuda.
library;

import 'package:flutter/foundation.dart';
import 'package:kam_core/kam_core.dart';

import '../server/game_server.dart';

export 'package:kam_core/kam_core.dart'
    show
        KamRules,
        Mertebe,
        mertebeler,
        mertebeFor,
        mertebeStars,
        nextMertebe,
        kamXpToNext,
        kamXpForLevel,
        kamLevelForXp,
        kamTierCap,
        ownedTierFor,
        kamGainFromPool;

class KamProgress extends ChangeNotifier {
  KamProgress._() {
    GameServer.instance.addListener(notifyListeners);
  }

  static final KamProgress instance = KamProgress._();

  int get xp => GameServer.instance.data.kamXp;
  int get level => kamLevelForXp(xp);
  Mertebe get mertebe => mertebeFor(level);
  int get stars => mertebeStars(level);

  /// Seviye içindeki XP ve basamak.
  int get xpIntoLevel => xp - kamXpForLevel(level);
  int get xpStep => kamXpToNext(level);

  Future<void> load() async {}
}
