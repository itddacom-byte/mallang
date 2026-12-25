import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:material_ui/material_ui.dart';

import '../config.dart';
import '../data/models.dart';
import '../data/phone.dart';
import '../data/repo.dart';
import '../main.dart' show messengerKey;

/// 웹 체험판용 가짜 저장소. 서버 없이 메모리 안에서만 동작합니다.
/// 실제 앱(lib/main.dart)에서는 쓰이지 않습니다.
class DemoRepo extends Repo {
  DemoRepo() : super.base() {
    _seed();
  }

  @override
  bool get isDemo => true;

  @override
  String get uid => 'me';

  final _changes = StreamController<void>.broadcast();
  void _notify() => _changes.add(null);

  Stream<T> _watch<T>(T Function() read) async* {
    yield read();
    await for (final _ in _changes.stream) {
      yield read();
    }
  }

  late Profile _me;
  int _hearts = 9;
  int _usedToday = 0;
  String? _verification;
  final _people = <String, Profile>{};
  final _matches = <String, Match>{};
  final _messages = <String, List<Message>>{};
  final _blocked = <String>{};
  int _seq = 0;

  void _seed() {
    _me = Profile(
      uid: 'me',
      nick: '준',
      age: 31,
      gender: 'm',
      lookingFor: 'f',
      area: '서울 성동구',
      job: '회사원',
      intro: '주말엔 성수동 카페를 돌아다니고, 저녁엔 러닝을 해요. 대화가 잘 통하는 사람을 만나고 싶어요.',
      question: '요즘 제일 자주 듣는 노래는 뭐예요?',
      photos: const ['demo/me_1.jpg', 'demo/me_2.jpg'],
      tags: const ['러닝', '카페', '영화'],
    );
    final list = [
      (
        'f1',
        '하린',
        29,
        '서울 마포구',
        '출판 편집자',
        '책 냄새 나는 곳을 좋아해요. 망원동 작은 서점에서 자주 시간을 보내요. 조용히 이야기 나누는 걸 좋아해요.',
        '최근에 읽고 오래 기억에 남은 문장이 있어요?',
        ['책', '산책', '전시'],
        true,
        96,
        3,
      ),
      (
        'f2',
        '서윤',
        27,
        '서울 강남구',
        '간호사',
        '쉬는 날엔 바다를 보러 훌쩍 떠나요. 맛있는 거 먹는 걸 좋아하고 잘 웃어요.',
        '혼자 여행 가 본 곳 중에 제일 좋았던 곳은요?',
        ['여행', '바다', '맛집'],
        true,
        88,
        2,
      ),
      (
        'f3',
        '지우',
        31,
        '경기 성남시',
        'UX 디자이너',
        '주말엔 한강에서 자전거를 타요. 새로운 동네 구경하는 걸 좋아해요.',
        '요즘 빠져 있는 취미가 있다면?',
        ['자전거', '디자인', '사진'],
        false,
        100,
        2,
      ),
      (
        'f4',
        '민서',
        28,
        '서울 종로구',
        '대학원생',
        '고양이 두 마리랑 살아요. 비 오는 날 창가에서 책 읽는 게 행복이에요.',
        '강아지파예요, 고양이파예요? 이유도요!',
        ['고양이', '독서', '재즈'],
        true,
        74,
        2,
      ),
      (
        'f5',
        '예린',
        30,
        '서울 용산구',
        '마케터',
        '퇴근하고 필라테스, 주말엔 캠핑. 바쁘게 사는 걸 좋아하지만 여유도 좋아해요.',
        '완벽한 일요일 하루를 보낸다면 어떻게 보낼래요?',
        ['캠핑', '필라테스', '와인'],
        false,
        92,
        3,
      ),
      (
        'f6',
        '수아',
        26,
        '인천 연수구',
        '초등 교사',
        '아이들이랑 지내서 그런지 웃음이 많아요. 바닷가 산책을 좋아해요.',
        '어릴 때 꿈은 뭐였어요?',
        ['산책', '요리', '드라마'],
        true,
        100,
        2,
      ),
      (
        'f7',
        '다은',
        32,
        '서울 송파구',
        '회계사',
        '석촌호수 러닝 크루에서 뛰어요. 같이 운동할 수 있는 사람이면 좋겠어요.',
        '하루 중 가장 좋아하는 시간대는 언제예요?',
        ['러닝', '등산', '베이킹'],
        false,
        81,
        2,
      ),
      (
        'f8',
        '채원',
        29,
        '서울 성동구',
        '바리스타',
        '성수동에서 커피를 내려요. 좋은 원두 이야기라면 밤새 할 수 있어요.',
        '커피 어떻게 마셔요? 아니면 커피 말고 최애 음료는?',
        ['커피', '빈티지', '음악'],
        true,
        98,
        2,
      ),
    ];
    list.addAll([
      (
        'm1',
        '도윤',
        32,
        '서울 마포구',
        '개발자',
        '퇴근하면 동네 서점이나 보드게임 카페에 가요. 이야기 들어 주는 걸 좋아해요.',
        '요즘 가장 많이 웃었던 순간은 언제예요?',
        ['보드게임', '책', '요리'],
        true,
        94,
        2,
      ),
      (
        'm2',
        '시우',
        30,
        '경기 고양시',
        '물리치료사',
        '주말엔 호수공원에서 자전거를 타요. 건강하게 사는 게 목표예요.',
        '여행 가면 꼭 하는 나만의 습관이 있어요?',
        ['자전거', '여행', '사진'],
        false,
        89,
        2,
      ),
      (
        'm3',
        '현우',
        31,
        '서울 성동구',
        '바리스타',
        '성수동에서 커피를 내려요. 좋은 원두 이야기라면 밤새 할 수 있어요.',
        '커피 어떻게 마셔요? 아니면 커피 말고 최애 음료는?',
        ['커피', '음악', '러닝'],
        true,
        97,
        2,
      ),
      (
        'm4',
        '지호',
        29,
        '서울 관악구',
        '대학원생',
        '고양이 한 마리랑 살아요. 비 오는 날 재즈 들으면서 책 읽는 걸 좋아해요.',
        '강아지파예요, 고양이파예요? 이유도요!',
        ['고양이', '재즈', '독서'],
        true,
        76,
        2,
      ),
    ]);
    for (final (id, nick, age, area, job, intro, q, tags, ver, rate, n) in list) {
      final male = id.startsWith('m');
      _people[id] = Profile(
        uid: id,
        nick: nick,
        age: age,
        gender: male ? 'm' : 'f',
        lookingFor: male ? 'f' : 'm',
        area: area,
        job: job,
        intro: intro,
        question: q,
        photos: [for (var i = 1; i <= n; i++) 'demo/${id}_$i.jpg'],
        tags: tags,
        verified: ver,
        responseRate: rate,
        lastActive: DateTime.now().subtract(Duration(minutes: _activeAgo[id] ?? 60 * 24 * 5)),
      );
    }
  }

  /// 체험판: 사람마다 마지막 접속 (분 전)
  static const _activeAgo = {'f1': 2, 'f2': 3, 'f3': 90, 'f5': 300, 'f7': 5, 'f8': 1, 'm1': 4, 'm2': 200, 'm4': 1};

  @override
  Future<void> touchActive() async {}

  /// 프로필을 처음 만들면, 만나고 싶은 성별에 맞춰 예시 대화·신청을 채웁니다.
  void _seedMatches(String lookingFor) {
    final f = lookingFor == 'f';
    final (chat, recv1, recv2, old) = f ? ('f8', 'f6', 'f3', 'f4') : ('m3', 'm1', 'm2', 'm4');
    final now = DateTime.now();
    _messages[chat] = [
      _msg('me', '라떼에 시럽 없이요! 원두는 산미 있는 걸 좋아해요 :)', now.subtract(const Duration(hours: 3))),
      _msg(chat, '오 산미파시군요! 가게에 에티오피아 원두 들어왔는데 딱이에요', now.subtract(const Duration(hours: 2))),
      _msg('me', '성수동 어디쯤이에요? 주말에 산책하다 들르면 되겠네요', now.subtract(const Duration(minutes: 20))),
      _msg(chat, '서울숲 근처예요. 오시면 시원한 거 추천해 드릴게요!', now.subtract(const Duration(minutes: 12))),
    ];
    final last = _messages[chat]!.last;
    _matches[chat] = Match(
      id: chat,
      users: ['me', chat],
      requester: 'me',
      status: MatchStatus.active,
      lastText: last.text,
      lastSender: last.sender,
      lastAt: last.sentAt,
    );
    // 받은 신청: 내 첫 질문에 대한 답
    _addMatch(
      recv1,
      requester: recv1,
      status: MatchStatus.pending,
      at: now.subtract(const Duration(hours: 5)),
      text: '좋은 질문이에요! 저는 요즘 퇴근하고 산책하는 시간이 제일 좋아요. 프로필 보고 이야기 나눠 보고 싶었어요.',
    );
    _addMatch(
      recv2,
      requester: recv2,
      status: MatchStatus.pending,
      at: now.subtract(const Duration(hours: 20)),
      text: '음 고민하다가 답해요. 주말마다 새로운 동네 구경 다니는 게 요즘 제일 재밌어요.',
    );
    // 보낸 신청 (답이 없어 환불된 것)
    _addMatch(
      old,
      requester: 'me',
      status: MatchStatus.expired,
      at: now.subtract(const Duration(days: 2)),
      text: '저는 강아지파예요! 산책을 같이 할 수 있어서요. 고양이 이름이 궁금해요',
    );
  }

  Message _msg(String sender, String text, DateTime at) =>
      Message(id: 'm${_seq++}', sender: sender, text: text, sentAt: at);

  void _addMatch(
    String other, {
    required String requester,
    required MatchStatus status,
    required DateTime at,
    String? text,
  }) {
    final m = Match(
      id: other,
      users: ['me', other],
      requester: requester,
      status: status,
      lastText: text ?? '',
      lastSender: requester,
      lastAt: at,
      expiresAt: status == MatchStatus.pending ? at.add(const Duration(hours: AppConfig.expireHours)) : null,
    );
    _matches[other] = m;
    if (text != null) _messages[other] = [_msg(requester, text, at)];
  }

  void _update(String id, {MatchStatus? status, String? lastText, String? lastSender}) {
    final o = _matches[id]!;
    _matches[id] = Match(
      id: o.id,
      users: o.users,
      requester: o.requester,
      status: status ?? o.status,
      lastText: lastText ?? o.lastText,
      lastSender: lastSender ?? o.lastSender,
      lastAt: lastText != null ? DateTime.now() : o.lastAt,
      expiresAt: (status ?? o.status) == MatchStatus.pending ? o.expiresAt : null,
    );
  }

  void _say(String matchId, String sender, String text) {
    (_messages[matchId] ??= []).add(_msg(sender, text, DateTime.now()));
    _update(matchId, lastText: text, lastSender: sender);
    _notify();
  }

  // ---------- 내 정보 ----------

  @override
  Stream<Profile?> myProfile() => _watch(() => _hasProfile ? _me : null);

  @override
  Stream<Wallet> wallet() =>
      _watch(() => Wallet(
            hearts: _hearts,
            usedToday: _usedToday,
            consented: _consented,
            locationOn: _locationOn,
            plusUntil: _plusUntil,
            phoneVerified: _phoneVerified,
            avoidCount: _avoidCount,
          ));

  @override
  Future<void> saveConsents({required bool marketing}) async {
    _consented = true;
    _notify();
  }

  @override
  Future<void> saveFcmToken(String token) async {}

  @override
  Future<void> signOut() async {
    _signedIn = false;
    _notify();
  }

  // ---------- 가입·로그인 (체험판: 아무 이메일이나 통과) ----------

  bool _signedIn = false, _consented = false, _hasProfile = false;

  @override
  Stream<String?> authState() => _watch(() => _signedIn ? 'me' : null);

  void _checkForm(String email, String password) {
    if (!email.contains('@')) throw const DemoNotice('이메일 형식을 확인해 주세요.');
    if (password.length < 6) throw const DemoNotice('비밀번호는 6자 이상이어야 해요.');
  }

  @override
  Future<void> signUp(String email, String password) async {
    _checkForm(email, password);
    await Future.delayed(const Duration(milliseconds: 400));
    _signedIn = true;
    _notify();
  }

  @override
  Future<void> signIn(String email, String password) => signUp(email, password);

  @override
  Future<void> resetPassword(String email) async =>
      throw const DemoNotice('체험판에서는 메일이 가지 않아요. 실제 앱에서는 비밀번호 재설정 메일이 가요.');

  @override
  Future<Profile?> profile(String id) async => id == 'me' ? _me : _people[id];

  @override
  Future<void> saveProfile(Profile p, {required List<Object> photos}) async {
    _me = Profile(
      uid: 'me',
      nick: p.nick,
      age: p.age,
      gender: p.gender,
      lookingFor: p.lookingFor,
      area: p.area,
      job: p.job,
      intro: p.intro,
      question: p.question,
      photos: photos.whereType<String>().toList(),
      tags: p.tags,
      verified: _me.verified,
    );
    if (!_hasProfile) {
      _hasProfile = true;
      _seedMatches(p.lookingFor);
    }
    _notify();
  }

  final _photoCache = <String, Uint8List>{};

  /// 체험판: 갤러리에서 고른 사진을 기기 밖으로 보내지 않고 메모리에만 둡니다.
  @override
  String addPickedPhoto(Uint8List bytes) {
    final path = 'picked/${_photoCache.length}_${DateTime.now().millisecondsSinceEpoch}';
    _photoCache[path] = bytes;
    return path;
  }

  @override
  Future<Uint8List?> photo(String path) async {
    final hit = _photoCache[path];
    if (hit != null) return hit;
    // 웹에서는 build/web/assets/<path> 를 바로 받아옵니다 (web/assets/demo 폴더, 앱 번들에는 들어가지 않음)
    final data = await rootBundle.load(path);
    return _photoCache[path] = data.buffer.asUint8List();
  }

  // ---------- 위치 (체험판: 정해 둔 거리) ----------

  bool _locationOn = false;
  DateTime? _plusUntil;
  final _liked = <String>{};
  static const _fakeKm = {
    'f1': 3,
    'f2': 15,
    'f3': 1,
    'f4': 7,
    'f5': 4,
    'f6': 25,
    'f7': 9,
    'f8': 2,
    'm1': 4,
    'm2': 20,
    'm3': 2,
    'm4': 6,
  };

  @override
  Future<bool> enableLocation() async {
    await Future.delayed(const Duration(milliseconds: 400));
    _locationOn = true;
    _notify();
    showSnack('체험판이라 실제 위치 대신 예시 거리로 보여 드려요.');
    return true;
  }

  @override
  Future<void> refreshLocation() async {}

  @override
  Future<void> disableLocation() async {
    _locationOn = false;
    _notify();
  }

  @override
  Future<Map<String, int>> distances(List<String> uids) async => _locationOn
      ? {
          for (final u in uids)
            if (_fakeKm[u] != null) u: _fakeKm[u]!,
        }
      : const {};

  // ---------- 셀카 인증 ----------

  @override
  Stream<String?> verificationStatus() => _watch(() => _verification);

  @override
  Future<void> requestVerification(File? selfie) async {
    _verification = 'pending';
    _notify();
    showSnack('체험판이라 카메라 대신 바로 심사 요청을 보냈어요. 5초 뒤에 승인돼요.');
    Future.delayed(const Duration(seconds: 5), () {
      _verification = 'approved';
      _me = Profile(
        uid: 'me',
        nick: _me.nick,
        age: _me.age,
        gender: _me.gender,
        lookingFor: _me.lookingFor,
        area: _me.area,
        job: _me.job,
        intro: _me.intro,
        question: _me.question,
        photos: _me.photos,
        tags: _me.tags,
        verified: true,
      );
      _notify();
      showSnack('셀카 인증이 완료됐어요. 프로필에 인증 배지가 붙었어요.');
    });
  }

  // ---------- 둘러보기 ----------

  @override
  Future<List<Profile>> discover(Profile me) async {
    await Future.delayed(const Duration(milliseconds: 300));
    return _people.values
        .where((p) => p.gender == me.lookingFor)
        .where((p) => !_blocked.contains(p.uid) && !_avoided.contains(p.uid))
        .where((p) => _matches[p.uid] == null || _matches[p.uid]!.status == MatchStatus.expired)
        .toList();
  }

  // ---------- 대화 신청 ----------

  @override
  Future<void> sendRequest(String to, String answer) async {
    if (_usedToday >= AppConfig.dailyLimit) throw const DemoNotice('오늘 신청 횟수를 모두 썼어요.');
    if (_hearts < AppConfig.requestCost) throw const DemoNotice('하트가 부족해요.');
    _hearts -= AppConfig.requestCost;
    _usedToday++;
    _addMatch(to, requester: 'me', status: MatchStatus.pending, at: DateTime.now(), text: answer);
    _notify();
    final who = _people[to]!;
    // 체험판에서는 상대가 6초 뒤에 수락하고 먼저 인사를 건넵니다.
    Future.delayed(const Duration(seconds: 6), () {
      if (_matches[to]?.status != MatchStatus.pending) return;
      _update(to, status: MatchStatus.active);
      _say(to, to, '한마디 잘 받았어요! 답이 마음에 들어서 수락했어요 ${_replies[to.hashCode % _replies.length]}');
      showSnack('${who.nick}님이 대화를 수락했어요. 채팅 탭에서 확인해 보세요.');
    });
  }

  static const _replies = ['오늘 하루는 어땠어요?', '주말엔 주로 뭐 하면서 보내요?', '프로필 사진 분위기 좋던데 어디서 찍었어요?'];

  @override
  Future<void> respond(String matchId, {required bool accept}) async {
    if (accept) {
      _update(matchId, status: MatchStatus.active);
      _say(matchId, matchId, '수락해 줘서 고마워요! 반가워요');
    } else {
      _update(matchId, status: MatchStatus.declined);
      _notify();
    }
  }

  @override
  Stream<List<Match>> myMatches() => _watch(() {
    final l = _matches.values.toList();
    l.sort((a, b) => (b.lastAt ?? DateTime(0)).compareTo(a.lastAt ?? DateTime(0)));
    return l;
  });

  @override
  Stream<Match> match(String id) => _watch(() => _matches[id]!);

  // ---------- 채팅 ----------

  @override
  Stream<List<Message>> messages(String matchId) => _watch(() => List.of(_messages[matchId] ?? const []));

  static const _chatReplies = ['맞아요 ㅎㅎ 저도 그렇게 생각해요!', '오 그거 좋네요. 더 얘기해 주세요!', '헉 진짜요? 신기하다', '그럼 다음에 같이 가 봐요!'];
  int _replyIdx = 0;

  @override
  Future<void> send(String matchId, String text) async {
    _say(matchId, 'me', text);
    Future.delayed(const Duration(seconds: 2), () {
      if (_matches[matchId]?.status != MatchStatus.active) return;
      _say(matchId, matchId, _chatReplies[_replyIdx++ % _chatReplies.length]);
    });
  }

  // ---------- 안전 ----------

  @override
  Future<void> report(String target, String reason, {String? detail, String? matchId}) async {
    _blocked.add(target);
    if (_matches.containsKey(target)) _update(target, status: MatchStatus.blocked);
    _notify();
  }

  @override
  Future<void> block(String target) => report(target, 'block');

  @override
  Future<void> deleteAccount() async {
    // 체험판: 처음 상태로 되돌립니다.
    _signedIn = _consented = _hasProfile = _locationOn = false;
    _plusUntil = null;
    _liked.clear();
    _phoneVerified = false;
    _avoidCount = 0;
    _avoided.clear();
    _hearts = 9;
    _usedToday = 0;
    _verification = null;
    _matches.clear();
    _messages.clear();
    _blocked.clear();
    _notify();
  }

  // ---------- 아는 사람 피하기 (체험판: 문자·연락처 없이 흉내) ----------

  bool _phoneVerified = false;
  int _avoidCount = 0;
  final _avoided = <String>{};

  /// 체험판 연락처에 들어 있는 회원 (번호 → 회원 id)
  Map<String, String> get _memberNumbers =>
      _me.lookingFor == 'f' ? {'+821000000101': 'f1', '+821000000105': 'f5'} : {'+821000000201': 'm4'};

  @override
  List<PhoneContact> demoContacts() {
    showSnack('체험판이라 내 휴대폰 연락처 대신 예시 연락처를 보여 드려요.');
    final members = _memberNumbers.entries
        .map((e) => PhoneContact(name: '${_people[e.value]!.nick} (대학 동기)', numbers: [e.key]))
        .toList();
    const others = ['엄마', '아빠', '김민준 팀장', '이수진', '박지훈 (헬스장)', '최유나', '정태윤', '한소희 (회사)', '오세훈', '윤아름'];
    return [
      ...members,
      for (var i = 0; i < others.length; i++) PhoneContact(name: others[i], numbers: ['+82100000${(300 + i).toString()}']),
    ]..sort((a, b) => a.name.compareTo(b.name));
  }

  @override
  Future<String> sendPhoneCode(String e164) async {
    await Future.delayed(const Duration(milliseconds: 400));
    showSnack('체험판이라 문자가 가지 않아요. 아무 숫자 6자리를 넣어 주세요.');
    return 'demo';
  }

  @override
  Future<void> confirmPhoneCode(String verificationId, String code) async {
    if (!RegExp(r'^[0-9]{6}$').hasMatch(code)) throw const DemoNotice('숫자 6자리를 넣어 주세요.');
    _phoneVerified = true;
    _notify();
  }

  @override
  Future<void> setAvoidContacts(List<String> e164s) async {
    await Future.delayed(const Duration(milliseconds: 500));
    _avoidCount = e164s.toSet().length;
    _avoided
      ..clear()
      ..addAll([for (final n in e164s) ?_memberNumbers[n]]);
    _notify();
  }

  // ---------- 통화 (체험판) ----------

  @override
  Future<void> demoCallEnded(String matchId, {required bool video, required int seconds, required bool answered}) async {
    final kind = video ? '영상 통화' : '음성 통화';
    _say(matchId, 'me', answered ? '📞 $kind · ${seconds ~/ 60}분 ${seconds % 60}초' : '📞 $kind · 취소됨');
  }

  @override
  Stream<List<CallInfo>> incomingCalls() => const Stream.empty();

  // ---------- 관심 표시 · 구독 ----------

  @override
  Future<void> markInterest(String target) async => _liked.add(target);

  @override
  Future<Interested> interestedInMe() async {
    await Future.delayed(const Duration(milliseconds: 250));
    if (!_hasProfile) return const Interested(count: 0, plus: false);
    // 체험판: 아직 대화하지 않은 몇 명이 나에게 관심을 보낸 것으로 보여 줍니다.
    final ids = (_me.lookingFor == 'f' ? ['f2', 'f5', 'f7'] : ['m4', 'm1']).where((id) => !_blocked.contains(id) && !_avoided.contains(id)).toList();
    final plus = _plusUntil != null && _plusUntil!.isAfter(DateTime.now());
    return Interested(count: ids.length, plus: plus, uids: plus ? ids : const []);
  }

  @override
  Future<void> verifySubscription({required String platform, required String productId, required String token}) async {
    _plusUntil = DateTime.now().add(const Duration(days: 30));
    _notify();
  }

  @override
  Future<int> verifyPurchase({required String platform, required String productId, required String token}) async =>
      throw const DemoNotice('체험판에서는 결제가 되지 않아요.');
}

/// 체험판 안내용: 화면 아래에 짧게 띄웁니다.
void showSnack(String m) => messengerKey.currentState
  ?..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(m)));
