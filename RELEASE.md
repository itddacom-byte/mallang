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
- [x] 신고 기록 탈퇴 후 1년 보관: 매일 새벽 4시에 `purgeOldReports` 가 지워요
- [ ] **계정 삭제 안내 페이지** `web_legal/delete-account.html` 의 [대괄호]를 채우고, 호스팅 주소(`.../delete-account`)를 Play Console > 앱 콘텐츠 > 데이터 보안 > 계정 삭제 URL 에 넣기 (Google Play 필수)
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

### "받은 관심 보기" 구독
- [ ] 가격 정하기 → `lib/config.dart` 의 `plusPriceFallback` 을 같은 값으로, `plusPriceIsTemporary = false` 로 바꾸기
  (스토어에서 상품을 불러오면 앱은 스토어 가격을 보여 줍니다. 임시 가격은 상품을 못 불러올 때만 보여요)
- [ ] 두 스토어에 **자동 갱신 구독** 상품 만들기: id `plus_monthly`, 기간 1개월
  - Google Play: 수익 창출 > 정기 결제 > 기본 요금제(월간, 자동 갱신) 추가 후 활성화
  - App Store Connect: 구독 그룹(예: "받은 관심 보기") 안에 만들기, 심사용 스크린샷과 설명 필요
- [ ] 이용약관 제7조의2의 가격, 하루 관심 수 [30] 을 실제 값으로 채우기
- [ ] **갱신·환불 알림 연결 (출시 전 필수)**: 코드는 들어 있어요 (`onPlayNotification`, `appleNotifications`). 콘솔에서 연결만 하세요.
  - Google Play: Google Cloud 콘솔에서 Pub/Sub 주제 `play-billing` 을 만들고, `google-play-developer-notifications@system.gserviceaccount.com` 에 그 주제의 **게시자** 권한을 줘요. Play Console > 수익 창출 설정 > 실시간 개발자 알림에 `projects/<프로젝트 id>/topics/play-billing` 을 넣고 "테스트 알림 보내기"
  - Apple: App Store Connect > 앱 > 앱 정보 > App Store 서버 알림에 **버전 2**로, 운영·샌드박스 주소 모두 `https://asia-northeast3-<프로젝트 id>.cloudfunctions.net/appleNotifications` 넣기
  - 자동 갱신되면 만료일이 늘어나고, 환불되면 구독은 바로 끝나고 하트는 남은 만큼 회수돼요
- [ ] iOS 심사: 구독 화면에 가격·기간·자동 갱신 안내·이용약관·개인정보처리방침 링크·구매 복원 버튼이 있어야 해요 (이미 들어가 있음)
- [ ] `firebase deploy --only firestore:indexes` (탈퇴할 때 보낸 관심을 지우는 색인)

## 4-1. 아는 사람 피하기 · 캡처 방지
- [ ] Firebase 콘솔 > Authentication > 로그인 방법에서 **전화** 사용 설정
  - Android: 앱 서명 SHA-1·SHA-256 을 Firebase 프로젝트에 등록 (Play 앱 서명 키 포함), Play Integrity API 사용 설정
  - iOS: APNs 인증 키 업로드, Info.plist 에 REVERSED_CLIENT_ID URL 스킴 추가
  - 문자 요금이 나와요 (Blaze 요금제). 남용을 막으려면 App Check 도 켜 두세요
- [ ] 번호 해시용 비밀 값 정하기: `functions/.env` 에 `PHONE_PEPPER=<아무도 모르는 긴 문자열>` (한 번 정하면 바꾸지 마세요. 바꾸면 기존 등록이 맞지 않게 돼요)
- [ ] `firebase deploy --only firestore:indexes` (연락처 비교 색인)
- [ ] Google Play 데이터 보안 양식: 전화번호(계정 관리·기능), 연락처(앱 기능, 기기 밖으로는 해시만 전송) 신고
- [ ] App Store 개인정보 라벨: 연락처, 전화번호 (추적에 쓰지 않음)
- [ ] 캡처 방지: 안드로이드는 스크린샷·녹화가 막혀요(FLAG_SECURE). 아이폰은 스크린샷에 앱 화면이 비어 보이게 하고 캡처하면 경고를 띄워요.
  아이폰은 완전히 막을 수 없어서 사진에 보는 사람 닉네임·회원 코드 워터마크를 깔아요. 실제 기기에서 한 번씩 확인하세요.

## 4-2. 음성·영상 통화 (직접 운영)
통화는 기기끼리 WebRTC 로 바로 연결하고, 연결이 막히는 곳(회사 와이파이, 일부 LTE)에서는 직접 띄운 중계 서버(TURN)를 거쳐요.
- [ ] 중계 서버 1대 만들기: 작은 클라우드 서버(서울 지역)에 오픈소스 **coturn** 설치
  - 포트 열기: 3478 TCP/UDP, 5349 TCP(TLS), 49152-65535 UDP
  - `/etc/turnserver.conf` 핵심: `use-auth-secret`, `static-auth-secret=<긴 비밀값>`, `realm=<도메인>`, TLS 인증서(Let's Encrypt)
  - 트래픽 요금은 서버 업체 기준이에요. 중계를 거치는 통화만 트래픽이 나가요
- [ ] `functions/.env` 에 추가:
  ```
  TURN_URLS=turn:turn.<도메인>:3478,turns:turn.<도메인>:5349
  TURN_SECRET=<coturn 의 static-auth-secret 과 같은 값>
  ```
  비워 두면 중계 없이(STUN 만) 연결을 시도해요. 같은 와이파이에서는 되지만 밖에서는 안 될 수 있어요
- [ ] `firebase deploy --only firestore:indexes` (통화 중인지 확인하는 색인)
- [ ] 실제 휴대폰 두 대로 확인: 와이파이↔LTE, 음성/영상, 받기/거절/40초 무응답, 통화 중 앱 전환
- [ ] 알려진 한계: 앱이 완전히 꺼져 있으면 푸시 알림으로만 알려요 (전화 앱처럼 잠금 화면에서 울리게 하려면 CallKit·ConnectionService 연동이 추가로 필요)
- [ ] Google Play: 카메라·마이크 권한 사용 이유 확인, 데이터 보안 양식에 "오디오·영상은 수집하지 않음" 표시

## 5. 보안

- [ ] Firebase App Check 켜기: 앱 코드는 이미 Play Integrity(Android), App Attest(iOS)로 토큰을 받아요.
  1. Firebase 콘솔 > App Check 에서 두 앱을 등록 (Android 는 앱 서명 SHA-256, iOS 는 팀 id)
  2. 내부 테스트로 며칠 돌려 보고 콘솔의 "확인된 요청" 비율이 높으면 Firestore·Storage 의 **적용**을 켜기
  3. `functions/.env` 에 `ENFORCE_APP_CHECK=true` 넣고 함수 다시 배포
  - 개발용 빌드는 디버그 토큰을 써요. 실행 로그에 찍힌 토큰을 콘솔 > App Check > 디버그 토큰 관리에 넣기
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

## 6-1. 앱 서명과 빌드
- [ ] **출시 서명 키 만들기 (한 번만, 잃어버리면 안 돼요)**
  ```bash
  keytool -genkey -v -keystore ~/cheotdaum-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
  ```
  `android/key.properties` 파일을 만들어 적기 (git 에 올라가지 않아요):
  ```
  storeFile=/Users/<이름>/cheotdaum-upload.jks
  storePassword=<비밀번호>
  keyAlias=upload
  keyPassword=<비밀번호>
  ```
  키 파일과 비밀번호는 안전한 곳에 따로 백업. Play Console 에서는 "Play 앱 서명"을 쓰고, 이 키는 업로드 키가 돼요
- [ ] Play 앱 서명 키와 업로드 키의 SHA-1·SHA-256 을 Firebase 프로젝트 설정 > Android 앱에 등록 (전화 로그인, App Check 에 필요)
- [ ] `flutter build appbundle` → `build/app/outputs/bundle/release/app-release.aab` 를 Play Console 내부 테스트에 올리기
- 참고: 2026-12-29 에 서버에서 출시용 APK 빌드가 끝까지 되는 것을 확인했어요 (Firebase 연결 전이라 실행은 못 해 봄)
- [ ] iOS: Mac 에서 `cd ios && pod install` 후 Xcode 로 Archive. 최소 iOS 15. 통화가 앱 전환 중에도 이어지도록 Background Modes 에 Audio 를 넣어 두었어요 (심사 메모에 "음성·영상 통화" 라고 적기)
- [ ] iOS 개인정보 매니페스트(PrivacyInfo.xcprivacy): Xcode > New File > App Privacy 로 만들고 추적 안 함, UserDefaults 사용 이유 CA92.1 선택

## 7. 출시 직전 확인

- [ ] 실제 기기 두 대로 가입 → 프로필 → 신청 → 수락 → 채팅 → 신고 → 탈퇴 전체 흐름
- [ ] 푸시 알림이 앱을 닫은 상태에서도 오는지
- [ ] 48시간 만료 환불이 실제로 도는지 (Cloud Scheduler 에 `expireRequests` 작업이 보이는지)
- [ ] Android: `flutter build appbundle` / iOS: Xcode Archive 후 내부 테스트(TestFlight, 내부 테스트 트랙)
