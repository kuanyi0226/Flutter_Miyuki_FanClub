import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:project5_miyuki/screens/setting_system/about_app_page.dart';
import 'package:project5_miyuki/screens/setting_system/copyright_page.dart';
import 'package:project5_miyuki/screens/setting_system/privacy_policy_page.dart';
import 'package:project5_miyuki/l10n/app_localizations.dart';
import '../../class/MiyukiUser.dart';
import '../../l10n/l10n.dart';
import '../../materials/web_theme.dart';
import '../../screens/auth_system/forgot_password_page.dart';
import '../../services/ad_mob_service.dart';
import '../../services/firebase/official_service.dart';
import './update_page.dart';
import './profile_page.dart';
import '../../widgets/web_page_shell.dart';

class SettingsPage extends StatefulWidget {
  SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _bannerAdLoaded = false;
  BannerAd? _bannerAd;

  @override
  void initState() {
    super.initState();
    if (!kIsWeb) {
      _createBannerAd();
    }
  }

  void _createBannerAd() {
    _bannerAd = BannerAd(
      size: AdSize.fullBanner,
      adUnitId: AdMobService.bannerAdUnitId!,
      //adUnitId: 'ca-app-pub-3940256099942544/6300978111',
      listener: AdMobService.bannerAdListener,
      request: const AdRequest(),
    )..load();
    setState(() {
      _bannerAdLoaded = true;
    });
  }

  String _languageName(String? code) => switch (code) {
        'zh' => '中文',
        'ja' => '日本語',
        'en' => 'English',
        _ => AppLocalizations.of(context)!.language_auto,
      };

  Future<void> _chooseLanguage() async {
    final current = L10n.selected.value?.languageCode;
    final choice = await showDialog<(String?,)>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(AppLocalizations.of(context)!.language_setting),
        children: [
          for (final code in [null, 'zh', 'ja', 'en'])
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 24),
              selected: code == current,
              title: Text(_languageName(code)),
              trailing: code == current ? const Icon(Icons.check) : null,
              onTap: () => Navigator.of(context).pop((code,)),
            ),
        ],
      ),
    );
    if (choice == null || choice.$1 == current) return;
    // 先切換畫面再存檔，存不進去就換回原本的語言
    L10n.select(choice.$1);
    try {
      await MiyukiUser.updateLanguage(choice.$1);
    } catch (_) {
      L10n.select(current);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context)!.channel_error)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Settings'),
      ),
      body: WebPageShell(
        maxWidth: 900,
        child: SingleChildScrollView(
          child: Column(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            ListTile(
              leading: const Icon(Icons.person),
              title: Text(
                AppLocalizations.of(context)!.account,
                style: TextStyle(fontSize: 22),
              ),
            ),
            //Account
            Card(
              child: Column(children: [
                GestureDetector(
                  onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (context) => ProfilePage())),
                  child: ListTile(
                    title: Text(
                      AppLocalizations.of(context)!.profile,
                      style: TextStyle(fontSize: 20),
                    ),
                    trailing: Icon(Icons.arrow_forward_ios),
                  ),
                ),
                GestureDetector(
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (context) => ForGotPasswordPage())),
                  child: ListTile(
                    title: Text(
                      AppLocalizations.of(context)!.forgot_password,
                      style: TextStyle(fontSize: 20),
                    ),
                    trailing: Icon(Icons.arrow_forward_ios),
                  ),
                ),
                //Language
                ListTile(
                  onTap: _chooseLanguage,
                  title: Text(
                    AppLocalizations.of(context)!.language_setting,
                    style: TextStyle(fontSize: 20),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _languageName(L10n.selected.value?.languageCode),
                        style: TextStyle(fontSize: 15, color: yukiWebMuted),
                      ),
                      SizedBox(width: 10),
                      Icon(Icons.arrow_forward_ios),
                    ],
                  ),
                ),
              ]),
            ),
            //More info
            ListTile(
              leading: const Icon(Icons.info),
              title: Text(
                AppLocalizations.of(context)!.more_info_support,
                style: TextStyle(fontSize: 22),
              ),
            ),
            Card(
              child: Column(children: [
                //About App
                GestureDetector(
                  onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (context) => AboutAppPage())),
                  child: ListTile(
                    title: Text(
                      AppLocalizations.of(context)!.about_app,
                      style: TextStyle(fontSize: 20),
                    ),
                    trailing: Icon(Icons.arrow_forward_ios),
                  ),
                ),

                GestureDetector(
                  onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (context) => UpdatePage())),
                  child: ListTile(
                    title: Text(
                      AppLocalizations.of(context)!.check_update,
                      style: TextStyle(fontSize: 20),
                    ),
                    trailing: Icon(Icons.arrow_forward_ios),
                  ),
                ),
                GestureDetector(
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (context) => PrivacyPolicyPage())),
                  child: ListTile(
                    title: Text(
                      AppLocalizations.of(context)!.privacy_policy,
                      style: TextStyle(fontSize: 20),
                    ),
                    trailing: Icon(Icons.arrow_forward_ios),
                  ),
                ),
                //Copyright
                GestureDetector(
                  onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (context) => CopyrightPage())),
                  child: ListTile(
                    title: Text(
                      AppLocalizations.of(context)!.copyright,
                      style: TextStyle(fontSize: 20),
                    ),
                    trailing: Icon(Icons.arrow_forward_ios),
                  ),
                ),
              ]),
            )
            ],
          ),
        ),
      ),
      bottomNavigationBar: (_bannerAd == null || !_bannerAdLoaded)
          ? Container(height: 52)
          : Container(
              margin: const EdgeInsets.only(bottom: 12),
              height: 52,
              child: AdWidget(ad: _bannerAd!),
            ),
    );
  }
}
