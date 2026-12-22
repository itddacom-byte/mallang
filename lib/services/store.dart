import 'dart:async';
import 'dart:io';

import 'package:in_app_purchase/in_app_purchase.dart';

import '../config.dart';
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

  /// "나에게 관심 있는 사람 보기" 구독 상품. 스토어에서 못 불러오면 null (화면은 임시 가격으로 보여 줍니다)
  Future<ProductDetails?> loadPlus() async {
    if (Repo.instance.isDemo || !await _iap.isAvailable()) return null;
    _sub ??= _iap.purchaseStream.listen(_onPurchases, onError: (_) => onResult('결제 중 문제가 생겼어요.'));
    final res = await _iap.queryProductDetails({AppConfig.plusProductId});
    return res.productDetails.isEmpty ? null : res.productDetails.first;
  }

  Future<void> subscribe(ProductDetails? p) async {
    if (Repo.instance.isDemo) {
      await Repo.instance.verifySubscription(platform: 'demo', productId: AppConfig.plusProductId, token: 'demo');
      onResult('체험판이라 결제 없이 구독을 켰어요. 출시 버전에서는 스토어 결제 창이 떠요.');
      return;
    }
    if (p == null) {
      onResult('지금은 구독 상품을 불러올 수 없어요. 잠시 후 다시 시도해 주세요.');
      return;
    }
    await _iap.buyNonConsumable(purchaseParam: PurchaseParam(productDetails: p));
  }

  /// 다른 휴대폰에서 산 구독을 이 계정에 다시 연결합니다 (iOS 심사 필수 버튼).
  Future<void> restore() async {
    if (Repo.instance.isDemo) {
      onResult('체험판에서는 복원할 구매가 없어요.');
      return;
    }
    _sub ??= _iap.purchaseStream.listen(_onPurchases, onError: (_) => onResult('결제 중 문제가 생겼어요.'));
    await _iap.restorePurchases();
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
            final platform = Platform.isIOS ? 'ios' : 'android';
            if (p.productID == AppConfig.plusProductId) {
              await Repo.instance.verifySubscription(platform: platform, productId: p.productID, token: token);
              onResult('구독이 시작됐어요. 나에게 관심 있는 사람을 볼 수 있어요.');
              if (p.pendingCompletePurchase) await _iap.completePurchase(p);
              continue;
            }
            final hearts = await Repo.instance.verifyPurchase(
              platform: platform,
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
