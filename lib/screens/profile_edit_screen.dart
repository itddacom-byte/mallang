import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../data/presets.dart';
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
  late final _tags = <String>{...?widget.initial?.tags};
  late final _question = TextEditingController(text: widget.initial?.question);
  /// 추천 질문 중 하나를 골랐으면 그 문장, 직접 쓰기면 null
  late String? _preset = questionPresets.contains(widget.initial?.question) ? widget.initial!.question : null;
  late bool _customQuestion = widget.initial != null && _preset == null;
  late String _gender = widget.initial?.gender ?? 'm';
  late String _lookingFor = widget.initial?.lookingFor ?? 'f';
  /// 기존 사진은 Storage 경로(String), 새로 고른 사진은 File
  late final List<Object> _photos = [...?widget.initial?.photos];
  bool _busy = false;

  Future<void> _addPhoto() async {
    if (Repo.instance.isDemo) {
      await _addDemoPhoto();
      return;
    }
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1440, imageQuality: 85);
    if (x != null) setState(() => _photos.add(File(x.path)));
  }

  /// 체험판: 갤러리에서 고르거나(사진은 이 화면 안에만 있고 어디에도 올라가지 않아요) 예시 그림을 넣습니다.
  Future<void> _addDemoPhoto() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('갤러리에서 고르기'),
            subtitle: const Text('체험판에서는 사진이 어디에도 올라가지 않아요'),
            onTap: () => Navigator.pop(c, 'gallery'),
          ),
          ListTile(
            leading: const Icon(Icons.face_retouching_natural_outlined),
            title: const Text('예시 사진 넣기'),
            onTap: () => Navigator.pop(c, 'sample'),
          ),
        ]),
      ),
    );
    if (choice == 'sample') {
      final base = _gender == 'm' ? 'me' : 'mef';
      final next = ['demo/${base}_1.jpg', 'demo/${base}_2.jpg'].where((p) => !_photos.contains(p)).firstOrNull;
      if (next == null) {
        if (mounted) toast(context, '예시 사진은 2장까지 있어요. 갤러리에서 골라 보세요.');
      } else {
        setState(() => _photos.add(next));
      }
    } else if (choice == 'gallery') {
      try {
        final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1440, imageQuality: 85);
        if (x == null) return;
        final path = Repo.instance.addPickedPhoto(await x.readAsBytes());
        if (mounted) setState(() => _photos.add(path));
      } catch (_) {
        if (mounted) toast(context, '이 화면에서는 갤러리를 열 수 없어요. 예시 사진을 넣어 보세요.');
      }
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (!_customQuestion && _preset == null) {
      toast(context, '첫 질문을 하나 골라 주세요.');
      return;
    }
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
          question: (_customQuestion ? _question.text : _preset ?? '').trim(),
          photos: const [],
          tags: _tags.take(maxTags).toList(),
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
            TextFormField(scrollPadding: fieldScrollPadding, controller: _nick, decoration: const InputDecoration(labelText: '닉네임'), validator: _required, maxLength: 12),
            TextFormField(scrollPadding: fieldScrollPadding, 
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
            TextFormField(scrollPadding: fieldScrollPadding, controller: _area, decoration: const InputDecoration(labelText: '지역 (예: 서울 마포)'), validator: _required, maxLength: 30),
            TextFormField(scrollPadding: fieldScrollPadding, controller: _job, decoration: const InputDecoration(labelText: '하는 일'), validator: _required, maxLength: 30),
            TextFormField(scrollPadding: fieldScrollPadding, 
              controller: _intro,
              decoration: const InputDecoration(labelText: '소개글'),
              minLines: 3,
              maxLines: 6,
              maxLength: 500,
              validator: (v) => (v == null || v.trim().length < 10) ? '10자 이상 써 주세요' : null,
            ),
            const SizedBox(height: 8),
            _InterestPicker(
              selected: _tags,
              onToggle: (tag) => setState(() {
                if (!_tags.remove(tag)) {
                  if (_tags.length >= maxTags) {
                    toast(context, '관심사는 $maxTags개까지 고를 수 있어요.');
                  } else {
                    _tags.add(tag);
                  }
                }
              }),
            ),
            const SizedBox(height: 24),
            Text('첫 질문', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            const Text('나에게 대화를 신청하는 사람이 한마디로 답할 질문이에요.'),
            const SizedBox(height: 8),
            for (final q in questionPresets)
              _QuestionTile(
                text: q,
                selected: !_customQuestion && _preset == q,
                onTap: () => setState(() {
                  _preset = q;
                  _customQuestion = false;
                }),
              ),
            _QuestionTile(
              text: '직접 쓸게요',
              selected: _customQuestion,
              onTap: () => setState(() => _customQuestion = true),
            ),
            if (_customQuestion)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: TextFormField(scrollPadding: fieldScrollPadding, 
                  controller: _question,
                  autofocus: _question.text.isEmpty,
                  decoration: const InputDecoration(labelText: '내 첫 질문', hintText: '예: 요즘 제일 맛있게 먹은 음식은?'),
                  validator: _required,
                  maxLength: 60,
                ),
              ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: _busy ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('저장하기'),
            ),
            SizedBox(height: keyboardSpacer),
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
    for (final c in [_nick, _age, _area, _job, _intro, _question]) {
      c.dispose();
    }
    super.dispose();
  }
}

/// 분류별 관심사 칩. 목록에 없는 기존 관심사도 함께 보여줍니다.
class _InterestPicker extends StatelessWidget {
  const _InterestPicker({required this.selected, required this.onToggle});
  final Set<String> selected;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final known = {for (final (_, items) in interestGroups) ...items};
    final extra = selected.where((s) => !known.contains(s)).toList();
    Widget chips(List<String> items) => Wrap(spacing: 6, runSpacing: 6, children: [
          for (final tag in items)
            FilterChip(
              label: Text(tag),
              selected: selected.contains(tag),
              onSelected: (_) => onToggle(tag),
              showCheckmark: false,
              selectedColor: const Color(0xFFFCEBDF),
              side: BorderSide(color: selected.contains(tag) ? const Color(0xFFE07A3F) : const Color(0xFFDADDE3)),
              labelStyle: TextStyle(
                color: selected.contains(tag) ? const Color(0xFF9A4418) : null,
                fontWeight: selected.contains(tag) ? FontWeight.w700 : null,
              ),
            ),
        ]);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Text('관심사', style: t.titleMedium),
        const Spacer(),
        Text('${selected.length}/$maxTags', style: t.bodyMedium),
      ]),
      const SizedBox(height: 4),
      const Text('나를 잘 보여 주는 관심사를 골라 주세요.'),
      if (extra.isNotEmpty) ...[const SizedBox(height: 12), chips(extra)],
      for (final (group, items) in interestGroups) ...[
        const SizedBox(height: 12),
        Text(group, style: t.labelLarge),
        const SizedBox(height: 6),
        chips(items),
      ],
    ]);
  }
}

class _QuestionTile extends StatelessWidget {
  const _QuestionTile({required this.text, required this.selected, required this.onTap});
  final String text;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: selected ? c.primary : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: selected ? c.primary : const Color(0xFFDADDE3)),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(children: [
              Expanded(child: Text(text, style: TextStyle(color: selected ? Colors.white : null))),
              if (selected) const Icon(Icons.check, color: Colors.white, size: 20),
            ]),
          ),
        ),
      ),
    );
  }
}
