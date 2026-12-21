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

  void _reload() => setState(() {
        _idx = 0;
        _future = _load();
      });

  @override
  void didUpdateWidget(DiscoverScreen old) {
    super.didUpdateWidget(old);
    if (old.wallet.locationOn != widget.wallet.locationOn) _reload();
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
    final w = widget.wallet;
    if (w.usedToday >= AppConfig.dailyLimit) {
      toast(context, '오늘은 ${AppConfig.dailyLimit}번 모두 신청했어요. 내일 다시 만나요.');
      return;
    }
    if (w.hearts < AppConfig.requestCost) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => const StoreScreen()));
      return;
    }
    final sent = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _RequestSheet(profile: p),
    );
    if (sent == true && mounted) {
      toast(context, '${p.nick}님에게 한마디를 건넸어요. ${AppConfig.expireHours}시간 안에 답이 없으면 하트를 돌려드려요.');
      setState(() => _idx++);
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
          Row(children: [
            Text('첫닿음', style: t.headlineMedium?.copyWith(fontWeight: FontWeight.w900)),
            const Spacer(),
            Pill('하트 ${w.hearts}'),
            const SizedBox(width: 6),
            Pill('오늘 신청 ${AppConfig.dailyLimit - w.usedToday}/${AppConfig.dailyLimit}'),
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
                    Expanded(child: OutlinedButton(onPressed: () => setState(() => _idx++), child: const Text('다음에'))),
                    const SizedBox(width: 12),
                    Expanded(flex: 2, child: FilledButton(onPressed: () => _request(p), child: const Text('한마디 건네기'))),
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
    return Card(
      color: Colors.white,
      elevation: 2,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: CustomScrollView(slivers: [
        SliverToBoxAdapter(
          child: AspectRatio(
            aspectRatio: 4 / 5,
            child: Stack(fit: StackFit.expand, children: [
              PageView.builder(
                itemCount: p.photos.length,
                onPageChanged: (i) => setState(() => _page = i),
                itemBuilder: (_, i) => StoragePhoto(path: p.photos[i]),
              ),
              if (p.photos.length > 1)
                Positioned(
                  top: 8,
                  left: 12,
                  right: 12,
                  child: Row(children: [
                    for (var i = 0; i < p.photos.length; i++)
                      Expanded(
                        child: Container(
                          height: 3,
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          decoration: BoxDecoration(
                            color: i == _page ? Colors.white : Colors.white54,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                  ]),
                ),
              Positioned(
                top: 20,
                left: 12,
                right: 12,
                child: Row(children: [
                  if (p.verified) const VerifiedBadge(),
                  const Spacer(),
                  if (widget.km != null) ...[Pill(widget.km! <= 1 ? '1km 이내' : '${widget.km}km'), const SizedBox(width: 6)],
                  Pill('응답률 ${p.responseRate}%'),
                ]),
              ),
            ]),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.all(18),
          sliver: SliverList.list(children: [
            Text('${p.nick}, ${p.age}', style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
            Text(
              [p.area, p.job, if (widget.km != null) (widget.km! <= 1 ? '1km 이내' : '${widget.km}km')].join(' · '),
              style: t.bodyMedium?.copyWith(color: const Color(0xFF5E6678)),
            ),
            const SizedBox(height: 12),
            Text(p.intro, style: t.bodyLarge?.copyWith(height: 1.55)),
            if (p.tags.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(spacing: 6, runSpacing: 6, children: [for (final tag in p.tags) Chip(label: Text('#$tag'))]),
            ],
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: const Color(0xFFF8F7F4), borderRadius: BorderRadius.circular(12)),
              child: Text.rich(TextSpan(children: [
                const TextSpan(text: '첫 질문 · ', style: TextStyle(fontWeight: FontWeight.w700)),
                TextSpan(text: p.question),
              ])),
            ),
          ]),
        ),
      ]),
    );
  }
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
        TextField(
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
