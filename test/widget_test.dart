import 'package:flutter_test/flutter_test.dart';
import 'package:cheotdaum/data/models.dart';

void main() {
  test('대화방 id는 순서와 상관없이 같다', () {
    expect(pairId('b', 'a'), 'a_b');
    expect(pairId('a', 'b'), 'a_b');
  });

  test('한국 시간 기준 날짜는 서버와 같은 방식으로 계산한다', () {
    expect(kstDay(DateTime.utc(2026, 12, 20, 14, 59)), '2026-12-20');
    expect(kstDay(DateTime.utc(2026, 12, 20, 15, 0)), '2026-12-21');
  });
}
