import { onCall, HttpsError } from 'firebase-functions/v2/https';
import { onSchedule } from 'firebase-functions/v2/scheduler';
import { FieldValue, Timestamp } from 'firebase-admin/firestore';
import {
  DAILY_LIMIT, EXPIRE_HOURS, REGION, REQUEST_COST,
  addHearts, db, kstDay, matchRef, pairId, privateRef, recordResponse, requireAuth, userRef,
} from './core';

/** 대화 신청: 하트 차감, 하루 한도, 차단 확인, 대화방과 첫 메시지 생성을 한 번에 처리 */
export const sendRequest = onCall({ region: REGION }, async (req) => {
  const uid = requireAuth(req);
  const { to, answer } = (req.data ?? {}) as { to?: string; answer?: string };
  const text = (answer ?? '').trim();
  if (typeof to !== 'string' || !to || to === uid) throw new HttpsError('invalid-argument', '상대가 올바르지 않아요.');
  if (text.length < 5 || text.length > 300) throw new HttpsError('invalid-argument', '한마디는 5자 이상 300자 이하로 써 주세요.');

  const id = pairId(uid, to);
  const today = kstDay();
  await db.runTransaction(async (tx) => {
    const [me, them, wallet, m, blockedByThem, blockedByMe] = await Promise.all([
      tx.get(userRef(uid)),
      tx.get(userRef(to)),
      tx.get(privateRef(uid)),
      tx.get(matchRef(id)),
      tx.get(privateRef(to).collection('blocks').doc(uid)),
      tx.get(privateRef(uid).collection('blocks').doc(to)),
    ]);
    if (!me.exists || me.get('active') === false) throw new HttpsError('failed-precondition', '프로필을 먼저 완성해 주세요.');
    if (!them.exists || them.get('active') === false) throw new HttpsError('not-found', '지금은 신청할 수 없는 상대예요.');
    if (blockedByThem.exists || blockedByMe.exists) throw new HttpsError('permission-denied', '신청할 수 없는 상대예요.');
    if (m.exists && m.get('status') !== 'expired') throw new HttpsError('already-exists', '이미 대화를 신청한 상대예요.');

    const hearts = (wallet.get('hearts') as number | undefined) ?? 0;
    if (hearts < REQUEST_COST) throw new HttpsError('resource-exhausted', '하트가 부족해요.');
    const quota = wallet.get('quota') as { day?: string; count?: number } | undefined;
    const used = quota?.day === today ? quota.count ?? 0 : 0;
    if (used >= DAILY_LIMIT) throw new HttpsError('resource-exhausted', `오늘은 ${DAILY_LIMIT}번 모두 신청했어요. 내일 다시 만나요.`);

    const now = Timestamp.now();
    const msg = matchRef(id).collection('messages').doc();
    tx.set(matchRef(id), {
      users: [uid, to],
      requester: uid,
      status: 'pending',
      cost: REQUEST_COST,
      createdAt: now,
      expiresAt: Timestamp.fromMillis(now.toMillis() + EXPIRE_HOURS * 3600 * 1000),
      lastText: text,
      lastAt: now,
      lastSender: uid,
    });
    tx.set(msg, { sender: uid, text, sentAt: now });
    tx.set(privateRef(uid), { quota: { day: today, count: used + 1 } }, { merge: true });
    addHearts(tx, uid, -REQUEST_COST, 'request', { matchId: id });
  });
  return { matchId: id };
});

/** 받은 신청에 수락 또는 거절. 거절하면 신청한 사람에게 하트를 돌려줍니다. */
export const respondRequest = onCall({ region: REGION }, async (req) => {
  const uid = requireAuth(req);
  const { matchId, accept } = (req.data ?? {}) as { matchId?: string; accept?: boolean };
  if (typeof matchId !== 'string' || typeof accept !== 'boolean') throw new HttpsError('invalid-argument', '요청이 올바르지 않아요.');

  await db.runTransaction(async (tx) => {
    const m = await tx.get(matchRef(matchId));
    if (!m.exists) throw new HttpsError('not-found', '신청을 찾을 수 없어요.');
    const users = m.get('users') as string[];
    const requester = m.get('requester') as string;
    if (!users.includes(uid) || requester === uid) throw new HttpsError('permission-denied', '내가 받은 신청이 아니에요.');
    if (m.get('status') !== 'pending') throw new HttpsError('failed-precondition', '이미 처리된 신청이에요.');
    if ((m.get('expiresAt') as Timestamp).toMillis() < Date.now()) throw new HttpsError('deadline-exceeded', '48시간이 지나 만료된 신청이에요.');

    const mine = await tx.get(privateRef(uid));
    recordResponse(tx, uid, mine.get('stats'), true);
    if (accept) {
      tx.update(m.ref, { status: 'active', acceptedAt: FieldValue.serverTimestamp() });
    } else {
      tx.update(m.ref, { status: 'declined' });
      addHearts(tx, requester, m.get('cost') ?? 0, 'refund_declined', { matchId });
    }
  });
  return { ok: true };
});

/** 30분마다 48시간이 지난 신청을 만료시키고 하트를 돌려줍니다. */
export const expireRequests = onSchedule(
  { region: REGION, schedule: 'every 30 minutes', timeZone: 'Asia/Seoul' },
  async () => {
    await expireDue();
  },
);

export async function expireDue(now = Timestamp.now()): Promise<number> {
  const due = await db
    .collection('matches')
    .where('status', '==', 'pending')
    .where('expiresAt', '<=', now)
    .limit(300)
    .get();
  let n = 0;
  for (const doc of due.docs) {
    await db.runTransaction(async (tx) => {
      const m = await tx.get(doc.ref);
      if (m.get('status') !== 'pending') return;
      const users = m.get('users') as string[];
      const requester = m.get('requester') as string;
      const receiver = users.find((u) => u !== requester)!;
      const stats = (await tx.get(privateRef(receiver))).get('stats');
      tx.update(m.ref, { status: 'expired' });
      addHearts(tx, requester, m.get('cost') ?? 0, 'refund_expired', { matchId: m.id });
      recordResponse(tx, receiver, stats, false);
      n++;
    });
  }
  return n;
}
