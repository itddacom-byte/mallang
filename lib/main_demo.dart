import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'data/repo.dart';
import 'demo/demo_repo.dart';
import 'main.dart';

/// 웹 체험판: 서버 없이 가짜 회원 데이터로 실제 화면을 둘러봅니다.
/// 빌드: flutter build web -t lib/main_demo.dart
// ignore: unused_element
SemanticsHandle? _semantics;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // 휴대폰 앱 안의 웹 화면(WebView)에서는 Flutter 가 첫 터치를 접근성 감지용으로 가로채
  // 화면이 눌리지 않는 경우가 있어요. 접근성 트리를 처음부터 켜 두면 버튼이 보통의
  // HTML 요소로도 깔려서, 터치가 그대로 버튼에 닿아요.
  _semantics = SemanticsBinding.instance.ensureSemantics();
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
          child: const CheotdaumApp(fontFamily: 'NanumGothic'),
        ),
      ),
    ),
  );
}
