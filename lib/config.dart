/// 출시 전에 반드시 실제 값으로 바꾸세요.
class AppConfig {
  static const appName = '첫닿음';

  /// 서비스 이용약관과 개인정보처리방침 웹페이지 주소 (스토어 심사 필수)
  /// `firebase deploy --only hosting` 으로 web_legal 폴더를 올린 뒤 주소를 바꾸세요.
  static const termsUrl = 'https://YOUR-PROJECT-ID.web.app/terms';
  static const privacyUrl = 'https://YOUR-PROJECT-ID.web.app/privacy';

  /// 고객 문의 이메일 (스토어 심사에서 연락처를 요구합니다)
  static const supportEmail = 'support@example.com';

  /// Cloud Functions 지역 (functions/src/core.ts 의 REGION 과 같아야 합니다)
  static const functionsRegion = 'asia-northeast3';

  /// functions/src/core.ts 와 같은 값이어야 합니다.
  static const requestCost = 3;
  static const dailyLimit = 5;
  static const expireHours = 48;
}
