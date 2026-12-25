import 'package:flutter_contacts/flutter_contacts.dart';

import '../data/phone.dart';
import '../data/repo.dart';

/// 휴대폰 연락처를 읽어 휴대폰 번호가 있는 사람만 돌려줍니다. 허용하지 않으면 null.
/// 번호는 이 기기 안에서만 쓰이고, 서버로는 해시로 바꾼 값만 갑니다 (Repo.setAvoidContacts).
Future<List<PhoneContact>?> readPhoneContacts() async {
  final demo = Repo.instance.demoContacts();
  if (demo != null) return demo;
  final status = await FlutterContacts.permissions.request(PermissionType.read);
  if (status != PermissionStatus.granted && status != PermissionStatus.limited) return null;
  final all = await FlutterContacts.getAll(properties: {ContactProperty.name, ContactProperty.phone});
  final out = <PhoneContact>[];
  for (final c in all) {
    final nums = {for (final p in c.phones) ?toE164(p.normalizedNumber ?? p.number)}.toList();
    if (nums.isEmpty) continue;
    out.add(PhoneContact(name: (c.displayName ?? '').trim().isEmpty ? nums.first : c.displayName!.trim(), numbers: nums));
  }
  out.sort((a, b) => a.name.compareTo(b.name));
  return out;
}
