import { onDocumentCreated, onDocumentUpdated, onDocumentWritten } from 'firebase-functions/v2/firestore';
import { FieldValue } from 'firebase-admin/firestore';
import { getMessaging } from 'firebase-admin/messaging';
import { logger } from 'firebase-functions/v2';
import {
  HIDE_AFTER_REPORTS, REGION, WELCOME_HEARTS, db, matchRef, pairId, privateRef, userRef,
} from './core';

/** 앱 사용자에게 푸시 알림을 보냅니다. 만료된 토큰은 정리합니다. */
export async function notify(uid: string, title: string, body: string, data: Record<string, string>): Promise<void> {
  const snap = await privateRef(uid).get();
  const tokens = (snap.get('fcmTokens') as string[] | undefined) ?? [];
  if (tokens.length === 0) return;
  const res = await getMessaging().sendEachForMulticast({
    tokens,
    notification: { title, body },
    data,
    apns: { payload: { aps: { sound: 'default' } } },
    android: { priority: 'high', notification: { channelId: 'chat' } },
  });
  const dead = res.responses
    .map((r, i) => (!r.success && r.error?.code === 'messaging/registration-token-not-registered' ? tokens[i] : null))
    .filter((t): t is string => t !== null);
  if (dead.length) await privateRef(uid).update({ fcmTokens: FieldValue.arrayRemove(...dead) });
}

async function nick(uid: string): Promise<string> {
  return ((await userRef(uid).get()).get('nick') as string | undefined) ?? '누군가';
}

/** 처음 프로필을 만들면 지갑을 만들고 가입 축하 하트를 줍니다. */
export const onProfileCreated = onDocumentCreated({ document: 'users/{uid}', region: REGION }, async (e) => {
  const uid = e.params.uid;
  await db.runTransaction(async (tx) => {
    const w = await tx.get(privateRef(uid));
    if (w.get('welcomed')) return;
    tx.set(privateRef(uid), { hearts: FieldValue.increment(WELCOME_HEARTS), welcomed: true }, { merge: true });
    tx.set(userRef(uid), { active: true, verified: false, responseRate: 100 }, { merge: true });
    tx.create(privateRef(uid).collection('ledger').doc(), { delta: WELCOME_HEARTS, reason: 'welcome', at: FieldValue.serverTimestamp() });
  });
});

/** 새 메시지: 대화방 미리보기를 갱신하고 상대에게 알림 */
export const onMessageCreated = onDocumentCreated(
  { document: 'matches/{matchId}/messages/{msgId}', region: REGION },
  async (e) => {
    const msg = e.data?.data();
    if (!msg) return;
    const m = await matchRef(e.params.matchId).get();
    if (m.get('status') !== 'active') return; // 첫 신청 메시지는 sendRequest가 처리
    await m.ref.update({ lastText: msg.text, lastAt: msg.sentAt ?? FieldValue.serverTimestamp(), lastSender: msg.sender });
    const other = (m.get('users') as string[]).find((u) => u !== msg.sender);
    if (other) await notify(other, await nick(msg.sender), String(msg.text).slice(0, 80), { matchId: m.id, type: 'message' });
  },
);

/** 신청이 들어왔을 때, 수락됐을 때 알림 */
export const onMatchWritten = onDocumentWritten({ document: 'matches/{matchId}', region: REGION }, async (e) => {
  const before = e.data?.before.data();
  const after = e.data?.after.data();
  if (!after) return;
  const requester = after.requester as string;
  const receiver = (after.users as string[]).find((u) => u !== requester)!;
  const was = before?.status;
  if (after.status === 'pending' && was !== 'pending') {
    await notify(receiver, '새 대화 신청', `${await nick(requester)}님이 한마디를 건넸어요`, { matchId: e.params.matchId, type: 'request' });
  } else if (after.status === 'active' && was === 'pending') {
    await notify(requester, '대화가 시작됐어요', `${await nick(receiver)}님이 신청을 수락했어요`, { matchId: e.params.matchId, type: 'accepted' });
  }
});

/** 신고: 서로 차단하고, 여러 명에게 신고된 계정은 둘러보기에서 숨깁니다. */
export const onReportCreated = onDocumentCreated({ document: 'reports/{id}', region: REGION }, async (e) => {
  const r = e.data?.data();
  if (!r) return;
  const reporter = r.reporter as string;
  const target = r.target as string;
  const batch = db.batch();
  batch.set(privateRef(reporter).collection('blocks').doc(target), { at: FieldValue.serverTimestamp(), reason: 'report' });
  const m = await matchRef(pairId(reporter, target)).get();
  if (m.exists) batch.update(m.ref, { status: 'blocked' });
  const mod = db.collection('moderation').doc(target);
  batch.set(mod, { reporters: FieldValue.arrayUnion(reporter), lastReportAt: FieldValue.serverTimestamp() }, { merge: true });
  await batch.commit();

  const reporters = ((await mod.get()).get('reporters') as string[] | undefined) ?? [];
  if (reporters.length >= HIDE_AFTER_REPORTS) {
    await userRef(target).set({ active: false }, { merge: true });
    logger.warn('신고 누적으로 숨김 처리', { target, count: reporters.length });
  }
});

/** 인증 셀카: 운영자가 콘솔에서 status를 approved로 바꾸면 배지를 답니다. */
export const onVerificationUpdated = onDocumentUpdated({ document: 'verifications/{uid}', region: REGION }, async (e) => {
  const after = e.data?.after.data();
  if (!after) return;
  const verified = after.status === 'approved';
  await userRef(e.params.uid).set({ verified }, { merge: true });
  if (after.status !== e.data?.before.data()?.status && (after.status === 'approved' || after.status === 'rejected')) {
    await notify(
      e.params.uid,
      verified ? '인증 완료' : '인증 반려',
      verified ? '프로필에 인증 배지가 붙었어요' : '셀카 인증이 반려됐어요. 얼굴이 잘 보이게 다시 찍어 주세요.',
      { type: 'verification' },
    );
  }
});
