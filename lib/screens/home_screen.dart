import 'dart:async';

import '../services/capture_guard.dart';
import 'watermark.dart';
import 'package:material_ui/material_ui.dart';

import '../config.dart';
import '../data/models.dart';
import '../data/repo.dart';
import '../main.dart' show messengerKey;
import '../services/push.dart';
import 'call_screen.dart';
import 'chat_list_screen.dart';
import 'discover_screen.dart';
import 'likes_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.me, required this.wallet});
  final Profile me;
  final Wallet wallet;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;
  int _likes = 0;
  late final AppLifecycleListener _life;

  /// 접속 표시용: 앱을 열 때마다 마지막 접속 시각을 남깁니다.
  void _touch() => Repo.instance.touchActive().catchError((Object _) {});

  StreamSubscription<List<CallInfo>>? _calls;
  final _shownCalls = <String>{};

  /// 걸려 온 통화가 있으면 받기 화면을 띄워요 (40초 안에 걸려 온 것만)
  Future<void> _onIncoming(List<CallInfo> calls) async {
    for (final c in calls) {
      if (_shownCalls.contains(c.id)) continue;
      if (c.createdAt != null && DateTime.now().difference(c.createdAt!).inSeconds > 40) continue;
      _shownCalls.add(c.id);
      final other = await Repo.instance.profile(c.caller);
      if (other == null || !mounted) continue;
      Navigator.push(
        context,
        MaterialPageRoute(fullscreenDialog: true, builder: (_) => IncomingCallScreen(call: c, other: other)),
      );
    }
  }

  @override
  void dispose() {
    _calls?.cancel();
    _life.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    // 사진 위에 흐리게 깔 '보는 사람' 표시, 캡처 방지
    viewerMark.value = markFor(widget.me.nick, Repo.instance.uid);
    _touch();
    _life = AppLifecycleListener(onResume: _touch);
    _calls = Repo.instance.incomingCalls().listen(_onIncoming, onError: (Object _) {});
    if (!Repo.instance.isDemo) {
      Push.start(messengerKey);
      CaptureGuard.start(messengerKey);
    }
    // 위치를 켠 사람은 앱을 켤 때마다 대략적인 위치를 새로 저장합니다.
    if (AppConfig.useLocation && widget.wallet.locationOn) Repo.instance.refreshLocation().catchError((Object _) {});
  }

  @override
  void didUpdateWidget(HomeScreen old) {
    super.didUpdateWidget(old);
    if (old.me.nick != widget.me.nick) viewerMark.value = markFor(widget.me.nick, Repo.instance.uid);
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      DiscoverScreen(me: widget.me, wallet: widget.wallet),
      LikesScreen(
        wallet: widget.wallet,
        onCount: (n) {
          if (mounted && n != _likes) setState(() => _likes = n);
        },
      ),
      const ChatListScreen(),
      SettingsScreen(me: widget.me, wallet: widget.wallet),
    ];
    return Scaffold(
      body: SafeArea(child: IndexedStack(index: _tab, children: pages)),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [
          const NavigationDestination(icon: Icon(Icons.style_outlined), selectedIcon: Icon(Icons.style), label: '둘러보기'),
          NavigationDestination(
            icon: Badge(isLabelVisible: _likes > 0, label: Text('$_likes'), child: const Icon(Icons.favorite_outline)),
            selectedIcon: Badge(isLabelVisible: _likes > 0, label: Text('$_likes'), child: const Icon(Icons.favorite)),
            label: '받은 관심',
          ),
          const NavigationDestination(icon: Icon(Icons.chat_bubble_outline), selectedIcon: Icon(Icons.chat_bubble), label: '채팅'),
          const NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: '내 정보'),
        ],
      ),
    );
  }
}
