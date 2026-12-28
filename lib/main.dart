import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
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
  // 진짜 첫닿음 앱에서 온 요청인지 서버가 확인할 수 있게 합니다 (RELEASE.md 5번).
  // 개발용 빌드는 디버그 토큰을 쓰고, 로그에 찍힌 토큰을 Firebase 콘솔에 등록하면 돼요.
  await FirebaseAppCheck.instance.activate(
    providerAndroid: kDebugMode ? const AndroidDebugProvider() : const AndroidPlayIntegrityProvider(),
    providerApple: kDebugMode ? const AppleDebugProvider() : const AppleAppAttestWithDeviceCheckFallbackProvider(),
  );
  runApp(const CheotdaumApp());
}

/// 브랜드 색: 아이콘의 남색 선 + 주황 겹침
const brand = Color(0xFF1F2A44);
const accent = Color(0xFFE07A3F);
const ground = Color(0xFFF6F3EE);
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
        colorScheme: ColorScheme.fromSeed(
          seedColor: brand,
          primary: brand,
          secondary: accent,
          tertiary: accent,
          surface: ground,
          surfaceContainer: ground,
        ),
        scaffoldBackgroundColor: ground,
        appBarTheme: AppBarTheme(
          backgroundColor: ground,
          surfaceTintColor: Colors.transparent,
          scrolledUnderElevation: 0,
          elevation: 0,
          foregroundColor: ink,
          centerTitle: false,
          titleTextStyle: TextStyle(
            fontFamily: fontFamily,
            fontSize: 19,
            fontWeight: FontWeight.w800,
            color: ink,
            letterSpacing: -0.4,
          ),
        ),
        // 버튼은 알약 모양, 높이 56
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(56),
            backgroundColor: brand,
            shape: const StadiumBorder(),
            textStyle: TextStyle(
              fontFamily: fontFamily,
              fontSize: 16,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
            ),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(56),
            foregroundColor: ink,
            side: const BorderSide(color: Color(0xFFD9D5CC)),
            shape: const StadiumBorder(),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: Color(0xFFE2DED6)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: Color(0xFFE2DED6)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: brand, width: 1.5),
          ),
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          indicatorColor: const Color(0xFFF3ECE3),
          height: 68,
          labelTextStyle: WidgetStateProperty.resolveWith(
            (s) => TextStyle(
              fontFamily: fontFamily,
              fontSize: 12,
              fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
              color: s.contains(WidgetState.selected) ? ink : muted,
            ),
          ),
          iconTheme: WidgetStateProperty.resolveWith(
            (s) => IconThemeData(color: s.contains(WidgetState.selected) ? brand : muted),
          ),
        ),
        tabBarTheme: const TabBarThemeData(
          labelColor: ink,
          unselectedLabelColor: muted,
          indicatorColor: accent,
          dividerColor: Color(0xFFE8E4DC),
        ),
        cardTheme: const CardThemeData(color: Colors.white, elevation: 0, surfaceTintColor: Colors.transparent),
        snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating, backgroundColor: ink),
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
        return _SignedIn(key: ValueKey(auth.data));
      },
    );
  }
}

/// 로그인한 뒤: 지갑과 내 프로필을 한 번만 구독해서, 하트나 구독 상태가 바뀌어도 화면(탭)이 처음으로 돌아가지 않게 합니다.
class _SignedIn extends StatefulWidget {
  const _SignedIn({super.key});
  @override
  State<_SignedIn> createState() => _SignedInState();
}

class _SignedInState extends State<_SignedIn> {
  final _wallet = Repo.instance.wallet();
  late final _profile = Repo.instance.myProfile(); // 동의를 마친 뒤 처음 필요할 때 만듭니다

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Wallet>(
      stream: _wallet,
      builder: (context, w) {
        if (!w.hasData) return const _Loading();
        if (!w.data!.consented) return const ConsentScreen();
        return StreamBuilder<Profile?>(
          stream: _profile,
          builder: (context, p) {
            if (p.connectionState == ConnectionState.waiting) return const _Loading();
            final me = p.data;
            if (me == null || me.photos.isEmpty) return const ProfileEditScreen();
            return HomeScreen(me: me, wallet: w.data!);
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
