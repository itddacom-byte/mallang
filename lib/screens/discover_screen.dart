import 'watermark.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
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

  /// X 로 넘긴 직전 카드 (되돌리기용)
  int? _undo;

  /// 구독 중일 때만: 나에게 관심을 보낸 사람 (카드에 '나를 찜한 회원' 표시)
  Set<String> _likedMe = const {};

  DiscoverFilter _filter = const DiscoverFilter();

  Future<List<Profile>> _load() async {
    _filter = await DiscoverFilter.load();
    _undo = null;
    var list = await Repo.instance.discover(widget.me);
    _likedMe = widget.wallet.plus
        ? await Repo.instance
            .interestedInMe()
            .then((i) => i.uids.toSet())
            .catchError((Object _) => const <String>{})
        : const {};
    if (!AppConfig.useLocation || !widget.wallet.locationOn) {
      _km = const {};
    } else {
      _km = await Repo.instance.distances([for (final p in list) p.uid]).catchError((Object _) => const <String, int>{});
      // 가까운 사람 먼저, 거리를 모르는 사람은 뒤로 (같은 거리면 원래 순서)
      final order = {for (var i = 0; i < list.length; i++) list[i].uid: i};
      list.sort((a, b) {
        final c = (_km[a.uid] ?? 1 << 20).compareTo(_km[b.uid] ?? 1 << 20);
        return c != 0 ? c : order[a.uid]!.compareTo(order[b.uid]!);
      });
    }
    list = list.where((p) => _filter.accepts(p, _km[p.uid])).toList();
    return list;
  }

  Future<void> _openFilter() async {
    final f = await showModalBottomSheet<DiscoverFilter>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (_) => _FilterSheet(initial: _filter, hasDistance: AppConfig.useLocation && widget.wallet.locationOn),
    );
    if (f == null) return;
    await f.save();
    _reload();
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
    if (await startRequest(context, widget.wallet, p) && mounted) {
      setState(() {
        _undo = null;
        _idx++;
      });
    }
  }

  /// ♡: 무료로 관심만 보내고 다음 사람으로 넘어갑니다.
  Future<void> _interest(Profile p) async {
    setState(() {
      _undo = null; // 관심을 보낸 사람은 되돌리지 않아요
      _idx++;
    });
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
            _IconPill(
              icon: Icons.undo_rounded,
              tooltip: '되돌리기',
              onTap: _undo == null
                  ? null
                  : () => setState(() {
                        _idx = _undo!;
                        _undo = null;
                      }),
            ),
            const SizedBox(width: 6),
            _IconPill(icon: Icons.tune_rounded, tooltip: '필터', dot: !_filter.isDefault, onTap: _openFilter),
            const SizedBox(width: 6),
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
                  Expanded(child: ProfileCard(key: ValueKey(p.uid), profile: p, km: _km[p.uid], likedMe: _likedMe.contains(p.uid))),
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
                        onPressed: () => setState(() => _undo = _idx++),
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
  const ProfileCard({super.key, required this.profile, this.km, this.likedMe = false});
  final Profile profile;

  /// 나에게 관심을 보낸 사람인지 (구독 중일 때만 true 로 넘어와요)
  final bool likedMe;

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
                    if (p.verified) ...[const VerifiedBadge(), const SizedBox(width: 6)],
                    if (widget.likedMe)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(color: const Color(0xFFE07A3F), borderRadius: BorderRadius.circular(99)),
                        child: const Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(Icons.favorite_rounded, size: 13, color: Colors.white),
                          SizedBox(width: 4),
                          Text('나를 찜한 회원', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                        ]),
                      ),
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
                      if (p.activeLabel != null) ...[
                        const SizedBox(height: 4),
                        Row(children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: p.activeLabel == '접속 중' ? const Color(0xFF3DD68C) : const Color(0xFFB9C0CC),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(p.activeLabel!, style: t.labelMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w700)),
                        ]),
                      ],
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

class _IconPill extends StatelessWidget {
  const _IconPill({required this.icon, required this.tooltip, required this.onTap, this.dot = false});
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final bool dot;
  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: Material(
          color: Colors.white,
          shape: const CircleBorder(side: BorderSide(color: Color(0xFFE8E4DC))),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox.square(
              dimension: 34,
              child: Stack(alignment: Alignment.center, children: [
                Icon(icon, size: 18, color: onTap == null ? const Color(0xFFC9CDD5) : const Color(0xFF1F2A44)),
                if (dot)
                  const Positioned(
                    top: 6,
                    right: 6,
                    child: CircleAvatar(radius: 3.5, backgroundColor: Color(0xFFE07A3F)),
                  ),
              ]),
            ),
          ),
        ),
      );
}

/// 둘러보기 필터: 나이, 거리, 인증한 사람만. 휴대폰에 저장해요.
class DiscoverFilter {
  const DiscoverFilter({this.minAge = 19, this.maxAge = 60, this.maxKm, this.verifiedOnly = false});
  final int minAge;
  final int maxAge;

  /// null 이면 거리 상관없이
  final int? maxKm;
  final bool verifiedOnly;

  bool get isDefault => minAge == 19 && maxAge == 60 && maxKm == null && !verifiedOnly;

  bool accepts(Profile p, int? km) =>
      p.age >= minAge &&
      (maxAge >= 60 || p.age <= maxAge) &&
      (!verifiedOnly || p.verified) &&
      (maxKm == null || km == null || km <= maxKm!);

  static Future<DiscoverFilter> load() async {
    try {
      final sp = await SharedPreferences.getInstance();
      final km = sp.getInt('f_maxKm') ?? 0;
      return DiscoverFilter(
        minAge: sp.getInt('f_minAge') ?? 19,
        maxAge: sp.getInt('f_maxAge') ?? 60,
        maxKm: km > 0 ? km : null,
        verifiedOnly: sp.getBool('f_verified') ?? false,
      );
    } catch (_) {
      return const DiscoverFilter();
    }
  }

  Future<void> save() async {
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setInt('f_minAge', minAge);
      await sp.setInt('f_maxAge', maxAge);
      await sp.setInt('f_maxKm', maxKm ?? 0);
      await sp.setBool('f_verified', verifiedOnly);
    } catch (_) {
      // 저장하지 못해도 이번에는 적용돼요
    }
  }
}

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({required this.initial, required this.hasDistance});
  final DiscoverFilter initial;
  final bool hasDistance;
  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late RangeValues _age = RangeValues(widget.initial.minAge.toDouble(), widget.initial.maxAge.toDouble());
  late int? _km = widget.initial.maxKm;
  late bool _verified = widget.initial.verifiedOnly;
  static const _kmSteps = [5, 10, 30, 50];

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final maxLabel = _age.end >= 60 ? '60세 이상' : '${_age.end.round()}세';
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('필터', style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 16),
          Row(children: [
            Text('나이', style: t.titleSmall),
            const Spacer(),
            Text('${_age.start.round()}세 ~ $maxLabel', style: const TextStyle(fontWeight: FontWeight.w700)),
          ]),
          RangeSlider(
            values: _age,
            min: 19,
            max: 60,
            divisions: 41,
            activeColor: const Color(0xFFE07A3F),
            onChanged: (v) => setState(() => _age = v),
          ),
          const SizedBox(height: 8),
          Text('거리', style: t.titleSmall),
          const SizedBox(height: 8),
          if (!widget.hasDistance)
            const Text('위치를 켜면 거리로 고를 수 있어요.', style: TextStyle(color: Color(0xFF5E6678)))
          else
            Wrap(spacing: 8, children: [
              ChoiceChip(label: const Text('상관없음'), selected: _km == null, onSelected: (_) => setState(() => _km = null)),
              for (final k in _kmSteps)
                ChoiceChip(label: Text('${k}km 이내'), selected: _km == k, onSelected: (_) => setState(() => _km = k)),
            ]),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('셀카 인증한 사람만'),
            value: _verified,
            onChanged: (v) => setState(() => _verified = v),
          ),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => Navigator.pop(context, const DiscoverFilter()),
                child: const Text('초기화'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: FilledButton(
                onPressed: () => Navigator.pop(
                  context,
                  DiscoverFilter(
                    minAge: _age.start.round(),
                    maxAge: _age.end.round(),
                    maxKm: widget.hasDistance ? _km : null,
                    verifiedOnly: _verified,
                  ),
                ),
                child: const Text('적용하기'),
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}
