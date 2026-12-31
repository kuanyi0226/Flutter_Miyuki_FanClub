import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ja.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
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
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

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
    Locale('ja'),
    Locale('zh')
  ];

  /// The current language
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get language;

  /// No description provided for @yakai.
  ///
  /// In en, this message translates to:
  /// **'Yakai'**
  String get yakai;

  /// No description provided for @concert.
  ///
  /// In en, this message translates to:
  /// **'Concert'**
  String get concert;

  /// No description provided for @chat_room.
  ///
  /// In en, this message translates to:
  /// **'Chat\nRoom'**
  String get chat_room;

  /// No description provided for @yuki_world.
  ///
  /// In en, this message translates to:
  /// **'Yuki\nWorld'**
  String get yuki_world;

  /// No description provided for @message_board.
  ///
  /// In en, this message translates to:
  /// **'Message Board(type here...)'**
  String get message_board;

  /// No description provided for @home_announcements.
  ///
  /// In en, this message translates to:
  /// **'Announcements'**
  String get home_announcements;

  /// No description provided for @home_message_board.
  ///
  /// In en, this message translates to:
  /// **'Message Board'**
  String get home_message_board;

  /// No description provided for @account.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get account;

  /// No description provided for @language_setting.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language_setting;

  /// No description provided for @language_auto.
  ///
  /// In en, this message translates to:
  /// **'Automatic'**
  String get language_auto;

  /// No description provided for @forgot_password.
  ///
  /// In en, this message translates to:
  /// **'Forgot Password'**
  String get forgot_password;

  /// No description provided for @email.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get email;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @login.
  ///
  /// In en, this message translates to:
  /// **'Login'**
  String get login;

  /// No description provided for @or.
  ///
  /// In en, this message translates to:
  /// **'Or'**
  String get or;

  /// No description provided for @not_a_member.
  ///
  /// In en, this message translates to:
  /// **'Not a member?'**
  String get not_a_member;

  /// No description provided for @sign_up.
  ///
  /// In en, this message translates to:
  /// **'Sign Up'**
  String get sign_up;

  /// No description provided for @user_name.
  ///
  /// In en, this message translates to:
  /// **'User Name(Nickname)'**
  String get user_name;

  /// No description provided for @password_type_again.
  ///
  /// In en, this message translates to:
  /// **'Type the password again'**
  String get password_type_again;

  /// No description provided for @already_have_account.
  ///
  /// In en, this message translates to:
  /// **'Already have an account?'**
  String get already_have_account;

  /// No description provided for @sign_up_warning.
  ///
  /// In en, this message translates to:
  /// **'If you have any concerns about personal info,\nplease use fake info'**
  String get sign_up_warning;

  /// No description provided for @type_username.
  ///
  /// In en, this message translates to:
  /// **'Please type your username'**
  String get type_username;

  /// No description provided for @password_length_error.
  ///
  /// In en, this message translates to:
  /// **'Passwords has to be at least 6 letters'**
  String get password_length_error;

  /// No description provided for @password_not_match.
  ///
  /// In en, this message translates to:
  /// **'Passwords don\'t match!'**
  String get password_not_match;

  /// No description provided for @home.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get home;

  /// No description provided for @lives.
  ///
  /// In en, this message translates to:
  /// **'Lives'**
  String get lives;

  /// No description provided for @live_other.
  ///
  /// In en, this message translates to:
  /// **'Others'**
  String get live_other;

  /// No description provided for @live_tv.
  ///
  /// In en, this message translates to:
  /// **'TV'**
  String get live_tv;

  /// No description provided for @live_guest.
  ///
  /// In en, this message translates to:
  /// **'Guest'**
  String get live_guest;

  /// No description provided for @live_event.
  ///
  /// In en, this message translates to:
  /// **'Event'**
  String get live_event;

  /// No description provided for @archive.
  ///
  /// In en, this message translates to:
  /// **'Archive'**
  String get archive;

  /// No description provided for @archive_releases.
  ///
  /// In en, this message translates to:
  /// **'Releases'**
  String get archive_releases;

  /// No description provided for @archive_not_found.
  ///
  /// In en, this message translates to:
  /// **'Not found'**
  String get archive_not_found;

  /// No description provided for @archive_radio.
  ///
  /// In en, this message translates to:
  /// **'Radio'**
  String get archive_radio;

  /// No description provided for @archive_tv.
  ///
  /// In en, this message translates to:
  /// **'TV'**
  String get archive_tv;

  /// No description provided for @archive_movies.
  ///
  /// In en, this message translates to:
  /// **'Films'**
  String get archive_movies;

  /// No description provided for @archive_events.
  ///
  /// In en, this message translates to:
  /// **'Events'**
  String get archive_events;

  /// No description provided for @archive_host.
  ///
  /// In en, this message translates to:
  /// **'Host'**
  String get archive_host;

  /// No description provided for @archive_guest.
  ///
  /// In en, this message translates to:
  /// **'Guest'**
  String get archive_guest;

  /// No description provided for @archive_appear.
  ///
  /// In en, this message translates to:
  /// **'Appearances'**
  String get archive_appear;

  /// No description provided for @archive_voice.
  ///
  /// In en, this message translates to:
  /// **'Voice only'**
  String get archive_voice;

  /// No description provided for @archive_feature.
  ///
  /// In en, this message translates to:
  /// **'Features'**
  String get archive_feature;

  /// No description provided for @archive_message.
  ///
  /// In en, this message translates to:
  /// **'Message'**
  String get archive_message;

  /// No description provided for @archive_tribute.
  ///
  /// In en, this message translates to:
  /// **'Tribute concert'**
  String get archive_tribute;

  /// No description provided for @archive_utaenishi.
  ///
  /// In en, this message translates to:
  /// **'Utaenishi'**
  String get archive_utaenishi;

  /// No description provided for @archive_exhibition.
  ///
  /// In en, this message translates to:
  /// **'Exhibition'**
  String get archive_exhibition;

  /// No description provided for @archive_bonus.
  ///
  /// In en, this message translates to:
  /// **'Cinema-only footage'**
  String get archive_bonus;

  /// No description provided for @archive_books.
  ///
  /// In en, this message translates to:
  /// **'Books'**
  String get archive_books;

  /// No description provided for @archive_publisher.
  ///
  /// In en, this message translates to:
  /// **'Publisher'**
  String get archive_publisher;

  /// No description provided for @archive_fanclub.
  ///
  /// In en, this message translates to:
  /// **'Fan club'**
  String get archive_fanclub;

  /// No description provided for @archive_novel.
  ///
  /// In en, this message translates to:
  /// **'Fiction'**
  String get archive_novel;

  /// No description provided for @archive_essay.
  ///
  /// In en, this message translates to:
  /// **'Essays'**
  String get archive_essay;

  /// No description provided for @archive_lyrics.
  ///
  /// In en, this message translates to:
  /// **'Lyrics'**
  String get archive_lyrics;

  /// No description provided for @archive_poetry.
  ///
  /// In en, this message translates to:
  /// **'Poetry'**
  String get archive_poetry;

  /// No description provided for @archive_script.
  ///
  /// In en, this message translates to:
  /// **'Script'**
  String get archive_script;

  /// No description provided for @archive_photobook.
  ///
  /// In en, this message translates to:
  /// **'Photo book'**
  String get archive_photobook;

  /// No description provided for @archive_picture_book.
  ///
  /// In en, this message translates to:
  /// **'Picture book'**
  String get archive_picture_book;

  /// No description provided for @archive_talk.
  ///
  /// In en, this message translates to:
  /// **'Conversations'**
  String get archive_talk;

  /// No description provided for @archive_place.
  ///
  /// In en, this message translates to:
  /// **'Station / Venue'**
  String get archive_place;

  /// No description provided for @archive_time.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get archive_time;

  /// No description provided for @archive_date.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get archive_date;

  /// No description provided for @archive_count.
  ///
  /// In en, this message translates to:
  /// **'Times'**
  String get archive_count;

  /// No description provided for @archive_songs.
  ///
  /// In en, this message translates to:
  /// **'Songs ({count})'**
  String archive_songs(int count);

  /// No description provided for @archive_rerun.
  ///
  /// In en, this message translates to:
  /// **'Repeat'**
  String get archive_rerun;

  /// No description provided for @lyrics.
  ///
  /// In en, this message translates to:
  /// **'Lyrics'**
  String get lyrics;

  /// No description provided for @lyrics_japanese.
  ///
  /// In en, this message translates to:
  /// **'Japanese'**
  String get lyrics_japanese;

  /// No description provided for @lyrics_chinese.
  ///
  /// In en, this message translates to:
  /// **'Chinese'**
  String get lyrics_chinese;

  /// No description provided for @lyrics_both.
  ///
  /// In en, this message translates to:
  /// **'Both'**
  String get lyrics_both;

  /// No description provided for @lyrics_furigana.
  ///
  /// In en, this message translates to:
  /// **'Furigana'**
  String get lyrics_furigana;

  /// No description provided for @lyrics_translator.
  ///
  /// In en, this message translates to:
  /// **'Translation: {name}'**
  String lyrics_translator(String name);

  /// No description provided for @comment.
  ///
  /// In en, this message translates to:
  /// **'Comment'**
  String get comment;

  /// No description provided for @message_board_confirm.
  ///
  /// In en, this message translates to:
  /// **'Sure To Send Message\nto channel'**
  String get message_board_confirm;

  /// No description provided for @money_not_enough.
  ///
  /// In en, this message translates to:
  /// **'Your Yuki Coin is not enough'**
  String get money_not_enough;

  /// No description provided for @no_wifi.
  ///
  /// In en, this message translates to:
  /// **'No Wifi Connection'**
  String get no_wifi;

  /// No description provided for @send.
  ///
  /// In en, this message translates to:
  /// **'send'**
  String get send;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'cancel'**
  String get cancel;

  /// No description provided for @share.
  ///
  /// In en, this message translates to:
  /// **'share'**
  String get share;

  /// No description provided for @share_song.
  ///
  /// In en, this message translates to:
  /// **'share a song'**
  String get share_song;

  /// No description provided for @choose_song.
  ///
  /// In en, this message translates to:
  /// **'choose a song from the list'**
  String get choose_song;

  /// No description provided for @song_name.
  ///
  /// In en, this message translates to:
  /// **'Song Name'**
  String get song_name;

  /// No description provided for @type_here.
  ///
  /// In en, this message translates to:
  /// **'type here...'**
  String get type_here;

  /// No description provided for @comment_thank.
  ///
  /// In en, this message translates to:
  /// **'Thanks for your comment~'**
  String get comment_thank;

  /// No description provided for @comment_length_error.
  ///
  /// In en, this message translates to:
  /// **'Please enter at least 15 letters'**
  String get comment_length_error;

  /// No description provided for @comment_delete.
  ///
  /// In en, this message translates to:
  /// **'Delete this comment'**
  String get comment_delete;

  /// No description provided for @comment_deleted.
  ///
  /// In en, this message translates to:
  /// **'This comment has been deleted'**
  String get comment_deleted;

  /// No description provided for @comment_delete_confirm.
  ///
  /// In en, this message translates to:
  /// **'Sure to delete this comment?'**
  String get comment_delete_confirm;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @comment_report.
  ///
  /// In en, this message translates to:
  /// **'Report This Comment'**
  String get comment_report;

  /// No description provided for @comment_received.
  ///
  /// In en, this message translates to:
  /// **'We have Received your report!'**
  String get comment_received;

  /// No description provided for @report.
  ///
  /// In en, this message translates to:
  /// **'Report'**
  String get report;

  /// No description provided for @more_info_support.
  ///
  /// In en, this message translates to:
  /// **'More Info & Support'**
  String get more_info_support;

  /// No description provided for @profile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get profile;

  /// No description provided for @about_app.
  ///
  /// In en, this message translates to:
  /// **'About This App'**
  String get about_app;

  /// No description provided for @check_update.
  ///
  /// In en, this message translates to:
  /// **'Check Update'**
  String get check_update;

  /// No description provided for @privacy_policy.
  ///
  /// In en, this message translates to:
  /// **'Privacy Policy'**
  String get privacy_policy;

  /// No description provided for @copyright.
  ///
  /// In en, this message translates to:
  /// **'Copyright'**
  String get copyright;

  /// No description provided for @all.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get all;

  /// No description provided for @yuki_coin.
  ///
  /// In en, this message translates to:
  /// **'Yuki Coin'**
  String get yuki_coin;

  /// No description provided for @sign_out.
  ///
  /// In en, this message translates to:
  /// **'Sign Out'**
  String get sign_out;

  /// No description provided for @sign_out_confirm.
  ///
  /// In en, this message translates to:
  /// **'Sure To Sign Out?'**
  String get sign_out_confirm;

  /// No description provided for @mirage_hotel.
  ///
  /// In en, this message translates to:
  /// **'Mirage Hotel'**
  String get mirage_hotel;

  /// No description provided for @yuki_store.
  ///
  /// In en, this message translates to:
  /// **'Yuki Store'**
  String get yuki_store;

  /// No description provided for @garment.
  ///
  /// In en, this message translates to:
  /// **'Garment'**
  String get garment;

  /// No description provided for @garment_info.
  ///
  /// In en, this message translates to:
  /// **'You can put on a garment in \"Yuki World\", changing your current garment to another if you have already purchased it.(You can only pay by \"Yuki Coin\")'**
  String get garment_info;

  /// No description provided for @garment_change.
  ///
  /// In en, this message translates to:
  /// **'Change the current garment to:'**
  String get garment_change;

  /// No description provided for @garment_put_on_already.
  ///
  /// In en, this message translates to:
  /// **'You have already put on this garment.'**
  String get garment_put_on_already;

  /// No description provided for @garment_changed.
  ///
  /// In en, this message translates to:
  /// **'Successfully changed your current garment!'**
  String get garment_changed;

  /// No description provided for @purchased.
  ///
  /// In en, this message translates to:
  /// **'purchased'**
  String get purchased;

  /// No description provided for @purchase_confirm.
  ///
  /// In en, this message translates to:
  /// **'Sure to purchase?'**
  String get purchase_confirm;

  /// No description provided for @price.
  ///
  /// In en, this message translates to:
  /// **'Price(Yuki Coin)'**
  String get price;

  /// No description provided for @remaining_yukicoin.
  ///
  /// In en, this message translates to:
  /// **'Remaining Yuki Coin'**
  String get remaining_yukicoin;

  /// No description provided for @yes.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get yes;

  /// No description provided for @current_garment.
  ///
  /// In en, this message translates to:
  /// **'Current Garment'**
  String get current_garment;

  /// No description provided for @daily_check_in.
  ///
  /// In en, this message translates to:
  /// **'Daily Check-in'**
  String get daily_check_in;

  /// No description provided for @daily_check_in_success.
  ///
  /// In en, this message translates to:
  /// **'Successfully checked in today!'**
  String get daily_check_in_success;

  /// No description provided for @daily_check_in_fail.
  ///
  /// In en, this message translates to:
  /// **'You have already checked in today'**
  String get daily_check_in_fail;

  /// No description provided for @daily_check_in_tomorrow.
  ///
  /// In en, this message translates to:
  /// **'You can check in again tomorrow and get yuki coin.'**
  String get daily_check_in_tomorrow;

  /// No description provided for @username_edit.
  ///
  /// In en, this message translates to:
  /// **'Edit Username'**
  String get username_edit;

  /// No description provided for @username_edit_error.
  ///
  /// In en, this message translates to:
  /// **'Please type your name, and it should be 1~17 letters.'**
  String get username_edit_error;

  /// No description provided for @new_username.
  ///
  /// In en, this message translates to:
  /// **'New Username'**
  String get new_username;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @user_type.
  ///
  /// In en, this message translates to:
  /// **'User Type'**
  String get user_type;

  /// No description provided for @password_reset.
  ///
  /// In en, this message translates to:
  /// **'Reset Password'**
  String get password_reset;

  /// No description provided for @password_reset_info.
  ///
  /// In en, this message translates to:
  /// **'Enter Your Email\nwe will sent you a password reset link'**
  String get password_reset_info;

  /// No description provided for @password_reset_sent.
  ///
  /// In en, this message translates to:
  /// **'Password Reset Link Sent!\nPlease Check Your Email.'**
  String get password_reset_sent;

  /// No description provided for @password_reset_fail.
  ///
  /// In en, this message translates to:
  /// **'Please type the correct Email'**
  String get password_reset_fail;

  /// No description provided for @check_in_days.
  ///
  /// In en, this message translates to:
  /// **'Check-in Days'**
  String get check_in_days;

  /// No description provided for @user_not_found.
  ///
  /// In en, this message translates to:
  /// **'User Not Found'**
  String get user_not_found;

  /// No description provided for @invalid_email.
  ///
  /// In en, this message translates to:
  /// **'Invalid Email'**
  String get invalid_email;

  /// No description provided for @channel_error.
  ///
  /// In en, this message translates to:
  /// **'Something wrong happened'**
  String get channel_error;

  /// No description provided for @wrong_password.
  ///
  /// In en, this message translates to:
  /// **'Wrong Password'**
  String get wrong_password;

  /// No description provided for @email_already_in_use.
  ///
  /// In en, this message translates to:
  /// **'Email Already In Use'**
  String get email_already_in_use;

  /// No description provided for @rate.
  ///
  /// In en, this message translates to:
  /// **'Rate'**
  String get rate;

  /// No description provided for @rated.
  ///
  /// In en, this message translates to:
  /// **'You have rated'**
  String get rated;

  /// No description provided for @yuki_ask.
  ///
  /// In en, this message translates to:
  /// **'Ask Yuki'**
  String get yuki_ask;

  /// No description provided for @yuki_ask_cancel.
  ///
  /// In en, this message translates to:
  /// **'Exit ask mode'**
  String get yuki_ask_cancel;

  /// No description provided for @yuki_ask_hint.
  ///
  /// In en, this message translates to:
  /// **'Type your question…'**
  String get yuki_ask_hint;

  /// No description provided for @yuki_checking.
  ///
  /// In en, this message translates to:
  /// **'Checking your question quota…'**
  String get yuki_checking;

  /// No description provided for @yuki_searching.
  ///
  /// In en, this message translates to:
  /// **'Yuki is looking it up…'**
  String get yuki_searching;

  /// No description provided for @yuki_unavailable.
  ///
  /// In en, this message translates to:
  /// **'Ask Yuki is unavailable right now. Please reload and try again.'**
  String get yuki_unavailable;

  /// No description provided for @yuki_not_sent.
  ///
  /// In en, this message translates to:
  /// **'Your question was not sent. Please try again later.'**
  String get yuki_not_sent;

  /// No description provided for @yuki_no_reply.
  ///
  /// In en, this message translates to:
  /// **'Your question was sent, but Yuki cannot reply right now.'**
  String get yuki_no_reply;

  /// No description provided for @yuki_quota_failed.
  ///
  /// In en, this message translates to:
  /// **'Could not check your question quota. Please try again later.'**
  String get yuki_quota_failed;

  /// No description provided for @yuki_need_vip.
  ///
  /// In en, this message translates to:
  /// **'Ask Yuki requires a VIP account with a verified email.'**
  String get yuki_need_vip;

  /// No description provided for @yuki_site_limit.
  ///
  /// In en, this message translates to:
  /// **'Yuki has reached today\'s site-wide limit. Please ask again tomorrow.'**
  String get yuki_site_limit;

  /// No description provided for @yuki_user_limit.
  ///
  /// In en, this message translates to:
  /// **'You have reached your daily question limit. Please ask again tomorrow.'**
  String get yuki_user_limit;

  /// No description provided for @yuki_too_fast.
  ///
  /// In en, this message translates to:
  /// **'Too many questions in a short time. Please try again later.'**
  String get yuki_too_fast;

  /// No description provided for @yuki_coin_confirm.
  ///
  /// In en, this message translates to:
  /// **'You have used today\'s free questions. Confirm spending a Yuki Coin and ask again.'**
  String get yuki_coin_confirm;

  /// No description provided for @yuki_no_coin.
  ///
  /// In en, this message translates to:
  /// **'You have used today\'s free questions and do not have enough Yuki Coin.'**
  String get yuki_no_coin;

  /// No description provided for @yuki_limit_title.
  ///
  /// In en, this message translates to:
  /// **'Question limit reached'**
  String get yuki_limit_title;

  /// No description provided for @yuki_ok.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get yuki_ok;

  /// No description provided for @yuki_spend_title.
  ///
  /// In en, this message translates to:
  /// **'Spend Yuki Coin'**
  String get yuki_spend_title;

  /// No description provided for @yuki_spend_body.
  ///
  /// In en, this message translates to:
  /// **'You have used today\'s {free} free questions.\nThis question costs 1 Yuki Coin (balance: {coin}). You can ask {left} more today.\nSend it?'**
  String yuki_spend_body(int free, int coin, int left);

  /// No description provided for @yuki_spend_send.
  ///
  /// In en, this message translates to:
  /// **'Spend 1 and send'**
  String get yuki_spend_send;

  /// No description provided for @concert_tab_songs.
  ///
  /// In en, this message translates to:
  /// **'Songs'**
  String get concert_tab_songs;

  /// No description provided for @concert_tab_schedule.
  ///
  /// In en, this message translates to:
  /// **'Schedule'**
  String get concert_tab_schedule;

  /// No description provided for @concert_tab_info.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get concert_tab_info;

  /// No description provided for @concert_overview.
  ///
  /// In en, this message translates to:
  /// **'All Songs'**
  String get concert_overview;

  /// No description provided for @concert_shows.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 show} other{{count} shows}}'**
  String concert_shows(int count);

  /// No description provided for @concert_duration.
  ///
  /// In en, this message translates to:
  /// **'Running time'**
  String get concert_duration;

  /// No description provided for @concert_date.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get concert_date;

  /// No description provided for @concert_venue.
  ///
  /// In en, this message translates to:
  /// **'Venue'**
  String get concert_venue;

  /// No description provided for @concert_city.
  ///
  /// In en, this message translates to:
  /// **'City'**
  String get concert_city;

  /// No description provided for @concert_setlist.
  ///
  /// In en, this message translates to:
  /// **'Setlist'**
  String get concert_setlist;

  /// No description provided for @concert_note.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get concert_note;

  /// No description provided for @concert_doors.
  ///
  /// In en, this message translates to:
  /// **'Doors / Start'**
  String get concert_doors;

  /// No description provided for @concert_promoter.
  ///
  /// In en, this message translates to:
  /// **'Promoter'**
  String get concert_promoter;

  /// No description provided for @concert_tickets.
  ///
  /// In en, this message translates to:
  /// **'Tickets'**
  String get concert_tickets;

  /// No description provided for @concert_address.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get concert_address;

  /// No description provided for @concert_summary.
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get concert_summary;

  /// No description provided for @concert_period.
  ///
  /// In en, this message translates to:
  /// **'Dates'**
  String get concert_period;

  /// No description provided for @concert_show_count.
  ///
  /// In en, this message translates to:
  /// **'Shows'**
  String get concert_show_count;

  /// No description provided for @concert_production.
  ///
  /// In en, this message translates to:
  /// **'Production'**
  String get concert_production;

  /// No description provided for @concert_intro_expand.
  ///
  /// In en, this message translates to:
  /// **'Read full introduction'**
  String get concert_intro_expand;

  /// No description provided for @concert_intro_collapse.
  ///
  /// In en, this message translates to:
  /// **'Show less'**
  String get concert_intro_collapse;

  /// No description provided for @concert_goods.
  ///
  /// In en, this message translates to:
  /// **'Merchandise'**
  String get concert_goods;

  /// No description provided for @concert_musicians.
  ///
  /// In en, this message translates to:
  /// **'Musicians'**
  String get concert_musicians;

  /// No description provided for @concert_cast.
  ///
  /// In en, this message translates to:
  /// **'Cast'**
  String get concert_cast;

  /// No description provided for @concert_staff.
  ///
  /// In en, this message translates to:
  /// **'Stage Staff'**
  String get concert_staff;

  /// No description provided for @concert_people.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 person} other{{count} people}}'**
  String concert_people(int count);

  /// No description provided for @concert_only.
  ///
  /// In en, this message translates to:
  /// **'{when} only'**
  String concert_only(String when);

  /// No description provided for @concert_except.
  ///
  /// In en, this message translates to:
  /// **'except {when}'**
  String concert_except(String when);

  /// No description provided for @concert_not_found.
  ///
  /// In en, this message translates to:
  /// **'Concert information not found'**
  String get concert_not_found;

  /// No description provided for @concert_song_not_found.
  ///
  /// In en, this message translates to:
  /// **'Song not found'**
  String get concert_song_not_found;

  /// No description provided for @video_choose_live.
  ///
  /// In en, this message translates to:
  /// **'Tap the video icon in Lives to watch a performance'**
  String get video_choose_live;

  /// No description provided for @video_unavailable.
  ///
  /// In en, this message translates to:
  /// **'No video available for this performance'**
  String get video_unavailable;

  /// No description provided for @video_load_failed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the video. Tap to retry.'**
  String get video_load_failed;

  /// No description provided for @footer_unofficial.
  ///
  /// In en, this message translates to:
  /// **'An unofficial, non-profit fan site for Miyuki Nakajima. Not affiliated with or endorsed by Miyuki Nakajima, Yamaha Music Entertainment Holdings, Inc., or related companies.'**
  String get footer_unofficial;

  /// No description provided for @footer_rights.
  ///
  /// In en, this message translates to:
  /// **'Songs, lyrics, videos and photos belong to Yamaha Music Entertainment Holdings, Inc. and their respective owners.'**
  String get footer_rights;

  /// No description provided for @footer_site.
  ///
  /// In en, this message translates to:
  /// **'Site design, features and original compiled content'**
  String get footer_site;

  /// No description provided for @view_details.
  ///
  /// In en, this message translates to:
  /// **'Learn more'**
  String get view_details;

  /// No description provided for @releases.
  ///
  /// In en, this message translates to:
  /// **'Releases'**
  String get releases;

  /// No description provided for @release_empty.
  ///
  /// In en, this message translates to:
  /// **'No confirmed releases'**
  String get release_empty;

  /// No description provided for @release_load_error.
  ///
  /// In en, this message translates to:
  /// **'Could not load. Retry'**
  String get release_load_error;

  /// No description provided for @release_not_found.
  ///
  /// In en, this message translates to:
  /// **'Release not found'**
  String get release_not_found;

  /// No description provided for @release_tracklist.
  ///
  /// In en, this message translates to:
  /// **'Tracklist'**
  String get release_tracklist;

  /// No description provided for @release_partial_tracklist.
  ///
  /// In en, this message translates to:
  /// **'Only confirmed tracks are listed'**
  String get release_partial_tracklist;

  /// No description provided for @release_no_credits.
  ///
  /// In en, this message translates to:
  /// **'Credits unavailable for this version'**
  String get release_no_credits;

  /// No description provided for @release_credit_short_lyricist.
  ///
  /// In en, this message translates to:
  /// **'LYR'**
  String get release_credit_short_lyricist;

  /// No description provided for @release_credit_short_composer.
  ///
  /// In en, this message translates to:
  /// **'MUS'**
  String get release_credit_short_composer;

  /// No description provided for @release_credit_short_arranger.
  ///
  /// In en, this message translates to:
  /// **'ARR'**
  String get release_credit_short_arranger;

  /// No description provided for @release_credit_artist_label.
  ///
  /// In en, this message translates to:
  /// **'Vocals:'**
  String get release_credit_artist_label;

  /// No description provided for @release_credit_lyricist_label.
  ///
  /// In en, this message translates to:
  /// **'Lyrics:'**
  String get release_credit_lyricist_label;

  /// No description provided for @release_credit_composer_label.
  ///
  /// In en, this message translates to:
  /// **'Music:'**
  String get release_credit_composer_label;

  /// No description provided for @release_credit_arranger_label.
  ///
  /// In en, this message translates to:
  /// **'Arrangement:'**
  String get release_credit_arranger_label;

  /// No description provided for @release_credit_artist.
  ///
  /// In en, this message translates to:
  /// **'Vocals: {value}'**
  String release_credit_artist(Object value);

  /// No description provided for @release_credit_lyricist.
  ///
  /// In en, this message translates to:
  /// **'Lyrics: {value}'**
  String release_credit_lyricist(Object value);

  /// No description provided for @release_credit_composer.
  ///
  /// In en, this message translates to:
  /// **'Music: {value}'**
  String release_credit_composer(Object value);

  /// No description provided for @release_credit_arranger.
  ///
  /// In en, this message translates to:
  /// **'Arrangement: {value}'**
  String release_credit_arranger(Object value);

  /// No description provided for @release_single.
  ///
  /// In en, this message translates to:
  /// **'Single'**
  String get release_single;

  /// No description provided for @release_album.
  ///
  /// In en, this message translates to:
  /// **'Album'**
  String get release_album;

  /// No description provided for @release_original.
  ///
  /// In en, this message translates to:
  /// **'Original'**
  String get release_original;

  /// No description provided for @release_best.
  ///
  /// In en, this message translates to:
  /// **'Best of'**
  String get release_best;

  /// No description provided for @release_compilation.
  ///
  /// In en, this message translates to:
  /// **'Compilation'**
  String get release_compilation;

  /// No description provided for @release_live.
  ///
  /// In en, this message translates to:
  /// **'Live album'**
  String get release_live;

  /// No description provided for @release_video.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get release_video;

  /// No description provided for @release_box.
  ///
  /// In en, this message translates to:
  /// **'Box set'**
  String get release_box;

  /// No description provided for @release_digital.
  ///
  /// In en, this message translates to:
  /// **'Digital release'**
  String get release_digital;

  /// No description provided for @release_other.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get release_other;

  /// No description provided for @release_unknown_date.
  ///
  /// In en, this message translates to:
  /// **'Date unavailable'**
  String get release_unknown_date;

  /// No description provided for @release_song_open_error.
  ///
  /// In en, this message translates to:
  /// **'Could not open the song'**
  String get release_song_open_error;

  /// No description provided for @release_soundtrack.
  ///
  /// In en, this message translates to:
  /// **'Soundtrack'**
  String get release_soundtrack;

  /// No description provided for @release_cassette.
  ///
  /// In en, this message translates to:
  /// **'Cassette'**
  String get release_cassette;

  /// No description provided for @release_expand_track.
  ///
  /// In en, this message translates to:
  /// **'Expand track details'**
  String get release_expand_track;

  /// No description provided for @release_collapse_track.
  ///
  /// In en, this message translates to:
  /// **'Collapse track details'**
  String get release_collapse_track;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ja', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'ja':
      return AppLocalizationsJa();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
