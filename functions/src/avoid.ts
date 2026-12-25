import { onCall, HttpsError } from 'firebase-functions/v2/https';
import { defineString } from 'firebase-functions/params';
import { FieldValue } from 'firebase-admin/firestore';
import { createHash, createHmac } from 'node:crypto';
import { REGION, db, privateRef, requireAuth } from './core';

/**
 * 아는 사람 피하기.
 * - 앱은 연락처 번호를 +82 형식으로 맞춘 뒤 SHA-256 으로만 보냅니다 (번호 자체는 오지 않아요).
 * - 서버는 그 값을 비밀 키(PHONE_PEPPER)로 한 번 더 바꿔 저장해서, DB가 새도 번호를 되돌릴 수 없게 합니다.
 * - 서로 연락처에 있는 사람은 private/{uid}/blocks 에 reason 'contact' 로 양쪽 모두 숨깁니다.
 *   (둘러보기, 대화 신청, 관심 표시가 모두 이 차단 목록을 봅니다)
 */
const PHONE_PEPPER = defineString('PHONE_PEPPER', { default: '' });
export const MAX_CONTACTS = 5000;

const sha256 = (s: string) => createHash('sha256').update(s).digest('hex');
/** 앱이 보내는 값과 같은 방식: +82 형식 번호의 SHA-256 */
export const phoneDigest = (e164: string) => sha256(e164);
export function pepper(digest: string, key: string = PHONE_PEPPER.value()): string {
  return createHmac('sha256', key || 'cheotdaum-dev-only').update(digest).digest('hex').slice(0, 40);
}

const indexRef = (h: string) => db.collection('phoneIndex').doc(h);
const avoidRef = (uid: string) => privateRef(uid).collection('avoid').doc('list');
const blockRef = (a: string, b: string) => privateRef(a).collection('blocks').doc(b);

/** by 가 연락처에 a(또는 b)를 넣어서, a 와 b 를 서로 숨깁니다. 직접 차단한 기록은 건드리지 않아요. */
async function hidePair(by: string, a: string, b: string): Promise<void> {
  for (const [x, y] of [[a, b], [b, a]]) {
    const ref = blockRef(x, y);
    const cur = await ref.get();
    if (cur.exists && cur.get('reason') !== 'contact') continue;
    await ref.set({ reason: 'contact', contactBy: FieldValue.arrayUnion(by), at: FieldValue.serverTimestamp() }, { merge: true });
  }
}

/** by 가 연락처에서 뺐을 때: 다른 쪽도 연락처로 숨긴 게 아니면 다시 보이게 합니다. */
async function unhidePair(by: string, a: string, b: string): Promise<void> {
  for (const [x, y] of [[a, b], [b, a]]) {
    const ref = blockRef(x, y);
    await db.runTransaction(async (tx) => {
      const cur = await tx.get(ref);
      if (!cur.exists || cur.get('reason') !== 'contact') return;
      const left = ((cur.get('contactBy') as string[] | undefined) ?? []).filter((u) => u !== by);
      if (left.length) tx.update(ref, { contactBy: left });
      else tx.delete(ref);
    });
  }
}

/** 해시 목록 → 가입한 회원 uid */
async function membersOf(hashes: string[], me: string): Promise<Set<string>> {
  const out = new Set<string>();
  for (let i = 0; i < hashes.length; i += 300) {
    const docs = await db.getAll(...hashes.slice(i, i + 300).map(indexRef));
    for (const d of docs) {
      const u = d.exists ? (d.get('uid') as string) : null;
      if (u && u !== me) out.add(u);
    }
  }
  return out;
}

/**
 * 전화번호 인증을 마친 뒤 부릅니다. 번호는 Firebase 인증 토큰에서만 읽어서, 남의 번호로 등록할 수 없어요.
 * 이미 나를 연락처에 넣어 둔 회원이 있으면 바로 서로 숨깁니다.
 */
export const registerPhone = onCall({ region: REGION }, async (req) => {
  const uid = requireAuth(req);
  const phone = req.auth?.token.phone_number as string | undefined;
  if (!phone) throw new HttpsError('failed-precondition', '전화번호 인증을 먼저 해 주세요.');
  const h = pepper(phoneDigest(phone));

  const old = (await privateRef(uid).get()).get('phone.hash') as string | undefined;
  if (old && old !== h) await indexRef(old).delete();
  await indexRef(h).set({ uid, at: FieldValue.serverTimestamp() }); // 번호가 다른 사람에게 넘어간 경우 새 주인으로
  await privateRef(uid).set({ phone: { hash: h, verifiedAt: FieldValue.serverTimestamp() } }, { merge: true });

  const listers = await db.collectionGroup('avoid').where('hashes', 'array-contains', h).get();
  for (const d of listers.docs) {
    const other = d.ref.parent.parent?.id;
    if (other && other !== uid) await hidePair(other, other, uid);
  }
  // 누가 나를 연락처에 넣었는지, 몇 명인지는 알려 주지 않아요.
  return { ok: true };
});

/** 연락처(해시) 목록을 새로 저장하고, 가입한 사람과 서로 숨깁니다. 빈 목록이면 기능을 끕니다. */
export const setAvoidContacts = onCall({ region: REGION }, async (req) => {
  const uid = requireAuth(req);
  const raw = (req.data as { hashes?: unknown } | undefined)?.hashes;
  if (!Array.isArray(raw) || raw.length > MAX_CONTACTS || !raw.every((x) => typeof x === 'string' && /^[0-9a-f]{64}$/.test(x))) {
    throw new HttpsError('invalid-argument', '연락처 목록이 올바르지 않아요.');
  }
  const priv = await privateRef(uid).get();
  if (!priv.get('phone.hash')) throw new HttpsError('failed-precondition', '전화번호 인증을 먼저 해 주세요.');
  const myHash = priv.get('phone.hash') as string;

  const hashes = [...new Set((raw as string[]).map((x) => pepper(x)))].filter((h) => h !== myHash);
  const prev = ((await avoidRef(uid).get()).get('hashes') as string[] | undefined) ?? [];

  const [now, before] = await Promise.all([membersOf(hashes, uid), membersOf(prev, uid)]);
  for (const other of now) if (!before.has(other)) await hidePair(uid, uid, other);
  for (const other of before) if (!now.has(other)) await unhidePair(uid, uid, other);

  if (hashes.length) {
    await avoidRef(uid).set({ hashes, at: FieldValue.serverTimestamp() });
  } else {
    await avoidRef(uid).delete();
  }
  // 연락처 중 몇 명이 회원인지는 돌려주지 않아요. 번호 하나만 올려서 가입 여부를 알아내는 걸 막기 위해서예요.
  await privateRef(uid).set({ avoid: { count: hashes.length, at: FieldValue.serverTimestamp() } }, { merge: true });
  return { count: hashes.length };
});

/** 탈퇴할 때: 내 번호 색인을 지웁니다 (연락처 목록은 private 와 함께 지워져요). */
export async function deletePhone(uid: string): Promise<void> {
  const h = (await privateRef(uid).get()).get('phone.hash') as string | undefined;
  if (h) {
    const d = await indexRef(h).get();
    if (d.exists && d.get('uid') === uid) await indexRef(h).delete();
  }
}
