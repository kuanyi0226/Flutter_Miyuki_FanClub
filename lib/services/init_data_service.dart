import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';

import '../class/MiyukiUser.dart';
import '../l10n/l10n.dart';
import '../materials/InitData.dart';
import 'firebase/remote_config_service.dart';

class InitDataService {
  static Future<bool> checkInit() async {
    bool needSetState = false;
    if (InitData.allSongs.isEmpty || InitData.allSongs == null) {
      print('init data for: all songs');
      InitData.allSongs = await RemoteConfigService().fetchAllSongs();
      needSetState = true;
    } else if (InitData.miyukiUser.email == 'No data') {
      print('init data for: MiyukiUser');
      await readMiyukiUser();
      needSetState = true;
    }

    return needSetState;
  }

  static Future<MiyukiUser> readMiyukiUser() async {
    final user = FirebaseAuth.instance.currentUser!;
    final member = await _loadMiyukiUser(user);
    _applyMiyukiUser(member);
    return member;
  }

  static Future<void> initializeWebSession(
    User user, {
    required bool Function() isCurrentSession,
  }) async {
    final results = await Future.wait<Object>([
      _loadMiyukiUser(user, isCurrentSession: isCurrentSession),
      RemoteConfigService().fetchAllSongs(),
      _loadSongKana(),
    ]);
    if (!isCurrentSession()) return;

    final member = results[0] as MiyukiUser;
    final songs = results[1] as List<String>;
    _applyMiyukiUser(member);
    InitData.allSongs = songs;
    InitData.songKana = results[2] as Map<String, String>;
  }

  static Future<Map<String, String>> _loadSongKana() async {
    try {
      final json = await rootBundle.loadString('assets/song_kana.json');
      return Map<String, String>.from(jsonDecode(json));
    } catch (_) {
      // 讀不到讀音就只顯示歌名，不影響登入
      return {};
    }
  }

  static void clearWebAccountData() {
    InitData.miyukiUser = InitData.emptyMiyukiUser();
    InitData.curr_garment = InitData.defaultGarment;
    InitData.checkinDate = '';
    L10n.select(null);
  }

  static Future<MiyukiUser> _loadMiyukiUser(
    User user, {
    bool Function()? isCurrentSession,
  }) async {
    final member = await MiyukiUser.readUser(
      user.email!,
      isCurrentSession: isCurrentSession,
    );
    member.uid = user.uid;
    member.imgUrl = user.photoURL;
    try {
      member.isAdmin = (await user.getIdTokenResult()).claims?['admin'] == true;
    } catch (_) {
      // 讀不到權限就當一般會員，不影響登入
    }
    return member;
  }

  static void _applyMiyukiUser(MiyukiUser member) {
    InitData.miyukiUser = member;
    L10n.select(member.language);
    for (final collection in member.collections ?? const []) {
      if (collection is String &&
          collection.startsWith('[garment]') &&
          collection.contains('[current]')) {
        InitData.curr_garment =
            collection.replaceFirst('[garment][current]', '');
      }
    }
  }
}
