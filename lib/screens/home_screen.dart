import 'package:material_ui/material_ui.dart';

import '../config.dart';
import '../data/models.dart';
import '../data/repo.dart';
import '../main.dart' show messengerKey;
import '../services/push.dart';
import 'chat_list_screen.dart';
import 'discover_screen.dart';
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

  @override
  void initState() {
    super.initState();
    if (!Repo.instance.isDemo) Push.start(messengerKey);
    // 위치를 켠 사람은 앱을 켤 때마다 대략적인 위치를 새로 저장합니다.
    if (AppConfig.useLocation && widget.wallet.locationOn) Repo.instance.refreshLocation().catchError((Object _) {});
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      DiscoverScreen(me: widget.me, wallet: widget.wallet),
      const ChatListScreen(),
      SettingsScreen(me: widget.me, wallet: widget.wallet),
    ];
    return Scaffold(
      body: SafeArea(child: IndexedStack(index: _tab, children: pages)),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.favorite_outline), selectedIcon: Icon(Icons.favorite), label: '둘러보기'),
          NavigationDestination(icon: Icon(Icons.chat_bubble_outline), selectedIcon: Icon(Icons.chat_bubble), label: '채팅'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: '내 정보'),
        ],
      ),
    );
  }
}
