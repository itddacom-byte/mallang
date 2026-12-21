import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../data/repo.dart';
import 'widgets.dart';

/// 처음 프로필 만들기와 '내 정보 > 프로필 수정'에서 함께 씁니다.
class ProfileEditScreen extends StatefulWidget {
  const ProfileEditScreen({super.key, this.initial});
  final Profile? initial;

  @override
  State<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends State<ProfileEditScreen> {
  static const maxPhotos = 6;
  final _form = GlobalKey<FormState>();
  late final _nick = TextEditingController(text: widget.initial?.nick);
  late final _age = TextEditingController(text: widget.initial?.age.toString());
  late final _area = TextEditingController(text: widget.initial?.area);
  late final _job = TextEditingController(text: widget.initial?.job);
  late final _intro = TextEditingController(text: widget.initial?.intro);
  late final _tags = TextEditingController(text: widget.initial?.tags.join(', '));
  late final _question = TextEditingController(text: widget.initial?.question);
  late String _gender = widget.initial?.gender ?? 'm';
  late String _lookingFor = widget.initial?.lookingFor ?? 'f';
  /// 기존 사진은 Storage 경로(String), 새로 고른 사진은 File
  late final List<Object> _photos = [...?widget.initial?.photos];
  bool _busy = false;

  Future<void> _addPhoto() async {
    if (Repo.instance.isDemo) {
      // 체험판은 휴대폰 사진 대신 예시 그림을 넣습니다.
      final base = _gender == 'm' ? 'me' : 'mef';
      final next = ['demo/${base}_1.jpg', 'demo/${base}_2.jpg'].where((p) => !_photos.contains(p)).firstOrNull;
      if (next == null) {
        toast(context, '체험판에서는 예시 사진 2장까지만 넣을 수 있어요.');
      } else {
        setState(() => _photos.add(next));
      }
      return;
    }
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1440, imageQuality: 85);
    if (x != null) setState(() => _photos.add(File(x.path)));
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_photos.isEmpty) {
      toast(context, '사진을 한 장 이상 올려 주세요. 첫 사진이 대표 사진이 돼요.');
      return;
    }
    setState(() => _busy = true);
    try {
      await Repo.instance.saveProfile(
        Profile(
          uid: Repo.instance.uid,
          nick: _nick.text.trim(),
          age: int.parse(_age.text.trim()),
          gender: _gender,
          lookingFor: _lookingFor,
          area: _area.text.trim(),
          job: _job.text.trim(),
          intro: _intro.text.trim(),
          question: _question.text.trim(),
          photos: const [],
          tags: _tags.text.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).take(5).toList(),
        ),
        photos: _photos,
      );
      if (mounted && widget.initial != null) Navigator.pop(context);
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String? _required(String? v) => (v == null || v.trim().isEmpty) ? '입력해 주세요' : null;

  Widget _photoTile(int i) {
    final item = _photos[i];
    final img = item is File ? Image.file(item, fit: BoxFit.cover) : StoragePhoto(path: item as String);
    return Stack(fit: StackFit.expand, children: [
      ClipRRect(borderRadius: BorderRadius.circular(14), child: img),
      if (i == 0) const Positioned(left: 6, bottom: 6, child: Pill('대표')),
      Positioned(
        right: 2,
        top: 2,
        child: IconButton.filledTonal(
          tooltip: '사진 빼기',
          iconSize: 18,
          onPressed: () => setState(() => _photos.removeAt(i)),
          icon: const Icon(Icons.close),
        ),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.initial == null ? '프로필 만들기' : '프로필 수정')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text('사진 (최대 $maxPhotos장)', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            const Text('얼굴이 잘 보이는 사진일수록 대화 신청을 많이 받아요.'),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 3 / 4,
              children: [
                for (var i = 0; i < _photos.length; i++) _photoTile(i),
                if (_photos.length < maxPhotos)
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: Size.zero,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: _addPhoto,
                    child: const Icon(Icons.add_a_photo_outlined),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            TextFormField(controller: _nick, decoration: const InputDecoration(labelText: '닉네임'), validator: _required, maxLength: 12),
            TextFormField(
              controller: _age,
              decoration: const InputDecoration(labelText: '나이'),
              keyboardType: TextInputType.number,
              validator: (v) {
                final n = int.tryParse(v ?? '');
                return (n == null || n < 19 || n > 99) ? '만 19세 이상만 이용할 수 있어요' : null;
              },
            ),
            const SizedBox(height: 16),
            _choice('나는', _gender, (v) => setState(() => _gender = v)),
            const SizedBox(height: 12),
            _choice('만나고 싶은 사람', _lookingFor, (v) => setState(() => _lookingFor = v)),
            const SizedBox(height: 16),
            TextFormField(controller: _area, decoration: const InputDecoration(labelText: '지역 (예: 서울 마포)'), validator: _required, maxLength: 30),
            TextFormField(controller: _job, decoration: const InputDecoration(labelText: '하는 일'), validator: _required, maxLength: 30),
            TextFormField(
              controller: _intro,
              decoration: const InputDecoration(labelText: '소개글'),
              minLines: 3,
              maxLines: 6,
              maxLength: 500,
              validator: (v) => (v == null || v.trim().length < 10) ? '10자 이상 써 주세요' : null,
            ),
            TextFormField(controller: _tags, decoration: const InputDecoration(labelText: '관심사 (쉼표로 구분, 최대 5개)')),
            const SizedBox(height: 16),
            TextFormField(
              controller: _question,
              decoration: const InputDecoration(labelText: '첫 질문', hintText: '나에게 대화를 신청하는 사람이 답할 질문'),
              validator: _required,
              maxLength: 60,
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: _busy ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('저장하기'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _choice(String label, String value, ValueChanged<String> onChanged) {
    return Row(children: [
      Expanded(child: Text(label)),
      SegmentedButton<String>(
        segments: const [
          ButtonSegment(value: 'm', label: Text('남성')),
          ButtonSegment(value: 'f', label: Text('여성')),
        ],
        selected: {value},
        onSelectionChanged: (s) => onChanged(s.first),
      ),
    ]);
  }

  @override
  void dispose() {
    for (final c in [_nick, _age, _area, _job, _intro, _tags, _question]) {
      c.dispose();
    }
    super.dispose();
  }
}
