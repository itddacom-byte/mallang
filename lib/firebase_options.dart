// 이 파일은 `flutterfire configure` 명령을 실행하면 실제 값으로 덮어써집니다.
// README.md의 "Firebase 연결하기"를 따라 주세요.
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
      case TargetPlatform.iOS:
        throw UnsupportedError(
          'Firebase가 아직 연결되지 않았습니다. `flutterfire configure`를 먼저 실행하세요.',
        );
      default:
        throw UnsupportedError('이 플랫폼은 지원하지 않습니다.');
    }
  }
}
