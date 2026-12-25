import { onCall, HttpsError } from 'firebase-functions/v2/https';
import { FieldValue } from 'firebase-admin/firestore';
import { getStorage } from 'firebase-admin/storage';
import { getAuth } from 'firebase-admin/auth';
import { REGION, db, matchRef, pairId, privateRef, requireAuth, userRef } from './core';
import { deleteInterests } from './interest';
import { deletePhone } from './avoid';

/** 차단: 대화를 막고, 둘러보기에서 서로 보이지 않게 합니다. */
export const blockUser = onCall({ region: REGION }, async (req) => {
  const uid = requireAuth(req);
  const target = (req.data as { target?: string } | undefined)?.target;
  if (typeof target !== 'string' || !target || target === uid) throw new HttpsError('invalid-argument', '대상이 올바르지 않아요.');
  const batch = db.batch();
  batch.set(privateRef(uid).collection('blocks').doc(target), { at: FieldValue.serverTimestamp() });
  const m = await matchRef(pairId(uid, target)).get();
  if (m.exists) batch.update(m.ref, { status: 'blocked' });
  await batch.commit();
  return { ok: true };
});

/**
 * 회원 탈퇴 (앱스토어·플레이스토어 필수): 사진, 프로필, 지갑, 대화방을 지우고 계정을 삭제합니다.
 * 신고 기록(reports, moderation)은 악용 방지를 위해 남깁니다. 개인정보처리방침에 적어 두세요.
 */
export const deleteAccount = onCall({ region: REGION }, async (req) => {
  const uid = requireAuth(req);
  await deleteUserData(uid);
  await getAuth().deleteUser(uid).catch(() => undefined);
  return { ok: true };
});

export async function deleteUserData(uid: string): Promise<void> {
  const bucket = getStorage().bucket();
  await Promise.all([
    bucket.deleteFiles({ prefix: `photos/${uid}/` }).catch(() => undefined),
    bucket.deleteFiles({ prefix: `selfies/${uid}/` }).catch(() => undefined),
  ]);
  const matches = await db.collection('matches').where('users', 'array-contains', uid).get();
  for (const m of matches.docs) await db.recursiveDelete(m.ref);
  await deletePhone(uid);
  await db.recursiveDelete(privateRef(uid));
  await deleteInterests(uid);
  await db.collection('verifications').doc(uid).delete();
  await userRef(uid).delete();
}
