import 'package:material_ui/material_ui.dart';

import '../config.dart';
import '../data/models.dart';
import '../data/repo.dart';
import 'chat_screen.dart';
import 'widgets.dart';

/// 대화 중 / 받은 신청 / 보낸 신청을 탭으로 나눠 보여줍니다.
class ChatListScreen extends StatelessWidget {
  const ChatListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final me = Repo.instance.uid;
    return StreamBuilder<List<Match>>(
      stream: Repo.instance.myMatches(),
      builder: (context, snap) {
        if (snap.hasError) return const Center(child: Text('불러오지 못했어요.'));
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final all = snap.data!;
        final active = all.where((m) => m.status == MatchStatus.active).toList();
        final received = all.where((m) => m.status == MatchStatus.pending && !m.sentBy(me)).toList();
        final sent = all
            .where((m) => m.sentBy(me) && (m.status == MatchStatus.pending || m.status == MatchStatus.expired || m.status == MatchStatus.declined))
            .toList();
        return DefaultTabController(
          length: 3,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: Text('채팅', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w900)),
            ),
            TabBar(tabs: [
              Tab(text: '대화 ${active.length}'),
              Tab(text: '받은 신청 ${received.length}'),
              Tab(text: '보낸 신청'),
            ]),
            Expanded(
              child: TabBarView(children: [
                _List(items: active, empty: '아직 대화가 없어요. 둘러보기에서 한마디를 건네 보세요.'),
                _List(items: received, empty: '받은 신청이 없어요.', incoming: true),
                _List(items: sent, empty: '보낸 신청이 없어요.'),
              ]),
            ),
          ]),
        );
      },
    );
  }
}

class _List extends StatelessWidget {
  const _List({required this.items, required this.empty, this.incoming = false});
  final List<Match> items;
  final String empty;
  final bool incoming;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(empty, textAlign: TextAlign.center)));
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: items.length,
      itemBuilder: (_, i) => _MatchTile(key: ValueKey(items[i].id), match: items[i], incoming: incoming),
    );
  }
}

String _left(DateTime? until) {
  if (until == null) return '';
  final d = until.difference(DateTime.now());
  if (d.isNegative) return '곧 만료';
  return d.inHours >= 1 ? '${d.inHours}시간 남음' : '${d.inMinutes}분 남음';
}

class _MatchTile extends StatefulWidget {
  const _MatchTile({super.key, required this.match, required this.incoming});
  final Match match;
  final bool incoming;
  @override
  State<_MatchTile> createState() => _MatchTileState();
}

class _MatchTileState extends State<_MatchTile> {
  late final Future<Profile?> _other = Repo.instance.profile(widget.match.other(Repo.instance.uid));
  bool _busy = false;

  Future<void> _respond(bool accept) async {
    setState(() => _busy = true);
    try {
      await Repo.instance.respond(widget.match.id, accept: accept);
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.match;
    return FutureBuilder<Profile?>(
      future: _other,
      builder: (context, snap) {
        final p = snap.data;
        final (String status, Color bg, Color fg) = switch (m.status) {
          MatchStatus.pending => (_left(m.expiresAt), const Color(0xFFFCEBDF), const Color(0xFF9A4418)),
          MatchStatus.expired => ('하트 ${AppConfig.requestCost}개 환불됨', const Color(0xFFE9EBEF), const Color(0xFF4A5263)),
          MatchStatus.declined => ('하트 ${AppConfig.requestCost}개 환불됨', const Color(0xFFE9EBEF), const Color(0xFF4A5263)),
          _ => ('', Colors.transparent, Colors.transparent),
        };
        return Card(
          color: Colors.white,
          margin: const EdgeInsets.only(bottom: 10),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: m.status == MatchStatus.active && p != null
                    ? () => Navigator.push(context, MaterialPageRoute(builder: (_) => ChatScreen(matchId: m.id, other: p)))
                    : null,
                child: Row(children: [
                  Avatar(photos: p?.photos ?? const [], size: 52),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(p == null ? '' : '${p.nick}, ${p.age}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 2),
                      Text(m.lastText, maxLines: widget.incoming ? 3 : 1, overflow: TextOverflow.ellipsis),
                    ]),
                  ),
                  if (status.isNotEmpty) Pill(status, bg: bg, fg: fg),
                ]),
              ),
              if (widget.incoming) ...[
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(child: OutlinedButton(onPressed: _busy ? null : () => _respond(false), child: const Text('정중히 거절'))),
                  const SizedBox(width: 8),
                  Expanded(child: FilledButton(onPressed: _busy ? null : () => _respond(true), child: const Text('수락하기'))),
                ]),
              ],
            ]),
          ),
        );
      },
    );
  }
}
