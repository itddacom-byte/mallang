import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../data/repo.dart';
import 'widgets.dart';

/// 앱 카메라로만 찍는 인증 셀카. 운영자가 프로필 사진과 같은 사람인지 확인합니다.
class VerificationScreen extends StatefulWidget {
  const VerificationScreen({super.key});
  @override
  State<VerificationScreen> createState() => _VerificationScreenState();
}

class _VerificationScreenState extends State<VerificationScreen> {
  bool _busy = false;

  Future<void> _shoot() async {
    if (Repo.instance.isDemo) {
      await Repo.instance.requestVerification(null);
      return;
    }
    final x = await ImagePicker().pickImage(
      source: ImageSource.camera, // 갤러리 사진은 받지 않습니다
      preferredCameraDevice: CameraDevice.front,
      maxWidth: 1080,
      imageQuality: 85,
    );
    if (x == null) return;
    setState(() => _busy = true);
    try {
      await Repo.instance.requestVerification(File(x.path));
      if (mounted) toast(context, '인증 요청을 보냈어요. 보통 하루 안에 결과를 알려드려요.');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('셀카 인증')),
      body: StreamBuilder<String?>(
        stream: Repo.instance.verificationStatus(),
        builder: (context, s) {
          final status = s.data;
          final (String title, String body) = switch (status) {
            'pending' => ('심사 중이에요', '운영자가 프로필 사진과 같은 사람인지 확인하고 있어요.'),
            'approved' => ('인증 완료', '프로필에 인증 배지가 붙었어요. 프로필 사진을 크게 바꾸면 다시 인증해 주세요.'),
            'rejected' => ('인증이 반려됐어요', '얼굴이 잘 보이게, 밝은 곳에서 다시 찍어 주세요.'),
            _ => ('인증 배지를 받아 보세요', '앱 카메라로 지금 셀카를 찍으면, 프로필 사진과 같은 사람인지 확인해 배지를 달아 드려요. 셀카는 다른 사람에게 보이지 않아요.'),
          };
          return ListView(padding: const EdgeInsets.all(24), children: [
            const Icon(Icons.verified_user_outlined, size: 64, color: Color(0xFF1D5FA8)),
            const SizedBox(height: 16),
            Text(title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(body, textAlign: TextAlign.center),
            const SizedBox(height: 32),
            if (status != 'pending' && status != 'approved')
              FilledButton.icon(
                onPressed: _busy ? null : _shoot,
                icon: const Icon(Icons.photo_camera_front_outlined),
                label: const Text('셀카 찍기'),
              ),
          ]);
        },
      ),
    );
  }
}
