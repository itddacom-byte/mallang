import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../data/models.dart';
import '../data/repo.dart';
import '../services/store.dart';
import 'widgets.dart';

/// "나에게 관심 있는 사람 보기" 구독 안내와 결제
class PlusScreen extends StatefulWidget {
  const PlusScreen({super.key});
  @override
  State<PlusScreen> createState() => _PlusScreenState();
}

class _PlusScreenState extends State<PlusScreen> {
  late final HeartStore _store = HeartStore(
    onResult: (m) {
      if (mounted) toast(context, m);
    },
  );
  late final Future<ProductDetails?> _product = _store.loadPlus().catchError((Object _) => null);
  bool _busy = false;

  @override
  void dispose() {
    _store.dispose();
    super.dispose();
  }

  static String _date(DateTime d) =>
      '${d.year}.${d.month.toString().padLeft(2, '0')}.${d.day.toString().padLeft(2, '0')}';

  String _price(ProductDetails? p) {
    if (p != null) return '${p.price} / 월';
    return AppConfig.plusPriceIsTemporary ? '${AppConfig.plusPriceFallback} (임시 가격)' : AppConfig.plusPriceFallback;
  }

  Future<void> _subscribe(ProductDetails? p) async {
    setState(() => _busy = true);
    try {
      await _store.subscribe(p);
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _manage() {
    final ios = !kIsWeb && Platform.isIOS;
    launchUrl(Uri.parse(ios ? AppConfig.manageSubsIos : AppConfig.manageSubsAndroid));
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('받은 관심 보기')),
      body: StreamBuilder<Wallet>(
        stream: Repo.instance.wallet(),
        builder: (context, ws) {
          final w = ws.data;
          return FutureBuilder<ProductDetails?>(
            future: _product,
            builder: (context, ps) {
              final p = ps.data;
              return ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                children: [
                  Container(
                    padding: const EdgeInsets.fromLTRB(22, 26, 22, 24),
                    decoration: BoxDecoration(color: const Color(0xFF1F2A44), borderRadius: BorderRadius.circular(24)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: const BoxDecoration(color: Color(0x33E07A3F), shape: BoxShape.circle),
                          child: const Icon(Icons.favorite_rounded, color: Color(0xFFF4A574), size: 26),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          '나에게 관심 있는 사람 보기',
                          style: t.titleLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '누가 나에게 ♡를 보냈는지 확인하고, 마음에 드는 사람에게 먼저 한마디를 건네 보세요.',
                          style: t.bodyMedium?.copyWith(color: const Color(0xFFD5DAE5), height: 1.5),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  const _Benefit(icon: Icons.visibility_outlined, text: '누가 관심을 보냈는지 모두 볼 수 있어요 (최근 30일)'),
                  const _Benefit(
                    icon: Icons.chat_bubble_outline_rounded,
                    text: '바로 한마디를 건넬 수 있어요 (하트는 평소처럼 들고, 답이 없으면 돌려드려요)',
                  ),
                  const _Benefit(icon: Icons.lock_outline_rounded, text: '내가 구독 중인지는 다른 사람에게 보이지 않아요'),
                  const SizedBox(height: 18),
                  if (w?.plus == true) ...[
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF6EF),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFF0C9AE)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.check_circle_rounded, color: Color(0xFFE07A3F)),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              '구독 중이에요 · ${_date(w!.plusUntil!)}까지 (자동 갱신)',
                              style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(backgroundColor: Colors.white),
                      onPressed: _manage,
                      child: const Text('구독 관리 · 해지'),
                    ),
                  ] else ...[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFE8E4DC)),
                      ),
                      child: Row(
                        children: [
                          Text('1개월', style: t.titleSmall),
                          const Spacer(),
                          Text(_price(p), style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    FilledButton(onPressed: _busy ? null : () => _subscribe(p), child: const Text('구독하고 확인하기')),
                    TextButton(onPressed: _store.restore, child: const Text('구매 복원')),
                  ],
                  const SizedBox(height: 12),
                  Text(
                    '• 결제는 스토어 계정으로 청구되고, 해지하지 않으면 매달 같은 가격으로 자동 갱신돼요.\n'
                    '• 다음 결제일 24시간 전까지 스토어의 구독 관리에서 해지할 수 있어요. 해지해도 남은 기간은 그대로 이용할 수 있어요.\n'
                    '• 하트 충전과는 별개 상품이에요. 대화 신청에는 지금처럼 하트가 들어요.\n'
                    '• 환불은 각 스토어의 환불 정책을 따라요.',
                    style: t.bodySmall?.copyWith(color: const Color(0xFF5E6678), height: 1.6),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      TextButton(onPressed: () => launchUrl(Uri.parse(AppConfig.termsUrl)), child: const Text('이용약관')),
                      TextButton(
                        onPressed: () => launchUrl(Uri.parse(AppConfig.privacyUrl)),
                        child: const Text('개인정보처리방침'),
                      ),
                    ],
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

class _Benefit extends StatelessWidget {
  const _Benefit({required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: const Color(0xFFE07A3F)),
        const SizedBox(width: 12),
        Expanded(child: Text(text, style: Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.45))),
      ],
    ),
  );
}
