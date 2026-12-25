import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';

import '../config.dart';
import '../services/location.dart';
import 'models.dart';
import 'phone.dart';

/// 서버 함수가 돌려준 오류를 사용자에게 보여줄 문장으로 바꿉니다.
String friendlyError(Object e) {
  if (e is DemoNotice) return e.message;
  if (e is FirebaseFunctionsException) return e.message ?? '잠시 후 다시 시도해 주세요.';
  if (e is FirebaseException && e.code == 'permission-denied') return '권한이 없어요.';
  // 체험판에서는 원인을 찾을 수 있게 오류 내용을 짧게 덧붙입니다.
  if (Repo.instance.isDemo) {
    final d = e.toString();
    return '문제가 생겼어요. (${d.length > 120 ? d.substring(0, 120) : d})';
  }
  return '문제가 생겼어요. 잠시 후 다시 시도해 주세요.';
}

/// 체험판에서 막힌 기능을 알릴 때 씁니다.
class DemoNotice implements Exception {
  const DemoNotice(this.message);
  final String message;
}

class Repo {
  Repo.base();

  /// 체험판(lib/main_demo.dart)은 이 값을 가짜 데이터 저장소로 바꿉니다.
  static Repo instance = Repo.base();

  /// 가짜 데이터로 도는 웹 체험판인지
  bool get isDemo => false;

  late final _db = FirebaseFirestore.instance;
  late final _storage = FirebaseStorage.instance;
  late final _fn = FirebaseFunctions.instanceFor(region: AppConfig.functionsRegion);

  String get uid => FirebaseAuth.instance.currentUser!.uid;

  Future<void> signOut() => FirebaseAuth.instance.signOut();

  // ---------- 가입·로그인 ----------

  /// 로그인한 사람의 uid (로그아웃 상태면 null)
  Stream<String?> authState() => FirebaseAuth.instance.authStateChanges().map((u) => u?.uid);

  Future<void> signUp(String email, String password) =>
      FirebaseAuth.instance.createUserWithEmailAndPassword(email: email, password: password);

  Future<void> signIn(String email, String password) =>
      FirebaseAuth.instance.signInWithEmailAndPassword(email: email, password: password);

  Future<void> resetPassword(String email) => FirebaseAuth.instance.sendPasswordResetEmail(email: email);

  DocumentReference<Map<String, dynamic>> _user(String id) => _db.collection('users').doc(id);
  DocumentReference<Map<String, dynamic>> get _private => _db.collection('private').doc(uid);
  CollectionReference<Map<String, dynamic>> get _matches => _db.collection('matches');

  // ---------- 내 정보 ----------

  Stream<Profile?> myProfile() =>
      _user(uid).snapshots().map((s) => s.exists ? Profile.fromDoc(s) : null);

  Stream<Wallet> wallet() => _private.snapshots().map((s) => Wallet.fromDoc(s, kstDay()));

  Future<void> saveConsents({required bool marketing}) => _private.set({
        'consents': {
          'terms': true,
          'privacy': true,
          'adult': true,
          'marketing': marketing,
          'at': FieldValue.serverTimestamp(),
        },
      }, SetOptions(merge: true));

  Future<void> saveFcmToken(String token) =>
      _private.set({'fcmTokens': FieldValue.arrayUnion([token])}, SetOptions(merge: true));

  Future<Profile?> profile(String id) async {
    final s = await _user(id).get();
    return s.exists ? Profile.fromDoc(s) : null;
  }

  /// 새 사진을 올리고 프로필을 저장합니다. 빠진 옛 사진은 지웁니다.
  Future<void> saveProfile(Profile p, {required List<Object> photos}) async {
    final paths = <String>[];
    for (final item in photos) {
      if (item is String) {
        paths.add(item);
      } else if (item is File) {
        final path = 'photos/$uid/${DateTime.now().microsecondsSinceEpoch}.jpg';
        await _storage.ref(path).putFile(item, SettableMetadata(contentType: 'image/jpeg'));
        paths.add(path);
      }
    }
    final old = (await _user(uid).get()).data()?['photos'] as List? ?? const [];
    await _user(uid).set({
      ...p.toEditableMap(),
      'photos': paths,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    for (final o in old) {
      if (!paths.contains(o)) await _storage.ref(o as String).delete().catchError((_) {});
    }
  }

  final _photoCache = <String, Uint8List>{};

  /// 사진 바이트를 보안 규칙을 거쳐 받습니다 (외부로 새는 다운로드 URL을 만들지 않습니다).
  /// 체험판 전용: 고른 사진을 메모리에만 두고 경로를 돌려줍니다. 실제 앱은 저장할 때 Storage 에 올립니다.
  String addPickedPhoto(Uint8List bytes) => throw UnsupportedError('demo only');

  Future<Uint8List?> photo(String path) async {
    final hit = _photoCache[path];
    if (hit != null) return hit;
    try {
      final b = await _storage.ref(path).getData(6 * 1024 * 1024);
      if (b != null) {
        if (_photoCache.length > 80) _photoCache.remove(_photoCache.keys.first);
        _photoCache[path] = b;
      }
      return b;
    } on FirebaseException {
      return null;
    }
  }

  // ---------- 위치 (거리 표시) ----------

  /// 위치 이용에 동의하고 지금 위치를 저장합니다. 위치를 못 얻으면 false.
  Future<bool> enableLocation() async {
    final loc = await coarseLocation();
    if (loc == null) return false;
    await _private.set({
      'consents': {'location': true, 'locationAt': FieldValue.serverTimestamp()},
      'loc': {'lat': loc.lat, 'lng': loc.lng, 'at': FieldValue.serverTimestamp()},
    }, SetOptions(merge: true));
    return true;
  }

  /// 동의한 사람의 위치를 앱을 켤 때마다 새로 저장합니다.
  Future<void> refreshLocation() async {
    final loc = await coarseLocation().catchError((Object _) => null);
    if (loc == null) return;
    await _private.set({
      'loc': {'lat': loc.lat, 'lng': loc.lng, 'at': FieldValue.serverTimestamp()},
    }, SetOptions(merge: true));
  }

  /// 위치 이용을 끄고 저장된 위치를 지웁니다.
  Future<void> disableLocation() => _private.set({
        'consents': {'location': false},
        'loc': FieldValue.delete(),
      }, SetOptions(merge: true));

  /// 상대들과의 대략적인 거리(km). 서버가 계산하고 좌표는 돌려주지 않습니다.
  Future<Map<String, int>> distances(List<String> uids) async {
    if (uids.isEmpty) return const {};
    final r = await _fn.httpsCallable('distances').call({'uids': uids.take(60).toList()});
    final km = (r.data as Map)['km'] as Map? ?? const {};
    return {for (final e in km.entries) e.key as String: (e.value as num).toInt()};
  }

  // ---------- 셀카 인증 ----------

  Stream<String?> verificationStatus() => _db
      .collection('verifications')
      .doc(uid)
      .snapshots()
      .map((s) => s.data()?['status'] as String?);

  Future<void> requestVerification(File? selfie) async {
    final path = 'selfies/$uid/${DateTime.now().millisecondsSinceEpoch}.jpg';
    await _storage.ref(path).putFile(selfie!, SettableMetadata(contentType: 'image/jpeg'));
    await _db.collection('verifications').doc(uid).set({
      'status': 'pending',
      'path': path,
      'requestedAt': FieldValue.serverTimestamp(),
    });
  }

  // ---------- 접속 표시 ----------

  DateTime? _lastTouch;

  /// 앱을 열거나 다시 볼 때 부릅니다. 5분에 한 번만 저장해요.
  Future<void> touchActive() async {
    final now = DateTime.now();
    if (_lastTouch != null && now.difference(_lastTouch!).inMinutes < 5) return;
    _lastTouch = now;
    await _user(uid).update({'lastActive': FieldValue.serverTimestamp()});
  }

  // ---------- 둘러보기 ----------

  Future<List<Profile>> discover(Profile me) async {
    final blocked = await _private.collection('blocks').get();
    final mine = await _matches.where('users', arrayContains: uid).get();
    final exclude = <String>{
      uid,
      ...blocked.docs.map((d) => d.id),
      for (final m in mine.docs)
        if (m.data()['status'] != 'expired') ...List<String>.from(m.data()['users'] as List),
    };
    final snap = await _db
        .collection('users')
        .where('active', isEqualTo: true)
        .where('gender', isEqualTo: me.lookingFor)
        .where('lookingFor', isEqualTo: me.gender)
        .orderBy('updatedAt', descending: true)
        .limit(60)
        .get();
    return snap.docs.where((d) => !exclude.contains(d.id)).map(Profile.fromDoc).toList();
  }

  // ---------- 대화 신청 (서버 함수) ----------

  Future<void> sendRequest(String to, String answer) =>
      _fn.httpsCallable('sendRequest').call({'to': to, 'answer': answer});

  Future<void> respond(String matchId, {required bool accept}) =>
      _fn.httpsCallable('respondRequest').call({'matchId': matchId, 'accept': accept});

  Stream<List<Match>> myMatches() => _matches
      .where('users', arrayContains: uid)
      .orderBy('lastAt', descending: true)
      .limit(200)
      .snapshots()
      .map((s) => s.docs.map(Match.fromDoc).toList());

  Stream<Match> match(String id) => _matches.doc(id).snapshots().map(Match.fromDoc);

  // ---------- 채팅 ----------

  Stream<List<Message>> messages(String matchId) => _matches
      .doc(matchId)
      .collection('messages')
      .orderBy('sentAt')
      .limitToLast(300)
      .snapshots()
      .map((s) => s.docs.map(Message.fromDoc).toList());

  Future<void> send(String matchId, String text) => _matches.doc(matchId).collection('messages').add({
        'sender': uid,
        'text': text,
        'sentAt': FieldValue.serverTimestamp(),
      });

  // ---------- 음성·영상 통화 ----------
  // 연결은 services/call_session.dart 가 하고, 여기서는 서버 함수와 신호 문서만 다룹니다.

  CollectionReference<Map<String, dynamic>> get _calls => _db.collection('calls');

  /// 통화를 겁니다. 돌려받는 iceServers 로 연결을 만들어요.
  Future<({String callId, List<Map<String, dynamic>> iceServers})> startCall(String matchId, {required bool video}) async {
    final r = await _fn.httpsCallable('startCall').call({'matchId': matchId, 'video': video});
    final d = Map<String, dynamic>.from(r.data as Map);
    return (callId: d['callId'] as String, iceServers: _ice(d['iceServers']));
  }

  Future<List<Map<String, dynamic>>> answerCall(String callId) async {
    final r = await _fn.httpsCallable('answerCall').call({'callId': callId});
    return _ice((r.data as Map)['iceServers']);
  }

  Future<void> endCall(String callId) => _fn.httpsCallable('endCall').call({'callId': callId});

  static List<Map<String, dynamic>> _ice(Object? v) =>
      [for (final e in (v as List? ?? const [])) Map<String, dynamic>.from(e as Map)];

  Stream<CallInfo> call(String callId) => _calls.doc(callId).snapshots().map(CallInfo.fromDoc);

  /// 나에게 걸려 오는 통화
  Stream<List<CallInfo>> incomingCalls() => _calls
      .where('callee', isEqualTo: uid)
      .where('status', isEqualTo: 'ringing')
      .snapshots()
      .map((s) => s.docs.map(CallInfo.fromDoc).toList());

  Future<void> setOffer(String callId, Map<String, dynamic> sdp) => _calls.doc(callId).update({'offer': sdp});
  Future<void> setAnswer(String callId, Map<String, dynamic> sdp) => _calls.doc(callId).update({'answer': sdp});

  Future<void> addCandidate(String callId, Map<String, dynamic> c) =>
      _calls.doc(callId).collection('candidates').add({...c, 'from': uid});

  /// 상대가 보낸 연결 후보
  Stream<List<Map<String, dynamic>>> remoteCandidates(String callId) => _calls
      .doc(callId)
      .collection('candidates')
      .snapshots()
      .map((s) => [
            for (final ch in s.docChanges)
              if (ch.type == DocumentChangeType.added && ch.doc.data()?['from'] != uid) ch.doc.data()!,
          ]);

  /// 체험판 전용: 흉내 낸 통화가 끝나면 채팅에 기록을 남겨요. 실제 앱은 서버(endCall)가 남깁니다.
  Future<void> demoCallEnded(String matchId, {required bool video, required int seconds, required bool answered}) async {}

  // ---------- 안전 ----------

  Future<void> report(String target, String reason, {String? detail, String? matchId}) =>
      _db.collection('reports').add({
        'reporter': uid,
        'target': target,
        'reason': reason,
        'detail': ?detail,
        'matchId': ?matchId,
        'createdAt': FieldValue.serverTimestamp(),
      });

  Future<void> block(String target) => _fn.httpsCallable('blockUser').call({'target': target});

  /// 회원 탈퇴: 서버가 사진·프로필·대화를 지우고 계정을 삭제합니다.
  Future<void> deleteAccount() async {
    await _fn.httpsCallable('deleteAccount', options: HttpsCallableOptions(timeout: const Duration(minutes: 2))).call();
    await FirebaseAuth.instance.signOut();
  }

  // ---------- 관심 표시 ----------

  /// 둘러보기에서 ♡ 를 누르면 부릅니다 (무료).
  Future<void> markInterest(String target) => _fn.httpsCallable('markInterest').call({'target': target});

  /// 나에게 관심을 보인 사람. 구독 중이 아니면 숫자만 옵니다.
  Future<Interested> interestedInMe() async {
    final r = await _fn.httpsCallable('interestedInMe').call();
    final d = Map<String, dynamic>.from(r.data as Map);
    return Interested(
      count: (d['count'] as num?)?.toInt() ?? 0,
      plus: d['plus'] == true,
      uids: [for (final u in (d['uids'] as List? ?? const [])) u as String],
    );
  }

  // ---------- 아는 사람 피하기 ----------

  /// 인증 문자를 보냅니다. 돌려받은 값을 [confirmPhoneCode] 에 넘기세요.
  Future<String> sendPhoneCode(String e164) {
    final done = Completer<String>();
    FirebaseAuth.instance.verifyPhoneNumber(
      phoneNumber: e164,
      verificationCompleted: (_) {},
      verificationFailed: (e) {
        if (!done.isCompleted) done.completeError(DemoNotice(e.message ?? '인증 문자를 보내지 못했어요.'));
      },
      codeSent: (id, _) {
        if (!done.isCompleted) done.complete(id);
      },
      codeAutoRetrievalTimeout: (_) {},
    );
    return done.future;
  }

  /// 문자로 받은 번호를 확인해 이 계정에 전화번호를 연결하고, 서버에 등록합니다.
  Future<void> confirmPhoneCode(String verificationId, String code) async {
    final cred = PhoneAuthProvider.credential(verificationId: verificationId, smsCode: code);
    final user = FirebaseAuth.instance.currentUser!;
    if (user.phoneNumber == null) {
      await user.linkWithCredential(cred);
    } else {
      await user.updatePhoneNumber(cred);
    }
    await user.getIdToken(true); // 토큰에 전화번호가 들어가야 서버가 읽을 수 있어요
    await _fn.httpsCallable('registerPhone').call();
  }

  /// 피할 연락처를 등록합니다. 번호는 기기에서 해시로 바꾼 뒤에만 보냅니다. 빈 목록이면 끕니다.
  Future<void> setAvoidContacts(List<String> e164s) => _fn
      .httpsCallable('setAvoidContacts')
      .call({'hashes': e164s.map(phoneDigest).toSet().take(5000).toList()});

  /// 체험판 전용 가짜 연락처 (실제 앱은 null)
  List<PhoneContact>? demoContacts() => null;

  // ---------- 결제 ----------

  /// 구독 결제를 서버가 스토어에 확인하고 구독을 켭니다.
  Future<void> verifySubscription({required String platform, required String productId, required String token}) =>
      _fn.httpsCallable('verifySubscription').call({'platform': platform, 'productId': productId, 'token': token});

  Future<int> verifyPurchase({required String platform, required String productId, required String token}) async {
    final r = await _fn
        .httpsCallable('verifyPurchase')
        .call({'platform': platform, 'productId': productId, 'token': token});
    return (r.data['hearts'] as num?)?.toInt() ?? 0;
  }
}
