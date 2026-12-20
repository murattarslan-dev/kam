/// Kahraman tecrübesi (XP) ve seviye (Murat 17 Ara).
///
/// Maç sonu dağıtım: havuz takımın toplam katkı puanı kadardır (Murat
/// 17 Ara: sabit değil, skorla orantılı). Yarısı takımdaki herkese eşit
/// (savaşa hiç girmeyen yedek dahil), yarısı takım içi katkı payına göre.
/// Takım ortalamasının altındaki kahraman, altında kaldığı her tam seviye
/// için +%10 (en fazla +%50) yetişme bonusu alır.
///
/// Seviye eğrisi (Murat 17 Ara): kahraman seviyesi kesintisiz 1-50.
/// 1→2 5000 XP, sonraki her basamak ×1,095 (ölçüldü: 2. seviye ~4 savaş,
/// 20. ~157 savaş, 50. ~970 savaş; her savaşa giren kahraman için).
/// 20. seviyede 2. kademe, 50. seviyede 3. kademe açılır (kam seviyesi
/// kapısı da aranır, bkz. kam_level.dart). Her seviye temel statlara +%2.
///
/// Kurallar sunucu ile ortak pakette (packages/kam_core), XP sunucuda
/// (player_state) tutulur ve savaş sonunda sunucu dağıtır.
library;

import 'package:flutter/foundation.dart';

import '../server/game_server.dart';

export 'package:kam_core/kam_core.dart'
    show
        XpRules,
        XpEntrant,
        XpGain,
        allocateXp,
        levelForXp,
        levelProgress,
        levelStatFactor,
        teamXpPool,
        tierForLevel,
        xpForLevel,
        xpToNext;

/// Kahramanların toplam XP'si (sunucudaki verinin okuma yüzü).
class HeroXp extends ChangeNotifier {
  HeroXp._() {
    GameServer.instance.addListener(notifyListeners);
  }

  static final HeroXp instance = HeroXp._();

  int xpOf(String heroId) => GameServer.instance.data.xpOf(heroId);
  int levelOf(String heroId) => GameServer.instance.data.levelOf(heroId);

  Future<void> load() async {}
}
