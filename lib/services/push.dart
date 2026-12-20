import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:material_ui/material_ui.dart';

import '../data/repo.dart';

/// 푸시 알림 권한을 받고 토큰을 서버에 저장합니다. 로그인 후 한 번 부르세요.
class Push {
  static bool _started = false;

  static Future<void> start(GlobalKey<ScaffoldMessengerState> messenger) async {
    if (_started) return;
    _started = true;
    final fm = FirebaseMessaging.instance;
    final settings = await fm.requestPermission();
    if (settings.authorizationStatus == AuthorizationStatus.denied) return;
    // 토큰이 처음 만들어지거나 바뀔 때마다 서버에 저장합니다.
    fm.onRegistered.listen(Repo.instance.saveFcmToken);
    await fm.register();
    // 앱을 보고 있을 때 온 알림은 화면 아래 알림줄로 보여줍니다.
    FirebaseMessaging.onMessage.listen((m) {
      final n = m.notification;
      if (n == null) return;
      messenger.currentState?.showSnackBar(SnackBar(content: Text('${n.title ?? ''}  ${n.body ?? ''}')));
    });
  }
}
