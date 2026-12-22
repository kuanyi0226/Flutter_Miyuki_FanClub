import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';
import 'package:internet_connection_checker/internet_connection_checker.dart';
import 'package:intl/intl.dart';
import 'package:project5_miyuki/materials/InitData.dart';
import 'package:project5_miyuki/screens/ad_page.dart';
import 'package:project5_miyuki/screens/yuki_store_page.dart';
import 'package:project5_miyuki/services/firebase/yukicoin_service.dart';
import 'package:project5_miyuki/widgets/SquareTile.dart';
import 'package:project5_miyuki/widgets/ClubCachedImage.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:project5_miyuki/l10n/app_localizations.dart';
import '../services/firebase/official_service.dart';
import '../widgets/InstallGuideDialog.dart';
import 'concert/concert_page.dart';
import './setting_system/settings_page.dart';
import 'admin_page.dart';
import 'Yuki_Sekai/yuki_world_entry.dart';
import '../navigation/web_paths.dart';
import 'yakai/yakai_page.dart';

import '../materials/MyText.dart';
import '../materials/colors.dart';

const _cover = AssetImage('assets/images/login_icon_cover.jpg');

Widget _avatar() => InitData.miyukiUser.imgUrl != null
    ? ClubCachedAvatar(url: InitData.miyukiUser.imgUrl, radius: 64)
    : const CircleAvatar(
        radius: 64, backgroundImage: AssetImage('assets/images/logo.png'));

class HomeDrawerPage extends StatefulWidget {
  GlobalKey<ScaffoldState> scaffoldKey;
  HomeDrawerPage({super.key, required this.scaffoldKey});

  /// 放在首頁、不會顯示：先載好選單頂部的圖片並留著，打開選單時才不會突然跳出來。
  /// 72 是 UserAccountsDrawerHeader 的頭像大小，尺寸相同才會共用同一張圖
  static Widget preload() => Offstage(
        child: SizedBox.square(
          dimension: 72,
          child: Stack(children: [const Image(image: _cover), _avatar()]),
        ),
      );

  @override
  State<HomeDrawerPage> createState() => _HomeDrawerPageState(
        scaffoldKey: scaffoldKey,
      );
}

class _HomeDrawerPageState extends State<HomeDrawerPage> {
  GlobalKey<ScaffoldState> scaffoldKey;
  bool _checked = false;
  final int CHECK_IN_COIN = 5;
  final double ICON_SIZE = 20;
  final double ICON_PADDING = 10;

  _HomeDrawerPageState({required this.scaffoldKey});

  //check to sign out
  Future _signOutCheck() {
    return showDialog(
        context: context,
        builder: (context) => AlertDialog(
              title: Text(
                AppLocalizations.of(context)!.sign_out_confirm,
                style: TextStyle(fontSize: 25),
              ),
              actions: [
                TextButton(
                    onPressed: () {
                      _signOut();
                      Navigator.of(context).pop();
                    },
                    child: Text(
                      AppLocalizations.of(context)!.sign_out,
                      style: TextStyle(color: theme_purple, fontSize: 15),
                    )),
              ],
            ));
  }

  //sign out
  void _signOut() {
    FirebaseAuth.instance.signOut();
    if (!kIsWeb) GoogleSignIn().signOut();
  }

  void _showCheckinDialog(bool checkinStatus) {
    String title = '';
    String content = '';
    if (kIsWeb ||
        Provider.of<InternetConnectionStatus>(context, listen: false) ==
            InternetConnectionStatus.connected) {
      if (checkinStatus) {
        title = AppLocalizations.of(context)!.daily_check_in_success;
        content = AppLocalizations.of(context)!.yuki_coin + ' + $CHECK_IN_COIN';
        try {
          YukicoinService.addCoins(CHECK_IN_COIN); //5
        } catch (e) {
          print(e.toString());
        }
      } else {
        title = AppLocalizations.of(context)!.daily_check_in_fail;
        content = AppLocalizations.of(context)!.daily_check_in_tomorrow;
      }
    } else {
      title = AppLocalizations.of(context)!.no_wifi;
    }
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(content, style: TextStyle(color: theme_purple)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Drawer(
      child: ListView(
        children: [
          UserAccountsDrawerHeader(
            decoration: BoxDecoration(
                color: theme_dark_grey,
                image: DecorationImage(
                    image: _cover,
                    fit: BoxFit.fill)),
            currentAccountPicture: _avatar(),
            accountName: Text(InitData.miyukiUser.name!,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  shadows: [
                    Shadow(
                      blurRadius: 20,
                    )
                  ],
                )),
            accountEmail: Text(
              AppLocalizations.of(context)!.yuki_coin +
                  ': \$' +
                  InitData.miyukiUser.coin.toString(),
              style: TextStyle(
                fontSize: 18,
                shadows: [
                  Shadow(
                    blurRadius: 15,
                  )
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 16, top: 5),
            child: Text('中島みゆき非公式ファンクラブ $CURR_VERSION'),
          ),
          //Daily Check-in
          (DateFormat('yyyyMMdd').format(DateTime.now()) ==
                      InitData.checkinDate ||
                  _checked)
              ? Container()
              : Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: OutlinedButton(
                    onPressed: () async {
                      if (_checked == false) {
                        _checked = true;
                        _showCheckinDialog(
                            await OfficialService.dailyCheckIn());
                      }
                      setState(() {});
                    },
                    child: Text(
                      AppLocalizations.of(context)!.daily_check_in,
                      style: TextStyle(color: theme_pink),
                    ),
                    style: OutlinedButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18.0),
                      ),
                      side: BorderSide(width: 2.0, color: theme_pink),
                    ),
                  ),
                ),
          ListTile(
            leading: Icon(Icons.disc_full),
            title: Text('作品 Discography'),
            onTap: () => _launchURL(
                'https', 'www.miyuki.jp', 's/y10/search/discography'),
          ),
          ListTile(
              leading: Icon(Icons.music_note_outlined),
              title: Text('コンサート Concert'),
              onTap: () {
                Navigator.of(context).push(
                    MaterialPageRoute(builder: (context) => ConcertPage()));
                scaffoldKey.currentState!.openEndDrawer(); //close drawer
              }),
          ListTile(
              leading: Icon(Icons.nightlife),
              title: Text('夜会 Yakai'),
              onTap: () {
                if (kIsWeb) {
                  context.push(WebPaths.yakais);
                } else {
                  Navigator.of(context).push(
                      MaterialPageRoute(builder: (context) => YakaiPage()));
                }
                scaffoldKey.currentState!.openEndDrawer(); //close drawer
              }),
          ListTile(
              leading: Icon(Icons.meeting_room_outlined),
              title: Text('雪の世界 Yuki World'),
              onTap: () {
                Navigator.of(context).push(MaterialPageRoute(
                    builder: (context) => const YukiWorldEntry()));
                scaffoldKey.currentState!.openEndDrawer(); //close drawer
              }),
          ListTile(
              leading: Icon(Icons.store),
              title: Text('雪の店 Yuki Store'),
              onTap: () {
                Navigator.of(context).push(
                    MaterialPageRoute(builder: (context) => YukiStorePage()));
                scaffoldKey.currentState!.openEndDrawer(); //close drawer
              }),
          //Websites
          Padding(
            padding: const EdgeInsets.only(left: 16, top: 20),
            child: Text('Websites', style: TextStyle(color: theme_purple)),
          ),
          ListTile(
            leading: Icon(Icons.assignment),
            title: Text('中島みゆき公式 Official'),
            onTap: () => _launchURL('https', 'www.miyuki.jp', ''),
          ),
          ListTile(
            leading: Icon(Icons.school),
            title: Text('中島みゆき研究所 Miyuki Lab'),
            onTap: () => _launchURL('http', 'miyuki-lab.jp', ''),
          ),
          ListTile(
            leading: Icon(Icons.lyrics),
            title: Text('Orika歌詞 Lyrics'),
            onTap: () => _launchURL('https', 'orikamushi.netlify.app',
                '/miyuki_zone/miyukiframeset'),
          ),

          //Others
          Padding(
            padding: const EdgeInsets.only(left: 16, top: 20),
            child: Text('Others', style: TextStyle(color: theme_purple)),
          ),
          (kIsWeb)
              ? ListTile(
                  leading: Icon(Icons.android),
                  title: Text('アプリをダウンロードする Download App'),
                  onTap: () => installWebApp(context),
                )
              : Container(),
          (kIsWeb)
              ? Container()
              : ListTile(
                  leading: Icon(Icons.ad_units),
                  title: Text('Watch Ads to Earn Yuki Coin'),
                  onTap: () => Navigator.of(context)
                      .push(MaterialPageRoute(builder: (context) => AdPage())),
                ),
          ListTile(
            leading: Icon(Icons.coffee_rounded),
            title: Text('寄付する Donate Me'),
            onTap: () => _launchURL('https', 'bmc.link', 'kevinhe'),
          ),
          ListTile(
            leading: Icon(Icons.comment),
            title: Text('アドバイス Talk to us'),
            onTap: () => _launchURL('https', 'forms.gle', 'pZduHPmGgd7MVpZw6'),
          ),
          ListTile(
            leading: Icon(Icons.check_box),
            title: Text('リソース共有する Share Resource'),
            onTap: () => _launchURL('https', 'forms.gle', '7mJKqXmXtVU2xphQ6'),
          ),
          if (InitData.miyukiUser.isAdmin)
            ListTile(
                leading: Icon(Icons.admin_panel_settings),
                title: Text('管理 Admin'),
                onTap: () {
                  Navigator.of(context).push(MaterialPageRoute(
                      builder: (context) => const AdminPage()));
                  scaffoldKey.currentState!.openEndDrawer(); //close drawer
                }),
          ListTile(
              leading: Icon(Icons.settings),
              title: Text('設定 Settings'),
              onTap: () {
                Navigator.of(context).push(
                    MaterialPageRoute(builder: (context) => SettingsPage()));
                scaffoldKey.currentState!.openEndDrawer(); //close drawer
              }),
          SizedBox(height: 30),
          Row(
            children: [
              //Instagram
              Padding(
                padding: const EdgeInsets.only(left: 20),
                child: SquareTile(
                  imagePath: 'assets/images/instagram_icon.png',
                  imageSize: ICON_SIZE,
                  squareSize: ICON_PADDING,
                  imageColor: Colors.white,
                  borderColor: Colors.white54,
                  onTap: () => _launchURL(
                      'https', 'www.instagram.com', 'miyuki.yukiclub'),
                ),
              ),
              // //Youtube
              // Padding(
              //   padding: const EdgeInsets.only(left: 20),
              //   child: SquareTile(
              //     imagePath: 'assets/images/youtube_icon.png',
              //     imageSize: ICON_SIZE,
              //     squareSize: ICON_PADDING,
              //     onTap: () =>
              //         _launchURL('https', 'www.youtube.com', '@YUkiClub-'),
              //   ),
              // ),
              //X
              Padding(
                padding: const EdgeInsets.only(left: 20),
                child: SquareTile(
                  imagePath: 'assets/images/x_icon.png',
                  imageSize: ICON_SIZE,
                  squareSize: ICON_PADDING,
                  imageColor: Colors.white,
                  borderColor: Colors.white54,
                  onTap: () => _launchURL('https', 'x.com', 'miyuki_yukiclub'),
                ),
              ),
            ],
          ),
          SizedBox(height: 50),
          ListTile(
            leading: Icon(Icons.exit_to_app),
            title: Text('サインアウト Sign Out'),
            onTap: _signOutCheck,
          ),
        ],
      ),
    );
  }
}

//open url
Future<void> _launchURL(String scheme, String url, String path) async {
  final Uri uri = (path != "")
      ? Uri(scheme: scheme, host: url, path: path)
      : Uri(scheme: scheme, host: url);
  if (!await launchUrl(
    uri,
    mode: LaunchMode.externalNonBrowserApplication,
  )) {
    throw "Can not launch the url";
  }
}
