import 'package:material_ui/material_ui.dart';

import '../config.dart';

const _navy = Color(0xFF1F2A44);
const _orange = Color(0xFFE07A3F);
const _soft = Color(0xFFFCEBDF);

/// 처음 설치한 사람에게 한 번 보여주는 소개 화면 3장
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.onDone});
  final VoidCallback onDone;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _pages = PageController();
  int _page = 0;

  static const _slides = [
    (
      '사진과 소개글을 먼저',
      '사진, 하는 일, 관심사, 소개글을 천천히 넘겨 보고 마음이 가는 사람을 찾아요.',
      _Look.profile,
    ),
    (
      '"좋아요" 대신 한마디로',
      '상대가 프로필에 남긴 첫 질문에 한마디로 답하며 대화를 신청해요. 그래서 누가, 어떤 마음으로 왔는지 보여요.',
      _Look.chat,
    ),
    (
      '답이 없으면 하트를 돌려드려요',
      '거절되거나 ${AppConfig.expireHours}시간 안에 답이 없으면 신청에 쓴 하트가 자동으로 돌아와요.',
      _Look.refund,
    ),
  ];

  void _next() {
    if (_page == _slides.length - 1) {
      widget.onDone();
    } else {
      _pages.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final last = _page == _slides.length - 1;
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 8, 0),
            child: Row(children: [
              Image.asset('assets/brand/mark.png', height: 28),
              const SizedBox(width: 8),
              Text(AppConfig.appName, style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800, color: _navy)),
              const Spacer(),
              if (!last) TextButton(onPressed: widget.onDone, child: const Text('건너뛰기')),
            ]),
          ),
          Expanded(
            child: PageView(
              controller: _pages,
              onPageChanged: (i) => setState(() => _page = i),
              children: [
                for (final (title, body, look) in _slides)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 28),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Flexible(child: _Picture(look)),
                      const SizedBox(height: 36),
                      Text(title,
                          textAlign: TextAlign.center,
                          style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w800, color: _navy)),
                      const SizedBox(height: 12),
                      Text(body,
                          textAlign: TextAlign.center,
                          style: t.bodyLarge?.copyWith(color: const Color(0xFF5E6678), height: 1.55)),
                    ]),
                  ),
              ],
            ),
          ),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 0; i < _slides.length; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.symmetric(horizontal: 4),
                width: i == _page ? 22 : 8,
                height: 8,
                decoration: BoxDecoration(
                  color: i == _page ? _orange : const Color(0xFFDADDE3),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
          ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
            child: FilledButton(onPressed: _next, child: Text(last ? '시작하기' : '다음')),
          ),
        ]),
      ),
    );
  }
}

enum _Look { profile, chat, refund }

/// 각 장의 그림 (이미지 파일 없이 위젯으로 그립니다)
class _Picture extends StatelessWidget {
  const _Picture(this.look);
  final _Look look;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 280, maxHeight: 300),
      child: AspectRatio(
        aspectRatio: 1,
        child: DecoratedBox(
          decoration: BoxDecoration(color: const Color(0xFFF3EEE6), borderRadius: BorderRadius.circular(36)),
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: switch (look) {
              _Look.profile => _profile(),
              _Look.chat => _chat(),
              _Look.refund => _refund(),
            },
          ),
        ),
      ),
    );
  }

  Widget _profile() => DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 16, offset: Offset(0, 6))],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(
            child: Container(
              margin: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: _soft, borderRadius: BorderRadius.circular(14)),
              child: const Icon(Icons.person, size: 84, color: _orange),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 2, 14, 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _bar(90, _navy),
              const SizedBox(height: 8),
              _bar(150, const Color(0xFFDADDE3)),
              const SizedBox(height: 6),
              _bar(120, const Color(0xFFDADDE3)),
            ]),
          ),
        ]),
      );

  Widget _chat() => Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Align(
          alignment: Alignment.centerLeft,
          child: _bubble('요즘 빠져 있는 취미가 있다면?', Colors.white, _navy),
        ),
        const SizedBox(height: 14),
        Align(
          alignment: Alignment.centerRight,
          child: _bubble('주말마다 한강에서 자전거 타요!', _navy, Colors.white),
        ),
      ]);

  Widget _refund() => Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Stack(alignment: Alignment.center, children: [
          Container(
            width: 120,
            height: 120,
            decoration: const BoxDecoration(color: _soft, shape: BoxShape.circle),
          ),
          const Icon(Icons.favorite, size: 64, color: _orange),
          const Positioned(right: 0, bottom: 0, child: Icon(Icons.replay_circle_filled, size: 40, color: _navy)),
        ]),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
          child: Text('${AppConfig.expireHours}시간 무응답 = 자동 환불',
              style: const TextStyle(color: _navy, fontWeight: FontWeight.w700, fontSize: 13)),
        ),
      ]);

  static Widget _bar(double w, Color c) =>
      Container(width: w, height: 10, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(5)));

  static Widget _bubble(String text, Color bg, Color fg) => Container(
        constraints: const BoxConstraints(maxWidth: 190),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [BoxShadow(color: Color(0x12000000), blurRadius: 10, offset: Offset(0, 4))],
        ),
        child: Text(text, style: TextStyle(color: fg, fontSize: 14, height: 1.4)),
      );
}
