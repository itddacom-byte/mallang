import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:material_ui/material_ui.dart';

import '../config.dart';
import '../services/store.dart';
import 'widgets.dart';

class StoreScreen extends StatefulWidget {
  const StoreScreen({super.key});
  @override
  State<StoreScreen> createState() => _StoreScreenState();
}

class _StoreScreenState extends State<StoreScreen> {
  late final HeartStore _store = HeartStore(onResult: (m) {
    if (mounted) toast(context, m);
  });
  late final Future<List<ProductDetails>> _products = _store.load();

  @override
  void dispose() {
    _store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('하트 충전')),
      body: FutureBuilder<List<ProductDetails>>(
        future: _products,
        builder: (context, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final list = snap.data!;
          return ListView(padding: const EdgeInsets.all(20), children: [
            Text(
              '대화 신청 1번에 하트 ${AppConfig.requestCost}개가 들어요.\n'
              '상대가 거절하거나 ${AppConfig.expireHours}시간 안에 답이 없으면 그대로 돌려드려요.',
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: 20),
            if (list.isEmpty) const Text('지금은 상품을 불러올 수 없어요. 잠시 후 다시 시도해 주세요.'),
            for (final p in list)
              Card(
                color: Colors.white,
                child: ListTile(
                  leading: const Icon(Icons.favorite, color: Color(0xFFE07A3F)),
                  title: Text(p.title),
                  subtitle: Text(p.description),
                  trailing: FilledButton(
                    style: FilledButton.styleFrom(minimumSize: const Size(88, 44)),
                    onPressed: () => _store.buy(p),
                    child: Text(p.price),
                  ),
                ),
              ),
          ]);
        },
      ),
    );
  }
}
