import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/models.dart';
import 'data/repo.dart';
import 'firebase_options.dart';
import 'screens/consent_screen.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/profile_edit_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const CheotdaumApp());
}

/// 브랜드 색: 아이콘의 남색 선 + 주황 겹침
const brand = Color(0xFF1F2A44);
const accent = Color(0xFFE07A3F);
const ground = Color(0xFFF8F7F4);
const ink = Color(0xFF1A2133);
const muted = Color(0xFF5E6678);

final messengerKey = GlobalKey<ScaffoldMessengerState>();

class CheotdaumApp extends StatelessWidget {
  const CheotdaumApp({super.key, this.home = const AuthGate(), this.fontFamily});

  /// 첫 화면. 체험판은 로그인 없이 바로 홈으로 갑니다.
  final Widget home;

  /// 체험판은 한글 글꼴을 직접 싣습니다 (휴대폰 앱은 기기 글꼴 사용)
  final String? fontFamily;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '첫닿음',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: messengerKey,
      theme: ThemeData(
        fontFamily: fontFamily,
        colorScheme: ColorScheme.fromSeed(seedColor: brand, primary: brand, secondary: accent, tertiary: accent, surface: ground),
        scaffoldBackgroundColor: ground,
        appBarTheme: const AppBarTheme(backgroundColor: ground, centerTitle: false),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      home: home,
    );
  }
}

/// 로그인 → 약관 동의 → 프로필 작성 → 홈 순서로 안내합니다.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<String?>(
      stream: Repo.instance.authState(),
      builder: (context, auth) {
        if (auth.connectionState == ConnectionState.waiting) return const _Loading();
        if (auth.data == null) return const _Welcome();
        return StreamBuilder<Wallet>(
          key: ValueKey(auth.data),
          stream: Repo.instance.wallet(),
          builder: (context, w) {
            if (!w.hasData) return const _Loading();
            if (!w.data!.consented) return const ConsentScreen();
            return StreamBuilder<Profile?>(
              stream: Repo.instance.myProfile(),
              builder: (context, p) {
                if (p.connectionState == ConnectionState.waiting) return const _Loading();
                final me = p.data;
                if (me == null || me.photos.isEmpty) return const ProfileEditScreen();
                return HomeScreen(me: me, wallet: w.data!);
              },
            );
          },
        );
      },
    );
  }
}

/// 처음 설치한 사람에게는 소개 화면을, 그다음부터는 바로 로그인 화면을 보여줍니다.
class _Welcome extends StatefulWidget {
  const _Welcome();
  @override
  State<_Welcome> createState() => _WelcomeState();
}

class _WelcomeState extends State<_Welcome> {
  static const _key = 'onboarded';
  bool _justOnboarded = false;
  late Future<bool> _seen = SharedPreferences.getInstance()
      .then((p) => p.getBool(_key) ?? false)
      .catchError((Object _) => false); // 저장소를 못 쓰는 브라우저에서도 소개부터

  Future<void> _done() async {
    try {
      (await SharedPreferences.getInstance()).setBool(_key, true);
    } catch (_) {}
    setState(() {
      _justOnboarded = true;
      _seen = Future.value(true);
    });
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<bool>(
        future: _seen,
        builder: (context, s) {
          if (!s.hasData) return const _Loading();
          // 소개를 본 직후에는 가입 화면부터, 다시 찾은 사람에게는 로그인 화면부터
          return s.data! ? LoginScreen(startWithSignUp: _justOnboarded) : OnboardingScreen(onDone: _done);
        },
      );
}

class _Loading extends StatelessWidget {
  const _Loading();
  @override
  Widget build(BuildContext context) => const Scaffold(body: Center(child: CircularProgressIndicator()));
}
