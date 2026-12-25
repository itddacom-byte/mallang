import 'dart:async';

import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../data/repo.dart';

enum CallPhase { preparing, ringing, connecting, connected, ended }

/// 통화 한 번. 실제 앱은 [RtcCallSession], 체험판은 [DemoCallSession].
abstract class CallSession {
  CallSession({required this.video});

  /// 영상 통화인지 (음성 통화면 false)
  final bool video;

  final phase = ValueNotifier<CallPhase>(CallPhase.preparing);
  final muted = ValueNotifier<bool>(false);
  final cameraOff = ValueNotifier<bool>(false);
  final speaker = ValueNotifier<bool>(true);

  /// 끝난 이유 (화면에 잠깐 보여 줘요)
  String? endReason;
  DateTime? connectedAt;

  RTCVideoRenderer? get localView => null;
  RTCVideoRenderer? get remoteView => null;

  Future<void> toggleMute();
  Future<void> toggleCamera();
  Future<void> switchCamera();
  Future<void> toggleSpeaker();
  Future<void> hangUp();
  void dispose();

  /// 거는 쪽
  static CallSession outgoing(String matchId, {required bool video}) =>
      Repo.instance.isDemo ? (DemoCallSession(video: video)..matchId = matchId) : RtcCallSession.outgoing(matchId, video: video);

  /// 받는 쪽
  static CallSession incoming(CallInfo call) => RtcCallSession.incoming(call);
}

/// WebRTC 로 기기끼리 바로 연결합니다. 신호는 Firestore calls/{id} 로 주고받아요.
class RtcCallSession extends CallSession {
  RtcCallSession.outgoing(this.matchId, {required super.video})
      : _incoming = null,
        _caller = true {
    _startOutgoing();
  }

  RtcCallSession.incoming(CallInfo call)
      : matchId = call.matchId,
        _incoming = call,
        _caller = false,
        super(video: call.video) {
    _startIncoming();
  }

  final String matchId;
  final CallInfo? _incoming;
  final bool _caller;
  final _repo = Repo.instance;

  String? _callId;
  RTCPeerConnection? _pc;
  MediaStream? _local;
  final _localView = RTCVideoRenderer();
  final _remoteView = RTCVideoRenderer();
  final _subs = <StreamSubscription<Object?>>[];
  Timer? _ringTimeout;
  bool _remoteSet = false;
  final _pendingCandidates = <RTCIceCandidate>[];

  @override
  RTCVideoRenderer get localView => _localView;
  @override
  RTCVideoRenderer get remoteView => _remoteView;

  Future<void> _media() async {
    await _localView.initialize();
    await _remoteView.initialize();
    _local = await navigator.mediaDevices.getUserMedia({
      'audio': true,
      'video': video ? {'facingMode': 'user', 'width': 640, 'height': 480} : false,
    });
    _localView.srcObject = _local;
  }

  Future<void> _peer(List<Map<String, dynamic>> ice) async {
    final pc = _pc = await createPeerConnection({'iceServers': ice, 'sdpSemantics': 'unified-plan'});
    for (final t in _local!.getTracks()) {
      await pc.addTrack(t, _local!);
    }
    pc.onIceCandidate = (c) {
      if (c.candidate == null || _callId == null) return;
      _repo.addCandidate(_callId!, {
        'candidate': c.candidate,
        'sdpMid': c.sdpMid,
        'sdpMLineIndex': c.sdpMLineIndex,
      });
    };
    pc.onTrack = (e) {
      if (e.streams.isNotEmpty) _remoteView.srcObject = e.streams.first;
    };
    pc.onConnectionState = (s) {
      if (s == RTCPeerConnectionState.RTCPeerConnectionStateConnected && phase.value != CallPhase.connected) {
        connectedAt = DateTime.now();
        phase.value = CallPhase.connected;
      } else if (s == RTCPeerConnectionState.RTCPeerConnectionStateFailed) {
        _finish('연결이 끊겼어요');
      }
    };
    await Helper.setSpeakerphoneOn(video);
    speaker.value = video;
  }

  void _listen() {
    _subs.add(_repo.call(_callId!).listen((c) async {
      if (c.over) {
        _finish(switch (c.status) {
          'declined' => '상대가 받지 않았어요',
          'missed' => _caller ? '상대가 받지 않았어요' : '통화가 취소됐어요',
          _ => '통화가 끝났어요',
        });
        return;
      }
      if (_caller && c.status == 'active' && phase.value == CallPhase.ringing) {
        _ringTimeout?.cancel();
        phase.value = CallPhase.connecting;
      }
      if (_caller && c.answer != null && !_remoteSet) {
        _remoteSet = true;
        await _pc?.setRemoteDescription(RTCSessionDescription(c.answer!['sdp'] as String, 'answer'));
        await _flushCandidates();
      }
    }));
    _subs.add(_repo.remoteCandidates(_callId!).listen((list) async {
      for (final c in list) {
        final cand = RTCIceCandidate(c['candidate'] as String?, c['sdpMid'] as String?, (c['sdpMLineIndex'] as num?)?.toInt());
        if (_remoteSet) {
          await _pc?.addCandidate(cand);
        } else {
          _pendingCandidates.add(cand);
        }
      }
    }));
  }

  Future<void> _flushCandidates() async {
    for (final c in _pendingCandidates) {
      await _pc?.addCandidate(c);
    }
    _pendingCandidates.clear();
  }

  Future<void> _startOutgoing() async {
    try {
      await _media();
      final r = await _repo.startCall(matchId, video: video);
      _callId = r.callId;
      await _peer(r.iceServers);
      final offer = await _pc!.createOffer();
      await _pc!.setLocalDescription(offer);
      await _repo.setOffer(_callId!, {'type': 'offer', 'sdp': offer.sdp});
      phase.value = CallPhase.ringing;
      _listen();
      // 40초 동안 받지 않으면 끊어요 (서버와 같은 시간)
      _ringTimeout = Timer(const Duration(seconds: 40), () {
        if (phase.value == CallPhase.ringing) hangUp();
      });
    } catch (e) {
      _finish(friendlyError(e));
    }
  }

  Future<void> _startIncoming() async {
    final call = _incoming!;
    _callId = call.id;
    try {
      final ice = await _repo.answerCall(call.id);
      phase.value = CallPhase.connecting;
      await _media();
      await _peer(ice);
      // offer 가 아직 안 왔으면 올 때까지 기다려요
      final offer = call.offer ?? (await _repo.call(call.id).firstWhere((c) => c.offer != null || c.over)).offer;
      if (offer == null) return _finish('통화가 취소됐어요');
      await _pc!.setRemoteDescription(RTCSessionDescription(offer['sdp'] as String, 'offer'));
      _remoteSet = true;
      final answer = await _pc!.createAnswer();
      await _pc!.setLocalDescription(answer);
      await _repo.setAnswer(call.id, {'type': 'answer', 'sdp': answer.sdp});
      _listen();
      await _flushCandidates();
    } catch (e) {
      _finish(friendlyError(e));
    }
  }

  void _finish(String reason) {
    if (phase.value == CallPhase.ended) return;
    endReason = reason;
    phase.value = CallPhase.ended;
    _ringTimeout?.cancel();
    for (final s in _subs) {
      s.cancel();
    }
    _local?.getTracks().forEach((t) => t.stop());
    _pc?.close();
  }

  @override
  Future<void> hangUp() async {
    final id = _callId;
    _finish('통화를 끝냈어요');
    if (id != null) await _repo.endCall(id).catchError((Object _) {});
  }

  @override
  Future<void> toggleMute() async {
    muted.value = !muted.value;
    for (final t in _local?.getAudioTracks() ?? const <MediaStreamTrack>[]) {
      t.enabled = !muted.value;
    }
  }

  @override
  Future<void> toggleCamera() async {
    cameraOff.value = !cameraOff.value;
    for (final t in _local?.getVideoTracks() ?? const <MediaStreamTrack>[]) {
      t.enabled = !cameraOff.value;
    }
  }

  @override
  Future<void> switchCamera() async {
    final t = _local?.getVideoTracks();
    if (t != null && t.isNotEmpty) await Helper.switchCamera(t.first);
  }

  @override
  Future<void> toggleSpeaker() async {
    speaker.value = !speaker.value;
    await Helper.setSpeakerphoneOn(speaker.value);
  }

  @override
  void dispose() {
    _finish(endReason ?? '통화를 끝냈어요');
    _localView.dispose();
    _remoteView.dispose();
  }
}

/// 체험판: 실제로 연결하지 않고 통화 화면만 보여 줘요. 끊으면 채팅에 통화 기록이 남아요.
class DemoCallSession extends CallSession {
  DemoCallSession({required super.video}) {
    phase.value = CallPhase.ringing;
    _t = Timer(const Duration(milliseconds: 2500), () {
      connectedAt = DateTime.now();
      phase.value = CallPhase.connected;
    });
  }
  Timer? _t;
  String? matchId;

  @override
  Future<void> hangUp() async {
    _t?.cancel();
    endReason = '통화를 끝냈어요';
    final secs = connectedAt == null ? 0 : DateTime.now().difference(connectedAt!).inSeconds;
    phase.value = CallPhase.ended;
    if (matchId != null) await Repo.instance.demoCallEnded(matchId!, video: video, seconds: secs, answered: connectedAt != null);
  }

  @override
  Future<void> toggleMute() async => muted.value = !muted.value;
  @override
  Future<void> toggleCamera() async => cameraOff.value = !cameraOff.value;
  @override
  Future<void> switchCamera() async {}
  @override
  Future<void> toggleSpeaker() async => speaker.value = !speaker.value;
  @override
  void dispose() => _t?.cancel();
}
