import 'dart:js_interop';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:web/web.dart' as web;
import 'package:material_ui/material_ui.dart';

import 'data/repo.dart';
import 'demo/demo_repo.dart';
import 'main.dart';

/// 웹 체험판: 서버 없이 가짜 회원 데이터로 실제 화면을 둘러봅니다.
/// 빌드: flutter build web -t lib/main_demo.dart
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // 체험판은 외부 글꼴을 받을 수 없는 곳에서도 열리도록 한글 글꼴을 직접 싣습니다.
  final loader = FontLoader('NanumGothic');
  for (final w in ['Regular', 'Bold', 'ExtraBold']) {
    loader.addFont(rootBundle.load('demo/fonts/NanumGothic-$w.ttf'));
  }
  await loader.load();
  Repo.instance = DemoRepo();
  // 넓은 화면에서도 휴대폰처럼 보이도록 가운데에 폭을 제한합니다.
  runApp(
    ColoredBox(
      color: const Color(0xFFE9E5DE),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: const _KeyboardInset(child: CheotdaumApp(fontFamily: 'NanumGothic')),
        ),
      ),
    ),
  );
}

/// 휴대폰 키보드가 화면을 덮는 높이를 브라우저(visualViewport)에서 읽어 앱에 알려 줍니다.
/// 다른 앱 안에 열린 체험판처럼 화면 크기가 바뀌지 않는 곳에서도 입력칸이 키보드 위로 올라오게 합니다.
class _KeyboardInset extends StatefulWidget {
  const _KeyboardInset({required this.child});
  final Widget child;
  @override
  State<_KeyboardInset> createState() => _KeyboardInsetState();
}

class _KeyboardInsetState extends State<_KeyboardInset> {
  double _inset = 0;
  late final JSFunction _listener = ((web.Event _) => _measure()).toJS;

  void _measure() {
    final vv = web.window.visualViewport;
    if (vv == null) return;
    final covered = math.max(0.0, web.window.innerHeight - vv.height - vv.offsetTop).toDouble();
    final inset = covered < 80 ? 0.0 : covered; // 주소창이 줄어드는 정도는 무시
    if ((inset - _inset).abs() > 1) setState(() => _inset = inset);
  }

  @override
  void initState() {
    super.initState();
    web.window.visualViewport?.addEventListener('resize', _listener);
    web.window.visualViewport?.addEventListener('scroll', _listener);
  }

  @override
  void dispose() {
    web.window.visualViewport?.removeEventListener('resize', _listener);
    web.window.visualViewport?.removeEventListener('scroll', _listener);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    if (_inset <= mq.viewInsets.bottom) return widget.child;
    return MediaQuery(
      data: mq.copyWith(viewInsets: mq.viewInsets.copyWith(bottom: _inset)),
      child: widget.child,
    );
  }
}
