/// 출시 전에 반드시 실제 값으로 바꾸세요.
class AppConfig {
  static const appName = '첫닿음';

  /// 서비스 이용약관과 개인정보처리방침 웹페이지 주소 (스토어 심사 필수)
  /// `firebase deploy --only hosting` 으로 web_legal 폴더를 올린 뒤 주소를 바꾸세요.
  static const termsUrl = 'https://YOUR-PROJECT-ID.web.app/terms';
  static const privacyUrl = 'https://YOUR-PROJECT-ID.web.app/privacy';

  /// 가까운 사람 거리 표시를 쓸지 (false 로 바꾸면 위치 관련 화면이 모두 사라집니다)
  static const useLocation = true;

  /// 위치기반서비스 이용약관 주소
  static const locationTermsUrl = 'https://YOUR-PROJECT-ID.web.app/location';

  /// 고객 문의 이메일 (스토어 심사에서 연락처를 요구합니다)
  static const supportEmail = 'support@example.com';

  /// 사업자 정보 (전자상거래법상 앱 안에 표시해야 합니다). 사업자등록증·통신판매업 신고증과 같게 채우세요.
  static const businessInfo = [
    '상호: [상호]',
    '대표자: [대표자 이름]',
    '사업자등록번호: [000-00-00000]',
    '통신판매업 신고번호: [제0000-서울00-0000호]',
    '주소: [사업장 주소]',
    '전화: [전화번호]',
  ];

  /// Cloud Functions 지역 (functions/src/core.ts 의 REGION 과 같아야 합니다)
  static const functionsRegion = 'asia-northeast3';

  /// "나에게 관심 있는 사람 보기" 구독 (스토어 콘솔에 같은 id로 '자동 갱신 구독' 상품을 만드세요.
  /// functions/src/interest.ts 의 PLUS_PRODUCTS 와 같아야 합니다)
  static const plusProductId = 'plus_monthly';

  /// 가격이 정해지기 전까지 화면에 보여 줄 임시 가격. 실제 앱에서는 스토어에 등록한 가격이 대신 표시됩니다.
  static const plusPriceFallback = '월 9,900원';
  static const plusPriceIsTemporary = true;

  /// 구독 관리(해지) 페이지
  static const androidPackage = 'com.cheotdaum.app';
  static const manageSubsAndroid =
      'https://play.google.com/store/account/subscriptions?sku=$plusProductId&package=$androidPackage';
  static const manageSubsIos = 'https://apps.apple.com/account/subscriptions';

  /// functions/src/core.ts 와 같은 값이어야 합니다.
  static const requestCost = 3;
  static const dailyLimit = 5;
  static const expireHours = 48;
}
