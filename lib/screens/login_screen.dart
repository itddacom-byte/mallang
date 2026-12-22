import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuthException;
import 'package:material_ui/material_ui.dart';

import '../data/repo.dart';
import 'widgets.dart';

/// 이메일 가입·로그인. 처음 온 사람은 가입 화면부터 봅니다.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.startWithSignUp = false});
  final bool startWithSignUp;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _pw = TextEditingController();
  final _pw2 = TextEditingController();
  late bool _signUp = widget.startWithSignUp;
  bool _busy = false;
  String? _error;

  Future<void> _submit() async {
    final email = _email.text.trim();
    final local = _signUp
        ? (!email.contains('@') || !email.contains('.')
            ? '이메일 형식을 확인해 주세요.'
            : _pw.text.length < 6
                ? '비밀번호는 6자 이상이어야 해요.'
                : _pw.text != _pw2.text
                    ? '비밀번호가 서로 달라요.'
                    : null)
        : null;
    if (local != null) {
      setState(() => _error = local);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_signUp) {
        await Repo.instance.signUp(email, _pw.text);
      } else {
        await Repo.instance.signIn(email, _pw.text);
      }
    } on FirebaseAuthException catch (e) {
      setState(() => _error = _message(e.code));
    } catch (e) {
      setState(() => _error = friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reset() async {
    final email = _email.text.trim();
    if (email.isEmpty) {
      setState(() => _error = '비밀번호를 찾을 이메일을 먼저 입력해 주세요.');
      return;
    }
    try {
      await Repo.instance.resetPassword(email);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('비밀번호 재설정 메일을 보냈어요.')));
      }
    } on FirebaseAuthException catch (e) {
      setState(() => _error = _message(e.code));
    } catch (e) {
      setState(() => _error = friendlyError(e));
    }
  }

  String _message(String code) => switch (code) {
        'invalid-email' => '이메일 형식을 확인해 주세요.',
        'weak-password' => '비밀번호는 6자 이상이어야 해요.',
        'email-already-in-use' => '이미 가입된 이메일이에요.',
        'invalid-credential' || 'wrong-password' || 'user-not-found' => '이메일 또는 비밀번호가 맞지 않아요.',
        'too-many-requests' => '시도가 너무 많아요. 잠시 후 다시 해 주세요.',
        _ => '문제가 생겼어요. 잠시 후 다시 시도해 주세요.',
      };

  @override
  void dispose() {
    _email.dispose();
    _pw.dispose();
    _pw2.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: AutofillGroup(
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              const SizedBox(height: 40),
              Row(children: [
                Image.asset('assets/brand/mark.png', height: 36),
                const SizedBox(width: 10),
                Text('첫닿음', style: t.headlineMedium?.copyWith(fontWeight: FontWeight.w900)),
              ]),
              const SizedBox(height: 28),
              Text(_signUp ? '회원가입' : '다시 만나서 반가워요',
                  style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text(
                _signUp ? '이메일로 가입하고 약관 동의, 프로필 작성을 마치면 바로 시작할 수 있어요.' : '가입한 이메일로 로그인해 주세요.',
                style: t.bodyMedium?.copyWith(color: const Color(0xFF5E6678)),
              ),
              if (Repo.instance.isDemo) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: const Color(0xFFFCEBDF), borderRadius: BorderRadius.circular(12)),
                  child: const Text('체험판이라 아무 이메일과 6자 이상 비밀번호로 가입돼요. 실제로 저장되지는 않아요.'),
                ),
              ],
              const SizedBox(height: 24),
              TextField(scrollPadding: fieldScrollPadding, 
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                decoration: const InputDecoration(labelText: '이메일'),
              ),
              const SizedBox(height: 12),
              TextField(scrollPadding: fieldScrollPadding, 
                controller: _pw,
                obscureText: true,
                autofillHints: [_signUp ? AutofillHints.newPassword : AutofillHints.password],
                decoration: InputDecoration(labelText: _signUp ? '비밀번호 (6자 이상)' : '비밀번호'),
                onSubmitted: _signUp ? null : (_) => _submit(),
              ),
              if (_signUp) ...[
                const SizedBox(height: 12),
                TextField(scrollPadding: fieldScrollPadding, 
                  controller: _pw2,
                  obscureText: true,
                  autofillHints: const [AutofillHints.newPassword],
                  decoration: const InputDecoration(labelText: '비밀번호 확인'),
                  onSubmitted: (_) => _submit(),
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ],
              const SizedBox(height: 24),
              FilledButton(onPressed: _busy ? null : _submit, child: Text(_signUp ? '가입하기' : '로그인')),
              TextButton(
                onPressed: () => setState(() {
                  _signUp = !_signUp;
                  _error = null;
                }),
                child: Text(_signUp ? '이미 계정이 있어요' : '처음이에요, 가입할게요'),
              ),
              if (!_signUp) TextButton(onPressed: _reset, child: const Text('비밀번호를 잊었어요')),

              SizedBox(height: keyboardSpacer),
            ],
          ),
        ),
      ),
    );
  }
}
