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
  String get navChat => 'Chat';

  @override
  String get navFriends => 'Friends';

  @override
  String get navInventory => 'Inventory';

  @override
  String get chatEmpty => 'No messages yet. Tap to join the chat.';

  @override
  String get navMail => 'Mail';

  @override
  String get arenaTestBattle => 'Test battle';

  @override
  String get arenaIntro =>
      'Tournaments, friendly matches, ranked battles and the leaderboard will live here. For now you can open the engine test battle.';

  @override
  String get resYada => 'Yada Stone';

  @override
  String get resBitig => 'Bitig';

  @override
  String get resCrystal => 'Crystal';
}
