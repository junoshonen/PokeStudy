// PokéStudy ↔ 서버(Daily Anatomy와 같은 Firebase): 구글 로그인 + 게임 세이브(save.dart)만.
// 공부(학습·퀴즈·기록)는 Daily Anatomy가 하고, 게임은 띄운 화면의 신호만 받는다 (da_frame.dart, DATA.md).
// 미리보기(GAME_SITE 없음): 로그인·서버 없이 체험
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import 'firebase.dart';

/// 진짜 게임 사이트로 빌드했는지 (--dart-define=GAME_SITE=true). 아니면 미리보기
const bool gameOnline = bool.fromEnvironment('GAME_SITE');

class Link extends ChangeNotifier {
  bool ready = false; // 처음 준비 끝
  User? user;
  final bool loading = false;
  bool get loaded => user != null || demo; // 게임을 시작할 수 있음
  String? error;
  bool demo = false; // 미리보기 체험 중

  String get nick => user?.displayName ?? user?.email?.split('@').first ?? '체험';

  Future<void> init() async {
    if (gameOnline) {
      try {
        await initFirebase();
        FirebaseAuth.instance.authStateChanges().listen((u) {
          user = u;
          notifyListeners();
        });
      } catch (e) {
        error = '서버에 연결하지 못했습니다';
      }
    }
    ready = true;
    notifyListeners();
  }

  /// 미리보기: 로그인 없이
  void startDemo() {
    demo = true;
    notifyListeners();
  }

  Future<String?> signIn() async {
    if (!gameOnline) return '미리보기에서는 로그인할 수 없습니다';
    try {
      await FirebaseAuth.instance.signInWithPopup(GoogleAuthProvider());
      return null;
    } on FirebaseAuthException catch (e) {
      if (e.code == 'popup-closed-by-user' || e.code == 'cancelled-popup-request') return '로그인이 완료되지 않았습니다';
      if (e.code == 'popup-blocked') return '팝업이 차단되었습니다. 주소창 옆에서 팝업을 허용해 주십시오';
      return '로그인에 실패했습니다 (${e.code})';
    } catch (_) {
      return '로그인에 실패했습니다';
    }
  }

  Future<void> signOut() async {
    if (gameOnline) await FirebaseAuth.instance.signOut();
    demo = false;
    notifyListeners();
  }
}

final link = Link();
