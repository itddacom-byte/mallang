# 스토어 출시 체크리스트

코드에 들어 있지 않고, 계정·서류·콘솔 설정이 필요한 일들입니다. 위에서부터 순서대로 진행하세요.

## 1. 계정과 사업자

**개인사업자로 작게 시작합니다.** 회원이 늘면 법인 전환을 검토합니다.

- [ ] 사업자등록 (홈택스, 개인사업자) → 통신판매업 신고 (정부24, 하트 판매에 필요)
- [ ] 사업자 정보를 `lib/config.dart` 의 `businessInfo` 에 채우기 (상호, 대표자, 사업자등록번호, 통신판매업 신고번호, 주소, 전화). 앱의 내 정보 화면 맨 아래에 표시됨. 전자상거래법상 표시 의무
- [ ] **Google Play**: D-U-N-S 번호 발급(무료, 1~2주) 후 **조직** 계정으로 등록 (1회 25달러). 개인사업자도 조직 계정 가능하고, 조직 계정이면 "테스터 12명 14일 비공개 테스트" 조건이 없음. 개인 계정은 나중에 조직으로 바꿀 수 없음
- [ ] **Apple**: 조직 계정은 법인만 가능하므로 **개인** 계정으로 가입 (연 99달러). App Store 판매자 이름이 대표자 실명으로 표시됨. 법인 전환 후 조직 계정으로 앱 이전 가능
- [ ] 두 스토어에 판매자 정보·정산 계좌·세금 정보 등록
- [ ] 회원이 늘면: 개인정보 배상책임보험 가입, 법인 전환 검토
- [x] 앱 고유 id: `com.cheotdaum.app` (스토어에 올린 뒤에는 못 바꿈). 바꾸려면 Android `applicationId`, iOS Bundle Identifier, `functions/.env` 의 값을 함께 바꾸고 `flutterfire configure` 를 다시 실행

## 2. 법률 문서 (스토어 심사 필수)

- [ ] `web_legal/terms.html`, `web_legal/privacy.html` 초안의 [대괄호] 부분(회사명, 시행일, 사업자 정보, 책임자)을 채우고 **법률 전문가 검토** 받기
- [ ] `firebase deploy --only hosting` 으로 약관 페이지를 올리고, 나온 주소로 `lib/config.dart` 의 `termsUrl`, `privacyUrl` 바꾸기 (스토어 등록 정보에도 같은 주소 입력)
- [ ] 개인정보처리방침에 적은 '신고 기록 탈퇴 후 1년 보관'을 지키도록, 1년 지난 신고 기록을 지우는 작업 만들기 (지금 코드는 신고 기록을 계속 보관)
- [ ] 고객센터 이메일을 `lib/config.dart` 에 넣기
- [ ] 국내 소개팅 앱 관련 규정(청소년 보호 등)을 법률 전문가와 확인
- [ ] **위치기반서비스사업 신고** (방송통신위원회, 개인사업자도 가능, 무료): "가까운 사람 거리 보기" 기능 때문에 필요. 신고 전에는 출시하지 말 것. 기능을 빼려면 `lib/config.dart` 의 `useLocation` 을 `false` 로
- [ ] `web_legal/location.html` (위치기반서비스 이용약관) 초안의 [대괄호]를 채우고 법률 검토, 위치정보관리책임자 지정
- [ ] 위치정보 이용·제공 사실 확인 자료 보관 방식 정하기 (지금은 저장된 위치만 있고 별도 기록은 없음)
- [ ] 호스팅 배포 후 `lib/config.dart` 의 `locationTermsUrl` 주소 바꾸기

## 3. 푸시 알림

- [ ] iOS: Apple Developer에서 APNs 인증 키(.p8)를 만들어 Firebase 콘솔 > 프로젝트 설정 > 클라우드 메시징에 올리기
- [ ] Xcode에서 Runner 타깃 > Signing & Capabilities 에 **Push Notifications**, **Background Modes > Remote notifications** 추가

## 4. 인앱 결제

- [ ] 두 스토어에 소모성 상품 3개 만들기: `hearts_15`, `hearts_45`, `hearts_100` (가격은 직접 정하기)
- [ ] Google Play: Play Console > 사용자 및 권한에서 Firebase 서비스 계정(`<프로젝트>@appspot.gserviceaccount.com`)에 **재무 데이터 보기, 주문 관리** 권한 주기
- [ ] Apple: App Store Connect > 사용자 및 액세스 > 통합 > **In-App Purchase 키** 생성 후
  ```bash
  firebase functions:secrets:set APPLE_KEY_ID
  firebase functions:secrets:set APPLE_ISSUER_ID
  firebase functions:secrets:set APPLE_PRIVATE_KEY   # .p8 파일 내용
  ```
- [ ] `functions/.env` 파일 만들기:
  ```
  ANDROID_PACKAGE=com.cheotdaum.app
  IOS_BUNDLE_ID=com.cheotdaum.app
  APPLE_APP_ID=<App Store Connect의 숫자 앱 id>
  APPLE_ENV=Sandbox
  ```
  출시 직전에 `APPLE_ENV=Production` 으로 바꾸고 다시 배포
- [ ] Apple 루트 인증서를 `functions/certs/` 에 넣기 (그 폴더의 README 참고)
- [ ] 샌드박스 계정(iOS), 라이선스 테스터(Android)로 실제 결제 → 하트 지급 확인

## 5. 보안

- [ ] Firebase App Check 켜기 (Android: Play Integrity, iOS: App Attest). 켠 뒤 Functions 와 Firestore 에 적용
- [ ] Firebase 콘솔 > Authentication > 설정에서 이메일 열거 보호 켜기
- [ ] Google Cloud 예산 알림 설정

## 6. 스토어 등록 정보

- [x] 앱 아이콘 (겹친 말풍선, `assets/icon/icon.svg`), 로고 (`assets/logo/`)
- [ ] 스플래시 화면
- [ ] 상표 "첫닿음" 글자 상표, 로고 상표 출원 (변리사)
- [ ] 등록 문구: [STORE_LISTING.md](STORE_LISTING.md)
- [ ] 스크린샷 (iPhone 6.9인치, Android 휴대폰)
- [ ] 연령 등급: 두 스토어 모두 데이팅 앱은 성인 등급으로 설문 응답
- [ ] Google Play **데이터 보안** 양식, App Store **개인정보 라벨** 작성 (2번의 수집 항목과 같게, 대략적인 위치 포함)
- [ ] App Store 심사용 데모 계정 2개 준비해 심사 메모에 적기 (대화 신청·채팅을 해 볼 수 있게)
- [ ] 심사 메모에 신고·차단 위치(채팅 화면 오른쪽 위 메뉴)와 운영자 신고 처리 방식(24시간 안 검토) 적기

## 7. 출시 직전 확인

- [ ] 실제 기기 두 대로 가입 → 프로필 → 신청 → 수락 → 채팅 → 신고 → 탈퇴 전체 흐름
- [ ] 푸시 알림이 앱을 닫은 상태에서도 오는지
- [ ] 48시간 만료 환불이 실제로 도는지 (Cloud Scheduler 에 `expireRequests` 작업이 보이는지)
- [ ] Android: `flutter build appbundle` / iOS: Xcode Archive 후 내부 테스트(TestFlight, 내부 테스트 트랙)
