import 'dart:convert';

import 'package:crypto/crypto.dart';

/// 연락처의 휴대폰 번호 하나
class PhoneContact {
  const PhoneContact({required this.name, required this.numbers});
  final String name;

  /// +82 형식으로 맞춘 번호들
  final List<String> numbers;
}

/// 한국 번호를 +82 형식으로 맞춥니다. 휴대폰 번호로 볼 수 없으면 null.
/// 예: 010-1234-5678 → +821012345678
String? toE164(String raw) {
  final plus = raw.trim().startsWith('+');
  final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
  String e164;
  if (plus) {
    e164 = '+$digits';
  } else if (digits.startsWith('82') && digits.length >= 11) {
    e164 = '+$digits';
  } else if (digits.startsWith('0')) {
    e164 = '+82${digits.substring(1)}';
  } else {
    return null;
  }
  // +82 10 xxxx xxxx 처럼 0 이 한 번 더 붙은 경우
  if (e164.startsWith('+820')) e164 = '+82${e164.substring(4)}';
  final n = e164.length - 1;
  return n >= 10 && n <= 15 ? e164 : null;
}

/// 서버로는 번호 대신 이 값만 보냅니다 (functions/src/avoid.ts 의 phoneDigest 와 같아야 해요).
String phoneDigest(String e164) => sha256.convert(utf8.encode(e164)).toString();
