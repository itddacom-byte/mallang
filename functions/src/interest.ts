import { onCall, HttpsError } from 'firebase-functions/v2/https';
import { FieldValue, Timestamp } from 'firebase-admin/firestore';
import { REGION, db, privateRef, requireAuth, userRef } from './core';

/** "나에게 관심 있는 사람 보기" 구독 상품 id. 스토어 콘솔에 같은 id로 정기결제 상품을 만드세요. */
export const PLUS_PRODUCTS = ['plus_monthly'];
/** 무료 회원도 하루에 보낼 수 있는 관심 표시 수 */
export const DAILY_INTEREST_LIMIT = 30;
/** 이 기간보다 오래된 관심은 목록에서 뺍니다 */
export const INTEREST_DAYS = 30;

const interestsOf = (uid: string) => db.collection('interests').doc(uid).collection('from');

/** 구독이 지금 유효한지. private/{uid}.plus.until 은 서버만 씁니다. */
export function plusActive(plus: unknown, now: number = Date.now()): boolean {
  const until = (plus as { until?: Timestamp } | undefined)?.until;
  return !!until && typeof until.toMillis === 'function' && until.toMillis() > now;
}

/** 둘러보기에서 ♡ 를 누르면 부릅니다. 무료이고, 상대에게는 누가 눌렀는지 구독자에게만 보입니다. */
export const markInterest = onCall({ region: REGION }, async (req) => {
  const uid = requireAuth(req);
  const { target } = (req.data ?? {}) as { target?: string };
  if (!target || typeof target !== 'string' || target === uid) {
    throw new HttpsError('invalid-argument', '대상을 알 수 없어요.');
  }
  const [me, them, blockedByThem, blockedByMe] = await Promise.all([
    userRef(uid).get(),
    userRef(target).get(),
    privateRef(target).collection('blocks').doc(uid).get(),
    privateRef(uid).collection('blocks').doc(target).get(),
  ]);
  if (!me.exists || me.get('active') === false) throw new HttpsError('failed-precondition', '프로필을 먼저 완성해 주세요.');
  if (!them.exists || them.get('active') === false || blockedByThem.exists || blockedByMe.exists) {
    throw new HttpsError('not-found', '지금은 관심을 보낼 수 없는 상대예요.');
  }

  const ref = interestsOf(target).doc(uid);
  const counter = db.collection('interestCounters').doc(uid);
  const day = new Date(Date.now() + 9 * 3600 * 1000).toISOString().slice(0, 10);
  await db.runTransaction(async (tx) => {
    const [existing, c] = await Promise.all([tx.get(ref), tx.get(counter)]);
    if (existing.exists) return; // 이미 보낸 관심은 다시 세지 않아요
    const used = c.get('day') === day ? (c.get('count') ?? 0) : 0;
    if (used >= DAILY_INTEREST_LIMIT) throw new HttpsError('resource-exhausted', '오늘은 관심을 충분히 보냈어요. 내일 다시 해 주세요.');
    tx.set(counter, { day, count: used + 1 });
    tx.create(ref, { by: uid, at: FieldValue.serverTimestamp() });
  });
  return { ok: true };
});

/** 나에게 관심을 보인 사람. 숫자는 누구나, 누구인지는 구독 중일 때만 돌려줍니다. */
export const interestedInMe = onCall({ region: REGION }, async (req) => {
  const uid = requireAuth(req);
  const since = Timestamp.fromMillis(Date.now() - INTEREST_DAYS * 86400 * 1000);
  const [snap, priv] = await Promise.all([
    interestsOf(uid).where('at', '>=', since).orderBy('at', 'desc').limit(200).get(),
    privateRef(uid).get(),
  ]);
  const plus = priv.get('plus');
  const active = plusActive(plus);
  const until = active ? (plus.until as Timestamp).toMillis() : null;

  // 차단했거나 탈퇴·숨김된 사람은 빼고 셉니다.
  const blocks = new Set((await privateRef(uid).collection('blocks').get()).docs.map((d) => d.id));
  const ids = snap.docs.map((d) => d.id).filter((id) => !blocks.has(id));
  const users = ids.length ? await db.getAll(...ids.map((id) => userRef(id))) : [];
  const visible = users.filter((u) => u.exists && u.get('active') !== false);

  if (!active) return { count: visible.length, plus: false, until: null, uids: [] };
  return { count: visible.length, plus: true, until, uids: visible.map((u) => u.id) };
});

/** 탈퇴할 때: 내가 받은 관심과 내가 보낸 관심을 모두 지웁니다. */
export async function deleteInterests(uid: string): Promise<void> {
  await db.recursiveDelete(db.collection('interests').doc(uid));
  await db.collection('interestCounters').doc(uid).delete();
  const sent = await db.collectionGroup('from').where('by', '==', uid).get();
  const writer = db.bulkWriter();
  sent.docs.forEach((d) => writer.delete(d.ref));
  await writer.close();
}
