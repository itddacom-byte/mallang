import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../data/repo.dart';

/// Storage 경로의 사진을 보여줍니다.
class StoragePhoto extends StatefulWidget {
  const StoragePhoto({super.key, required this.path, this.fit = BoxFit.cover});
  final String path;
  final BoxFit fit;

  @override
  State<StoragePhoto> createState() => _StoragePhotoState();
}

class _StoragePhotoState extends State<StoragePhoto> {
  late Future<Uint8List?> _f = Repo.instance.photo(widget.path);

  @override
  void didUpdateWidget(StoragePhoto old) {
    super.didUpdateWidget(old);
    if (old.path != widget.path) _f = Repo.instance.photo(widget.path);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List?>(
      future: _f,
      builder: (context, s) {
        final b = s.data;
        if (b == null) {
          return ColoredBox(
            color: const Color(0xFFE9EBEF),
            child: s.connectionState == ConnectionState.done
                ? const Center(child: Icon(Icons.image_not_supported_outlined))
                : null,
          );
        }
        return Image.memory(b, fit: widget.fit, gaplessPlayback: true);
      },
    );
  }
}

class Avatar extends StatelessWidget {
  const Avatar({super.key, required this.photos, this.size = 48});
  final List<String> photos;
  final double size;

  @override
  Widget build(BuildContext context) {
    return ClipOval(
      child: SizedBox.square(
        dimension: size,
        child: photos.isEmpty ? const ColoredBox(color: Color(0xFFE9EBEF)) : StoragePhoto(path: photos.first),
      ),
    );
  }
}

class VerifiedBadge extends StatelessWidget {
  const VerifiedBadge({super.key});
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(99)),
      child: const Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.verified, size: 16, color: Color(0xFF1D5FA8)),
        SizedBox(width: 4),
        Text('인증 셀카', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF1D5FA8))),
      ]),
    );
  }
}

class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, this.bg = Colors.white, this.fg = const Color(0xFF4A5263)});
  final String text;
  final Color bg;
  final Color fg;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
        child: Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg)),
      );
}

void toast(BuildContext context, String message) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));

/// 웹 체험판은 휴대폰 키보드가 화면을 덮어도 앱이 알아채지 못할 때가 있어서,
/// 입력칸을 고르면 화면 위쪽으로 넉넉히 올려 줍니다. 실제 앱은 기본값을 씁니다.
EdgeInsets get fieldScrollPadding =>
    Repo.instance.isDemo ? const EdgeInsets.fromLTRB(20, 20, 20, 380) : const EdgeInsets.all(20);

/// 체험판에서 마지막 입력칸도 키보드 위로 올릴 수 있게 목록 끝에 두는 여백
double get keyboardSpacer => Repo.instance.isDemo ? 320 : 0;
