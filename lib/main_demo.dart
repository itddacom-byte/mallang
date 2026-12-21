import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'data/models.dart';
import 'data/repo.dart';
import 'demo/demo_repo.dart';
import 'main.dart';
import 'screens/home_screen.dart';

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
      color: const Color(0xFFE9EBEF),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: const CheotdaumApp(home: DemoGate()),
        ),
      ),
    ),
  );
}

class DemoGate extends StatelessWidget {
  const DemoGate({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        textTheme: theme.textTheme.apply(fontFamily: 'NanumGothic'),
        primaryTextTheme: theme.primaryTextTheme.apply(fontFamily: 'NanumGothic'),
      ),
      child: Banner(
        message: '체험판',
        location: BannerLocation.topEnd,
        color: const Color(0xFFE07A3F),
        textStyle: const TextStyle(fontFamily: 'NanumGothic', fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white),
        child: StreamBuilder<Wallet>(
          stream: Repo.instance.wallet(),
          builder: (context, w) => StreamBuilder<Profile?>(
            stream: Repo.instance.myProfile(),
            builder: (context, p) {
              if (!w.hasData || p.data == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
              return HomeScreen(me: p.data!, wallet: w.data!);
            },
          ),
        ),
      ),
    );
  }
}
