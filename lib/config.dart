/// 출시 전에 반드시 실제 값으로 바꾸세요.
class AppConfig {
  static const appName = '첫닿음';

  /// 서비스 이용약관과 개인정보처리방침 웹페이지 주소 (스토어 심사 필수)
  /// `firebase deploy --only hosting` 으로 web_legal 폴더를 올린 뒤 주소를 바꾸세요.
  static const termsUrl = 'https://YOUR-PROJECT-ID.web.app/terms';
  static const privacyUrl = 'https://YOUR-PROJECT-ID.web.app/privacy';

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

  /// functions/src/core.ts 와 같은 값이어야 합니다.
  static const requestCost = 3;
  static const dailyLimit = 5;
  static const expireHours = 48;
}
