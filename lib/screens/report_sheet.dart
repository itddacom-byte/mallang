import 'package:material_ui/material_ui.dart';

import '../data/repo.dart';
import 'widgets.dart';

const _reasons = {
  'abuse': '욕설·비방·괴롭힘',
  'sexual': '성적인 메시지나 사진',
  'scam': '사기·금전 요구·홍보',
  'fake': '다른 사람 사진 도용·허위 프로필',
  'minor': '미성년자로 보여요',
  'other': '기타',
};

/// 신고하면 바로 서로 차단되고, 운영자가 검토합니다. 신고했으면 true.
Future<bool> showReportSheet(BuildContext context, {required String target, String? matchId}) async {
  final reason = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (c) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Padding(padding: EdgeInsets.all(8), child: Text('신고 사유를 골라 주세요', style: TextStyle(fontWeight: FontWeight.w700))),
        for (final e in _reasons.entries) ListTile(title: Text(e.value), onTap: () => Navigator.pop(c, e.key)),
      ]),
    ),
  );
  if (reason == null) return false;
  try {
    await Repo.instance.report(target, reason, matchId: matchId);
    if (context.mounted) toast(context, '신고가 접수됐어요. 이 사람은 더 이상 보이지 않아요.');
    return true;
  } catch (e) {
    if (context.mounted) toast(context, friendlyError(e));
    return false;
  }
}
