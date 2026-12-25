import 'package:cloud_firestore/cloud_firestore.dart';

class Profile {
  Profile({
    required this.uid,
    required this.nick,
    required this.age,
    required this.gender,
    required this.lookingFor,
    required this.area,
    required this.job,
    required this.intro,
    required this.question,
    required this.photos,
    this.tags = const [],
    this.verified = false,
    this.responseRate = 100,
    this.active = true,
    this.lastActive,
  });

  final String uid;
  final String nick;
  final int age;
  final String gender; // 'm' | 'f'
  final String lookingFor; // 'm' | 'f'
  final String area;
  final String job;
  final String intro;
  final String question;
  final List<String> photos; // Storage 경로: photos/{uid}/{파일}
  final List<String> tags;
  final bool verified; // 서버만 씀
  final int responseRate; // 서버만 씀
  final bool active; // 서버만 씀 (신고 누적 시 false)
  final DateTime? lastActive; // 마지막으로 앱을 연 때

  /// 접속 표시: 10분 안이면 '접속 중', 하루 안이면 '오늘 접속', 사흘 안이면 '최근 접속'
  String? get activeLabel {
    final t = lastActive;
    if (t == null) return null;
    final ago = DateTime.now().difference(t);
    if (ago.inMinutes < 10) return '접속 중';
    if (ago.inHours < 24) return '오늘 접속';
    if (ago.inHours < 72) return '최근 접속';
    return null;
  }

  factory Profile.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    return Profile(
      uid: doc.id,
      nick: d['nick'] as String? ?? '',
      age: (d['age'] as num?)?.toInt() ?? 0,
      gender: d['gender'] as String? ?? 'm',
      lookingFor: d['lookingFor'] as String? ?? 'f',
      area: d['area'] as String? ?? '',
      job: d['job'] as String? ?? '',
      intro: d['intro'] as String? ?? '',
      question: d['question'] as String? ?? '',
      photos: List<String>.from(d['photos'] as List? ?? const []),
      tags: List<String>.from(d['tags'] as List? ?? const []),
      verified: d['verified'] as bool? ?? false,
      responseRate: (d['responseRate'] as num?)?.toInt() ?? 100,
      active: d['active'] as bool? ?? true,
      lastActive: (d['lastActive'] as Timestamp?)?.toDate(),
    );
  }

  /// 앱이 쓸 수 있는 필드만 (verified, responseRate, active 는 보안 규칙이 막습니다)
  Map<String, dynamic> toEditableMap() => {
        'nick': nick,
        'age': age,
        'gender': gender,
        'lookingFor': lookingFor,
        'area': area,
        'job': job,
        'intro': intro,
        'question': question,
        'photos': photos,
        'tags': tags,
      };
}

enum MatchStatus { pending, active, declined, expired, blocked, unknown }

class Match {
  Match({
    required this.id,
    required this.users,
    required this.requester,
    required this.status,
    required this.lastText,
    required this.lastSender,
    this.lastAt,
    this.expiresAt,
  });

  final String id;
  final List<String> users;
  final String requester;
  final MatchStatus status;
  final String lastText;
  final String lastSender;
  final DateTime? lastAt;
  final DateTime? expiresAt;

  String other(String me) => users.firstWhere((u) => u != me, orElse: () => '');
  bool sentBy(String me) => requester == me;

  factory Match.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    return Match(
      id: doc.id,
      users: List<String>.from(d['users'] as List? ?? const []),
      requester: d['requester'] as String? ?? '',
      status: MatchStatus.values.firstWhere(
        (s) => s.name == d['status'],
        orElse: () => MatchStatus.unknown,
      ),
      lastText: d['lastText'] as String? ?? '',
      lastSender: d['lastSender'] as String? ?? '',
      lastAt: (d['lastAt'] as Timestamp?)?.toDate(),
      expiresAt: (d['expiresAt'] as Timestamp?)?.toDate(),
    );
  }
}

class Message {
  Message({required this.id, required this.sender, required this.text, this.sentAt});

  final String id;
  final String sender;
  final String text;
  final DateTime? sentAt;

  factory Message.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    return Message(
      id: doc.id,
      sender: d['sender'] as String? ?? '',
      text: d['text'] as String? ?? '',
      sentAt: (d['sentAt'] as Timestamp?)?.toDate(),
    );
  }
}

/// 음성·영상 통화 한 건
class CallInfo {
  const CallInfo({
    required this.id,
    required this.matchId,
    required this.caller,
    required this.callee,
    required this.video,
    required this.status,
    this.offer,
    this.answer,
    this.createdAt,
  });
  final String id;
  final String matchId;
  final String caller;
  final String callee;
  final bool video;

  /// ringing, active, ended, declined, missed
  final String status;
  final Map<String, dynamic>? offer;
  final Map<String, dynamic>? answer;
  final DateTime? createdAt;

  bool get over => status == 'ended' || status == 'declined' || status == 'missed';

  factory CallInfo.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    return CallInfo(
      id: doc.id,
      matchId: d['matchId'] as String? ?? '',
      caller: d['caller'] as String? ?? '',
      callee: d['callee'] as String? ?? '',
      video: d['video'] == true,
      status: d['status'] as String? ?? 'ended',
      offer: (d['offer'] as Map?)?.cast<String, dynamic>(),
      answer: (d['answer'] as Map?)?.cast<String, dynamic>(),
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}

/// 본인만 볼 수 있는 정보 (하트, 오늘 신청 수, 약관 동의)
class Wallet {
  Wallet({required this.hearts, required this.usedToday, required this.consented, this.locationOn = false, this.plusUntil, this.phoneVerified = false, this.avoidCount = 0});
  final int hearts;
  final int usedToday;
  final bool consented;

  /// 위치기반서비스 이용에 동의했는지 (거리 표시)
  final bool locationOn;

  /// "나에게 관심 있는 사람 보기" 구독이 끝나는 때 (서버만 씁니다)
  final DateTime? plusUntil;
  bool get plus => plusUntil != null && plusUntil!.isAfter(DateTime.now());

  /// 아는 사람 피하기: 전화번호 인증을 마쳤는지, 피하고 있는 연락처 수
  final bool phoneVerified;
  final int avoidCount;

  factory Wallet.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc, String today) {
    final d = doc.data() ?? const {};
    final quota = d['quota'] as Map<String, dynamic>?;
    final consents = d['consents'] as Map<String, dynamic>?;
    return Wallet(
      hearts: (d['hearts'] as num?)?.toInt() ?? 0,
      usedToday: quota != null && quota['day'] == today ? (quota['count'] as num?)?.toInt() ?? 0 : 0,
      consented: consents?['terms'] == true && consents?['privacy'] == true && consents?['adult'] == true,
      locationOn: consents?['location'] == true,
      plusUntil: ((d['plus'] as Map<String, dynamic>?)?['until'] as Timestamp?)?.toDate(),
      phoneVerified: (d['phone'] as Map<String, dynamic>?)?['hash'] != null,
      avoidCount: ((d['avoid'] as Map<String, dynamic>?)?['count'] as num?)?.toInt() ?? 0,
    );
  }
}

/// 나에게 관심을 보인 사람. 누구인지(uids)는 구독 중일 때만 서버가 알려 줍니다.
class Interested {
  const Interested({required this.count, required this.plus, this.uids = const []});
  final int count;
  final bool plus;
  final List<String> uids;
}

String pairId(String a, String b) => a.compareTo(b) < 0 ? '${a}_$b' : '${b}_$a';

/// 한국 시간 기준 오늘 날짜 (서버의 kstDay 와 같은 계산)
String kstDay([DateTime? now]) =>
    (now ?? DateTime.now()).toUtc().add(const Duration(hours: 9)).toIso8601String().substring(0, 10);
