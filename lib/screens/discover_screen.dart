import 'watermark.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../data/models.dart';
import '../data/repo.dart';
import 'store_screen.dart';
import 'widgets.dart';

class DiscoverScreen extends StatefulWidget {
  const DiscoverScreen({super.key, required this.me, required this.wallet});
  final Profile me;
  final Wallet wallet;

  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen> {
  late Future<List<Profile>> _future = _load();
  int _idx = 0;

  /// 상대별 대략적인 거리(km). 위치를 켠 사람끼리만 있습니다.
  Map<String, int> _km = const {};

  Future<List<Profile>> _load() async {
    final list = await Repo.instance.discover(widget.me);
    if (!AppConfig.useLocation || !widget.wallet.locationOn) {
      _km = const {};
      return list;
    }
    _km = await Repo.instance.distances([for (final p in list) p.uid]).catchError((Object _) => const <String, int>{});
    // 가까운 사람 먼저, 거리를 모르는 사람은 뒤로 (같은 거리면 원래 순서)
    final order = {for (var i = 0; i < list.length; i++) list[i].uid: i};
    return list
      ..sort((a, b) {
        final c = (_km[a.uid] ?? 1 << 20).compareTo(_km[b.uid] ?? 1 << 20);
        return c != 0 ? c : order[a.uid]!.compareTo(order[b.uid]!);
      });
  }

  static String _today() {
    final d = DateTime.now();
    const w = ['월', '화', '수', '목', '금', '토', '일'];
    return '${d.month}월 ${d.day}일 ${w[d.weekday - 1]}요일';
  }

  void _reload() => setState(() {
        _idx = 0;
        _future = _load();
      });

  @override
  void didUpdateWidget(DiscoverScreen old) {
    super.didUpdateWidget(old);
    if (old.wallet.locationOn != widget.wallet.locationOn || old.wallet.avoidCount != widget.wallet.avoidCount) _reload();
  }

  Future<void> _turnOnLocation() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('가까운 사람 먼저 볼까요?'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('휴대폰 위치로 상대와의 대략적인 거리(예: 3km)를 보여 주고, 가까운 사람부터 소개해요.\n\n'
              '정확한 위치는 다른 사람에게 보이지 않고, 내 정보에서 언제든 끌 수 있어요.'),
          TextButton(
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            onPressed: () => launchUrl(Uri.parse(AppConfig.locationTermsUrl)),
            child: const Text('위치기반서비스 이용약관 보기'),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('나중에')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('동의하고 켜기')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final on = await Repo.instance.enableLocation();
      if (!on && mounted) toast(context, '위치를 가져오지 못했어요. 휴대폰 설정에서 위치 권한을 허용해 주세요.');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  Future<void> _request(Profile p) async {
    if (await startRequest(context, widget.wallet, p) && mounted) setState(() => _idx++);
  }

  /// ♡: 무료로 관심만 보내고 다음 사람으로 넘어갑니다.
  Future<void> _interest(Profile p) async {
    setState(() => _idx++);
    try {
      await Repo.instance.markInterest(p.uid);
      if (mounted) toast(context, '${p.nick}님에게 관심을 보냈어요.');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final w = widget.wallet;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_today(), style: t.labelMedium?.copyWith(color: const Color(0xFFB0773F), letterSpacing: 0.3)),
                const SizedBox(height: 2),
                Text('오늘의 소개', style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.6)),
              ]),
            ),
            _Stat(icon: Icons.favorite, text: '${w.hearts}'),
            const SizedBox(width: 6),
            _Stat(icon: Icons.send_rounded, text: '${AppConfig.dailyLimit - w.usedToday}/${AppConfig.dailyLimit}'),
          ]),
          if (AppConfig.useLocation && !w.locationOn) ...[
            const SizedBox(height: 10),
            Material(
              color: const Color(0xFFFCEBDF),
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: _turnOnLocation,
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Row(children: [
                    Icon(Icons.near_me_outlined, size: 20, color: Color(0xFF9A4418)),
                    SizedBox(width: 8),
                    Expanded(child: Text('위치를 켜면 가까운 사람부터 보여 드려요', style: TextStyle(color: Color(0xFF9A4418)))),
                    Text('켜기', style: TextStyle(color: Color(0xFF9A4418), fontWeight: FontWeight.w700)),
                  ]),
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Expanded(
            child: FutureBuilder<List<Profile>>(
              future: _future,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
                if (snap.hasError) {
                  return Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      const Text('불러오지 못했어요.'),
                      TextButton(onPressed: _reload, child: const Text('다시 시도')),
                    ]),
                  );
                }
                final list = snap.data!;
                if (_idx >= list.length) {
                  return Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text('지금은 새로운 소개가 없어요', style: t.titleMedium),
                      const SizedBox(height: 12),
                      OutlinedButton(onPressed: _reload, child: const Text('새로고침')),
                    ]),
                  );
                }
                final p = list[_idx];
                return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Expanded(child: ProfileCard(key: ValueKey(p.uid), profile: p, km: _km[p.uid])),
                  const SizedBox(height: 12),
                  Row(children: [
                    SizedBox.square(
                      dimension: 56,
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.zero,
                          minimumSize: const Size.square(56),
                          shape: const CircleBorder(),
                          side: const BorderSide(color: Color(0xFFD9D5CC)),
                          backgroundColor: Colors.white,
                        ),
                        onPressed: () => setState(() => _idx++),
                        child: const Icon(Icons.close_rounded, color: Color(0xFF5E6678)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox.square(
                      dimension: 56,
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.zero,
                          minimumSize: const Size.square(56),
                          shape: const CircleBorder(),
                          side: const BorderSide(color: Color(0xFFF0C9AE)),
                          backgroundColor: const Color(0xFFFFF6EF),
                        ),
                        onPressed: () => _interest(p),
                        child: const Icon(Icons.favorite_rounded, color: Color(0xFFE07A3F)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => _request(p),
                        icon: const Icon(Icons.chat_bubble_rounded, size: 18),
                        label: const Text('한마디 건네기'),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 6),
                  Text(
                    '${AppConfig.expireHours}시간 안에 답이 없으면 하트를 돌려드려요',
                    textAlign: TextAlign.center,
                    style: t.bodySmall,
                  ),
                ]);
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// 사진 넘겨보기 + 기본 정보 + 소개글
class ProfileCard extends StatefulWidget {
  const ProfileCard({super.key, required this.profile, this.km});
  final Profile profile;

  /// 대략적인 거리 (모르면 null)
  final int? km;
  @override
  State<ProfileCard> createState() => _ProfileCardState();
}

class _ProfileCardState extends State<ProfileCard> {
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final p = widget.profile;
    final t = Theme.of(context).textTheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: ColoredBox(
        color: Colors.white,
        child: CustomScrollView(slivers: [
          SliverToBoxAdapter(
            child: AspectRatio(
              aspectRatio: 3 / 4,
              child: Stack(fit: StackFit.expand, children: [
                PageView.builder(
                  itemCount: p.photos.length,
                  onPageChanged: (i) => setState(() => _page = i),
                  itemBuilder: (_, i) => Watermark(child: StoragePhoto(path: p.photos[i])),
                ),
                // 아래쪽을 어둡게 해서 사진 위 글씨가 잘 보이게
                const IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: [0, .18, .55, 1],
                        colors: [Color(0x55000000), Color(0x00000000), Color(0x00000000), Color(0xCC0E1424)],
                      ),
                    ),
                  ),
                ),
                if (p.photos.length > 1)
                  Positioned(
                    top: 10,
                    left: 14,
                    right: 14,
                    child: Row(children: [
                      for (var i = 0; i < p.photos.length; i++)
                        Expanded(
                          child: Container(
                            height: 3,
                            margin: const EdgeInsets.symmetric(horizontal: 2),
                            decoration: BoxDecoration(
                              color: i == _page ? Colors.white : Colors.white38,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                    ]),
                  ),
                Positioned(
                  top: 24,
                  left: 14,
                  right: 14,
                  child: Row(children: [
                    if (p.verified) const VerifiedBadge(),
                    const Spacer(),
                    _Glass('응답률 ${p.responseRate}%'),
                  ]),
                ),
                Positioned(
                  left: 20,
                  right: 20,
                  bottom: 18,
                  child: IgnorePointer(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text.rich(
                        TextSpan(children: [
                          TextSpan(text: p.nick),
                          TextSpan(text: '  ${p.age}', style: const TextStyle(fontWeight: FontWeight.w400)),
                        ]),
                        style: t.headlineMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w800, letterSpacing: -0.5),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        [p.job, p.area, if (widget.km != null) (widget.km! <= 1 ? '1km 이내' : '${widget.km}km')].join('  ·  '),
                        style: t.bodyMedium?.copyWith(color: Colors.white.withValues(alpha: .88)),
                      ),
                    ]),
                  ),
                ),
              ]),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 26),
            sliver: SliverList.list(children: [
              const _Label('첫 질문'),
              Container(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                decoration: BoxDecoration(
                  color: const Color(0xFF1F2A44),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Text('“${p.question}”',
                    style: t.titleMedium?.copyWith(color: Colors.white, height: 1.45, fontWeight: FontWeight.w600)),
              ),
              const SizedBox(height: 22),
              const _Label('소개'),
              Text(p.intro, style: t.bodyLarge?.copyWith(height: 1.7, color: const Color(0xFF2A3245))),
              if (p.tags.isNotEmpty) ...[
                const SizedBox(height: 22),
                const _Label('관심사'),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final tag in p.tags)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                      decoration: BoxDecoration(
                        border: Border.all(color: const Color(0xFFE2DED6)),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(tag, style: t.bodyMedium?.copyWith(color: const Color(0xFF2A3245))),
                    ),
                ]),
              ],
            ]),
          ),
        ]),
      ),
    );
  }
}

/// 사진 위에 얹는 반투명 알약
class _Glass extends StatelessWidget {
  const _Glass(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: const Color(0x66000000),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: Colors.white24),
        ),
        child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
      );
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(text,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFFB0773F), letterSpacing: 0.2)),
      );
}

/// 한마디 건네기: 한도·하트를 확인하고 답을 받아 신청합니다. 보냈으면 true.
Future<bool> startRequest(BuildContext context, Wallet w, Profile p) async {
  if (w.usedToday >= AppConfig.dailyLimit) {
    toast(context, '오늘은 ${AppConfig.dailyLimit}번 모두 신청했어요. 내일 다시 만나요.');
    return false;
  }
  if (w.hearts < AppConfig.requestCost) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => const StoreScreen()));
    return false;
  }
  final sent = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _RequestSheet(profile: p),
  );
  if (sent == true && context.mounted) {
    toast(context, '${p.nick}님에게 한마디를 건넸어요. ${AppConfig.expireHours}시간 안에 답이 없으면 하트를 돌려드려요.');
  }
  return sent == true;
}

class _RequestSheet extends StatefulWidget {
  const _RequestSheet({required this.profile});
  final Profile profile;
  @override
  State<_RequestSheet> createState() => _RequestSheetState();
}

class _RequestSheetState extends State<_RequestSheet> {
  final _c = TextEditingController();
  bool _busy = false;

  Future<void> _send() async {
    setState(() => _busy = true);
    try {
      await Repo.instance.sendRequest(widget.profile.uid, _c.text.trim());
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        toast(context, friendlyError(e));
        setState(() => _busy = false);
      }
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ok = _c.text.trim().length >= 5;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('${widget.profile.nick}님의 첫 질문', style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 4),
        Text(widget.profile.question, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 12),
        TextField(scrollPadding: fieldScrollPadding, 
          controller: _c,
          autofocus: true,
          maxLength: 300,
          minLines: 2,
          maxLines: 5,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(hintText: '한마디로 답해 주세요 (5자 이상)'),
        ),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: ok && !_busy ? _send : null,
          child: Text('하트 ${AppConfig.requestCost}개로 신청하기'),
        ),
      ]),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: const Color(0xFFE8E4DC)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 14, color: const Color(0xFFE07A3F)),
          const SizedBox(width: 5),
          Text(text, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF1F2A44))),
        ]),
      );
}
