import 'dart:async';
import 'dart:io';

import 'package:in_app_purchase/in_app_purchase.dart';

import '../data/repo.dart';

/// 하트 상품 (스토어 콘솔에 같은 id로 '소모성' 상품을 만드세요. 서버 PRODUCTS 와 같아야 합니다)
const heartProducts = {'hearts_15', 'hearts_45', 'hearts_100'};

/// 인앱 결제 흐름: 스토어 결제 → 서버(verifyPurchase)가 스토어에 확인 → 하트 지급 → 결제 마무리
class HeartStore {
  HeartStore({required this.onResult});

  final void Function(String message) onResult;
  final _iap = InAppPurchase.instance;
  StreamSubscription<List<PurchaseDetails>>? _sub;

  Future<List<ProductDetails>> load() async {
    if (Repo.instance.isDemo) {
      return [
        for (final (id, n, price, raw) in [('hearts_15', 15, '₩3,300', 3300.0), ('hearts_45', 45, '₩8,800', 8800.0), ('hearts_100', 100, '₩16,500', 16500.0)])
          ProductDetails(id: id, title: '하트 $n개', description: '대화 신청 ${n ~/ 3}번', price: price, rawPrice: raw, currencyCode: 'KRW'),
      ];
    }
    if (!await _iap.isAvailable()) return const [];
    _sub ??= _iap.purchaseStream.listen(_onPurchases, onError: (_) => onResult('결제 중 문제가 생겼어요.'));
    final res = await _iap.queryProductDetails(heartProducts);
    final list = res.productDetails.toList()..sort((a, b) => a.rawPrice.compareTo(b.rawPrice));
    return list;
  }

  Future<void> buy(ProductDetails p) async {
    if (Repo.instance.isDemo) {
      onResult('체험판에서는 실제 결제가 되지 않아요. 출시 버전에서는 스토어 결제 창이 떠요.');
      return;
    }
    await _iap.buyConsumable(purchaseParam: PurchaseParam(productDetails: p), autoConsume: false);
  }

  Future<void> _onPurchases(List<PurchaseDetails> list) async {
    for (final p in list) {
      switch (p.status) {
        case PurchaseStatus.pending:
          onResult('결제를 처리하고 있어요...');
        case PurchaseStatus.error:
          onResult('결제가 완료되지 않았어요.');
        case PurchaseStatus.canceled:
          break;
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          try {
            // iOS는 거래 id, 안드로이드는 구매 토큰을 서버로 보냅니다.
            final token = Platform.isIOS
                ? (p.purchaseID ?? '')
                : p.verificationData.serverVerificationData;
            final hearts = await Repo.instance.verifyPurchase(
              platform: Platform.isIOS ? 'ios' : 'android',
              productId: p.productID,
              token: token,
            );
            onResult('하트 $hearts개가 충전됐어요.');
          } catch (e) {
            onResult(friendlyError(e));
            continue; // 확인 실패 시 마무리하지 않아야 다음 실행 때 다시 시도됩니다.
          }
      }
      if (p.pendingCompletePurchase) await _iap.completePurchase(p);
    }
  }

  void dispose() => _sub?.cancel();
}
