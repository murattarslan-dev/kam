// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class LEn extends L {
  LEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Kam: Rise of Kut';

  @override
  String get gameTitle => 'KAM';

  @override
  String get gameSubtitle => 'Rise of Kut';

  @override
  String get splashConnecting => 'The Tengri awaken…';

  @override
  String get splashSigningIn => 'Kindling the shaman\'s hearth…';

  @override
  String get splashLoadingProfile => 'Calling your spirit…';

  @override
  String get errorOffline =>
      'Couldn\'t reach the server. Check your internet connection.';

  @override
  String get errorNotConfigured =>
      'Server settings are missing (SUPABASE_URL / SUPABASE_KEY).';

  @override
  String get errorUnknown => 'Something went wrong.';

  @override
  String get retry => 'Try again';

  @override
  String get navStory => 'Story';

  @override
  String get navHeroes => 'Heroes';

  @override
  String get navBattle => 'Arena';

  @override
  String get warPower => 'Battle power';

  @override
  String get crystals => 'Crystals';

  @override
  String get comingSoonTitle => 'Coming soon';

  @override
  String get comingSoonBody => 'This section is being prepared.';

  @override
  String get profileTitle => 'Profile';

  @override
  String get playerName => 'Player name';

  @override
  String get rename => 'Change name';

  @override
  String get renameHint => '1-24 characters';

  @override
  String get renameInvalid => 'Name must be 1 to 24 characters.';

  @override
  String get save => 'Save';

  @override
  String get cancel => 'Cancel';

  @override
  String get saved => 'Saved.';

  @override
  String get saveFailed => 'Couldn\'t save. Check your connection.';

  @override
  String get statsHeader => 'Kam';

  @override
  String get heroCount => 'Heroes';

  @override
  String get accountHeader => 'Account';

  @override
  String get guestWarning =>
      'You\'re playing as a guest. If you delete the app or change phones, your progress will be lost. Link an account to keep it.';

  @override
  String get accountSafe => 'Your account is linked and your progress is safe.';

  @override
  String get linkGoogle => 'Link with Google';

  @override
  String get linkApple => 'Link with Apple';

  @override
  String get linkedGoogle => 'Google linked';

  @override
  String get linkedApple => 'Apple linked';

  @override
  String get linkUnavailable => 'Account linking isn\'t available yet.';

  @override
  String get linkDone => 'Account linked.';

  @override
  String get linkFailed => 'Couldn\'t link. Try again.';

  @override
  String get switchTitle => 'This account already has a game';

  @override
  String get switchBody =>
      'If you switch to it, the progress on this device will be lost. The two are not merged.';

  @override
  String get switchStay => 'Keep this one';

  @override
  String get switchGo => 'Switch to it';

  @override
  String get languageHeader => 'Language';

  @override
  String get languageTr => 'Türkçe';

  @override
  String get languageEn => 'English';

  @override
  String get navMiracles => 'Miracles';

  @override
  String get continueStory => 'Continue';

  @override
  String get musicHeader => 'Music';

  @override
  String get sfxHeader => 'Sound effects';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get buyCrystals => 'Get crystals';

  @override
  String get shopComingSoon => 'The shop opens soon.';

  @override
  String get back => 'Back';

  @override
  String get close => 'Close';

  @override
  String get licenses => 'Licenses';

  @override
  String get errorSignInDisabled =>
      'Couldn\'t create an account: guest sign-in is disabled on the server.';

  @override
  String get navMarket => 'Market';

  @override
  String get navEvents => 'Events';

  @override
  String get navLeaderboard => 'Leaderboard';

  @override
  String get rankingTitle => 'Power Ranking';

  @override
  String get rankingRefresh => 'Refresh';

  @override
  String get rankingYou => 'Your rank';

  @override
  String get rankingHeader => 'All shamans';

  @override
  String get rankingUnavailable =>
      'The ranking is unavailable right now. Check your connection and refresh.';

  @override
  String get navChat => 'Chat';

  @override
  String get navFriends => 'Friends';

  @override
  String get navInventory => 'Inventory';

  @override
  String get chatEmpty => 'No messages yet. Tap to join the chat.';

  @override
  String get chatTitle => 'Chat';

  @override
  String get chatHint => 'Write a message…';

  @override
  String get chatSend => 'Send';

  @override
  String get chatTooFast => 'Slow down: one message every two seconds.';

  @override
  String get chatFailed => 'Message couldn\'t be sent. Check your connection.';

  @override
  String get chatOffline => 'Chat is unreachable right now.';

  @override
  String get chatNoMessages => 'No messages yet. Say the first word.';

  @override
  String get chatChannelGeneral => 'General';

  @override
  String get avatarPick => 'Profile picture';

  @override
  String get avatarHint =>
      'Pick a portrait from the tiers you\'ve unlocked on heroes you own. Other shamans see it too.';

  @override
  String get avatarDefault => 'Default';

  @override
  String get avatarFailed =>
      'Profile picture couldn\'t be saved. Check your connection.';

  @override
  String get avatarChange => 'Change profile picture';

  @override
  String get navMail => 'Mail';

  @override
  String get arenaIntro =>
      'Friendly matches, practice matches and ranked play live here. In a practice match you set the bot\'s personality and team yourself; it does not affect XP, bond or health.';

  @override
  String get arenaPractice => 'Practice match';

  @override
  String get arenaFriendly => 'Friendly match';

  @override
  String get arenaRanked => 'Ranked';

  @override
  String arenaModeSoon(String mode) {
    return '$mode opens soon.';
  }

  @override
  String get resYada => 'Yada Stone';

  @override
  String get resBitig => 'Bitig';

  @override
  String get resCrystal => 'Crystal';

  @override
  String get chP1 => 'The Bond';

  @override
  String get chP2 => 'Shahmaran';

  @override
  String get chP3 => 'Poison';

  @override
  String get chP4 => 'The Years';

  @override
  String get ch1_1 => 'Setting Out';

  @override
  String get ch1_2 => 'The Nomads';

  @override
  String get ch1_3 => 'The Rebels';

  @override
  String get ch1_4 => 'Tepegöz';

  @override
  String get ch1_5 => 'Yutpa';

  @override
  String get ch1_6 => 'Semruk';

  @override
  String get ch1_7 => 'The Dry Stream';

  @override
  String get ch1_8 => 'The Mirror World';

  @override
  String get ch1_9 => 'Erlik';

  @override
  String get ch1_10 => 'The Exchange';

  @override
  String get ch2_1 => 'The Door Left Ajar';

  @override
  String get ch2_2 => 'The Father\'s Vision';

  @override
  String get ch2_3 => 'Closing the Door';

  @override
  String get ch2_4 => 'Teaching the Bond';

  @override
  String get ch2_5 => 'Hüma';

  @override
  String get ch2_6 => 'Kutlu Dağ';

  @override
  String get ch2_7 => 'Revenge';

  @override
  String get ch2_8 => 'Too Late';

  @override
  String get ch2_9 => 'The Albasti';

  @override
  String get ch2_10 => 'Pruning';

  @override
  String get ch3_1 => 'The Migration';

  @override
  String get ch3_2 => 'Thirst';

  @override
  String get ch3_3 => 'The Dark Pass';

  @override
  String get ch3_4 => 'The Raiders';

  @override
  String get ch3_5 => 'The Watch';

  @override
  String get ch3_6 => 'The Mouth of the Valley';

  @override
  String get ch3_7 => 'Kayra';

  @override
  String get ch3_8 => 'The Iron Mountain';

  @override
  String get ch3_9 => 'The Reckoning';

  @override
  String get ch3_10 => 'The Tree of Life';

  @override
  String get bookPrologue => 'Prologue';

  @override
  String get book1 => 'Book One';

  @override
  String get book2 => 'Book Two';

  @override
  String get book3 => 'Book Three';

  @override
  String get prologueShort => 'P';

  @override
  String sideStoryOf(String hero) {
    return '$hero\'s tale';
  }

  @override
  String get heroBozkurt => 'Grey Wolf';

  @override
  String get heroTepegoz => 'Tepegöz';

  @override
  String get playChapter => 'Play';

  @override
  String get replayChapter => 'Replay';

  @override
  String get storyComingSoon => 'The story screen is coming soon.';

  @override
  String get chapterDone => 'Completed';

  @override
  String sideEpisode(int done, int total) {
    return 'Episode $done/$total';
  }

  @override
  String get filterAll => 'All';

  @override
  String get teamYer => 'Earth';

  @override
  String get teamGok => 'Sky';

  @override
  String get teamYeralti => 'Underworld';

  @override
  String get elementOd => 'Fire';

  @override
  String get elementSub => 'Water';

  @override
  String get elementToprak => 'Soil';

  @override
  String get elementAgac => 'Wood';

  @override
  String get elementTemur => 'Iron';

  @override
  String get elementYel => 'Wind';

  @override
  String get roleOnder => 'Leader';

  @override
  String get roleVurucu => 'Striker';

  @override
  String get roleKalkan => 'Guardian';

  @override
  String get roleYardimci => 'Support';

  @override
  String get statHp => 'Health';

  @override
  String get statAttack => 'Attack';

  @override
  String get statDefense => 'Defense';

  @override
  String get heroLocked => 'Earned in the story';

  @override
  String get heroPower => 'Power';

  @override
  String tierN(int tier) {
    return 'Tier $tier';
  }

  @override
  String unlocksAtTier(int tier) {
    return 'Unlocks at tier $tier';
  }

  @override
  String get passiveLabel => 'Passive';

  @override
  String tozLabel(int n) {
    return 'Töz $n';
  }

  @override
  String kutCost(int n) {
    return '$n Kut';
  }

  @override
  String cooldownSira(int n) {
    return '$n-turn cooldown';
  }

  @override
  String get heroArtSoon => 'Art coming soon';

  @override
  String get heroDraft =>
      'This hero\'s tale and Töz are not written yet; values are temporary.';

  @override
  String get heroAbilities => 'Abilities';

  @override
  String get heroAbout => 'About';

  @override
  String get heroTraining => 'Training';

  @override
  String get heroTrainingSoon => 'Training is coming soon.';

  @override
  String effDamage(String mult) {
    return 'Deals ×$mult attack damage to the chosen enemy.';
  }

  @override
  String get effIgnoreDefense => 'Ignores defense.';

  @override
  String effTeamAttack(int pct, int sira) {
    return 'Allies gain +$pct% attack for $sira turns.';
  }

  @override
  String effTeamHeal(int pct) {
    return 'All allies heal $pct% of their health.';
  }

  @override
  String effSelfHeal(int pct) {
    return 'Heals $pct% of its own health.';
  }

  @override
  String effSelfGuard(int sira, int red, int refl) {
    return 'For the enemy\'s next $sira turns it takes $red% less damage and reflects $refl% to the attacker.';
  }

  @override
  String get effTaunt => 'Enemies can only target it.';

  @override
  String get passiveExtraAttack =>
      'After a kill, attacks once more in the same turn.';

  @override
  String passiveExtraAttackBonus(int pct) {
    return 'The extra attack hits $pct% harder.';
  }

  @override
  String get passiveExtraAttackChain =>
      'Attacks again after every kill (chain).';

  @override
  String passiveAllyAura(int pct) {
    return 'While on the field, allies gain +$pct% attack.';
  }

  @override
  String get tozUluma => 'Howl';

  @override
  String get tozBoruYuregi => 'Wolf Heart';

  @override
  String get passiveDisineKanDegen => 'Blood on the Fang';

  @override
  String passiveFirstHit(int pct) {
    return 'The first attack it takes in each enemy turn deals $pct% less damage. Does not work against critical hits.';
  }

  @override
  String effStealKut(int n, String mult) {
    return 'Takes $n Kut from the enemy\'s pool. If the enemy has no Kut, hits the chosen enemy for ×$mult attack.';
  }

  @override
  String effCoverAllies(int sira, int pct, int def) {
    return 'For the enemy\'s next $sira turns it takes $pct% of the attacks aimed at its allies, and its defense rises by $def%.';
  }

  @override
  String get tozHarac => 'Tribute';

  @override
  String get tozCig => 'Avalanche';

  @override
  String get tozIlkSu => 'First Broth';

  @override
  String get tozYolSasirtma => 'Lead Astray';

  @override
  String get tozAvIzi => 'Hunter\'s Mark';

  @override
  String get tozKutTasiyan => 'Kut Bearer';

  @override
  String get tozKaranliktaKanat => 'Wings in the Dark';

  @override
  String get tozKirkGun => 'Forty Days';

  @override
  String get tozBasaKonanGolge => 'Shadow on the Head';

  @override
  String get passiveDevletGolgesi => 'Shadow of Fortune';

  @override
  String get heroHuma => 'Hüma';

  @override
  String passiveCritAura(int pct) {
    return 'At the start of its turn its shadow falls on the ally with the highest attack on the field: that ally gains $pct% more critical chance this turn.';
  }

  @override
  String effCurse(int sira, int curse, int pct) {
    return 'For the enemy\'s next $sira turns, every enemy that hits Hüma is cursed: its attack drops $pct% for its next $curse turns.';
  }

  @override
  String effSureCrit(int hits) {
    return 'The chosen ally\'s next $hits hits that land are sure criticals.';
  }

  @override
  String get tozGirdap => 'Whirlpool';

  @override
  String get tozDipAkintisi => 'Undertow';

  @override
  String get passiveDerinSu => 'Deep Water';

  @override
  String get heroAbra => 'Abra';

  @override
  String passiveRegenLost(int pct) {
    return 'At the start of its turn it regains $pct% of the health it lost during the enemy\'s turn.';
  }

  @override
  String effRoot(int sira) {
    return 'For the enemy\'s next $sira turn(s), the chosen enemy cannot attack, use Töz or withdraw.';
  }

  @override
  String get effPullBack =>
      'Drags a resting enemy hero back onto the field and breaks its rest. If the enemy field is full, the hero they deployed last returns to the bench.';

  @override
  String get tozGelgit => 'Tide';

  @override
  String get tozKabaranDeniz => 'Swelling Sea';

  @override
  String get passiveDalgaYatistiran => 'Wave Calmer';

  @override
  String get heroTalayHan => 'Talay Khan';

  @override
  String passiveCritDampen(int pct) {
    return 'While on the field, the extra damage of critical hits against its allies drops by $pct%.';
  }

  @override
  String effTransfuse(int give, String ratio, int min) {
    return 'Gives $give% of its max health to the chosen ally, who heals $ratio times that amount. Cannot be used below $min% health.';
  }

  @override
  String effTeamReflect(int sira, int pct) {
    return 'For the enemy\'s next $sira turns, all allies on the field reflect $pct% of each hit back to the attacker.';
  }

  @override
  String get tozBirLokma => 'One Bite';

  @override
  String get tozGunTutulmasi => 'Eclipse';

  @override
  String get passiveDoymayanAgiz => 'Insatiable Maw';

  @override
  String get heroYutpa => 'Yutpa';

  @override
  String passiveKillStack(int pct, int max) {
    return 'Each kill raises its attack by $pct% until the end of the battle (up to $max times).';
  }

  @override
  String effDevour(String mult) {
    return 'Swallows all positive effects on the chosen enemy, then hits $mult.';
  }

  @override
  String effEclipse(int sira, int pct) {
    return 'Swallows the sun: for the enemy\'s next $sira turn(s), every enemy attack misses with a $pct% chance.';
  }

  @override
  String get tozYediAgiz => 'Seven Maws';

  @override
  String get tozYenidenBitenBas => 'Regrown Head';

  @override
  String get passiveKesilenBas => 'Severed Head';

  @override
  String get heroYelbegen => 'Yelbegen';

  @override
  String passiveWoundRage(int pct) {
    return 'The first time its health drops below 75%, 50% and 25% (each severed head), allies on the field gain $pct% attack until the end of the battle.';
  }

  @override
  String effCounter(int sira, String mult) {
    return 'For the enemy\'s next $sira turn(s), it strikes back at every enemy that hits its allies, dealing $mult.';
  }

  @override
  String get tozAlevKanat => 'Flame Wing';

  @override
  String get tozYeraltindanTasima => 'Out of the Underworld';

  @override
  String get passiveKullerindenDogus => 'Reborn from Ashes';

  @override
  String get heroSemruk => 'Semruk';

  @override
  String passiveRebirth(int pct) {
    return 'The first time it dies in a battle, it is reborn with $pct% health at the start of its next turn (to the bench if its place is taken).';
  }

  @override
  String effCarry(int pct, int sira) {
    return 'Carries the chosen ally on its back: negative effects are removed, it heals $pct% of its max health and cannot be targeted for the enemy\'s next $sira turn(s).';
  }

  @override
  String get tozHilalBoynuz => 'Crescent Horn';

  @override
  String get tozAyIsigi => 'Moonlight';

  @override
  String get passiveDolunay => 'Full Moon';

  @override
  String get heroYalcuk => 'Yalçuk';

  @override
  String passiveFullMoon(int cycle, int pct) {
    return 'The moon is full every $cycle rounds. On a full-moon round Yalçuk and allies on the field take $pct% less damage.';
  }

  @override
  String effArmorBreak(int sira, int pct) {
    return 'The target\'s defense drops by $pct% for its next $sira turn(s).';
  }

  @override
  String effRegen(int sira, int pct) {
    return 'All allies on the field heal $pct% of their max health at the start of their next $sira turns.';
  }

  @override
  String get tozCigerCalma => 'Liver Theft';

  @override
  String get tozGeceBinisi => 'Night Ride';

  @override
  String get passiveAlBasmasi => 'Al\'s Grip';

  @override
  String get heroAlKarisi => 'Al Karısı';

  @override
  String passiveHealCut(int pct) {
    return 'While on the field, all healing enemies receive is reduced by $pct%.';
  }

  @override
  String effDrain(int pct) {
    return 'Tears out $pct% of the chosen enemy\'s max health (ignores defense) and gives it to its weakest ally.';
  }

  @override
  String effExhaust(int cd, int sira, int pct) {
    return 'The chosen enemy\'s Töz cooldowns grow by $cd turns and its attack drops by $pct% for its next $sira turns.';
  }

  @override
  String get tozDisGecirme => 'Sink the Teeth';

  @override
  String get tozSuruSaldirisi => 'Pack Assault';

  @override
  String get passiveSuru => 'The Pack';

  @override
  String get heroItbarak => 'Itbarak';

  @override
  String passivePackHunt(int pct) {
    return 'Deals $pct% more damage to an enemy another ally has hit this turn.';
  }

  @override
  String effHold(int sira) {
    return 'The target cannot withdraw or be swapped for its next $sira turns.';
  }

  @override
  String effPackAttack(String mult) {
    return 'Every ally on the field strikes the chosen enemy once with its own attack, dealing $mult; their attacks are not spent.';
  }

  @override
  String get tozKuruk => 'Kuruk Lasso';

  @override
  String get tozYilkiAkini => 'Stampede of the Herd';

  @override
  String get passiveYilkiPiri => 'Patron of the Herd';

  @override
  String get heroKambar => 'Kambar';

  @override
  String passiveGuardLowest(int pct) {
    return 'At the start of each of its turns, shields the most wounded ally (not itself): that ally takes $pct% less damage during the enemy\'s next turn.';
  }

  @override
  String effLasso(int sira) {
    return 'Lassoes the chosen enemy: for its next $sira turn(s), while Kambar is on the field, its attacks and Töz can target only Kambar.';
  }

  @override
  String effAreaWeaken(int sira, int pct) {
    return 'Every enemy on the field has its attack reduced by $pct% for its next $sira turn(s).';
  }

  @override
  String get tozBinicisiniKurtarir => 'Saves Its Rider';

  @override
  String get passiveGorunmezKanat => 'Unseen Wings';

  @override
  String get heroTulpar => 'Tulpar';

  @override
  String passiveEvade(int pct) {
    return 'Dodges enemy hits with a $pct% chance.';
  }

  @override
  String effTakeFlight(int sira, int pct) {
    return 'Takes to the sky: cannot be targeted for the enemy\'s next $sira turn(s); its first attack after landing hits $pct% harder.';
  }

  @override
  String effDeathWard(int sira) {
    return 'For the enemy\'s next $sira turns, the chosen ally survives one fatal hit with 1 health.';
  }

  @override
  String get tozGoktenDalis => 'Sky Dive';

  @override
  String get passiveGoguHabercisi => 'Herald of the Sky';

  @override
  String get heroMerkut => 'Merküt';

  @override
  String get effResetCooldowns =>
      'Resets the Töz cooldowns of the chosen ally (not itself).';

  @override
  String get tozSonOk => 'Last Arrow';

  @override
  String get passiveAvinPayi => 'Hunter\'s Share';

  @override
  String get heroBayanay => 'Bayanay';

  @override
  String passiveKillReward(int kut) {
    return 'After a kill, its team gains $kut more Kut.';
  }

  @override
  String passiveKillRewardHeal(int pct) {
    return 'It heals $pct% of its health.';
  }

  @override
  String effMark(int sira, int pct) {
    return 'Marks the chosen enemy: for $sira turns all allies deal $pct% more damage to it.';
  }

  @override
  String effExecute(String mult, int thr, String low) {
    return 'Hits the chosen enemy for ×$mult attack, or ×$low if its health is below $thr%.';
  }

  @override
  String get tozGidiklama => 'Tickle';

  @override
  String get passiveAgacBoyu => 'Tree-Tall';

  @override
  String get heroArcura => 'Archura';

  @override
  String passiveSizeShift(int thr, int atk, int red) {
    return 'Above $thr% health its attack rises by $atk%; below it, it takes $red% less damage.';
  }

  @override
  String get effConfuse =>
      'The chosen enemy loses its way: its first attack next turn hits a random ally of its own.';

  @override
  String effMultiHit(int n, String mult) {
    return 'Hits the chosen enemy $n times in a row for ×$mult attack.';
  }

  @override
  String get tozIkinciSu => 'Second Broth';

  @override
  String get passiveOtlarinDili => 'Tongue of Herbs';

  @override
  String get heroSahmeran => 'Shahmaran';

  @override
  String passiveHealLowest(int pct) {
    return 'At the start of each of its turns, the most wounded ally heals $pct% of its health.';
  }

  @override
  String effPoison(int sira, int pct) {
    return 'Poisons the chosen enemy: for $sira turns it loses $pct% of its health at the start of each of its turns.';
  }

  @override
  String effAllyHeal(int pct) {
    return 'The chosen ally heals $pct% of its health.';
  }

  @override
  String effAllyGuard(int sira, int pct) {
    return 'For the enemy\'s next $sira turns that ally takes $pct% less damage.';
  }

  @override
  String get tozDaginSiginagi => 'Mountain\'s Shelter';

  @override
  String get passiveYolcuTasi => 'Wayfarer\'s Stone';

  @override
  String get heroDagHani => 'Mountain Khan';

  @override
  String passiveAllyDefense(int pct) {
    return 'While on the field, it and all its allies gain +$pct% defense.';
  }

  @override
  String effAreaDamage(String mult) {
    return 'Hits every enemy on the field for ×$mult attack.';
  }

  @override
  String effTeamGuard(int sira, int pct) {
    return 'For the enemy\'s next $sira turns, all allies take $pct% less damage.';
  }

  @override
  String get tozMagaraAgzi => 'Cave Mouth';

  @override
  String get passivePeriYuzugu => 'Fairy\'s Ring';

  @override
  String heroListCount(int count) {
    return '$count heroes';
  }

  @override
  String get storyClose => 'Leave the story';

  @override
  String get storySkip => 'Skip';

  @override
  String get storyAuto => 'Auto';

  @override
  String get storyTapHint => 'Tap to continue';

  @override
  String get bondStep1 => 'Take a handful of snow.';

  @override
  String get bondStep2 =>
      'Let the snow melt in your palm. Keep your finger on it.';

  @override
  String get bondStep3 =>
      'The wolf drank. Now swipe up to breathe on its muzzle.';

  @override
  String get bondStep4 =>
      'Whisper its name. Choose its true name, the one it recognizes.';

  @override
  String get bondWrong => 'The wolf turns its head. That is not its name.';

  @override
  String get bondDone => 'The bond is made.';

  @override
  String get storyNextChapter => 'Next chapter';

  @override
  String get storyBackToMap => 'Tap to return to the map';

  @override
  String get chapterComplete => 'Chapter complete';

  @override
  String get chapterLoot => 'Spoils';

  @override
  String get chapterLootFailed =>
      'Could not collect the spoils. Check your connection.';

  @override
  String get chapterLootRetry => 'Try again';

  @override
  String storyBattleLost(int level) {
    return 'Your team was not strong enough. Recommended hero level: $level. Fight in the Arena to strengthen your heroes.';
  }

  @override
  String storyBattleLostStars(int level, int stars) {
    return 'Your team was not strong enough. Recommended: level $level, $stars stars. Fight in the Arena to strengthen your heroes.';
  }

  @override
  String get chapterMissing => 'This chapter is not written yet.';

  @override
  String get heroPassives => 'Passive effects';

  @override
  String get heroOwnPassive => 'Hero passive';

  @override
  String get heroNoPassive =>
      'This hero\'s passive will be designed with its tale.';

  @override
  String get teamVirtue => 'Team virtue';

  @override
  String get teamFlaw => 'Team flaw';

  @override
  String get elementTitle => 'Element';

  @override
  String get virtueTevazu => 'Humility';

  @override
  String virtueTevazuDesc(int pct) {
    return 'Takes $pct% less damage.';
  }

  @override
  String get flawAgirkanli => 'Sluggish';

  @override
  String get flawAgirkanliDesc => 'Cannot attack on the turn it is deployed.';

  @override
  String get virtueBilgelik => 'Wisdom';

  @override
  String virtueBilgelikDesc(int n) {
    return 'Its Töz cost $n less Kut (at least 1).';
  }

  @override
  String get flawKibir => 'Pride';

  @override
  String flawKibirDesc(int pct) {
    return 'When hit by an enemy with less health than itself, its defense drops by $pct%.';
  }

  @override
  String get virtueGozuKara => 'Fearless';

  @override
  String virtueGozuKaraDesc(int hp, int pct) {
    return 'Below $hp% health, its attack rises by $pct%.';
  }

  @override
  String get flawOfkeKorlugu => 'Blind Rage';

  @override
  String flawOfkeKorluguDesc(int hp, int pct) {
    return 'Below $hp% health, $pct% of its attacks hit a random ally.';
  }

  @override
  String elementStrongVs(String element, String mult) {
    return 'Strong against $element (×$mult damage).';
  }

  @override
  String elementWeakVs(String element, String mult) {
    return 'Weak against $element (×$mult damage).';
  }

  @override
  String elementFedBy(String element, int pct) {
    return '+$pct% attack while an ally of $element is on the field.';
  }

  @override
  String get teamRulesTitle => 'Teams and elements';

  @override
  String get teamRulesInfo => 'Team and element rules';

  @override
  String elementCycle(String strong, String weak) {
    return 'Advantage cycle: Water > Fire > Iron > Wood > Soil > Wind > Water. Strong hits ×$strong, weak ×$weak.';
  }

  @override
  String elementFeedCycle(int pct) {
    return 'Feeding: Wind > Fire > Soil > Iron > Water > Wood > Wind. A fed hero gets +$pct% attack while its feeder ally is on the field or on the bench (not dead or resting).';
  }

  @override
  String heroLevel(int n) {
    return 'Level $n';
  }

  @override
  String heroXpProgress(int xp, int need) {
    return '$xp / $need XP';
  }

  @override
  String get kamLevel => 'Kam level';

  @override
  String kamLevelValue(int level, String mertebe) {
    return '$level · $mertebe';
  }

  @override
  String heroBond(int n) {
    return 'Bond $n';
  }

  @override
  String get temperamentLoyal => 'Loyal';

  @override
  String get temperamentBalanced => 'Balanced';

  @override
  String get temperamentRebel => 'Rebellious';

  @override
  String heroHp(String hp, String max) {
    return 'HP $hp / $max';
  }

  @override
  String heroHpFullIn(int s) {
    return 'full in ${s}s';
  }

  @override
  String heroNextTier(int tier, int level, int kam) {
    return 'Tier $tier: level $level + kam $kam';
  }

  @override
  String get heroMaxLevel => 'Max level';

  @override
  String get sortTitle => 'Sort';

  @override
  String get sortTeam => 'Team';

  @override
  String get sortName => 'Name';

  @override
  String get sortLevel => 'Level';

  @override
  String get sortRole => 'Role';

  @override
  String get sortElement => 'Element';

  @override
  String get rulesShort => 'Rules';

  @override
  String get settingsSound => 'Sound';

  @override
  String get settingsAbout => 'About';

  @override
  String get settingsVersion => 'Version';

  @override
  String get musicLevel => 'Music volume';

  @override
  String get sfxLevel => 'Effects volume';

  @override
  String profileLevel(int level) {
    return 'Level $level';
  }

  @override
  String nextMertebe(String name, int level) {
    return 'Next rank: $name · level $level';
  }

  @override
  String lastMertebe(int every) {
    return 'Highest rank · a star every $every levels';
  }

  @override
  String get mertebeHeader => 'Rank';

  @override
  String get statStory => 'Story';

  @override
  String get statArena => 'Arena wins';

  @override
  String get licensesIntro =>
      'Licenses of the fonts, icons and software packages used in the game.';

  @override
  String get licensesLoading => 'Reading licenses…';

  @override
  String get toggleOn => 'On';

  @override
  String get toggleOff => 'Off';

  @override
  String get resAkce => 'Akche';

  @override
  String get heroStars => 'Stars';

  @override
  String heroStarBonus(int pct) {
    return 'Star power +$pct%, unlocks when evolving in battle';
  }

  @override
  String heroShardsUnlock(int have, int need) {
    return '$have/$need shards: unlocks at $need';
  }

  @override
  String heroShardsHave(int n) {
    return '$n shards on hand';
  }

  @override
  String heroStarCost(int shards, String akce) {
    return 'Next star: $shards shards + $akce akche';
  }

  @override
  String get heroFillStar => 'Fill star';

  @override
  String get heroStarMaxed => 'All stars filled';

  @override
  String heroStarTierLocked(int tier) {
    return 'Next stars open at tier $tier';
  }

  @override
  String get heroStarNoShards =>
      'Not enough shards: they drop randomly from battles.';

  @override
  String get heroStarNoAkce => 'Not enough akche.';

  @override
  String heroStarFilled(int star) {
    return 'Star $star filled!';
  }

  @override
  String heroNextTierStars(int tier, int stars, int level, int kam) {
    return 'Tier $tier: $stars stars + level $level + kam $kam';
  }

  @override
  String get invShards => 'Hero shards';

  @override
  String get invOres => 'Ores';

  @override
  String get invToz => 'Töz';

  @override
  String get invChests => 'Chests';

  @override
  String get invShardsEmpty =>
      'No shards yet. They drop randomly from battles.';

  @override
  String get invTozEmpty => 'Töz crafting unlocks through research.';

  @override
  String get invChestsEmpty => 'No unopened chests.';

  @override
  String invUnlockProgress(int have, int need) {
    return '$have/$need · locked';
  }

  @override
  String invStarProgress(int stars, int have, int need) {
    return '$stars stars · $have/$need';
  }

  @override
  String oreOf(String element) {
    return '$element ore';
  }

  @override
  String get heroTierUp => 'Tier up';

  @override
  String heroTierUpTitle(int tier) {
    return 'Advance to tier $tier';
  }

  @override
  String heroTierUpDone(int tier) {
    return 'Advanced to tier $tier!';
  }

  @override
  String heroCondStars(int have, int need) {
    return 'Stars $have/$need';
  }

  @override
  String heroCondLevel(int have, int need) {
    return 'Level $have/$need';
  }

  @override
  String heroCondKam(int have, int need) {
    return 'Kam $have/$need';
  }

  @override
  String get gearKozYuregi => 'Ember Heart';

  @override
  String get gearPinarGozu => 'Spring\'s Eye';

  @override
  String get gearKayaSirti => 'Rock Ridge';

  @override
  String get gearKokBagi => 'Root Bond';

  @override
  String get gearBilenmisDemir => 'Honed Iron';

  @override
  String get gearEsinti => 'Breeze';

  @override
  String get gearToprakSesi => 'Voice of the Earth';

  @override
  String get gearGokOku => 'Sky Arrow';

  @override
  String get gearKaraSu => 'Black Water';

  @override
  String get gearKozYuregiDesc => 'Attack +6%.';

  @override
  String get gearPinarGozuDesc =>
      'Heals 3% of max health at the start of each of its turns.';

  @override
  String get gearKayaSirtiDesc => 'Damage taken from enemies -6%.';

  @override
  String get gearKokBagiDesc => 'Max health +8%.';

  @override
  String get gearBilenmisDemirDesc => 'Critical chance +5%.';

  @override
  String get gearEsintiDesc => '5% chance to evade an enemy hit.';

  @override
  String get gearToprakSesiDesc =>
      'Allies on the field gain +10% attack for one turn.';

  @override
  String get gearGokOkuDesc => 'Deals 1.3× attack damage to the chosen enemy.';

  @override
  String get gearKaraSuDesc =>
      'The chosen enemy takes poison damage equal to 4% of its max health on each of its turns for 2 turns.';

  @override
  String get tozCraft => 'Craft';

  @override
  String get tozSlots => 'Töz slots';

  @override
  String get tozSlotEmpty => 'Empty slot';

  @override
  String get tozRemove => 'Remove';

  @override
  String get tozPick => 'Equip Töz';

  @override
  String get tozNoneFits => 'No free matching Töz. Craft one in the Inventory.';

  @override
  String get tozPassiveTag => 'Passive';

  @override
  String tozManualTag(int kut) {
    return 'Manual · $kut Kut · once per battle';
  }

  @override
  String tozFitsFor(String what) {
    return 'Fits: $what';
  }

  @override
  String tozCrafted(String name) {
    return '$name crafted';
  }

  @override
  String get tozNotEnough => 'Not enough akçe or ore';

  @override
  String tozHaveCount(int have, int used) {
    return 'Owned $have · equipped $used';
  }

  @override
  String tozSlotLocked(int tier) {
    return 'Opens at tier $tier';
  }

  @override
  String get tozResearchNote =>
      'All recipes are open until the research tree arrives.';

  @override
  String get marketTrade => 'Trade';

  @override
  String get marketIntro =>
      'Trade anything for anything: akçe, ore, hero shards. The market takes a fee on every trade.';

  @override
  String marketFee(int pct) {
    return 'Market fee: $pct%';
  }

  @override
  String get marketFeeResearch => 'Research will lower this fee.';

  @override
  String get marketGive => 'Give';

  @override
  String get marketTake => 'Get';

  @override
  String get marketPick => 'Pick';

  @override
  String marketHave(String n) {
    return 'Owned $n';
  }

  @override
  String marketCost(String n) {
    return 'You give: $n';
  }

  @override
  String get marketMax => 'Max';

  @override
  String get marketSwap => 'Swap';

  @override
  String get marketDo => 'Trade';

  @override
  String get marketDone => 'Trade done';

  @override
  String get marketNotEnough => 'Not enough';

  @override
  String get marketSame => 'You can\'t trade a thing for itself';

  @override
  String marketHeroOpened(String name) {
    return '$name unlocked!';
  }

  @override
  String marketRate(String take, String give, String giveName) {
    return '1 $take = $give $giveName';
  }

  @override
  String get marketPickGive => 'What will you give?';

  @override
  String get marketPickTake => 'What will you get?';

  @override
  String marketShardOf(String name) {
    return '$name shard';
  }

  @override
  String get marketCrystalNote => 'Crystals can\'t be traded.';

  @override
  String get mailTitle => 'Mail';

  @override
  String get mailAll => 'All';

  @override
  String get mailPurchases => 'Purchases';

  @override
  String get mailPvp => 'PvP';

  @override
  String get mailOba => 'Clan';

  @override
  String get mailEmpty => 'Your mailbox is empty.';

  @override
  String get mailObaSoon =>
      'Clans are coming soon. Your clan messages will gather here.';

  @override
  String get mailOffline =>
      'Mail is unreachable right now. Check your connection.';

  @override
  String get mailReadAll => 'Mark all as read';

  @override
  String get mailDelete => 'Delete';

  @override
  String get mailDeleted => 'Mail deleted.';

  @override
  String get mailOpenProfile => 'Opponent\'s profile';

  @override
  String get mailPurchaseTitle => 'Purchase confirmed';

  @override
  String mailPurchaseBody(String product, String store) {
    return '$product · $store';
  }

  @override
  String get mailChallengeWin => 'Challenge: victory';

  @override
  String get mailChallengeLoss => 'Challenge: defeat';

  @override
  String get mailChallengeDraw => 'Challenge: draw';

  @override
  String get mailFriendlyWin => 'Friendly match: victory';

  @override
  String get mailFriendlyLoss => 'Friendly match: defeat';

  @override
  String get mailFriendlyDraw => 'Friendly match: draw';

  @override
  String get mailDesync => 'Battle results didn\'t match';

  @override
  String get mailDesyncNote =>
      'The two devices reached different results; the battle closed without Şan.';

  @override
  String mailPvpBody(String name, int moves) {
    return 'Opponent: $name · $moves moves';
  }

  @override
  String mailSan(String delta) {
    return 'Şan $delta';
  }

  @override
  String get mailObaTitle => 'Clan message';

  @override
  String get mailSystemTitle => 'Announcement';

  @override
  String get marketShelves => 'Shelves';

  @override
  String get marketOba => 'Clan';

  @override
  String get marketShelvesTitle => 'Today\'s shelves';

  @override
  String marketRefreshIn(int h, int m) {
    return 'Shelves refresh in $h h $m min';
  }

  @override
  String marketLeftToday(int left, int limit) {
    return '$left/$limit left today';
  }

  @override
  String get marketSoldOut => 'Sold out for today';

  @override
  String get marketBought => 'Purchased';

  @override
  String get marketBuy => 'Buy';

  @override
  String get marketObaSoon =>
      'Once clans arrive, clan members will post their own trade offers here: any item, for anything they want, in amounts they set.';

  @override
  String get chestDaily => 'Daily chest';

  @override
  String get chestValuable => 'Valuable chest';

  @override
  String get chestEvent => 'Event chest';

  @override
  String get chestOpen => 'Open';

  @override
  String get chestDone => 'Done';

  @override
  String get chestPickHero => 'Choice shard: pick a hero';

  @override
  String chestPickChoice(int n) {
    return 'Pick choice shard (×$n)';
  }

  @override
  String get marketFree => 'Free';
}
