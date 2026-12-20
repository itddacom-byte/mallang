import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../data/repo.dart';

/// 가입 직후 약관·개인정보 동의와 만 19세 이상 확인 (국내 법령과 스토어 심사 대응)
class ConsentScreen extends StatefulWidget {
  const ConsentScreen({super.key});
  @override
  State<ConsentScreen> createState() => _ConsentScreenState();
}

class _ConsentScreenState extends State<ConsentScreen> {
  bool adult = false, terms = false, privacy = false, marketing = false, busy = false;

  bool get ready => adult && terms && privacy;

  Future<void> _save() async {
    setState(() => busy = true);
    try {
      await Repo.instance.saveConsents(marketing: marketing);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e))));
      if (mounted) setState(() => busy = false);
    }
  }

  Widget _row(String label, bool value, ValueChanged<bool> on, {String? url}) => CheckboxListTile(
        value: value,
        onChanged: (v) => setState(() => on(v ?? false)),
        controlAffinity: ListTileControlAffinity.leading,
        contentPadding: EdgeInsets.zero,
        title: Text(label),
        secondary: url == null
            ? null
            : TextButton(onPressed: () => launchUrl(Uri.parse(url)), child: const Text('보기')),
      );

  @override
  Widget build(BuildContext context) {
    final all = adult && terms && privacy && marketing;
    return Scaffold(
      appBar: AppBar(title: const Text('약관 동의')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text('${AppConfig.appName}을 시작하기 전에 확인해 주세요', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            CheckboxListTile(
              value: all,
              onChanged: (v) => setState(() => adult = terms = privacy = marketing = v ?? false),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              title: const Text('모두 동의', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
            const Divider(),
            _row('(필수) 만 19세 이상입니다', adult, (v) => adult = v),
            _row('(필수) 서비스 이용약관', terms, (v) => terms = v, url: AppConfig.termsUrl),
            _row('(필수) 개인정보 수집·이용', privacy, (v) => privacy = v, url: AppConfig.privacyUrl),
            _row('(선택) 이벤트·혜택 알림 받기', marketing, (v) => marketing = v),
            const SizedBox(height: 24),
            FilledButton(onPressed: ready && !busy ? _save : null, child: const Text('동의하고 시작하기')),
          ],
        ),
      ),
    );
  }
}
