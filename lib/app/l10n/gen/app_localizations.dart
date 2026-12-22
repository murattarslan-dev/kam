import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_tr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of L
/// returned by `L.of(context)`.
///
/// Applications need to include `L.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'gen/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: L.localizationsDelegates,
///   supportedLocales: L.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the L.supportedLocales
/// property.
abstract class L {
  L(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static L of(BuildContext context) {
    return Localizations.of<L>(context, L)!;
  }

  static const LocalizationsDelegate<L> delegate = _LDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('tr'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In tr, this message translates to:
  /// **'Kam: Kut\'un Doğuşu'**
  String get appTitle;

  /// No description provided for @gameTitle.
  ///
  /// In tr, this message translates to:
  /// **'KAM'**
  String get gameTitle;

  /// No description provided for @gameSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Kut\'un Doğuşu'**
  String get gameSubtitle;

  /// No description provided for @splashConnecting.
  ///
  /// In tr, this message translates to:
  /// **'Tengriler uyanıyor…'**
  String get splashConnecting;

  /// No description provided for @splashSigningIn.
  ///
  /// In tr, this message translates to:
  /// **'Kam ocağı yakılıyor…'**
  String get splashSigningIn;

  /// No description provided for @splashLoadingProfile.
  ///
  /// In tr, this message translates to:
  /// **'Ruhun çağrılıyor…'**
  String get splashLoadingProfile;

  /// No description provided for @errorOffline.
  ///
  /// In tr, this message translates to:
  /// **'Sunucuya ulaşılamadı. İnternet bağlantını kontrol et.'**
  String get errorOffline;

  /// No description provided for @errorNotConfigured.
  ///
  /// In tr, this message translates to:
  /// **'Sunucu ayarları eksik (SUPABASE_URL / SUPABASE_KEY).'**
  String get errorNotConfigured;

  /// No description provided for @errorUnknown.
  ///
  /// In tr, this message translates to:
  /// **'Bir şeyler ters gitti.'**
  String get errorUnknown;

  /// No description provided for @retry.
  ///
  /// In tr, this message translates to:
  /// **'Tekrar dene'**
  String get retry;

  /// No description provided for @navStory.
  ///
  /// In tr, this message translates to:
  /// **'Hikaye'**
  String get navStory;

  /// No description provided for @navHeroes.
  ///
  /// In tr, this message translates to:
  /// **'Kahramanlar'**
  String get navHeroes;

  /// No description provided for @navBattle.
  ///
  /// In tr, this message translates to:
  /// **'Arena'**
  String get navBattle;

  /// No description provided for @warPower.
  ///
  /// In tr, this message translates to:
  /// **'Savaş gücü'**
  String get warPower;

  /// No description provided for @crystals.
  ///
  /// In tr, this message translates to:
  /// **'Kristal'**
  String get crystals;

  /// No description provided for @comingSoonTitle.
  ///
  /// In tr, this message translates to:
  /// **'Yakında'**
  String get comingSoonTitle;

  /// No description provided for @comingSoonBody.
  ///
  /// In tr, this message translates to:
  /// **'Bu bölüm hazırlanıyor.'**
  String get comingSoonBody;

  /// No description provided for @profileTitle.
  ///
  /// In tr, this message translates to:
  /// **'Profil'**
  String get profileTitle;

  /// No description provided for @playerName.
  ///
  /// In tr, this message translates to:
  /// **'Oyuncu adı'**
  String get playerName;

  /// No description provided for @rename.
  ///
  /// In tr, this message translates to:
  /// **'Adı değiştir'**
  String get rename;

  /// No description provided for @renameHint.
  ///
  /// In tr, this message translates to:
  /// **'1-24 karakter'**
  String get renameHint;

  /// No description provided for @renameInvalid.
  ///
  /// In tr, this message translates to:
  /// **'Ad 1 ile 24 karakter arasında olmalı.'**
  String get renameInvalid;

  /// No description provided for @save.
  ///
  /// In tr, this message translates to:
  /// **'Kaydet'**
  String get save;

  /// No description provided for @cancel.
  ///
  /// In tr, this message translates to:
  /// **'Vazgeç'**
  String get cancel;

  /// No description provided for @saved.
  ///
  /// In tr, this message translates to:
  /// **'Kaydedildi.'**
  String get saved;

  /// No description provided for @saveFailed.
  ///
  /// In tr, this message translates to:
  /// **'Kaydedilemedi. Bağlantını kontrol et.'**
  String get saveFailed;

  /// No description provided for @statsHeader.
  ///
  /// In tr, this message translates to:
  /// **'Kam'**
  String get statsHeader;

  /// No description provided for @heroCount.
  ///
  /// In tr, this message translates to:
  /// **'Kahraman'**
  String get heroCount;

  /// No description provided for @accountHeader.
  ///
  /// In tr, this message translates to:
  /// **'Hesap'**
  String get accountHeader;

  /// No description provided for @guestWarning.
  ///
  /// In tr, this message translates to:
  /// **'Misafir hesaptasın. Uygulamayı silersen ya da telefon değiştirirsen ilerlemen kaybolur. Korumak için bir hesap bağla.'**
  String get guestWarning;

  /// No description provided for @accountSafe.
  ///
  /// In tr, this message translates to:
  /// **'Hesabın bağlı, ilerlemen güvende.'**
  String get accountSafe;

  /// No description provided for @linkGoogle.
  ///
  /// In tr, this message translates to:
  /// **'Google ile bağla'**
  String get linkGoogle;

  /// No description provided for @linkApple.
  ///
  /// In tr, this message translates to:
  /// **'Apple ile bağla'**
  String get linkApple;

  /// No description provided for @linkedGoogle.
  ///
  /// In tr, this message translates to:
  /// **'Google bağlı'**
  String get linkedGoogle;

  /// No description provided for @linkedApple.
  ///
  /// In tr, this message translates to:
  /// **'Apple bağlı'**
  String get linkedApple;

  /// No description provided for @linkUnavailable.
  ///
  /// In tr, this message translates to:
  /// **'Hesap bağlama henüz açılmadı.'**
  String get linkUnavailable;

  /// No description provided for @linkDone.
  ///
  /// In tr, this message translates to:
  /// **'Hesap bağlandı.'**
  String get linkDone;

  /// No description provided for @linkFailed.
  ///
  /// In tr, this message translates to:
  /// **'Bağlanamadı. Tekrar dene.'**
  String get linkFailed;

  /// No description provided for @switchTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bu hesabın zaten bir oyunu var'**
  String get switchTitle;

  /// No description provided for @switchBody.
  ///
  /// In tr, this message translates to:
  /// **'O hesaba geçersen bu cihazdaki ilerleme kaybolacak. İki ilerleme birleştirilmez.'**
  String get switchBody;

  /// No description provided for @switchStay.
  ///
  /// In tr, this message translates to:
  /// **'Bununla devam et'**
  String get switchStay;

  /// No description provided for @switchGo.
  ///
  /// In tr, this message translates to:
  /// **'O hesaba geç'**
  String get switchGo;

  /// No description provided for @languageHeader.
  ///
  /// In tr, this message translates to:
  /// **'Dil'**
  String get languageHeader;

  /// No description provided for @languageTr.
  ///
  /// In tr, this message translates to:
  /// **'Türkçe'**
  String get languageTr;

  /// No description provided for @languageEn.
  ///
  /// In tr, this message translates to:
  /// **'English'**
  String get languageEn;

  /// No description provided for @navMiracles.
  ///
  /// In tr, this message translates to:
  /// **'Mucizeler'**
  String get navMiracles;

  /// No description provided for @continueStory.
  ///
  /// In tr, this message translates to:
  /// **'Devam et'**
  String get continueStory;

  /// No description provided for @musicHeader.
  ///
  /// In tr, this message translates to:
  /// **'Müzik'**
  String get musicHeader;

  /// No description provided for @sfxHeader.
  ///
  /// In tr, this message translates to:
  /// **'Ses efektleri'**
  String get sfxHeader;

  /// No description provided for @settingsTitle.
  ///
  /// In tr, this message translates to:
  /// **'Ayarlar'**
  String get settingsTitle;

  /// No description provided for @buyCrystals.
  ///
  /// In tr, this message translates to:
  /// **'Kristal al'**
  String get buyCrystals;

  /// No description provided for @shopComingSoon.
  ///
  /// In tr, this message translates to:
  /// **'Dükkân yakında açılacak.'**
  String get shopComingSoon;

  /// No description provided for @back.
  ///
  /// In tr, this message translates to:
  /// **'Geri'**
  String get back;

  /// No description provided for @close.
  ///
  /// In tr, this message translates to:
  /// **'Kapat'**
  String get close;

  /// No description provided for @licenses.
  ///
  /// In tr, this message translates to:
  /// **'Lisanslar'**
  String get licenses;

  /// No description provided for @errorSignInDisabled.
  ///
  /// In tr, this message translates to:
  /// **'Hesap açılamadı: sunucuda misafir girişi kapalı.'**
  String get errorSignInDisabled;

  /// No description provided for @navMarket.
  ///
  /// In tr, this message translates to:
  /// **'Pazar'**
  String get navMarket;

  /// No description provided for @navEvents.
  ///
  /// In tr, this message translates to:
  /// **'Etkinlikler'**
  String get navEvents;

  /// No description provided for @navLeaderboard.
  ///
  /// In tr, this message translates to:
  /// **'Sıralama'**
  String get navLeaderboard;

  /// No description provided for @rankingTitle.
  ///
  /// In tr, this message translates to:
  /// **'Güç Sıralaması'**
  String get rankingTitle;

  /// No description provided for @rankingRefresh.
  ///
  /// In tr, this message translates to:
  /// **'Yenile'**
  String get rankingRefresh;

  /// No description provided for @rankingYou.
  ///
  /// In tr, this message translates to:
  /// **'Senin sıran'**
  String get rankingYou;

  /// No description provided for @rankingHeader.
  ///
  /// In tr, this message translates to:
  /// **'Tüm kamlar'**
  String get rankingHeader;

  /// No description provided for @rankingUnavailable.
  ///
  /// In tr, this message translates to:
  /// **'Sıralamaya şu an ulaşılamıyor. Bağlantını kontrol edip yenile.'**
  String get rankingUnavailable;

  /// No description provided for @navChat.
  ///
  /// In tr, this message translates to:
  /// **'Sohbet'**
  String get navChat;

  /// No description provided for @navFriends.
  ///
  /// In tr, this message translates to:
  /// **'Arkadaşlar'**
  String get navFriends;

  /// No description provided for @navInventory.
  ///
  /// In tr, this message translates to:
  /// **'Envanter'**
  String get navInventory;

  /// No description provided for @chatEmpty.
  ///
  /// In tr, this message translates to:
  /// **'Henüz mesaj yok. Sohbete katılmak için dokun.'**
  String get chatEmpty;

  /// No description provided for @chatTitle.
  ///
  /// In tr, this message translates to:
  /// **'Sohbet'**
  String get chatTitle;

  /// No description provided for @chatHint.
  ///
  /// In tr, this message translates to:
  /// **'Mesaj yaz…'**
  String get chatHint;

  /// No description provided for @chatSend.
  ///
  /// In tr, this message translates to:
  /// **'Gönder'**
  String get chatSend;

  /// No description provided for @chatTooFast.
  ///
  /// In tr, this message translates to:
  /// **'Biraz yavaş: iki saniyede bir mesaj.'**
  String get chatTooFast;

  /// No description provided for @chatFailed.
  ///
  /// In tr, this message translates to:
  /// **'Mesaj gönderilemedi. Bağlantını kontrol et.'**
  String get chatFailed;

  /// No description provided for @chatOffline.
  ///
  /// In tr, this message translates to:
  /// **'Sohbete şu an ulaşılamıyor.'**
  String get chatOffline;

  /// No description provided for @chatNoMessages.
  ///
  /// In tr, this message translates to:
  /// **'Henüz mesaj yok. İlk sözü sen söyle.'**
  String get chatNoMessages;

  /// No description provided for @chatChannelGeneral.
  ///
  /// In tr, this message translates to:
  /// **'Genel'**
  String get chatChannelGeneral;

  /// No description provided for @avatarPick.
  ///
  /// In tr, this message translates to:
  /// **'Profil resmi'**
  String get avatarPick;

  /// No description provided for @avatarHint.
  ///
  /// In tr, this message translates to:
  /// **'Sahip olduğun kahramanların açtığın kademe portrelerinden birini seç. Diğer kamlar da bunu görür.'**
  String get avatarHint;

  /// No description provided for @avatarDefault.
  ///
  /// In tr, this message translates to:
  /// **'Varsayılan'**
  String get avatarDefault;

  /// No description provided for @avatarFailed.
  ///
  /// In tr, this message translates to:
  /// **'Profil resmi kaydedilemedi. Bağlantını kontrol et.'**
  String get avatarFailed;

  /// No description provided for @avatarChange.
  ///
  /// In tr, this message translates to:
  /// **'Profil resmini değiştir'**
  String get avatarChange;

  /// No description provided for @navMail.
  ///
  /// In tr, this message translates to:
  /// **'Posta'**
  String get navMail;

  /// No description provided for @arenaIntro.
  ///
  /// In tr, this message translates to:
  /// **'Dostluk maçı, hazırlık maçı ve sıralama burada. Hazırlık maçında rakip botun kişiliğini ve takımını sen kurarsın; XP, uyum ve cana etki etmez.'**
  String get arenaIntro;

  /// No description provided for @arenaPractice.
  ///
  /// In tr, this message translates to:
  /// **'Hazırlık maçı'**
  String get arenaPractice;

  /// No description provided for @arenaFriendly.
  ///
  /// In tr, this message translates to:
  /// **'Dostluk maçı'**
  String get arenaFriendly;

  /// No description provided for @arenaRanked.
  ///
  /// In tr, this message translates to:
  /// **'Sıralama'**
  String get arenaRanked;

  /// No description provided for @arenaModeSoon.
  ///
  /// In tr, this message translates to:
  /// **'{mode} yakında açılacak.'**
  String arenaModeSoon(String mode);

  /// No description provided for @resYada.
  ///
  /// In tr, this message translates to:
  /// **'Yada Taşı'**
  String get resYada;

  /// No description provided for @resBitig.
  ///
  /// In tr, this message translates to:
  /// **'Bitig'**
  String get resBitig;

  /// No description provided for @resCrystal.
  ///
  /// In tr, this message translates to:
  /// **'Kristal'**
  String get resCrystal;

  /// No description provided for @chP1.
  ///
  /// In tr, this message translates to:
  /// **'Bağ dersi'**
  String get chP1;

  /// No description provided for @chP2.
  ///
  /// In tr, this message translates to:
  /// **'Şahmeran'**
  String get chP2;

  /// No description provided for @chP3.
  ///
  /// In tr, this message translates to:
  /// **'Zehir'**
  String get chP3;

  /// No description provided for @chP4.
  ///
  /// In tr, this message translates to:
  /// **'Yıllar'**
  String get chP4;

  /// No description provided for @ch1_1.
  ///
  /// In tr, this message translates to:
  /// **'Yola çıkış'**
  String get ch1_1;

  /// No description provided for @ch1_2.
  ///
  /// In tr, this message translates to:
  /// **'Göçebeler'**
  String get ch1_2;

  /// No description provided for @ch1_3.
  ///
  /// In tr, this message translates to:
  /// **'Asiler'**
  String get ch1_3;

  /// No description provided for @ch1_4.
  ///
  /// In tr, this message translates to:
  /// **'Tepegöz'**
  String get ch1_4;

  /// No description provided for @ch1_5.
  ///
  /// In tr, this message translates to:
  /// **'Yutpa'**
  String get ch1_5;

  /// No description provided for @ch1_6.
  ///
  /// In tr, this message translates to:
  /// **'Semruk'**
  String get ch1_6;

  /// No description provided for @ch1_7.
  ///
  /// In tr, this message translates to:
  /// **'Kuru dere'**
  String get ch1_7;

  /// No description provided for @ch1_8.
  ///
  /// In tr, this message translates to:
  /// **'Ayna dünya'**
  String get ch1_8;

  /// No description provided for @ch1_9.
  ///
  /// In tr, this message translates to:
  /// **'Erlik'**
  String get ch1_9;

  /// No description provided for @ch1_10.
  ///
  /// In tr, this message translates to:
  /// **'Yer değiştirme'**
  String get ch1_10;

  /// No description provided for @ch2_1.
  ///
  /// In tr, this message translates to:
  /// **'Aralık kapı'**
  String get ch2_1;

  /// No description provided for @ch2_2.
  ///
  /// In tr, this message translates to:
  /// **'Babanın hayali'**
  String get ch2_2;

  /// No description provided for @ch2_3.
  ///
  /// In tr, this message translates to:
  /// **'Kapıyı kapatmak'**
  String get ch2_3;

  /// No description provided for @ch2_4.
  ///
  /// In tr, this message translates to:
  /// **'Bağı öğretmek'**
  String get ch2_4;

  /// No description provided for @ch2_5.
  ///
  /// In tr, this message translates to:
  /// **'Hüma'**
  String get ch2_5;

  /// No description provided for @ch2_6.
  ///
  /// In tr, this message translates to:
  /// **'Kutlu Dağ'**
  String get ch2_6;

  /// No description provided for @ch2_7.
  ///
  /// In tr, this message translates to:
  /// **'İntikam'**
  String get ch2_7;

  /// No description provided for @ch2_8.
  ///
  /// In tr, this message translates to:
  /// **'Geç kalmak'**
  String get ch2_8;

  /// No description provided for @ch2_9.
  ///
  /// In tr, this message translates to:
  /// **'Albastı'**
  String get ch2_9;

  /// No description provided for @ch2_10.
  ///
  /// In tr, this message translates to:
  /// **'Budama'**
  String get ch2_10;

  /// No description provided for @ch3_1.
  ///
  /// In tr, this message translates to:
  /// **'Göç'**
  String get ch3_1;

  /// No description provided for @ch3_2.
  ///
  /// In tr, this message translates to:
  /// **'Susuzluk'**
  String get ch3_2;

  /// No description provided for @ch3_3.
  ///
  /// In tr, this message translates to:
  /// **'Karanlık geçit'**
  String get ch3_3;

  /// No description provided for @ch3_4.
  ///
  /// In tr, this message translates to:
  /// **'Yağmacılar'**
  String get ch3_4;

  /// No description provided for @ch3_5.
  ///
  /// In tr, this message translates to:
  /// **'Nöbet'**
  String get ch3_5;

  /// No description provided for @ch3_6.
  ///
  /// In tr, this message translates to:
  /// **'Vadinin ağzı'**
  String get ch3_6;

  /// No description provided for @ch3_7.
  ///
  /// In tr, this message translates to:
  /// **'Kayra'**
  String get ch3_7;

  /// No description provided for @ch3_8.
  ///
  /// In tr, this message translates to:
  /// **'Demir dağ'**
  String get ch3_8;

  /// No description provided for @ch3_9.
  ///
  /// In tr, this message translates to:
  /// **'Yüzleşme'**
  String get ch3_9;

  /// No description provided for @ch3_10.
  ///
  /// In tr, this message translates to:
  /// **'Hayat ağacı'**
  String get ch3_10;

  /// No description provided for @bookPrologue.
  ///
  /// In tr, this message translates to:
  /// **'Önsöz'**
  String get bookPrologue;

  /// No description provided for @book1.
  ///
  /// In tr, this message translates to:
  /// **'Birinci kitap'**
  String get book1;

  /// No description provided for @book2.
  ///
  /// In tr, this message translates to:
  /// **'İkinci kitap'**
  String get book2;

  /// No description provided for @book3.
  ///
  /// In tr, this message translates to:
  /// **'Üçüncü kitap'**
  String get book3;

  /// No description provided for @prologueShort.
  ///
  /// In tr, this message translates to:
  /// **'Ö'**
  String get prologueShort;

  /// No description provided for @sideStoryOf.
  ///
  /// In tr, this message translates to:
  /// **'{hero} yan hikayesi'**
  String sideStoryOf(String hero);

  /// No description provided for @heroBozkurt.
  ///
  /// In tr, this message translates to:
  /// **'Bozkurt'**
  String get heroBozkurt;

  /// No description provided for @heroTepegoz.
  ///
  /// In tr, this message translates to:
  /// **'Tepegöz'**
  String get heroTepegoz;

  /// No description provided for @playChapter.
  ///
  /// In tr, this message translates to:
  /// **'Oyna'**
  String get playChapter;

  /// No description provided for @replayChapter.
  ///
  /// In tr, this message translates to:
  /// **'Yeniden oyna'**
  String get replayChapter;

  /// No description provided for @storyComingSoon.
  ///
  /// In tr, this message translates to:
  /// **'Hikaye ekranı yakında.'**
  String get storyComingSoon;

  /// No description provided for @chapterDone.
  ///
  /// In tr, this message translates to:
  /// **'Tamamlandı'**
  String get chapterDone;

  /// No description provided for @sideEpisode.
  ///
  /// In tr, this message translates to:
  /// **'{done}/{total}. bölüm'**
  String sideEpisode(int done, int total);

  /// No description provided for @filterAll.
  ///
  /// In tr, this message translates to:
  /// **'Tümü'**
  String get filterAll;

  /// No description provided for @teamYer.
  ///
  /// In tr, this message translates to:
  /// **'Yer'**
  String get teamYer;

  /// No description provided for @teamGok.
  ///
  /// In tr, this message translates to:
  /// **'Gök'**
  String get teamGok;

  /// No description provided for @teamYeralti.
  ///
  /// In tr, this message translates to:
  /// **'Yeraltı'**
  String get teamYeralti;

  /// No description provided for @elementOd.
  ///
  /// In tr, this message translates to:
  /// **'Od'**
  String get elementOd;

  /// No description provided for @elementSub.
  ///
  /// In tr, this message translates to:
  /// **'Sub'**
  String get elementSub;

  /// No description provided for @elementToprak.
  ///
  /// In tr, this message translates to:
  /// **'Toprak'**
  String get elementToprak;

  /// No description provided for @elementAgac.
  ///
  /// In tr, this message translates to:
  /// **'Ağaç'**
  String get elementAgac;

  /// No description provided for @elementTemur.
  ///
  /// In tr, this message translates to:
  /// **'Temür'**
  String get elementTemur;

  /// No description provided for @elementYel.
  ///
  /// In tr, this message translates to:
  /// **'Yel'**
  String get elementYel;

  /// No description provided for @roleOnder.
  ///
  /// In tr, this message translates to:
  /// **'Önder'**
  String get roleOnder;

  /// No description provided for @roleVurucu.
  ///
  /// In tr, this message translates to:
  /// **'Vurucu'**
  String get roleVurucu;

  /// No description provided for @roleKalkan.
  ///
  /// In tr, this message translates to:
  /// **'Kalkan'**
  String get roleKalkan;

  /// No description provided for @roleYardimci.
  ///
  /// In tr, this message translates to:
  /// **'Yardımcı'**
  String get roleYardimci;

  /// No description provided for @statHp.
  ///
  /// In tr, this message translates to:
  /// **'Can'**
  String get statHp;

  /// No description provided for @statAttack.
  ///
  /// In tr, this message translates to:
  /// **'Saldırı'**
  String get statAttack;

  /// No description provided for @statDefense.
  ///
  /// In tr, this message translates to:
  /// **'Savunma'**
  String get statDefense;

  /// No description provided for @heroLocked.
  ///
  /// In tr, this message translates to:
  /// **'Hikayede kazanılır'**
  String get heroLocked;

  /// No description provided for @heroPower.
  ///
  /// In tr, this message translates to:
  /// **'Güç'**
  String get heroPower;

  /// No description provided for @tierN.
  ///
  /// In tr, this message translates to:
  /// **'{tier}. kademe'**
  String tierN(int tier);

  /// No description provided for @unlocksAtTier.
  ///
  /// In tr, this message translates to:
  /// **'{tier}. kademede açılır'**
  String unlocksAtTier(int tier);

  /// No description provided for @passiveLabel.
  ///
  /// In tr, this message translates to:
  /// **'Pasif'**
  String get passiveLabel;

  /// No description provided for @tozLabel.
  ///
  /// In tr, this message translates to:
  /// **'Töz {n}'**
  String tozLabel(int n);

  /// No description provided for @kutCost.
  ///
  /// In tr, this message translates to:
  /// **'{n} Kut'**
  String kutCost(int n);

  /// No description provided for @cooldownSira.
  ///
  /// In tr, this message translates to:
  /// **'{n} sıra bekleme'**
  String cooldownSira(int n);

  /// No description provided for @heroArtSoon.
  ///
  /// In tr, this message translates to:
  /// **'Görsel yakında'**
  String get heroArtSoon;

  /// No description provided for @heroDraft.
  ///
  /// In tr, this message translates to:
  /// **'Bu kahramanın hikayesi ve Töz\'leri henüz yazılmadı; değerler geçici.'**
  String get heroDraft;

  /// No description provided for @heroAbilities.
  ///
  /// In tr, this message translates to:
  /// **'Yetenekler'**
  String get heroAbilities;

  /// No description provided for @heroAbout.
  ///
  /// In tr, this message translates to:
  /// **'Hakkında'**
  String get heroAbout;

  /// No description provided for @heroTraining.
  ///
  /// In tr, this message translates to:
  /// **'Antrenman'**
  String get heroTraining;

  /// No description provided for @heroTrainingSoon.
  ///
  /// In tr, this message translates to:
  /// **'Antrenman yakında açılacak.'**
  String get heroTrainingSoon;

  /// No description provided for @effDamage.
  ///
  /// In tr, this message translates to:
  /// **'Seçilen düşmana saldırının ×{mult} katı hasar.'**
  String effDamage(String mult);

  /// No description provided for @effIgnoreDefense.
  ///
  /// In tr, this message translates to:
  /// **'Savunma yok sayılır.'**
  String get effIgnoreDefense;

  /// No description provided for @effTeamAttack.
  ///
  /// In tr, this message translates to:
  /// **'Dostlar {sira} sıra boyunca +%{pct} saldırı kazanır.'**
  String effTeamAttack(int pct, int sira);

  /// No description provided for @effTeamHeal.
  ///
  /// In tr, this message translates to:
  /// **'Tüm dostlar canlarının %{pct}\'i kadar iyileşir.'**
  String effTeamHeal(int pct);

  /// No description provided for @effSelfHeal.
  ///
  /// In tr, this message translates to:
  /// **'Kendisi canının %{pct}\'i kadar iyileşir.'**
  String effSelfHeal(int pct);

  /// No description provided for @effSelfGuard.
  ///
  /// In tr, this message translates to:
  /// **'Rakibin {sira} sırası boyunca aldığı hasar %{red} azalır, vurana %{refl}\'si yansır.'**
  String effSelfGuard(int sira, int red, int refl);

  /// No description provided for @effTaunt.
  ///
  /// In tr, this message translates to:
  /// **'Düşmanlar yalnız onu hedefleyebilir.'**
  String get effTaunt;

  /// No description provided for @passiveExtraAttack.
  ///
  /// In tr, this message translates to:
  /// **'Düşman öldürünce aynı sırada bir kez daha saldırır.'**
  String get passiveExtraAttack;

  /// No description provided for @passiveExtraAttackBonus.
  ///
  /// In tr, this message translates to:
  /// **'Ek saldırı %{pct} daha güçlü vurur.'**
  String passiveExtraAttackBonus(int pct);

  /// No description provided for @passiveExtraAttackChain.
  ///
  /// In tr, this message translates to:
  /// **'Her öldürmede yeniden saldırır (zincir).'**
  String get passiveExtraAttackChain;

  /// No description provided for @passiveAllyAura.
  ///
  /// In tr, this message translates to:
  /// **'Sahadayken dostlarının saldırısı +%{pct} artar.'**
  String passiveAllyAura(int pct);

  /// No description provided for @tozUluma.
  ///
  /// In tr, this message translates to:
  /// **'Uluma'**
  String get tozUluma;

  /// No description provided for @tozBoruYuregi.
  ///
  /// In tr, this message translates to:
  /// **'Börü Yüreği'**
  String get tozBoruYuregi;

  /// No description provided for @passiveDisineKanDegen.
  ///
  /// In tr, this message translates to:
  /// **'Dişine Kan Değen'**
  String get passiveDisineKanDegen;

  /// No description provided for @passiveFirstHit.
  ///
  /// In tr, this message translates to:
  /// **'Rakibin her sırasında aldığı ilk saldırının hasarı %{pct} azalır. Kritik vuruşta işlemez.'**
  String passiveFirstHit(int pct);

  /// No description provided for @effStealKut.
  ///
  /// In tr, this message translates to:
  /// **'Rakibin havuzundan {n} Kut alır. Rakipte Kut yoksa seçilen düşmana saldırının ×{mult} katı vurur.'**
  String effStealKut(int n, String mult);

  /// No description provided for @effCoverAllies.
  ///
  /// In tr, this message translates to:
  /// **'Rakibin {sira} sırası boyunca dostlara gelen saldırıların %{pct}\'ini üstüne alır, savunması +%{def} artar.'**
  String effCoverAllies(int sira, int pct, int def);

  /// No description provided for @tozHarac.
  ///
  /// In tr, this message translates to:
  /// **'Haraç'**
  String get tozHarac;

  /// No description provided for @tozCig.
  ///
  /// In tr, this message translates to:
  /// **'Çığ'**
  String get tozCig;

  /// No description provided for @tozIlkSu.
  ///
  /// In tr, this message translates to:
  /// **'İlk Su'**
  String get tozIlkSu;

  /// No description provided for @tozYolSasirtma.
  ///
  /// In tr, this message translates to:
  /// **'Yol Şaşırtma'**
  String get tozYolSasirtma;

  /// No description provided for @tozAvIzi.
  ///
  /// In tr, this message translates to:
  /// **'Av İzi'**
  String get tozAvIzi;

  /// No description provided for @tozKutTasiyan.
  ///
  /// In tr, this message translates to:
  /// **'Kut Taşıyan'**
  String get tozKutTasiyan;

  /// No description provided for @tozKaranliktaKanat.
  ///
  /// In tr, this message translates to:
  /// **'Karanlıkta Kanat'**
  String get tozKaranliktaKanat;

  /// No description provided for @tozKirkGun.
  ///
  /// In tr, this message translates to:
  /// **'Kırk Gün'**
  String get tozKirkGun;

  /// No description provided for @tozBasaKonanGolge.
  ///
  /// In tr, this message translates to:
  /// **'Başa Konan Gölge'**
  String get tozBasaKonanGolge;

  /// No description provided for @passiveDevletGolgesi.
  ///
  /// In tr, this message translates to:
  /// **'Devlet Gölgesi'**
  String get passiveDevletGolgesi;

  /// No description provided for @heroHuma.
  ///
  /// In tr, this message translates to:
  /// **'Hüma'**
  String get heroHuma;

  /// No description provided for @passiveCritAura.
  ///
  /// In tr, this message translates to:
  /// **'Kendi sırası başında gölgesi sahadaki en yüksek saldırılı dostunun üstüne düşer: o dost bu sıra %{pct} daha yüksek kritik şansı kazanır.'**
  String passiveCritAura(int pct);

  /// No description provided for @effCurse.
  ///
  /// In tr, this message translates to:
  /// **'Rakibin {sira} sırası boyunca Hüma\'yı vuran her düşman lanetlenir: kendi sonraki {curse} sırası boyunca saldırısı %{pct} düşer.'**
  String effCurse(int sira, int curse, int pct);

  /// No description provided for @effSureCrit.
  ///
  /// In tr, this message translates to:
  /// **'Seçilen dostun sonraki {hits} isabetli vuruşu kesin kritik olur.'**
  String effSureCrit(int hits);

  /// No description provided for @tozGirdap.
  ///
  /// In tr, this message translates to:
  /// **'Girdap'**
  String get tozGirdap;

  /// No description provided for @tozDipAkintisi.
  ///
  /// In tr, this message translates to:
  /// **'Dip Akıntısı'**
  String get tozDipAkintisi;

  /// No description provided for @passiveDerinSu.
  ///
  /// In tr, this message translates to:
  /// **'Derin Su'**
  String get passiveDerinSu;

  /// No description provided for @heroAbra.
  ///
  /// In tr, this message translates to:
  /// **'Abra'**
  String get heroAbra;

  /// No description provided for @passiveRegenLost.
  ///
  /// In tr, this message translates to:
  /// **'Rakip sırasında kaybettiği canın %{pct}\'i kendi sırası başında geri gelir.'**
  String passiveRegenLost(int pct);

  /// No description provided for @effRoot.
  ///
  /// In tr, this message translates to:
  /// **'Seçilen düşman rakibin sonraki {sira} sırası boyunca saldıramaz, Töz kullanamaz, sahadan çekilemez.'**
  String effRoot(int sira);

  /// No description provided for @effPullBack.
  ///
  /// In tr, this message translates to:
  /// **'Rakibin kenara çekilip dinlenen bir kahramanını sahaya geri çeker, dinlenmesi bozulur. Saha doluysa rakibin en son sürdüğü kahraman yedeğe döner.'**
  String get effPullBack;

  /// No description provided for @tozGelgit.
  ///
  /// In tr, this message translates to:
  /// **'Gelgit'**
  String get tozGelgit;

  /// No description provided for @tozKabaranDeniz.
  ///
  /// In tr, this message translates to:
  /// **'Kabaran Deniz'**
  String get tozKabaranDeniz;

  /// No description provided for @passiveDalgaYatistiran.
  ///
  /// In tr, this message translates to:
  /// **'Dalga Yatıştıran'**
  String get passiveDalgaYatistiran;

  /// No description provided for @heroTalayHan.
  ///
  /// In tr, this message translates to:
  /// **'Talay Han'**
  String get heroTalayHan;

  /// No description provided for @passiveCritDampen.
  ///
  /// In tr, this message translates to:
  /// **'Sahadayken dostlarına gelen kritik vuruşların ek hasarı %{pct} azalır.'**
  String passiveCritDampen(int pct);

  /// No description provided for @effTransfuse.
  ///
  /// In tr, this message translates to:
  /// **'Maks canının %{give}\'i kadar canını seçilen dosta verir, dost bunun {ratio} katı iyileşir. Canı %{min} altındayken kullanılamaz.'**
  String effTransfuse(int give, String ratio, int min);

  /// No description provided for @effTeamReflect.
  ///
  /// In tr, this message translates to:
  /// **'Rakibin {sira} sırası boyunca sahadaki tüm dostlar aldıkları vuruşun %{pct}\'ini vurana yansıtır.'**
  String effTeamReflect(int sira, int pct);

  /// No description provided for @tozBirLokma.
  ///
  /// In tr, this message translates to:
  /// **'Bir Lokma'**
  String get tozBirLokma;

  /// No description provided for @tozGunTutulmasi.
  ///
  /// In tr, this message translates to:
  /// **'Gün Tutulması'**
  String get tozGunTutulmasi;

  /// No description provided for @passiveDoymayanAgiz.
  ///
  /// In tr, this message translates to:
  /// **'Doymayan Ağız'**
  String get passiveDoymayanAgiz;

  /// No description provided for @heroYutpa.
  ///
  /// In tr, this message translates to:
  /// **'Yutpa'**
  String get heroYutpa;

  /// No description provided for @passiveKillStack.
  ///
  /// In tr, this message translates to:
  /// **'Her öldürmede saldırısı savaş sonuna dek %{pct} artar (en fazla {max} kez).'**
  String passiveKillStack(int pct, int max);

  /// No description provided for @effDevour.
  ///
  /// In tr, this message translates to:
  /// **'Seçilen düşmanın tüm olumlu etkilerini yutar, sonra {mult} vurur.'**
  String effDevour(String mult);

  /// No description provided for @effEclipse.
  ///
  /// In tr, this message translates to:
  /// **'Güneşi yutar: rakibin sonraki {sira} sırası boyunca tüm düşman saldırıları %{pct} ihtimalle ıskalar.'**
  String effEclipse(int sira, int pct);

  /// No description provided for @tozYediAgiz.
  ///
  /// In tr, this message translates to:
  /// **'Yedi Ağız'**
  String get tozYediAgiz;

  /// No description provided for @tozYenidenBitenBas.
  ///
  /// In tr, this message translates to:
  /// **'Yeniden Biten Baş'**
  String get tozYenidenBitenBas;

  /// No description provided for @passiveKesilenBas.
  ///
  /// In tr, this message translates to:
  /// **'Kesilen Baş'**
  String get passiveKesilenBas;

  /// No description provided for @heroYelbegen.
  ///
  /// In tr, this message translates to:
  /// **'Yelbegen'**
  String get heroYelbegen;

  /// No description provided for @passiveWoundRage.
  ///
  /// In tr, this message translates to:
  /// **'Canı %75, %50 ve %25\'in altına ilk düştüğünde (her baş kesilişinde) sahadaki dostlar savaş sonuna dek %{pct} saldırı kazanır.'**
  String passiveWoundRage(int pct);

  /// No description provided for @effCounter.
  ///
  /// In tr, this message translates to:
  /// **'Rakibin sonraki {sira} sırası boyunca dostlarını vuran her düşmana {mult} karşı vuruş yapar.'**
  String effCounter(int sira, String mult);

  /// No description provided for @tozAlevKanat.
  ///
  /// In tr, this message translates to:
  /// **'Alev Kanat'**
  String get tozAlevKanat;

  /// No description provided for @tozYeraltindanTasima.
  ///
  /// In tr, this message translates to:
  /// **'Yeraltından Taşıma'**
  String get tozYeraltindanTasima;

  /// No description provided for @passiveKullerindenDogus.
  ///
  /// In tr, this message translates to:
  /// **'Küllerinden Doğuş'**
  String get passiveKullerindenDogus;

  /// No description provided for @heroSemruk.
  ///
  /// In tr, this message translates to:
  /// **'Semruk'**
  String get heroSemruk;

  /// No description provided for @passiveRebirth.
  ///
  /// In tr, this message translates to:
  /// **'Savaşta ilk öldüğünde kendi sonraki sırası başında %{pct} canla yeniden doğar (yeri doluysa yedeğe döner).'**
  String passiveRebirth(int pct);

  /// No description provided for @effCarry.
  ///
  /// In tr, this message translates to:
  /// **'Seçilen dostu sırtında taşır: olumsuz etkileri silinir, maks canının %{pct}\'i iyileşir ve rakibin sonraki {sira} sırası boyunca hedef alınamaz.'**
  String effCarry(int pct, int sira);

  /// No description provided for @tozHilalBoynuz.
  ///
  /// In tr, this message translates to:
  /// **'Hilal Boynuz'**
  String get tozHilalBoynuz;

  /// No description provided for @tozAyIsigi.
  ///
  /// In tr, this message translates to:
  /// **'Ay Işığı'**
  String get tozAyIsigi;

  /// No description provided for @passiveDolunay.
  ///
  /// In tr, this message translates to:
  /// **'Dolunay'**
  String get passiveDolunay;

  /// No description provided for @heroYalcuk.
  ///
  /// In tr, this message translates to:
  /// **'Yalçuk'**
  String get heroYalcuk;

  /// No description provided for @passiveFullMoon.
  ///
  /// In tr, this message translates to:
  /// **'Ay her {cycle} turda bir dolar. Dolunay turunda Yalçuk ve sahadaki dostları %{pct} daha az hasar alır.'**
  String passiveFullMoon(int cycle, int pct);

  /// No description provided for @effArmorBreak.
  ///
  /// In tr, this message translates to:
  /// **'Hedefin savunması kendi {sira} sırası boyunca %{pct} düşer.'**
  String effArmorBreak(int sira, int pct);

  /// No description provided for @effRegen.
  ///
  /// In tr, this message translates to:
  /// **'Sahadaki tüm dostlar sonraki {sira} kendi sırası başında maks canlarının %{pct}\'i iyileşir.'**
  String effRegen(int sira, int pct);

  /// No description provided for @tozCigerCalma.
  ///
  /// In tr, this message translates to:
  /// **'Ciğer Çalma'**
  String get tozCigerCalma;

  /// No description provided for @tozGeceBinisi.
  ///
  /// In tr, this message translates to:
  /// **'Gece Binişi'**
  String get tozGeceBinisi;

  /// No description provided for @passiveAlBasmasi.
  ///
  /// In tr, this message translates to:
  /// **'Al Basması'**
  String get passiveAlBasmasi;

  /// No description provided for @heroAlKarisi.
  ///
  /// In tr, this message translates to:
  /// **'Al Karısı'**
  String get heroAlKarisi;

  /// No description provided for @passiveHealCut.
  ///
  /// In tr, this message translates to:
  /// **'Sahadayken düşmanların aldığı tüm şifa %{pct} azalır.'**
  String passiveHealCut(int pct);

  /// No description provided for @effDrain.
  ///
  /// In tr, this message translates to:
  /// **'Seçilen düşmandan maks canının %{pct}\'i kadar can söker (savunmadan etkilenmez) ve canı en düşük dostuna verir.'**
  String effDrain(int pct);

  /// No description provided for @effExhaust.
  ///
  /// In tr, this message translates to:
  /// **'Seçilen düşmanın Töz bekleme süreleri {cd} sıra uzar ve kendi {sira} sırası boyunca saldırısı %{pct} düşer.'**
  String effExhaust(int cd, int sira, int pct);

  /// No description provided for @tozDisGecirme.
  ///
  /// In tr, this message translates to:
  /// **'Diş Geçirme'**
  String get tozDisGecirme;

  /// No description provided for @tozSuruSaldirisi.
  ///
  /// In tr, this message translates to:
  /// **'Sürü Saldırısı'**
  String get tozSuruSaldirisi;

  /// No description provided for @passiveSuru.
  ///
  /// In tr, this message translates to:
  /// **'Sürü'**
  String get passiveSuru;

  /// No description provided for @heroItbarak.
  ///
  /// In tr, this message translates to:
  /// **'Itbarak'**
  String get heroItbarak;

  /// No description provided for @passivePackHunt.
  ///
  /// In tr, this message translates to:
  /// **'Aynı sırada başka bir dostun vurduğu düşmana %{pct} fazla vurur.'**
  String passivePackHunt(int pct);

  /// No description provided for @effHold.
  ///
  /// In tr, this message translates to:
  /// **'Hedef kendi {sira} sırası boyunca kenara çekilemez, takas edilemez.'**
  String effHold(int sira);

  /// No description provided for @effPackAttack.
  ///
  /// In tr, this message translates to:
  /// **'Sahadaki tüm dostlar seçilen düşmana kendi saldırılarıyla {mult} birer vuruş yapar; saldırı hakları harcanmaz.'**
  String effPackAttack(String mult);

  /// No description provided for @tozKuruk.
  ///
  /// In tr, this message translates to:
  /// **'Kuruk'**
  String get tozKuruk;

  /// No description provided for @tozYilkiAkini.
  ///
  /// In tr, this message translates to:
  /// **'Yılkı Akını'**
  String get tozYilkiAkini;

  /// No description provided for @passiveYilkiPiri.
  ///
  /// In tr, this message translates to:
  /// **'Yılkı Piri'**
  String get passiveYilkiPiri;

  /// No description provided for @heroKambar.
  ///
  /// In tr, this message translates to:
  /// **'Kambar'**
  String get heroKambar;

  /// No description provided for @passiveGuardLowest.
  ///
  /// In tr, this message translates to:
  /// **'Kendi sırası başında canı en azalmış dostu (kendisi hariç) korur: o dost rakibin sonraki sırasında %{pct} az hasar alır.'**
  String passiveGuardLowest(int pct);

  /// No description provided for @effLasso.
  ///
  /// In tr, this message translates to:
  /// **'Seçilen düşmanı kurukla bağlar: düşman kendi {sira} sırası boyunca, Kambar sahadayken saldırı ve Töz\'le yalnız Kambar\'ı hedefleyebilir.'**
  String effLasso(int sira);

  /// No description provided for @effAreaWeaken.
  ///
  /// In tr, this message translates to:
  /// **'Sahadaki tüm düşmanların saldırısı kendi {sira} sırası boyunca %{pct} düşer.'**
  String effAreaWeaken(int sira, int pct);

  /// No description provided for @tozBinicisiniKurtarir.
  ///
  /// In tr, this message translates to:
  /// **'Binicisini Kurtarır'**
  String get tozBinicisiniKurtarir;

  /// No description provided for @passiveGorunmezKanat.
  ///
  /// In tr, this message translates to:
  /// **'Görünmez Kanat'**
  String get passiveGorunmezKanat;

  /// No description provided for @heroTulpar.
  ///
  /// In tr, this message translates to:
  /// **'Tulpar'**
  String get heroTulpar;

  /// No description provided for @passiveEvade.
  ///
  /// In tr, this message translates to:
  /// **'Düşmandan gelen vuruşları %{pct} ihtimalle savuşturur.'**
  String passiveEvade(int pct);

  /// No description provided for @effTakeFlight.
  ///
  /// In tr, this message translates to:
  /// **'Göğe yükselir: rakibin sonraki {sira} sırası boyunca hedef alınamaz; indiğinde ilk saldırısı %{pct} güçlü vurur.'**
  String effTakeFlight(int sira, int pct);

  /// No description provided for @effDeathWard.
  ///
  /// In tr, this message translates to:
  /// **'Seçilen dost, rakibin {sira} sırası boyunca ölümcül bir vuruşu bir kez 1 canla atlatır.'**
  String effDeathWard(int sira);

  /// No description provided for @tozGoktenDalis.
  ///
  /// In tr, this message translates to:
  /// **'Gökten Dalış'**
  String get tozGoktenDalis;

  /// No description provided for @passiveGoguHabercisi.
  ///
  /// In tr, this message translates to:
  /// **'Göğün Habercisi'**
  String get passiveGoguHabercisi;

  /// No description provided for @heroMerkut.
  ///
  /// In tr, this message translates to:
  /// **'Merküt'**
  String get heroMerkut;

  /// No description provided for @effResetCooldowns.
  ///
  /// In tr, this message translates to:
  /// **'Seçilen dostun (kendisi değil) Töz bekleme süreleri sıfırlanır.'**
  String get effResetCooldowns;

  /// No description provided for @tozSonOk.
  ///
  /// In tr, this message translates to:
  /// **'Son Ok'**
  String get tozSonOk;

  /// No description provided for @passiveAvinPayi.
  ///
  /// In tr, this message translates to:
  /// **'Avın Payı'**
  String get passiveAvinPayi;

  /// No description provided for @heroBayanay.
  ///
  /// In tr, this message translates to:
  /// **'Bayanay'**
  String get heroBayanay;

  /// No description provided for @passiveKillReward.
  ///
  /// In tr, this message translates to:
  /// **'Düşman öldürünce takımı {kut} Kut daha kazanır.'**
  String passiveKillReward(int kut);

  /// No description provided for @passiveKillRewardHeal.
  ///
  /// In tr, this message translates to:
  /// **'Kendisi canının %{pct}\'i kadar iyileşir.'**
  String passiveKillRewardHeal(int pct);

  /// No description provided for @effMark.
  ///
  /// In tr, this message translates to:
  /// **'Seçilen düşmanı işaretler: {sira} sıra boyunca bütün dostlar ona %{pct} fazla vurur.'**
  String effMark(int sira, int pct);

  /// No description provided for @effExecute.
  ///
  /// In tr, this message translates to:
  /// **'Seçilen düşmana saldırının ×{mult} katı vurur; canı %{thr}\'un altındaysa ×{low} katı.'**
  String effExecute(String mult, int thr, String low);

  /// No description provided for @tozGidiklama.
  ///
  /// In tr, this message translates to:
  /// **'Gıdıklama'**
  String get tozGidiklama;

  /// No description provided for @passiveAgacBoyu.
  ///
  /// In tr, this message translates to:
  /// **'Ağaç Boyu'**
  String get passiveAgacBoyu;

  /// No description provided for @heroArcura.
  ///
  /// In tr, this message translates to:
  /// **'Arçura'**
  String get heroArcura;

  /// No description provided for @passiveSizeShift.
  ///
  /// In tr, this message translates to:
  /// **'Canı %{thr}\'nin üstündeyken saldırısı +%{atk} artar; altına düşünce aldığı hasar %{red} azalır.'**
  String passiveSizeShift(int thr, int atk, int red);

  /// No description provided for @effConfuse.
  ///
  /// In tr, this message translates to:
  /// **'Seçilen düşman yolunu şaşırır: bir sonraki sırasındaki ilk saldırısı kendi takımından rastgele bir dosta gider.'**
  String get effConfuse;

  /// No description provided for @effMultiHit.
  ///
  /// In tr, this message translates to:
  /// **'Seçilen düşmana art arda {n} kez saldırının ×{mult} katı vurur.'**
  String effMultiHit(int n, String mult);

  /// No description provided for @tozIkinciSu.
  ///
  /// In tr, this message translates to:
  /// **'İkinci Su'**
  String get tozIkinciSu;

  /// No description provided for @passiveOtlarinDili.
  ///
  /// In tr, this message translates to:
  /// **'Otların Dili'**
  String get passiveOtlarinDili;

  /// No description provided for @heroSahmeran.
  ///
  /// In tr, this message translates to:
  /// **'Şahmeran'**
  String get heroSahmeran;

  /// No description provided for @passiveHealLowest.
  ///
  /// In tr, this message translates to:
  /// **'Her sırasının başında canı en düşük dostu, canının %{pct}\'i kadar iyileşir.'**
  String passiveHealLowest(int pct);

  /// No description provided for @effPoison.
  ///
  /// In tr, this message translates to:
  /// **'Seçilen düşman zehirlenir: {sira} sıra boyunca her sırasının başında canının %{pct}\'i kadar hasar alır.'**
  String effPoison(int sira, int pct);

  /// No description provided for @effAllyHeal.
  ///
  /// In tr, this message translates to:
  /// **'Seçilen dost canının %{pct}\'i kadar iyileşir.'**
  String effAllyHeal(int pct);

  /// No description provided for @effAllyGuard.
  ///
  /// In tr, this message translates to:
  /// **'Rakibin {sira} sırası boyunca o dostun aldığı hasar %{pct} azalır.'**
  String effAllyGuard(int sira, int pct);

  /// No description provided for @tozDaginSiginagi.
  ///
  /// In tr, this message translates to:
  /// **'Dağın Sığınağı'**
  String get tozDaginSiginagi;

  /// No description provided for @passiveYolcuTasi.
  ///
  /// In tr, this message translates to:
  /// **'Yolcu Taşı'**
  String get passiveYolcuTasi;

  /// No description provided for @heroDagHani.
  ///
  /// In tr, this message translates to:
  /// **'Dağ Hanı'**
  String get heroDagHani;

  /// No description provided for @passiveAllyDefense.
  ///
  /// In tr, this message translates to:
  /// **'Sahadayken kendisi dahil tüm dostlarının savunması +%{pct} artar.'**
  String passiveAllyDefense(int pct);

  /// No description provided for @effAreaDamage.
  ///
  /// In tr, this message translates to:
  /// **'Sahadaki tüm düşmanlara saldırının ×{mult} katı vurur.'**
  String effAreaDamage(String mult);

  /// No description provided for @effTeamGuard.
  ///
  /// In tr, this message translates to:
  /// **'Rakibin {sira} sırası boyunca bütün dostlara gelen hasar %{pct} azalır.'**
  String effTeamGuard(int sira, int pct);

  /// No description provided for @tozMagaraAgzi.
  ///
  /// In tr, this message translates to:
  /// **'Mağara Ağzı'**
  String get tozMagaraAgzi;

  /// No description provided for @passivePeriYuzugu.
  ///
  /// In tr, this message translates to:
  /// **'Peri Yüzüğü'**
  String get passivePeriYuzugu;

  /// No description provided for @heroListCount.
  ///
  /// In tr, this message translates to:
  /// **'{count} kahraman'**
  String heroListCount(int count);

  /// No description provided for @storyClose.
  ///
  /// In tr, this message translates to:
  /// **'Hikayeden çık'**
  String get storyClose;

  /// No description provided for @storySkip.
  ///
  /// In tr, this message translates to:
  /// **'Geç'**
  String get storySkip;

  /// No description provided for @storyAuto.
  ///
  /// In tr, this message translates to:
  /// **'Otomatik'**
  String get storyAuto;

  /// No description provided for @storyTapHint.
  ///
  /// In tr, this message translates to:
  /// **'Devam etmek için dokun'**
  String get storyTapHint;

  /// No description provided for @bondStep1.
  ///
  /// In tr, this message translates to:
  /// **'Avucuna bir avuç kar al.'**
  String get bondStep1;

  /// No description provided for @bondStep2.
  ///
  /// In tr, this message translates to:
  /// **'Kar avucunda erisin. Parmağını avucunda tut.'**
  String get bondStep2;

  /// No description provided for @bondStep3.
  ///
  /// In tr, this message translates to:
  /// **'Kurt suyu içti. Şimdi yukarı kaydırıp burnuna soluğunu üfle.'**
  String get bondStep3;

  /// No description provided for @bondStep4.
  ///
  /// In tr, this message translates to:
  /// **'Kulağına adını fısılda. Gerçek adı, ona tanıdık gelen adı seç.'**
  String get bondStep4;

  /// No description provided for @bondWrong.
  ///
  /// In tr, this message translates to:
  /// **'Kurt başını çevirir. Bu onun adı değil.'**
  String get bondWrong;

  /// No description provided for @bondDone.
  ///
  /// In tr, this message translates to:
  /// **'Bağ kuruldu.'**
  String get bondDone;

  /// No description provided for @storyNextChapter.
  ///
  /// In tr, this message translates to:
  /// **'Sonraki bölüm'**
  String get storyNextChapter;

  /// No description provided for @storyBackToMap.
  ///
  /// In tr, this message translates to:
  /// **'Haritaya dönmek için dokun'**
  String get storyBackToMap;

  /// No description provided for @chapterComplete.
  ///
  /// In tr, this message translates to:
  /// **'Bölüm tamamlandı'**
  String get chapterComplete;

  /// No description provided for @chapterLoot.
  ///
  /// In tr, this message translates to:
  /// **'Ganimet'**
  String get chapterLoot;

  /// No description provided for @chapterLootFailed.
  ///
  /// In tr, this message translates to:
  /// **'Ganimet alınamadı. Bağlantını kontrol et.'**
  String get chapterLootFailed;

  /// No description provided for @chapterLootRetry.
  ///
  /// In tr, this message translates to:
  /// **'Tekrar dene'**
  String get chapterLootRetry;

  /// No description provided for @storyBattleLost.
  ///
  /// In tr, this message translates to:
  /// **'Ekibin yetmedi. Önerilen kahraman seviyesi: {level}. Arena\'da savaşarak kahramanlarını güçlendir.'**
  String storyBattleLost(int level);

  /// No description provided for @storyBattleLostStars.
  ///
  /// In tr, this message translates to:
  /// **'Ekibin yetmedi. Önerilen kahraman gelişimi: seviye {level}, {stars} yıldız. Arena\'da savaşarak kahramanlarını güçlendir.'**
  String storyBattleLostStars(int level, int stars);

  /// No description provided for @chapterMissing.
  ///
  /// In tr, this message translates to:
  /// **'Bu bölüm henüz yazılmadı.'**
  String get chapterMissing;

  /// No description provided for @heroPassives.
  ///
  /// In tr, this message translates to:
  /// **'Pasif etkiler'**
  String get heroPassives;

  /// No description provided for @heroOwnPassive.
  ///
  /// In tr, this message translates to:
  /// **'Kahramanın pasifi'**
  String get heroOwnPassive;

  /// No description provided for @heroNoPassive.
  ///
  /// In tr, this message translates to:
  /// **'Bu kahramanın pasifi hikayesiyle birlikte tasarlanacak.'**
  String get heroNoPassive;

  /// No description provided for @teamVirtue.
  ///
  /// In tr, this message translates to:
  /// **'Takım erdemi'**
  String get teamVirtue;

  /// No description provided for @teamFlaw.
  ///
  /// In tr, this message translates to:
  /// **'Takım kusuru'**
  String get teamFlaw;

  /// No description provided for @elementTitle.
  ///
  /// In tr, this message translates to:
  /// **'Element'**
  String get elementTitle;

  /// No description provided for @virtueTevazu.
  ///
  /// In tr, this message translates to:
  /// **'Tevazu'**
  String get virtueTevazu;

  /// No description provided for @virtueTevazuDesc.
  ///
  /// In tr, this message translates to:
  /// **'Aldığı hasar %{pct} azalır.'**
  String virtueTevazuDesc(int pct);

  /// No description provided for @flawAgirkanli.
  ///
  /// In tr, this message translates to:
  /// **'Ağırkanlı'**
  String get flawAgirkanli;

  /// No description provided for @flawAgirkanliDesc.
  ///
  /// In tr, this message translates to:
  /// **'Sahaya sürüldüğü sıra saldıramaz.'**
  String get flawAgirkanliDesc;

  /// No description provided for @virtueBilgelik.
  ///
  /// In tr, this message translates to:
  /// **'Bilgelik'**
  String get virtueBilgelik;

  /// No description provided for @virtueBilgelikDesc.
  ///
  /// In tr, this message translates to:
  /// **'Töz\'leri {n} Kut ucuz (en az 1 Kut).'**
  String virtueBilgelikDesc(int n);

  /// No description provided for @flawKibir.
  ///
  /// In tr, this message translates to:
  /// **'Kibir'**
  String get flawKibir;

  /// No description provided for @flawKibirDesc.
  ///
  /// In tr, this message translates to:
  /// **'Canı kendisinden az olan bir düşman vurunca savunması %{pct} düşer.'**
  String flawKibirDesc(int pct);

  /// No description provided for @virtueGozuKara.
  ///
  /// In tr, this message translates to:
  /// **'Gözü Kara'**
  String get virtueGozuKara;

  /// No description provided for @virtueGozuKaraDesc.
  ///
  /// In tr, this message translates to:
  /// **'Canı %{hp} altındayken saldırısı %{pct} artar.'**
  String virtueGozuKaraDesc(int hp, int pct);

  /// No description provided for @flawOfkeKorlugu.
  ///
  /// In tr, this message translates to:
  /// **'Öfke Körlüğü'**
  String get flawOfkeKorlugu;

  /// No description provided for @flawOfkeKorluguDesc.
  ///
  /// In tr, this message translates to:
  /// **'Canı %{hp} altındayken saldırılarının %{pct}\'u rastgele bir dosta gider.'**
  String flawOfkeKorluguDesc(int hp, int pct);

  /// No description provided for @elementStrongVs.
  ///
  /// In tr, this message translates to:
  /// **'{element} karşısında üstün (×{mult} hasar).'**
  String elementStrongVs(String element, String mult);

  /// No description provided for @elementWeakVs.
  ///
  /// In tr, this message translates to:
  /// **'{element} karşısında zayıf (×{mult} hasar).'**
  String elementWeakVs(String element, String mult);

  /// No description provided for @elementFedBy.
  ///
  /// In tr, this message translates to:
  /// **'Sahada {element} dostu varken saldırısı +%{pct}.'**
  String elementFedBy(String element, int pct);

  /// No description provided for @teamRulesTitle.
  ///
  /// In tr, this message translates to:
  /// **'Takımlar ve elementler'**
  String get teamRulesTitle;

  /// No description provided for @teamRulesInfo.
  ///
  /// In tr, this message translates to:
  /// **'Takım ve element kuralları'**
  String get teamRulesInfo;

  /// No description provided for @elementCycle.
  ///
  /// In tr, this message translates to:
  /// **'Üstünlük döngüsü: Sub > Od > Temür > Ağaç > Toprak > Yel > Sub. Üstün element ×{strong}, zayıf ×{weak} vurur.'**
  String elementCycle(String strong, String weak);

  /// No description provided for @elementFeedCycle.
  ///
  /// In tr, this message translates to:
  /// **'Besleme: Yel > Od > Toprak > Temür > Sub > Ağaç > Yel. Besleyen dost sahada ya da yedekteyse beslenen +%{pct} saldırı (ölü ve dinlenen sayılmaz).'**
  String elementFeedCycle(int pct);

  /// No description provided for @heroLevel.
  ///
  /// In tr, this message translates to:
  /// **'Seviye {n}'**
  String heroLevel(int n);

  /// No description provided for @heroXpProgress.
  ///
  /// In tr, this message translates to:
  /// **'{xp} / {need} XP'**
  String heroXpProgress(int xp, int need);

  /// No description provided for @kamLevel.
  ///
  /// In tr, this message translates to:
  /// **'Kam seviyesi'**
  String get kamLevel;

  /// No description provided for @kamLevelValue.
  ///
  /// In tr, this message translates to:
  /// **'{level} · {mertebe}'**
  String kamLevelValue(int level, String mertebe);

  /// No description provided for @heroBond.
  ///
  /// In tr, this message translates to:
  /// **'Uyum {n}'**
  String heroBond(int n);

  /// No description provided for @temperamentLoyal.
  ///
  /// In tr, this message translates to:
  /// **'Sadık'**
  String get temperamentLoyal;

  /// No description provided for @temperamentBalanced.
  ///
  /// In tr, this message translates to:
  /// **'Dengeli'**
  String get temperamentBalanced;

  /// No description provided for @temperamentRebel.
  ///
  /// In tr, this message translates to:
  /// **'Asi'**
  String get temperamentRebel;

  /// No description provided for @heroHp.
  ///
  /// In tr, this message translates to:
  /// **'Can {hp} / {max}'**
  String heroHp(String hp, String max);

  /// No description provided for @heroHpFullIn.
  ///
  /// In tr, this message translates to:
  /// **'{s} sn\'de dolar'**
  String heroHpFullIn(int s);

  /// No description provided for @heroNextTier.
  ///
  /// In tr, this message translates to:
  /// **'{tier}. kademe: seviye {level} + kam {kam}'**
  String heroNextTier(int tier, int level, int kam);

  /// No description provided for @heroMaxLevel.
  ///
  /// In tr, this message translates to:
  /// **'En yüksek seviye'**
  String get heroMaxLevel;

  /// No description provided for @sortTitle.
  ///
  /// In tr, this message translates to:
  /// **'Sırala'**
  String get sortTitle;

  /// No description provided for @sortTeam.
  ///
  /// In tr, this message translates to:
  /// **'Takım'**
  String get sortTeam;

  /// No description provided for @sortName.
  ///
  /// In tr, this message translates to:
  /// **'Ad'**
  String get sortName;

  /// No description provided for @sortLevel.
  ///
  /// In tr, this message translates to:
  /// **'Seviye'**
  String get sortLevel;

  /// No description provided for @sortRole.
  ///
  /// In tr, this message translates to:
  /// **'Rol'**
  String get sortRole;

  /// No description provided for @sortElement.
  ///
  /// In tr, this message translates to:
  /// **'Element'**
  String get sortElement;

  /// No description provided for @rulesShort.
  ///
  /// In tr, this message translates to:
  /// **'Kurallar'**
  String get rulesShort;

  /// No description provided for @settingsSound.
  ///
  /// In tr, this message translates to:
  /// **'Ses'**
  String get settingsSound;

  /// No description provided for @settingsAbout.
  ///
  /// In tr, this message translates to:
  /// **'Hakkında'**
  String get settingsAbout;

  /// No description provided for @settingsVersion.
  ///
  /// In tr, this message translates to:
  /// **'Sürüm'**
  String get settingsVersion;

  /// No description provided for @musicLevel.
  ///
  /// In tr, this message translates to:
  /// **'Müzik düzeyi'**
  String get musicLevel;

  /// No description provided for @sfxLevel.
  ///
  /// In tr, this message translates to:
  /// **'Efekt düzeyi'**
  String get sfxLevel;

  /// No description provided for @profileLevel.
  ///
  /// In tr, this message translates to:
  /// **'Seviye {level}'**
  String profileLevel(int level);

  /// No description provided for @nextMertebe.
  ///
  /// In tr, this message translates to:
  /// **'Sonraki mertebe: {name} · seviye {level}'**
  String nextMertebe(String name, int level);

  /// No description provided for @lastMertebe.
  ///
  /// In tr, this message translates to:
  /// **'En yüce mertebe · her {every} seviyede bir yıldız'**
  String lastMertebe(int every);

  /// No description provided for @mertebeHeader.
  ///
  /// In tr, this message translates to:
  /// **'Mertebe'**
  String get mertebeHeader;

  /// No description provided for @statStory.
  ///
  /// In tr, this message translates to:
  /// **'Hikaye'**
  String get statStory;

  /// No description provided for @statArena.
  ///
  /// In tr, this message translates to:
  /// **'Arena zaferi'**
  String get statArena;

  /// No description provided for @licensesIntro.
  ///
  /// In tr, this message translates to:
  /// **'Oyunda kullanılan yazı tipleri, ikonlar ve yazılım paketlerinin lisansları.'**
  String get licensesIntro;

  /// No description provided for @licensesLoading.
  ///
  /// In tr, this message translates to:
  /// **'Lisanslar okunuyor…'**
  String get licensesLoading;

  /// No description provided for @toggleOn.
  ///
  /// In tr, this message translates to:
  /// **'Açık'**
  String get toggleOn;

  /// No description provided for @toggleOff.
  ///
  /// In tr, this message translates to:
  /// **'Kapalı'**
  String get toggleOff;

  /// No description provided for @resAkce.
  ///
  /// In tr, this message translates to:
  /// **'Akçe'**
  String get resAkce;

  /// No description provided for @heroStars.
  ///
  /// In tr, this message translates to:
  /// **'Yıldızlar'**
  String get heroStars;

  /// No description provided for @heroStarBonus.
  ///
  /// In tr, this message translates to:
  /// **'Yıldız gücü +%{pct}, savaşta evrimle açılır'**
  String heroStarBonus(int pct);

  /// No description provided for @heroShardsUnlock.
  ///
  /// In tr, this message translates to:
  /// **'{have}/{need} parça: {need} parçada açılır'**
  String heroShardsUnlock(int have, int need);

  /// No description provided for @heroShardsHave.
  ///
  /// In tr, this message translates to:
  /// **'Elde {n} parça'**
  String heroShardsHave(int n);

  /// No description provided for @heroStarCost.
  ///
  /// In tr, this message translates to:
  /// **'Sonraki yıldız: {shards} parça + {akce} akçe'**
  String heroStarCost(int shards, String akce);

  /// No description provided for @heroFillStar.
  ///
  /// In tr, this message translates to:
  /// **'Yıldız doldur'**
  String get heroFillStar;

  /// No description provided for @heroStarMaxed.
  ///
  /// In tr, this message translates to:
  /// **'Bütün yıldızlar dolu'**
  String get heroStarMaxed;

  /// No description provided for @heroStarTierLocked.
  ///
  /// In tr, this message translates to:
  /// **'Sonraki yıldızlar {tier}. kademede açılır'**
  String heroStarTierLocked(int tier);

  /// No description provided for @heroStarNoShards.
  ///
  /// In tr, this message translates to:
  /// **'Parça yetmiyor: savaşlardan rastgele düşer.'**
  String get heroStarNoShards;

  /// No description provided for @heroStarNoAkce.
  ///
  /// In tr, this message translates to:
  /// **'Akçe yetmiyor.'**
  String get heroStarNoAkce;

  /// No description provided for @heroStarFilled.
  ///
  /// In tr, this message translates to:
  /// **'{star}. yıldız doldu!'**
  String heroStarFilled(int star);

  /// No description provided for @heroNextTierStars.
  ///
  /// In tr, this message translates to:
  /// **'{tier}. kademe: {stars} yıldız + seviye {level} + kam {kam}'**
  String heroNextTierStars(int tier, int stars, int level, int kam);

  /// No description provided for @invShards.
  ///
  /// In tr, this message translates to:
  /// **'Kahraman parçaları'**
  String get invShards;

  /// No description provided for @invOres.
  ///
  /// In tr, this message translates to:
  /// **'Cevherler'**
  String get invOres;

  /// No description provided for @invToz.
  ///
  /// In tr, this message translates to:
  /// **'Töz\'ler'**
  String get invToz;

  /// No description provided for @invChests.
  ///
  /// In tr, this message translates to:
  /// **'Sandıklar'**
  String get invChests;

  /// No description provided for @invShardsEmpty.
  ///
  /// In tr, this message translates to:
  /// **'Henüz parça yok. Savaşlardan rastgele düşer.'**
  String get invShardsEmpty;

  /// No description provided for @invTozEmpty.
  ///
  /// In tr, this message translates to:
  /// **'Töz üretimi araştırmalarla açılacak.'**
  String get invTozEmpty;

  /// No description provided for @invChestsEmpty.
  ///
  /// In tr, this message translates to:
  /// **'Açılmamış sandık yok.'**
  String get invChestsEmpty;

  /// No description provided for @invUnlockProgress.
  ///
  /// In tr, this message translates to:
  /// **'{have}/{need} · açılmadı'**
  String invUnlockProgress(int have, int need);

  /// No description provided for @invStarProgress.
  ///
  /// In tr, this message translates to:
  /// **'{stars} yıldız · {have}/{need}'**
  String invStarProgress(int stars, int have, int need);

  /// No description provided for @oreOf.
  ///
  /// In tr, this message translates to:
  /// **'{element} cevheri'**
  String oreOf(String element);

  /// No description provided for @heroTierUp.
  ///
  /// In tr, this message translates to:
  /// **'Kademe atlat'**
  String get heroTierUp;

  /// No description provided for @heroTierUpTitle.
  ///
  /// In tr, this message translates to:
  /// **'{tier}. kademeye geçiş'**
  String heroTierUpTitle(int tier);

  /// No description provided for @heroTierUpDone.
  ///
  /// In tr, this message translates to:
  /// **'{tier}. kademeye geçildi!'**
  String heroTierUpDone(int tier);

  /// No description provided for @heroCondStars.
  ///
  /// In tr, this message translates to:
  /// **'Yıldız {have}/{need}'**
  String heroCondStars(int have, int need);

  /// No description provided for @heroCondLevel.
  ///
  /// In tr, this message translates to:
  /// **'Seviye {have}/{need}'**
  String heroCondLevel(int have, int need);

  /// No description provided for @heroCondKam.
  ///
  /// In tr, this message translates to:
  /// **'Kam {have}/{need}'**
  String heroCondKam(int have, int need);

  /// No description provided for @gearKozYuregi.
  ///
  /// In tr, this message translates to:
  /// **'Köz Yüreği'**
  String get gearKozYuregi;

  /// No description provided for @gearPinarGozu.
  ///
  /// In tr, this message translates to:
  /// **'Pınar Gözü'**
  String get gearPinarGozu;

  /// No description provided for @gearKayaSirti.
  ///
  /// In tr, this message translates to:
  /// **'Kaya Sırtı'**
  String get gearKayaSirti;

  /// No description provided for @gearKokBagi.
  ///
  /// In tr, this message translates to:
  /// **'Kök Bağı'**
  String get gearKokBagi;

  /// No description provided for @gearBilenmisDemir.
  ///
  /// In tr, this message translates to:
  /// **'Bilenmiş Demir'**
  String get gearBilenmisDemir;

  /// No description provided for @gearEsinti.
  ///
  /// In tr, this message translates to:
  /// **'Esinti'**
  String get gearEsinti;

  /// No description provided for @gearToprakSesi.
  ///
  /// In tr, this message translates to:
  /// **'Toprağın Sesi'**
  String get gearToprakSesi;

  /// No description provided for @gearGokOku.
  ///
  /// In tr, this message translates to:
  /// **'Gök Oku'**
  String get gearGokOku;

  /// No description provided for @gearKaraSu.
  ///
  /// In tr, this message translates to:
  /// **'Kara Su'**
  String get gearKaraSu;

  /// No description provided for @gearKozYuregiDesc.
  ///
  /// In tr, this message translates to:
  /// **'Saldırı +%6.'**
  String get gearKozYuregiDesc;

  /// No description provided for @gearPinarGozuDesc.
  ///
  /// In tr, this message translates to:
  /// **'Her kendi sırasının başında en yüksek canının %3\'ü kadar iyileşir.'**
  String get gearPinarGozuDesc;

  /// No description provided for @gearKayaSirtiDesc.
  ///
  /// In tr, this message translates to:
  /// **'Düşmandan aldığı hasar -%6.'**
  String get gearKayaSirtiDesc;

  /// No description provided for @gearKokBagiDesc.
  ///
  /// In tr, this message translates to:
  /// **'En yüksek can +%8.'**
  String get gearKokBagiDesc;

  /// No description provided for @gearBilenmisDemirDesc.
  ///
  /// In tr, this message translates to:
  /// **'Kritik şansı +%5.'**
  String get gearBilenmisDemirDesc;

  /// No description provided for @gearEsintiDesc.
  ///
  /// In tr, this message translates to:
  /// **'Düşman vuruşunu %5 olasılıkla savuşturur.'**
  String get gearEsintiDesc;

  /// No description provided for @gearToprakSesiDesc.
  ///
  /// In tr, this message translates to:
  /// **'Sahadaki dostlar bir sıra boyunca +%10 saldırı kazanır.'**
  String get gearToprakSesiDesc;

  /// No description provided for @gearGokOkuDesc.
  ///
  /// In tr, this message translates to:
  /// **'Seçilen düşmana saldırının 1,3 katı hasar.'**
  String get gearGokOkuDesc;

  /// No description provided for @gearKaraSuDesc.
  ///
  /// In tr, this message translates to:
  /// **'Seçilen düşman 2 sıra boyunca her sırasında en yüksek canının %4\'ü kadar zehir hasarı alır.'**
  String get gearKaraSuDesc;

  /// No description provided for @tozCraft.
  ///
  /// In tr, this message translates to:
  /// **'Üret'**
  String get tozCraft;

  /// No description provided for @tozSlots.
  ///
  /// In tr, this message translates to:
  /// **'Töz yuvaları'**
  String get tozSlots;

  /// No description provided for @tozSlotEmpty.
  ///
  /// In tr, this message translates to:
  /// **'Boş yuva'**
  String get tozSlotEmpty;

  /// No description provided for @tozRemove.
  ///
  /// In tr, this message translates to:
  /// **'Sök'**
  String get tozRemove;

  /// No description provided for @tozPick.
  ///
  /// In tr, this message translates to:
  /// **'Töz tak'**
  String get tozPick;

  /// No description provided for @tozNoneFits.
  ///
  /// In tr, this message translates to:
  /// **'Uyan, boşta Töz yok. Envanter\'den üretebilirsin.'**
  String get tozNoneFits;

  /// No description provided for @tozPassiveTag.
  ///
  /// In tr, this message translates to:
  /// **'Pasif'**
  String get tozPassiveTag;

  /// No description provided for @tozManualTag.
  ///
  /// In tr, this message translates to:
  /// **'Elle · {kut} Kut · savaşta bir kez'**
  String tozManualTag(int kut);

  /// No description provided for @tozFitsFor.
  ///
  /// In tr, this message translates to:
  /// **'Uyan: {what}'**
  String tozFitsFor(String what);

  /// No description provided for @tozCrafted.
  ///
  /// In tr, this message translates to:
  /// **'{name} üretildi'**
  String tozCrafted(String name);

  /// No description provided for @tozNotEnough.
  ///
  /// In tr, this message translates to:
  /// **'Akçe ya da cevher yetmiyor'**
  String get tozNotEnough;

  /// No description provided for @tozHaveCount.
  ///
  /// In tr, this message translates to:
  /// **'Elde {have} · takılı {used}'**
  String tozHaveCount(int have, int used);

  /// No description provided for @tozSlotLocked.
  ///
  /// In tr, this message translates to:
  /// **'{tier}. kademede açılır'**
  String tozSlotLocked(int tier);

  /// No description provided for @tozResearchNote.
  ///
  /// In tr, this message translates to:
  /// **'Araştırma ağı gelene kadar bütün tarifler açık.'**
  String get tozResearchNote;

  /// No description provided for @marketTrade.
  ///
  /// In tr, this message translates to:
  /// **'Takas'**
  String get marketTrade;

  /// No description provided for @marketIntro.
  ///
  /// In tr, this message translates to:
  /// **'Her şeyi her şeyle takas et: akçe, cevher, kahraman parçası. Pazar her takastan bir bedel alır.'**
  String get marketIntro;

  /// No description provided for @marketFee.
  ///
  /// In tr, this message translates to:
  /// **'Pazar bedeli: %{pct}'**
  String marketFee(int pct);

  /// No description provided for @marketFeeResearch.
  ///
  /// In tr, this message translates to:
  /// **'Araştırmalar bu bedeli azaltacak.'**
  String get marketFeeResearch;

  /// No description provided for @marketGive.
  ///
  /// In tr, this message translates to:
  /// **'Ver'**
  String get marketGive;

  /// No description provided for @marketTake.
  ///
  /// In tr, this message translates to:
  /// **'Al'**
  String get marketTake;

  /// No description provided for @marketPick.
  ///
  /// In tr, this message translates to:
  /// **'Seç'**
  String get marketPick;

  /// No description provided for @marketHave.
  ///
  /// In tr, this message translates to:
  /// **'Elde {n}'**
  String marketHave(String n);

  /// No description provided for @marketCost.
  ///
  /// In tr, this message translates to:
  /// **'Vereceğin: {n}'**
  String marketCost(String n);

  /// No description provided for @marketMax.
  ///
  /// In tr, this message translates to:
  /// **'En çok'**
  String get marketMax;

  /// No description provided for @marketSwap.
  ///
  /// In tr, this message translates to:
  /// **'Yer değiştir'**
  String get marketSwap;

  /// No description provided for @marketDo.
  ///
  /// In tr, this message translates to:
  /// **'Takas et'**
  String get marketDo;

  /// No description provided for @marketDone.
  ///
  /// In tr, this message translates to:
  /// **'Takas tamam'**
  String get marketDone;

  /// No description provided for @marketNotEnough.
  ///
  /// In tr, this message translates to:
  /// **'Yetmiyor'**
  String get marketNotEnough;

  /// No description provided for @marketSame.
  ///
  /// In tr, this message translates to:
  /// **'Aynı şeyi takas edemezsin'**
  String get marketSame;

  /// No description provided for @marketHeroOpened.
  ///
  /// In tr, this message translates to:
  /// **'{name} açıldı!'**
  String marketHeroOpened(String name);

  /// No description provided for @marketRate.
  ///
  /// In tr, this message translates to:
  /// **'1 {take} = {give} {giveName}'**
  String marketRate(String take, String give, String giveName);

  /// No description provided for @marketPickGive.
  ///
  /// In tr, this message translates to:
  /// **'Ne vereceksin?'**
  String get marketPickGive;

  /// No description provided for @marketPickTake.
  ///
  /// In tr, this message translates to:
  /// **'Ne alacaksın?'**
  String get marketPickTake;

  /// No description provided for @marketShardOf.
  ///
  /// In tr, this message translates to:
  /// **'{name} parçası'**
  String marketShardOf(String name);

  /// No description provided for @marketCrystalNote.
  ///
  /// In tr, this message translates to:
  /// **'Kristal takasa girmez.'**
  String get marketCrystalNote;

  /// No description provided for @mailTitle.
  ///
  /// In tr, this message translates to:
  /// **'Posta'**
  String get mailTitle;

  /// No description provided for @mailAll.
  ///
  /// In tr, this message translates to:
  /// **'Tümü'**
  String get mailAll;

  /// No description provided for @mailPurchases.
  ///
  /// In tr, this message translates to:
  /// **'Satın alımlar'**
  String get mailPurchases;

  /// No description provided for @mailPvp.
  ///
  /// In tr, this message translates to:
  /// **'PvP'**
  String get mailPvp;

  /// No description provided for @mailOba.
  ///
  /// In tr, this message translates to:
  /// **'Boy'**
  String get mailOba;

  /// No description provided for @mailEmpty.
  ///
  /// In tr, this message translates to:
  /// **'Posta kutun boş.'**
  String get mailEmpty;

  /// No description provided for @mailObaSoon.
  ///
  /// In tr, this message translates to:
  /// **'Boylar yakında. Boy mesajların burada toplanacak.'**
  String get mailObaSoon;

  /// No description provided for @mailOffline.
  ///
  /// In tr, this message translates to:
  /// **'Posta şu an alınamıyor. Bağlantını denetle.'**
  String get mailOffline;

  /// No description provided for @mailReadAll.
  ///
  /// In tr, this message translates to:
  /// **'Tümünü okundu say'**
  String get mailReadAll;

  /// No description provided for @mailDelete.
  ///
  /// In tr, this message translates to:
  /// **'Sil'**
  String get mailDelete;

  /// No description provided for @mailDeleted.
  ///
  /// In tr, this message translates to:
  /// **'Posta silindi.'**
  String get mailDeleted;

  /// No description provided for @mailOpenProfile.
  ///
  /// In tr, this message translates to:
  /// **'Rakibin profili'**
  String get mailOpenProfile;

  /// No description provided for @mailPurchaseTitle.
  ///
  /// In tr, this message translates to:
  /// **'Satın alım onaylandı'**
  String get mailPurchaseTitle;

  /// No description provided for @mailPurchaseBody.
  ///
  /// In tr, this message translates to:
  /// **'{product} · {store}'**
  String mailPurchaseBody(String product, String store);

  /// No description provided for @mailChallengeWin.
  ///
  /// In tr, this message translates to:
  /// **'Meydan okuma: zafer'**
  String get mailChallengeWin;

  /// No description provided for @mailChallengeLoss.
  ///
  /// In tr, this message translates to:
  /// **'Meydan okuma: yenilgi'**
  String get mailChallengeLoss;

  /// No description provided for @mailChallengeDraw.
  ///
  /// In tr, this message translates to:
  /// **'Meydan okuma: berabere'**
  String get mailChallengeDraw;

  /// No description provided for @mailFriendlyWin.
  ///
  /// In tr, this message translates to:
  /// **'Dostluk maçı: zafer'**
  String get mailFriendlyWin;

  /// No description provided for @mailFriendlyLoss.
  ///
  /// In tr, this message translates to:
  /// **'Dostluk maçı: yenilgi'**
  String get mailFriendlyLoss;

  /// No description provided for @mailFriendlyDraw.
  ///
  /// In tr, this message translates to:
  /// **'Dostluk maçı: berabere'**
  String get mailFriendlyDraw;

  /// No description provided for @mailDesync.
  ///
  /// In tr, this message translates to:
  /// **'Savaş sonucu uyuşmadı'**
  String get mailDesync;

  /// No description provided for @mailDesyncNote.
  ///
  /// In tr, this message translates to:
  /// **'İki cihaz farklı sonuç buldu; savaş Şan\'sız kapandı.'**
  String get mailDesyncNote;

  /// No description provided for @mailPvpBody.
  ///
  /// In tr, this message translates to:
  /// **'Rakip: {name} · {moves} hamle'**
  String mailPvpBody(String name, int moves);

  /// No description provided for @mailSan.
  ///
  /// In tr, this message translates to:
  /// **'Şan {delta}'**
  String mailSan(String delta);

  /// No description provided for @mailObaTitle.
  ///
  /// In tr, this message translates to:
  /// **'Boy mesajı'**
  String get mailObaTitle;

  /// No description provided for @mailSystemTitle.
  ///
  /// In tr, this message translates to:
  /// **'Duyuru'**
  String get mailSystemTitle;

  /// No description provided for @marketShelves.
  ///
  /// In tr, this message translates to:
  /// **'Raflar'**
  String get marketShelves;

  /// No description provided for @marketOba.
  ///
  /// In tr, this message translates to:
  /// **'Boy'**
  String get marketOba;

  /// No description provided for @marketShelvesTitle.
  ///
  /// In tr, this message translates to:
  /// **'Günün rafları'**
  String get marketShelvesTitle;

  /// No description provided for @marketRefreshIn.
  ///
  /// In tr, this message translates to:
  /// **'Raflar {h} sa {m} dk sonra yenilenir'**
  String marketRefreshIn(int h, int m);

  /// No description provided for @marketLeftToday.
  ///
  /// In tr, this message translates to:
  /// **'Bugün {left}/{limit} kaldı'**
  String marketLeftToday(int left, int limit);

  /// No description provided for @marketSoldOut.
  ///
  /// In tr, this message translates to:
  /// **'Bugünlük tükendi'**
  String get marketSoldOut;

  /// No description provided for @marketBought.
  ///
  /// In tr, this message translates to:
  /// **'Satın alındı'**
  String get marketBought;

  /// No description provided for @marketBuy.
  ///
  /// In tr, this message translates to:
  /// **'Satın al'**
  String get marketBuy;

  /// No description provided for @marketObaSoon.
  ///
  /// In tr, this message translates to:
  /// **'Boylar kurulunca, boy üyeleri buraya kendi takas tekliflerini koyacak: istediği malı, istediği karşılıkla, kendi belirlediği miktarda.'**
  String get marketObaSoon;

  /// No description provided for @chestDaily.
  ///
  /// In tr, this message translates to:
  /// **'Günlük sandık'**
  String get chestDaily;

  /// No description provided for @chestValuable.
  ///
  /// In tr, this message translates to:
  /// **'Değerli sandık'**
  String get chestValuable;

  /// No description provided for @chestEvent.
  ///
  /// In tr, this message translates to:
  /// **'Etkinlik sandığı'**
  String get chestEvent;

  /// No description provided for @chestOpen.
  ///
  /// In tr, this message translates to:
  /// **'Aç'**
  String get chestOpen;

  /// No description provided for @chestDone.
  ///
  /// In tr, this message translates to:
  /// **'Tamam'**
  String get chestDone;

  /// No description provided for @chestPickHero.
  ///
  /// In tr, this message translates to:
  /// **'Seçmeli parça: kahraman seç'**
  String get chestPickHero;

  /// No description provided for @chestPickChoice.
  ///
  /// In tr, this message translates to:
  /// **'Seçmeli parça seç (×{n})'**
  String chestPickChoice(int n);

  /// No description provided for @marketFree.
  ///
  /// In tr, this message translates to:
  /// **'Ücretsiz'**
  String get marketFree;
}

class _LDelegate extends LocalizationsDelegate<L> {
  const _LDelegate();

  @override
  Future<L> load(Locale locale) {
    return SynchronousFuture<L>(lookupL(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'tr'].contains(locale.languageCode);

  @override
  bool shouldReload(_LDelegate old) => false;
}

L lookupL(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return LEn();
    case 'tr':
      return LTr();
  }

  throw FlutterError(
    'L.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
