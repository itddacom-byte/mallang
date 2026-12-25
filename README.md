# 첫닿음: 채팅 소개팅 앱

**보고, 한마디 건네고, 답은 꼭 받는 소개팅.** 사진과 소개글을 보고 마음에 들면 상대의 "첫 질문"에 한마디로 답하며 대화를 신청합니다. 상대가 거절하거나 48시간 안에 답이 없으면 신청에 쓴 하트를 돌려줍니다.

Flutter(안드로이드·iOS) + Firebase(인증, Firestore, Storage, Cloud Functions, 푸시) 로 만들었습니다.

## 기능

| 영역 | 내용 |
| --- | --- |
| 가입 | 이메일 가입·로그인, 비밀번호 재설정, 약관·개인정보 동의, 만 19세 이상 확인 |
| 프로필 | 사진 최대 6장, 닉네임, 나이, 지역, 하는 일, 소개글, 관심사, 첫 질문 |
| 둘러보기 | 사진 넘겨보기, 인증 배지, 응답률, 소개글 |
| 관심 표시 | 둘러보기의 ♡ 버튼, 무료, 하루 30회. 기록은 서버만 읽고 씀 |
| 받은 관심 보기 (구독) | 받은 관심 탭: 구독 전엔 숫자와 흐린 자리만, 구독 중이면 누가 보냈는지 보고 바로 한마디. 월 정기결제 `plus_monthly` (임시 가격 월 9,900원), 서버가 스토어에 만료일 확인 |
| 아는 사람 피하기 | 전화번호 인증 후 연락처에서 고른 사람과 서로 안 보이게 (둘러보기·신청·관심 모두). 번호는 기기에서 SHA-256, 서버에서 한 번 더 비밀 키로 바꿔 저장. 몇 명이 회원인지는 알려 주지 않음 |
| 캡처 방지 | 안드로이드 캡처·녹화 차단, 아이폰 캡처 화면 가림·경고, 모든 프로필 사진에 보는 사람 닉네임·회원 코드 워터마크 |
| 음성·영상 통화 | 대화를 수락한 사이에서만, 채팅방 오른쪽 위 버튼. WebRTC 로 기기끼리 연결, 신호는 Firestore `calls`, 중계는 직접 운영하는 coturn (TURN_URLS/TURN_SECRET). 40초 무응답이면 끊고, 끝나면 채팅에 통화 기록 |
| 둘러보기 편의 | 접속 중·오늘 접속 표시, 방금 넘긴 사람 되돌리기, 나이·거리·인증 필터, 구독 중이면 '나를 찜한 회원' 표시 |
| 대화 신청 | 첫 질문에 5자 이상 답 필수, 하트 3개, 하루 5회 |
| 환불 | 거절 또는 48시간 무응답 시 하트 자동 환불 (30분마다 서버가 확인) |
| 채팅 | 실시간 채팅 (무료), 대화·받은 신청·보낸 신청 탭 |
| 거리 표시 | 위치를 켠 사람끼리 대략적인 거리(예: 3km)를 보여주고 가까운 순으로 소개. 좌표는 약 1km 단위로 줄여 저장하고 서버만 읽음 (`AppConfig.useLocation` 으로 끄기) |
| 응답률 | 받은 신청 중 48시간 안에 수락·거절한 비율, 서버가 계산 |
| 인증 셀카 | 앱 카메라로만 촬영, 운영자가 승인하면 배지 |
| 안전 | 신고 즉시 서로 차단, 3명에게 신고되면 자동 숨김 |
| 결제 | 하트 인앱 결제, 서버가 구글·애플에 직접 확인 후 지급 (중복 지급 방지) |
| 알림 | 새 신청, 수락, 새 메시지, 인증 결과 푸시 |
| 탈퇴 | 앱 안에서 회원 탈퇴 (사진·프로필·대화·하트 삭제) |

하트, 신청, 수락·거절, 만료, 응답률, 인증 배지처럼 조작되면 안 되는 값은 모두 서버(Cloud Functions)만 바꿀 수 있고, 보안 규칙이 앱의 직접 수정을 막습니다.

## 폴더 구조

```
lib/
  main.dart                 시작, 테마, 로그인 → 약관 → 프로필 → 홈 순서 안내
  config.dart               약관 주소, 고객센터 이메일 등 출시 전 바꿀 값
  data/                     데이터 형태(models)와 Firebase 접근(repo)
  services/                 푸시 알림, 인앱 결제
  screens/                  화면들
functions/src/              서버 함수 (TypeScript)
  requests.ts               대화 신청, 수락·거절, 48시간 만료·환불
  triggers.ts               가입 하트, 메시지 미리보기, 푸시, 신고 처리, 인증 배지
  account.ts                차단, 회원 탈퇴
  purchases.ts              인앱 결제 확인
firestore.rules, storage.rules   보안 규칙
tests/e2e.test.mjs          에뮬레이터 종합 테스트 (35개)
RELEASE.md                  스토어 출시 체크리스트
```

## 개발 환경 준비

- Flutter 3.50 이상, Node.js 22, Java 25 이상(에뮬레이터용)
- Android Studio, Xcode(Mac)
- `npm install -g firebase-tools` 와 `dart pub global activate flutterfire_cli`

## Firebase 연결

1. [Firebase 콘솔](https://console.firebase.google.com)에서 프로젝트를 만들고 **Blaze(종량제) 요금제**로 바꿉니다. Cloud Functions와 예약 작업에 필요합니다.
2. Authentication에서 **이메일/비밀번호**를 켭니다.
3. Firestore(지역 `asia-northeast3` 서울)와 Storage를 만듭니다.
4. 이 폴더에서:
   ```bash
   firebase login
   firebase use --add            # 만든 프로젝트 선택
   flutterfire configure         # lib/firebase_options.dart 생성
   cd functions && npm install && cd ..
   firebase deploy               # 보안 규칙, 인덱스, 서버 함수 한 번에 배포
   ```
5. `flutter run` 으로 실행합니다.

## 테스트

```bash
flutter analyze && flutter test                 # 앱 코드 검사
cd functions && npm run build && npm test       # 서버 단위 테스트
cd ../tests && npm install && npm test          # 에뮬레이터 종합 테스트
```

## 운영자 할 일

- **인증 셀카 심사**: Firestore `verifications` 에서 `status: pending` 문서를 열고, Storage `selfies/` 사진과 프로필 사진을 비교해 `approved` 또는 `rejected` 로 바꿉니다.
- **신고 확인**: `reports` 컬렉션과 `moderation/{uid}`(신고한 사람 목록)를 봅니다. 숨김을 풀려면 `users/{uid}.active` 를 `true` 로 바꿉니다.
- **하트 지급 내역**: `private/{uid}/ledger` 에 모든 증감 기록이 남습니다.

스토어 출시 전 할 일은 [RELEASE.md](RELEASE.md) 를 보세요.

## 웹 체험판

서버 없이 가짜 회원 데이터로 실제 화면을 눌러 보는 버전입니다. 앱 코드는 그대로 쓰고, 데이터만 `lib/demo/demo_repo.dart` 가 메모리에서 흉내 냅니다.

```bash
tool/build_demo.sh        # build/web 에 만들어짐
```

예시 그림과 한글 글꼴은 `web/assets/demo/` 에 있어 휴대폰 앱 번들에는 들어가지 않습니다.
