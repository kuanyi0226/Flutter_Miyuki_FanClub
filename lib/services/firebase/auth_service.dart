import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../init_data_service.dart';

class AuthService {
  //Google Sign In：成功後讀取（沒有就建立）miyukiusers 資料；使用者取消時回傳 null。
  Future<UserCredential?> signInWithGoogle() async {
    final UserCredential credential;
    if (kIsWeb) {
      // google_sign_in 5.x 的 Web 版依賴已停用的 gapi.auth2，改用 Firebase 彈出視窗。
      final provider = GoogleAuthProvider()
        ..setCustomParameters({'prompt': 'select_account'});
      try {
        credential = await FirebaseAuth.instance.signInWithPopup(provider);
      } on FirebaseAuthException catch (err) {
        // 手機瀏覽器或主畫面 App 擋掉彈出視窗時改用整頁跳轉；
        // 回來後由 AuthPage 的 authStateChanges 讀取（或建立）miyukiusers。
        if (err.code != 'popup-blocked' &&
            err.code != 'operation-not-supported-in-this-environment') {
          rethrow;
        }
        await FirebaseAuth.instance.signInWithRedirect(provider);
        return null;
      }
    } else {
      //begin interactive sign in process: select email
      final GoogleSignInAccount? gUser = await GoogleSignIn().signIn();
      if (gUser == null) return null;
      //obtain auth details from request
      final GoogleSignInAuthentication gAuth = await gUser.authentication;
      credential = await FirebaseAuth.instance.signInWithCredential(
        GoogleAuthProvider.credential(
          accessToken: gAuth.accessToken,
          idToken: gAuth.idToken,
        ),
      );
    }
    // MiyukiUser.readUser 找不到文件時會自動建立。
    await InitDataService.readMiyukiUser();
    return credential;
  }
}
