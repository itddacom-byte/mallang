import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _pw = TextEditingController();
  bool _signUp = false;
  bool _busy = false;
  String? _error;

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final auth = FirebaseAuth.instance;
    try {
      if (_signUp) {
        await auth.createUserWithEmailAndPassword(email: _email.text.trim(), password: _pw.text);
      } else {
        await auth.signInWithEmailAndPassword(email: _email.text.trim(), password: _pw.text);
      }
    } on FirebaseAuthException catch (e) {
      setState(() => _error = _message(e.code));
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
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('비밀번호 재설정 메일을 보냈어요.')));
      }
    } on FirebaseAuthException catch (e) {
      setState(() => _error = _message(e.code));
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
              const SizedBox(height: 48),
              Text('첫닿음', style: t.displaySmall?.copyWith(fontWeight: FontWeight.w900)),
              const SizedBox(height: 8),
              Text('보고, 한마디 건네고, 답은 꼭 받는 소개팅', style: t.bodyLarge),
              const SizedBox(height: 40),
              TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                decoration: const InputDecoration(labelText: '이메일'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _pw,
                obscureText: true,
                autofillHints: [_signUp ? AutofillHints.newPassword : AutofillHints.password],
                decoration: const InputDecoration(labelText: '비밀번호'),
                onSubmitted: (_) => _submit(),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ],
              const SizedBox(height: 24),
              FilledButton(onPressed: _busy ? null : _submit, child: Text(_signUp ? '가입하기' : '로그인')),
              TextButton(
                onPressed: () => setState(() => _signUp = !_signUp),
                child: Text(_signUp ? '이미 계정이 있어요' : '처음이에요, 가입할게요'),
              ),
              if (!_signUp) TextButton(onPressed: _reset, child: const Text('비밀번호를 잊었어요')),
            ],
          ),
        ),
      ),
    );
  }
}
