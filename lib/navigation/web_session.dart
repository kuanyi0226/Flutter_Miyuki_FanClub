import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../services/init_data_service.dart';

enum WebSessionStatus { checking, signedOut, loading, ready, failed }

class WebSession extends ChangeNotifier {
  WebSession() {
    _listenForAuthChanges();
  }

  final _auth = FirebaseAuth.instance;
  late StreamSubscription<User?> _authSubscription;
  WebSessionStatus _status = WebSessionStatus.checking;
  WebSessionStatus get status => _status;
  int _generation = 0;
  int get generation => _generation;
  String? _uid;
  Future<void>? _registration;

  void _listenForAuthChanges() {
    _authSubscription = _auth.authStateChanges().listen(
      _onAuthChanged,
      onError: (Object error, StackTrace stackTrace) {
        _generation++;
        _uid = null;
        InitDataService.clearWebAccountData();
        _setStatus(WebSessionStatus.failed);
      },
    );
  }

  void _onAuthChanged(User? user) {
    if (user != null && user.uid == _uid) return;
    _uid = user?.uid;
    final generation = ++_generation;
    InitDataService.clearWebAccountData();
    if (user == null) {
      _setStatus(WebSessionStatus.signedOut);
      return;
    }
    _setStatus(WebSessionStatus.loading);
    unawaited(_initialize(user, generation));
  }

  Future<void> _initialize(User user, int generation) async {
    bool isCurrentSession() =>
        generation == _generation && _auth.currentUser?.uid == user.uid;

    try {
      // Firebase Auth 會在會員文件寫入前發出註冊成功事件。
      await _registration;
      if (!isCurrentSession()) return;
      await InitDataService.initializeWebSession(
        user,
        isCurrentSession: isCurrentSession,
      );
      if (isCurrentSession()) _setStatus(WebSessionStatus.ready);
    } catch (error) {
      if (!isCurrentSession()) return;
      debugPrint('Web session initialization failed: ${error.runtimeType}');
      _setStatus(WebSessionStatus.failed);
    }
  }

  Future<void> register(Future<void> Function() createAccount) async {
    if (_registration != null) return;
    final completion = Completer<void>();
    _registration = completion.future;
    try {
      await createAccount();
    } catch (_) {
      if (_auth.currentUser != null) await _auth.signOut();
      rethrow;
    } finally {
      _registration = null;
      completion.complete();
    }
  }

  void retry() {
    if (_status != WebSessionStatus.failed) return;
    final user = _auth.currentUser;
    if (user != null && user.uid == _uid) {
      _setStatus(WebSessionStatus.loading);
      unawaited(_initialize(user, ++_generation));
    } else {
      _setStatus(WebSessionStatus.checking);
      unawaited(_authSubscription.cancel());
      _listenForAuthChanges();
    }
  }

  void _setStatus(WebSessionStatus status) {
    _status = status;
    notifyListeners();
  }

  @override
  void dispose() {
    _generation++;
    unawaited(_authSubscription.cancel());
    super.dispose();
  }
}
