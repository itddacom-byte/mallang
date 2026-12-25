import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../data/phone.dart';
import '../data/repo.dart';
import '../services/contacts.dart';
import 'widgets.dart';

/// 아는 사람 피하기: 전화번호 인증 → 연락처 고르기 → 서로 보이지 않게
class AvoidScreen extends StatelessWidget {
  const AvoidScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('아는 사람 피하기')),
      body: StreamBuilder<Wallet>(
        stream: Repo.instance.wallet(),
        builder: (context, s) {
          final w = s.data;
          if (w == null) return const Center(child: CircularProgressIndicator());
          return ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 28), children: [
            Text('연락처에 있는 사람과 나는\n서로 보이지 않아요',
                style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800, height: 1.35)),
            const SizedBox(height: 8),
            Text('친구, 직장 동료, 전 연인처럼 아는 사람을 소개에서 빼 드려요. 상대에게도 내가 보이지 않아요.',
                style: t.bodyMedium?.copyWith(color: const Color(0xFF5E6678), height: 1.5)),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: const Color(0xFFEFF1F5), borderRadius: BorderRadius.circular(14)),
              child: const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.lock_outline_rounded, size: 18, color: Color(0xFF1F2A44)),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '연락처 이름은 휴대폰 밖으로 나가지 않아요. 번호는 알아볼 수 없는 값으로 바꿔서 비교에만 쓰고, '
                    '누가 회원인지는 알려 드리지 않아요. 끄거나 탈퇴하면 바로 지워요.',
                    style: TextStyle(fontSize: 13, height: 1.5, color: Color(0xFF1F2A44)),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 22),
            _Step(n: 1, title: '전화번호 인증', done: w.phoneVerified),
            if (!w.phoneVerified) const _PhoneVerify(),
            const SizedBox(height: 18),
            _Step(n: 2, title: '피할 연락처 고르기', done: w.avoidCount > 0),
            if (w.phoneVerified) _ContactsPart(count: w.avoidCount),
          ]);
        },
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.n, required this.title, required this.done});
  final int n;
  final String title;
  final bool done;
  @override
  Widget build(BuildContext context) => Row(children: [
        CircleAvatar(
          radius: 13,
          backgroundColor: done ? const Color(0xFFE07A3F) : const Color(0xFF1F2A44),
          child: done
              ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
              : Text('$n', style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700)),
        ),
        const SizedBox(width: 10),
        Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        if (done) ...[
          const SizedBox(width: 8),
          const Text('완료', style: TextStyle(color: Color(0xFFB0773F), fontWeight: FontWeight.w700)),
        ],
      ]);
}

class _PhoneVerify extends StatefulWidget {
  const _PhoneVerify();
  @override
  State<_PhoneVerify> createState() => _PhoneVerifyState();
}

class _PhoneVerifyState extends State<_PhoneVerify> {
  final _phone = TextEditingController();
  final _code = TextEditingController();
  String? _verificationId;
  bool _busy = false;

  @override
  void dispose() {
    _phone.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() f) async {
    setState(() => _busy = true);
    try {
      await f();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _send() {
    final e164 = toE164(_phone.text);
    if (e164 == null) {
      toast(context, '휴대폰 번호를 확인해 주세요. 예: 010-1234-5678');
      return;
    }
    _run(() async {
      final id = await Repo.instance.sendPhoneCode(e164);
      if (mounted) setState(() => _verificationId = id);
    });
  }

  void _confirm() => _run(() async {
        await Repo.instance.confirmPhoneCode(_verificationId!, _code.text.trim());
        if (mounted) toast(context, '전화번호 인증을 마쳤어요.');
      });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('내 번호로 인증해야 상대 연락처에 있는 나도 서로 숨길 수 있어요. 번호는 다른 회원에게 보이지 않아요.'),
        const SizedBox(height: 12),
        TextField(
          scrollPadding: fieldScrollPadding,
          controller: _phone,
          enabled: _verificationId == null,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(labelText: '휴대폰 번호', hintText: '010-1234-5678'),
        ),
        const SizedBox(height: 10),
        if (_verificationId == null)
          FilledButton(onPressed: _busy ? null : _send, child: const Text('인증번호 받기'))
        else ...[
          TextField(
            scrollPadding: fieldScrollPadding,
            controller: _code,
            autofocus: true,
            keyboardType: TextInputType.number,
            maxLength: 6,
            decoration: const InputDecoration(labelText: '인증번호 6자리'),
          ),
          FilledButton(onPressed: _busy ? null : _confirm, child: const Text('확인')),
          TextButton(onPressed: () => setState(() => _verificationId = null), child: const Text('번호 다시 입력')),
        ],
      ]),
    );
  }
}

class _ContactsPart extends StatefulWidget {
  const _ContactsPart({required this.count});
  final int count;
  @override
  State<_ContactsPart> createState() => _ContactsPartState();
}

class _ContactsPartState extends State<_ContactsPart> {
  bool _busy = false;

  Future<void> _pick() async {
    setState(() => _busy = true);
    try {
      final contacts = await readPhoneContacts();
      if (!mounted) return;
      if (contacts == null) {
        toast(context, '연락처 접근을 허용해야 쓸 수 있어요. 휴대폰 설정에서 허용해 주세요.');
        return;
      }
      if (contacts.isEmpty) {
        toast(context, '휴대폰 번호가 있는 연락처가 없어요.');
        return;
      }
      final chosen = await Navigator.push<List<PhoneContact>>(
        context,
        MaterialPageRoute(builder: (_) => _ContactPicker(contacts: contacts)),
      );
      if (chosen == null) return;
      await Repo.instance.setAvoidContacts([for (final c in chosen) ...c.numbers]);
      if (mounted) toast(context, '연락처 ${chosen.length}명을 등록했어요. 이 사람들과는 서로 보이지 않아요.');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _off() async {
    setState(() => _busy = true);
    try {
      await Repo.instance.setAvoidContacts(const []);
      if (mounted) toast(context, '아는 사람 피하기를 껐어요. 등록한 연락처는 지웠어요.');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (widget.count > 0) ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF6EF),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFF0C9AE)),
            ),
            child: Text('연락처 ${widget.count}개를 피하고 있어요',
                style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF9A4418))),
          ),
          const SizedBox(height: 12),
          FilledButton(onPressed: _busy ? null : _pick, child: const Text('연락처 다시 고르기')),
          TextButton(onPressed: _busy ? null : _off, child: const Text('끄기 (등록한 연락처 지우기)')),
        ] else ...[
          const Text('연락처에서 피하고 싶은 사람을 고르세요. 처음에는 모두 골라져 있어요.'),
          const SizedBox(height: 12),
          FilledButton(onPressed: _busy ? null : _pick, child: const Text('연락처 불러오기')),
        ],
      ]),
    );
  }
}

/// 연락처 목록에서 피할 사람 고르기 (처음엔 모두 선택)
class _ContactPicker extends StatefulWidget {
  const _ContactPicker({required this.contacts});
  final List<PhoneContact> contacts;
  @override
  State<_ContactPicker> createState() => _ContactPickerState();
}

class _ContactPickerState extends State<_ContactPicker> {
  late final Set<int> _on = {for (var i = 0; i < widget.contacts.length; i++) i};

  @override
  Widget build(BuildContext context) {
    final all = _on.length == widget.contacts.length;
    return Scaffold(
      appBar: AppBar(title: const Text('피할 연락처 고르기')),
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 12, 4),
          child: Row(children: [
            Text('${_on.length}명 선택됨', style: const TextStyle(fontWeight: FontWeight.w700)),
            const Spacer(),
            TextButton(
              onPressed: () => setState(() => all
                  ? _on.clear()
                  : _on.addAll([for (var i = 0; i < widget.contacts.length; i++) i])),
              child: Text(all ? '전체 해제' : '전체 선택'),
            ),
          ]),
        ),
        const Divider(height: 1),
        Expanded(
          child: ListView.builder(
            itemCount: widget.contacts.length,
            itemBuilder: (_, i) {
              final c = widget.contacts[i];
              return CheckboxListTile(
                value: _on.contains(i),
                onChanged: (v) => setState(() => v == true ? _on.add(i) : _on.remove(i)),
                title: Text(c.name),
                activeColor: const Color(0xFF1F2A44),
              );
            },
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: FilledButton(
              onPressed: () => Navigator.pop(context, [for (final i in _on) widget.contacts[i]]),
              child: const Text('완료'),
            ),
          ),
        ),
      ]),
    );
  }
}
