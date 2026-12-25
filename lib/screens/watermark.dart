import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// 사진 위에 흐리게 깔 '보는 사람' 표시. 로그인 후 HomeScreen 에서 정합니다.
final viewerMark = ValueNotifier<String>('');

/// 보는 사람의 닉네임과 회원 코드로 표시를 만듭니다. 캡처가 퍼지면 누가 찍었는지 알 수 있어요.
String markFor(String nick, String uid) {
  final code = uid.length >= 6 ? uid.substring(0, 6).toUpperCase() : 'DEMO01';
  return '$nick · $code';
}

/// 자식 위에 보는 사람 표시를 비스듬히 반복해서 흐리게 그립니다. 터치는 그대로 통과해요.
class Watermark extends StatelessWidget {
  const Watermark({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(fit: StackFit.passthrough, children: [
      child,
      Positioned.fill(
        child: IgnorePointer(
          child: ValueListenableBuilder<String>(
            valueListenable: viewerMark,
            builder: (_, text, _) => text.isEmpty ? const SizedBox.shrink() : CustomPaint(painter: _MarkPainter(text)),
          ),
        ),
      ),
    ]);
  }
}

class _MarkPainter extends CustomPainter {
  _MarkPainter(this.text);
  final String text;

  @override
  void paint(Canvas canvas, Size size) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(
          color: Color(0x40FFFFFF),
          fontSize: 13,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.4,
          shadows: [Shadow(color: Color(0x14000000), blurRadius: 2)],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final stepX = tp.width + 48;
    const stepY = 70.0;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(-math.pi / 9);
    final r = math.sqrt(size.width * size.width + size.height * size.height) / 2 + stepX;
    var row = 0;
    for (var y = -r; y < r; y += stepY, row++) {
      final shift = row.isOdd ? stepX / 2 : 0.0;
      for (var x = -r - shift; x < r; x += stepX) {
        tp.paint(canvas, Offset(x, y));
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MarkPainter old) => old.text != text;
}
