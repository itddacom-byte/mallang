import 'watermark.dart';
import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../config.dart';
import '../data/models.dart';
import '../data/repo.dart';
import 'discover_screen.dart';
import 'plus_screen.dart';
import 'widgets.dart';

/// 받은 관심: 나에게 ♡를 보낸 사람. 구독 전에는 숫자만, 구독 중이면 누구인지 보여 줍니다.
class LikesScreen extends StatefulWidget {
  const LikesScreen({super.key, required this.wallet, this.onCount});
  final Wallet wallet;

  /// 탭 배지에 쓸 받은 관심 수
  final void Function(int count)? onCount;

  @override
  State<LikesScreen> createState() => _LikesScreenState();
}

class _LikesScreenState extends State<LikesScreen> {
  late Future<(Interested, List<Profile>)> _future = _load();

  Future<(Interested, List<Profile>)> _load() async {
    final i = await Repo.instance.interestedInMe();
    widget.onCount?.call(i.count);
    if (!i.plus) return (i, const <Profile>[]);
    final people = await Future.wait(i.uids.map(Repo.instance.profile));
    return (i, [for (final p in people) ?p]);
  }

  Future<void> _reload() async {
    final f = _load();
    setState(() => _future = f);
    await f.catchError((Object _) => (const Interested(count: 0, plus: false), const <Profile>[]));
  }

  @override
  void didUpdateWidget(LikesScreen old) {
    super.didUpdateWidget(old);
    if (old.wallet.plus != widget.wallet.plus || old.wallet.avoidCount != widget.wallet.avoidCount) _reload();
  }

  void _openPlus() => Navigator.push(context, MaterialPageRoute(builder: (_) => const PlusScreen()));

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return FutureBuilder<(Interested, List<Profile>)>(
      future: _future,
      builder: (context, snap) {
        final Widget body;
        if (snap.connectionState != ConnectionState.done) {
          body = const SliverFillRemaining(child: Center(child: CircularProgressIndicator()));
        } else if (snap.hasError) {
          body = SliverFillRemaining(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('불러오지 못했어요.'),
                  TextButton(onPressed: _reload, child: const Text('다시 시도')),
                ],
              ),
            ),
          );
        } else {
          final (i, people) = snap.data!;
          body = i.count == 0
              ? const SliverFillRemaining(hasScrollBody: false, child: _Empty())
              : i.plus
              ? _grid(people.map((p) => _PersonTile(profile: p, onTap: () => _open(p))).toList())
              : SliverMainAxisGroup(
                  slivers: [
                    SliverToBoxAdapter(
                      child: _Paywall(count: i.count, onTap: _openPlus),
                    ),
                    const SliverToBoxAdapter(child: SizedBox(height: 14)),
                    _grid([for (var k = 0; k < i.count.clamp(0, 6); k++) _LockedTile(seed: k, onTap: _openPlus)]),
                  ],
                );
        }
        final plus = snap.data?.$1.plus ?? widget.wallet.plus;
        return RefreshIndicator(
          onRefresh: _reload,
          child: CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                sliver: SliverToBoxAdapter(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '최근 30일',
                              style: t.labelMedium?.copyWith(color: const Color(0xFFB0773F), letterSpacing: 0.3),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '받은 관심',
                              style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.6),
                            ),
                          ],
                        ),
                      ),
                      if (plus)
                        TextButton.icon(
                          onPressed: _openPlus,
                          icon: const Icon(Icons.check_circle_rounded, size: 16, color: Color(0xFFE07A3F)),
                          label: const Text('구독 중'),
                        ),
                    ],
                  ),
                ),
              ),
              SliverPadding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 20), sliver: body),
            ],
          ),
        );
      },
    );
  }

  Widget _grid(List<Widget> tiles) => SliverGrid.count(
    crossAxisCount: 2,
    mainAxisSpacing: 12,
    crossAxisSpacing: 12,
    childAspectRatio: 3 / 4,
    children: tiles,
  );

  Future<void> _open(Profile p) => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => _LikedProfile(profile: p, wallet: widget.wallet),
    ),
  );
}

class _Empty extends StatelessWidget {
  const _Empty();
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.favorite_border_rounded, size: 40, color: Color(0xFFE0B89A)),
          const SizedBox(height: 12),
          Text('아직 받은 관심이 없어요', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          const Text('사진과 소개글을 채우면 관심을 더 많이 받을 수 있어요.', textAlign: TextAlign.center),
        ],
      ),
    ),
  );
}

/// 구독 전 안내: 몇 명이 관심을 보였는지와 구독 버튼
class _Paywall extends StatelessWidget {
  const _Paywall({required this.count, required this.onTap});
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
      decoration: BoxDecoration(color: const Color(0xFF1F2A44), borderRadius: BorderRadius.circular(22)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '$count명',
                  style: const TextStyle(color: Color(0xFFF4A574)),
                ),
                const TextSpan(text: '이 나에게\n관심을 보였어요'),
              ],
            ),
            style: t.titleLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w800, height: 1.35),
          ),
          const SizedBox(height: 6),
          Text('구독하면 누구인지 보고 먼저 말을 걸 수 있어요.', style: t.bodyMedium?.copyWith(color: const Color(0xFFD5DAE5))),
          const SizedBox(height: 16),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFE07A3F)),
            onPressed: onTap,
            child: Text('${AppConfig.plusPriceFallback}${AppConfig.plusPriceIsTemporary ? '(임시)' : ''}로 확인하기'),
          ),
        ],
      ),
    );
  }
}

/// 구독 전에 보이는 흐린 자리
class _LockedTile extends StatelessWidget {
  const _LockedTile({required this.seed, required this.onTap});
  final int seed;
  final VoidCallback onTap;

  static const _tones = [
    [Color(0xFFE8CDB8), Color(0xFFB98F78)],
    [Color(0xFFCBD3E1), Color(0xFF7E8AA3)],
    [Color(0xFFE6D6C4), Color(0xFFA08770)],
  ];

  @override
  Widget build(BuildContext context) {
    final c = _tones[seed % _tones.length];
    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          fit: StackFit.expand,
          children: [
            ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: c),
                ),
                child: Align(
                  alignment: const Alignment(0, 0.4),
                  child: Icon(Icons.person_rounded, size: 120, color: Colors.white.withValues(alpha: 0.55)),
                ),
              ),
            ),
            const Center(
              child: CircleAvatar(
                radius: 20,
                backgroundColor: Color(0x99FFFFFF),
                child: Icon(Icons.lock_rounded, size: 20, color: Color(0xFF1F2A44)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 구독 중일 때: 관심을 보낸 사람
class _PersonTile extends StatelessWidget {
  const _PersonTile({required this.profile, required this.onTap});
  final Profile profile;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = profile;
    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (p.photos.isNotEmpty) Watermark(child: StoragePhoto(path: p.photos.first)) else const ColoredBox(color: Color(0xFFE9EBEF)),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [.5, 1],
                  colors: [Color(0x00000000), Color(0xCC0E1424)],
                ),
              ),
            ),
            const Positioned(
              top: 10,
              right: 10,
              child: CircleAvatar(
                radius: 14,
                backgroundColor: Colors.white,
                child: Icon(Icons.favorite_rounded, size: 16, color: Color(0xFFE07A3F)),
              ),
            ),
            Positioned(
              left: 12,
              right: 12,
              bottom: 12,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${p.nick}, ${p.age}',
                    style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                  Text(
                    p.area,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Color(0xFFE2E5EC), fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 관심 보낸 사람의 프로필과 한마디 건네기
class _LikedProfile extends StatelessWidget {
  const _LikedProfile({required this.profile, required this.wallet});
  final Profile profile;
  final Wallet wallet;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('${profile.nick}님이 관심을 보였어요')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: ProfileCard(profile: profile)),
              const SizedBox(height: 12),
              StreamBuilder<Wallet>(
                stream: Repo.instance.wallet(),
                initialData: wallet,
                builder: (context, s) => FilledButton.icon(
                  onPressed: () async {
                    if (await startRequest(context, s.data ?? wallet, profile) && context.mounted) {
                      Navigator.pop(context);
                    }
                  },
                  icon: const Icon(Icons.chat_bubble_rounded, size: 18),
                  label: const Text('한마디 건네기'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
