import 'dart:async';

import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../data/repo.dart';
import '../services/call_session.dart';
import 'widgets.dart' show Avatar, StoragePhoto;

/// 통화 화면 (거는 쪽·받는 쪽 공통)
class CallScreen extends StatefulWidget {
  const CallScreen({super.key, required this.session, required this.other});
  final CallSession session;
  final Profile other;

  @override
  State<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends State<CallScreen> {
  late final Timer _tick = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  CallSession get s => widget.session;

  @override
  void initState() {
    super.initState();
    s.phase.addListener(_onPhase);
  }

  void _onPhase() {
    if (s.phase.value == CallPhase.ended) {
      Future.delayed(const Duration(milliseconds: 1200), () {
        if (mounted) Navigator.of(context).maybePop();
      });
    }
    setState(() {});
  }

  @override
  void dispose() {
    _tick.cancel();
    s.phase.removeListener(_onPhase);
    s.dispose();
    super.dispose();
  }

  String get _status => switch (s.phase.value) {
        CallPhase.preparing => '준비하고 있어요...',
        CallPhase.ringing => '거는 중...',
        CallPhase.connecting => '연결하고 있어요...',
        CallPhase.connected => _elapsed(),
        CallPhase.ended => s.endReason ?? '통화가 끝났어요',
      };

  String _elapsed() {
    final d = DateTime.now().difference(s.connectedAt ?? DateTime.now());
    return '${d.inMinutes.toString().padLeft(2, '0')}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final connected = s.phase.value == CallPhase.connected;
    final remote = s.remoteView;
    final local = s.localView;
    final showRemoteVideo = s.video && connected && remote != null;
    return PopScope(
      canPop: s.phase.value == CallPhase.ended,
      child: Scaffold(
        backgroundColor: const Color(0xFF111726),
        body: Stack(fit: StackFit.expand, children: [
          if (showRemoteVideo)
            RTCVideoView(remote, objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover)
          else if (s.video && connected && widget.other.photos.isNotEmpty)
            // 체험판: 상대 영상 대신 사진
            Opacity(opacity: .9, child: StoragePhoto(path: widget.other.photos.first))
          else
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF1F2A44), Color(0xFF111726)],
                ),
              ),
            ),
          if (s.video && connected)
            const IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: [0, .22, .6, 1],
                    colors: [Color(0xAA0E1424), Color(0x000E1424), Color(0x000E1424), Color(0xCC0E1424)],
                  ),
                ),
              ),
            ),
          SafeArea(
            child: Column(children: [
              if (Repo.instance.isDemo)
                Container(
                  margin: const EdgeInsets.only(top: 12),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(color: const Color(0x33FFFFFF), borderRadius: BorderRadius.circular(99)),
                  child: const Text('체험판: 실제로 연결되지 않고 화면만 보여 드려요',
                      style: TextStyle(color: Colors.white, fontSize: 12)),
                ),
              const SizedBox(height: 40),
              if (!(s.video && connected)) ...[
                Avatar(photos: widget.other.photos, size: 112),
                const SizedBox(height: 18),
              ],
              Text(widget.other.nick,
                  style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text('${s.video ? '영상 통화' : '음성 통화'} · $_status',
                  style: const TextStyle(color: Color(0xFFD5DAE5), fontSize: 15)),
              const Spacer(),
              _Controls(session: s),
              const SizedBox(height: 28),
            ]),
          ),
          if (s.video && local != null && s.phase.value != CallPhase.ended)
            Positioned(
              top: 56,
              right: 16,
              width: 104,
              height: 150,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: ValueListenableBuilder<bool>(
                  valueListenable: s.cameraOff,
                  builder: (_, off, _) => off
                      ? const ColoredBox(
                          color: Color(0xFF2A3350),
                          child: Center(child: Icon(Icons.videocam_off_rounded, color: Colors.white70)),
                        )
                      : RTCVideoView(local, mirror: true, objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls({required this.session});
  final CallSession session;

  @override
  Widget build(BuildContext context) {
    final s = session;
    return Column(children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
        _Toggle(n: s.muted, on: Icons.mic_off_rounded, off: Icons.mic_rounded, label: '음소거', onTap: s.toggleMute),
        if (s.video)
          _Toggle(
            n: s.cameraOff,
            on: Icons.videocam_off_rounded,
            off: Icons.videocam_rounded,
            label: '카메라',
            onTap: s.toggleCamera,
          ),
        if (s.video)
          _Round(icon: Icons.cameraswitch_rounded, label: '전환', onTap: s.switchCamera)
        else
          _Toggle(n: s.speaker, on: Icons.volume_up_rounded, off: Icons.hearing_rounded, label: '스피커', onTap: s.toggleSpeaker),
      ]),
      const SizedBox(height: 26),
      _Round(icon: Icons.call_end_rounded, label: '끊기', color: const Color(0xFFE0483F), size: 72, onTap: s.hangUp),
    ]);
  }
}

class _Toggle extends StatelessWidget {
  const _Toggle({required this.n, required this.on, required this.off, required this.label, required this.onTap});
  final ValueNotifier<bool> n;
  final IconData on;
  final IconData off;
  final String label;
  final Future<void> Function() onTap;
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: n,
        builder: (_, v, _) => _Round(
          icon: v ? on : off,
          label: label,
          color: v ? Colors.white : const Color(0x33FFFFFF),
          iconColor: v ? const Color(0xFF1F2A44) : Colors.white,
          onTap: onTap,
        ),
      );
}

class _Round extends StatelessWidget {
  const _Round({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color = const Color(0x33FFFFFF),
    this.iconColor = Colors.white,
    this.size = 60,
  });
  final IconData icon;
  final String label;
  final Future<void> Function() onTap;
  final Color color;
  final Color iconColor;
  final double size;
  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        Material(
          color: color,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox.square(dimension: size, child: Icon(icon, color: iconColor, size: size * .45)),
          ),
        ),
        const SizedBox(height: 6),
        Text(label, style: const TextStyle(color: Color(0xFFD5DAE5), fontSize: 12)),
      ]);
}

/// 걸려 온 통화: 받기 / 거절
class IncomingCallScreen extends StatelessWidget {
  const IncomingCallScreen({super.key, required this.call, required this.other});
  final CallInfo call;
  final Profile other;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF111726),
      body: SafeArea(
        child: Column(children: [
          const SizedBox(height: 72),
          Avatar(photos: other.photos, size: 120),
          const SizedBox(height: 18),
          Text(other.nick, style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text('${call.video ? '영상' : '음성'} 통화가 왔어요', style: const TextStyle(color: Color(0xFFD5DAE5), fontSize: 16)),
          const Spacer(),
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            _Round(
              icon: Icons.call_end_rounded,
              label: '거절',
              color: const Color(0xFFE0483F),
              size: 72,
              onTap: () async {
                Navigator.pop(context);
                await Repo.instance.endCall(call.id).catchError((Object _) {});
              },
            ),
            _Round(
              icon: call.video ? Icons.videocam_rounded : Icons.call_rounded,
              label: '받기',
              color: const Color(0xFF3DBE7A),
              size: 72,
              onTap: () async {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(builder: (_) => CallScreen(session: CallSession.incoming(call), other: other)),
                );
              },
            ),
          ]),
          const SizedBox(height: 48),
        ]),
      ),
    );
  }
}
