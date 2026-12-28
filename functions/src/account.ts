import { onCall, HttpsError } from 'firebase-functions/v2/https';
import { onSchedule } from 'firebase-functions/v2/scheduler';
import { logger } from 'firebase-functions/v2';
import { FieldValue, Timestamp } from 'firebase-admin/firestore';
import { getStorage } from 'firebase-admin/storage';
import { getAuth } from 'firebase-admin/auth';
import { REGION, db, matchRef, pairId, privateRef, requireAuth, userRef, CALLABLE } from './core';
import { deleteInterests } from './interest';
import { deletePhone } from './avoid';

/** 차단: 대화를 막고, 둘러보기에서 서로 보이지 않게 합니다. */
export const blockUser = onCall(CALLABLE, async (req) => {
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
 * 신고 기록(reports, moderation)은 악용 방지를 위해 탈퇴 후 1년 남기고 purgeOldReports 가 지웁니다 (개인정보처리방침).
 */
export const deleteAccount = onCall(CALLABLE, async (req) => {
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
  // 신고 기록을 1년 뒤에 지우기 위해 탈퇴 시각만 남깁니다.
  await db.collection('deletedUsers').doc(uid).set({ at: FieldValue.serverTimestamp() });
}

/** 신고 기록 보관 기간: 탈퇴 후 1년 */
export const REPORT_KEEP_DAYS = 365;

/** 매일 새벽, 탈퇴한 지 1년이 지난 사람이 들어 있는 신고 기록을 지웁니다. */
export const purgeOldReports = onSchedule(
  { schedule: 'every day 04:00', timeZone: 'Asia/Seoul', region: REGION },
  async () => {
    const cutoff = Timestamp.fromMillis(Date.now() - REPORT_KEEP_DAYS * 86400 * 1000);
    const due = await db.collection('deletedUsers').where('at', '<', cutoff).limit(200).get();
    for (const d of due.docs) {
      const uid = d.id;
      const [byMe, aboutMe, modRefs] = await Promise.all([
        db.collection('reports').where('reporter', '==', uid).get(),
        db.collection('reports').where('target', '==', uid).get(),
        db.collection('moderation').where('reporters', 'array-contains', uid).get(),
      ]);
      const writer = db.bulkWriter();
      for (const r of [...byMe.docs, ...aboutMe.docs]) writer.delete(r.ref);
      for (const m of modRefs.docs) writer.update(m.ref, { reporters: FieldValue.arrayRemove(uid) });
      writer.delete(db.collection('moderation').doc(uid));
      writer.delete(d.ref);
      await writer.close();
    }
    if (!due.empty) logger.info('오래된 신고 기록 삭제', { users: due.size });
  },
);
