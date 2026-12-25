import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../data/repo.dart';
import '../services/call_session.dart';
import 'call_screen.dart';
import 'report_sheet.dart';
import 'widgets.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.matchId, required this.other});
  final String matchId;
  final Profile other;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _input = TextEditingController();
  final _repo = Repo.instance;
  bool _sending = false;

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await _repo.send(widget.matchId, text);
      _input.clear();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _call({required bool video}) => Navigator.push(
        context,
        MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) => CallScreen(session: CallSession.outgoing(widget.matchId, video: video), other: widget.other),
        ),
      );

  Future<void> _menu(String action) async {
    final nav = Navigator.of(context);
    if (action == 'report') {
      final done = await showReportSheet(context, target: widget.other.uid, matchId: widget.matchId);
      if (done) nav.pop();
    } else if (action == 'block') {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text('${widget.other.nick}님을 차단할까요?'),
          content: const Text('대화가 끝나고 서로의 프로필이 다시 보이지 않아요.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('취소')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('차단')),
          ],
        ),
      );
      if (ok != true) return;
      try {
        await _repo.block(widget.other.uid);
        nav.pop();
      } catch (e) {
        if (mounted) toast(context, friendlyError(e));
      }
    }
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Match>(
      stream: _repo.match(widget.matchId),
      builder: (context, ms) {
        final m = ms.data;
        return Scaffold(
          appBar: AppBar(
            titleSpacing: 0,
            title: Row(children: [
              Avatar(photos: widget.other.photos, size: 36),
              const SizedBox(width: 10),
              Text(widget.other.nick),
            ]),
            actions: [
              if (m?.status == MatchStatus.active) ...[
                IconButton(tooltip: '음성 통화', icon: const Icon(Icons.call_outlined), onPressed: () => _call(video: false)),
                IconButton(tooltip: '영상 통화', icon: const Icon(Icons.videocam_outlined), onPressed: () => _call(video: true)),
              ],
              PopupMenuButton<String>(
                tooltip: '신고·차단',
                onSelected: _menu,
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'report', child: Text('신고하기')),
                  PopupMenuItem(value: 'block', child: Text('차단하기')),
                ],
              ),
            ],
          ),
          body: Column(children: [
            Expanded(
              child: StreamBuilder<List<Message>>(
                stream: _repo.messages(widget.matchId),
                builder: (context, snap) {
                  final msgs = snap.data ?? const <Message>[];
                  return ListView.builder(
                    reverse: true,
                    padding: const EdgeInsets.all(16),
                    itemCount: msgs.length,
                    itemBuilder: (context, i) {
                      final msg = msgs[msgs.length - 1 - i];
                      return _Bubble(msg: msg, mine: msg.sender == _repo.uid);
                    },
                  );
                },
              ),
            ),
            if (m != null && m.status != MatchStatus.active)
              const Padding(padding: EdgeInsets.all(16), child: Text('더 이상 대화할 수 없는 상대예요.'))
            else
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                  child: Row(children: [
                    Expanded(
                      child: TextField(
                        controller: _input,
                        maxLength: 1000,
                        minLines: 1,
                        maxLines: 4,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _send(),
                        decoration: const InputDecoration(hintText: '메시지를 입력하세요', counterText: ''),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(tooltip: '보내기', onPressed: _sending ? null : _send, icon: const Icon(Icons.send)),
                  ]),
                ),
              ),
          ]),
        );
      },
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.msg, required this.mine});
  final Message msg;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final brand = Theme.of(context).colorScheme.primary;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.75),
        decoration: BoxDecoration(color: mine ? brand : Colors.white, borderRadius: BorderRadius.circular(18)),
        child: Text(msg.text, style: TextStyle(color: mine ? Colors.white : const Color(0xFF1A2133), height: 1.4)),
      ),
    );
  }
}
