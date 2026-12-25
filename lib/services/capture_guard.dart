import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:screen_protector/screen_protector.dart';

/// 캡처 방지.
/// - 안드로이드: 스크린샷과 화면 녹화가 막혀요 (MainActivity 의 FLAG_SECURE 와 같은 효과).
/// - 아이폰: 스크린샷에 앱 화면이 비어 보이게 하고, 앱 전환 화면은 흐리게 가려요.
///   완전히 막을 수 없는 경우를 위해 사진 위에 보는 사람의 닉네임을 흐리게 깔아 둡니다 (Watermark).
class CaptureGuard {
  static bool _on = false;

  static Future<void> start(GlobalKey<ScaffoldMessengerState> messenger) async {
    if (kIsWeb || _on) return;
    _on = true;
    try {
      await ScreenProtector.preventScreenshotOn();
      await ScreenProtector.protectDataLeakageWithBlur();
      ScreenProtector.addListener(() {
        messenger.currentState?.showSnackBar(const SnackBar(
          content: Text('다른 회원의 사진과 대화는 저장하거나 퍼뜨릴 수 없어요. 화면에는 내 닉네임이 표시돼 있어요.'),
        ));
      }, null);
    } catch (_) {
      // 지원하지 않는 기기에서는 워터마크만으로 보호합니다.
    }
  }
}
