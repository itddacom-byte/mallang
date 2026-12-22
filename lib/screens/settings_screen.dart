import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../data/models.dart';
import '../data/repo.dart';
import 'plus_screen.dart';
import 'profile_edit_screen.dart';
import 'store_screen.dart';
import 'verification_screen.dart';
import 'widgets.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.me, required this.wallet});
  final Profile me;
  final Wallet wallet;

  void _push(BuildContext context, Widget page) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => page));

  Future<void> _delete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('정말 탈퇴할까요?'),
        content: const Text('사진, 프로필, 대화, 남은 하트가 모두 지워지고 되돌릴 수 없어요.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('취소')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(c).colorScheme.error, minimumSize: const Size(88, 44)),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('탈퇴하기'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await Repo.instance.deleteAccount();
    } catch (e) {
      if (context.mounted) toast(context, friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return ListView(padding: const EdgeInsets.symmetric(vertical: 12), children: [
      ListTile(
        leading: Avatar(photos: me.photos, size: 56),
        title: Row(children: [
          Text('${me.nick}, ${me.age}', style: t.titleLarge),
          if (me.verified) ...[const SizedBox(width: 6), const Icon(Icons.verified, size: 18, color: Color(0xFF1D5FA8))],
        ]),
        subtitle: Text('응답률 ${me.responseRate}%'),
      ),
      const SizedBox(height: 8),
      ListTile(
        leading: const Icon(Icons.favorite_outline),
        title: const Text('하트 충전'),
        trailing: Text('${wallet.hearts}개'),
        onTap: () => _push(context, const StoreScreen()),
      ),
      ListTile(
        leading: const Icon(Icons.auto_awesome_outlined),
        title: const Text('받은 관심 보기 구독'),
        trailing: Text(wallet.plus ? '구독 중' : '${AppConfig.plusPriceFallback}${AppConfig.plusPriceIsTemporary ? ' (임시)' : ''}'),
        onTap: () => _push(context, const PlusScreen()),
      ),
      ListTile(leading: const Icon(Icons.edit_outlined), title: const Text('프로필 수정'), onTap: () => _push(context, ProfileEditScreen(initial: me))),
      ListTile(leading: const Icon(Icons.verified_user_outlined), title: const Text('셀카 인증'), onTap: () => _push(context, const VerificationScreen())),
      if (AppConfig.useLocation)
        SwitchListTile(
          secondary: const Icon(Icons.near_me_outlined),
          title: const Text('가까운 사람 거리 보기'),
          subtitle: const Text('대략적인 거리만 보여요. 정확한 위치는 공개되지 않아요.'),
          value: wallet.locationOn,
          onChanged: (on) async {
            try {
              if (on) {
                final ok = await Repo.instance.enableLocation();
                if (!ok && context.mounted) toast(context, '휴대폰 설정에서 위치 권한을 허용해 주세요.');
              } else {
                await Repo.instance.disableLocation();
              }
            } catch (e) {
              if (context.mounted) toast(context, friendlyError(e));
            }
          },
        ),
      const Divider(),
      ListTile(title: const Text('이용약관'), onTap: () => launchUrl(Uri.parse(AppConfig.termsUrl))),
      ListTile(title: const Text('개인정보처리방침'), onTap: () => launchUrl(Uri.parse(AppConfig.privacyUrl))),
      if (AppConfig.useLocation)
        ListTile(title: const Text('위치기반서비스 이용약관'), onTap: () => launchUrl(Uri.parse(AppConfig.locationTermsUrl))),
      ListTile(
        title: const Text('고객센터'),
        subtitle: const Text(AppConfig.supportEmail),
        onTap: () => launchUrl(Uri.parse('mailto:${AppConfig.supportEmail}')),
      ),
      const Divider(),
      ListTile(title: const Text('로그아웃'), onTap: () async {
          try {
            await Repo.instance.signOut();
          } catch (e) {
            if (context.mounted) toast(context, friendlyError(e));
          }
        }),
      ListTile(
        title: Text('회원 탈퇴', style: TextStyle(color: Theme.of(context).colorScheme.error)),
        onTap: () => _delete(context),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
        child: Text(
          AppConfig.businessInfo.join('\n'),
          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey.shade600, height: 1.6),
        ),
      ),
    ]);
  }
}
