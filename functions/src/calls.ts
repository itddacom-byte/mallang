import { onCall, HttpsError } from 'firebase-functions/v2/https';
import { defineString } from 'firebase-functions/params';
import { FieldValue, Timestamp } from 'firebase-admin/firestore';
import { createHmac } from 'node:crypto';
import { REGION, db, matchRef, privateRef, requireAuth, userRef } from './core';
import { notify } from './triggers';

/**
 * 음성·영상 통화 (직접 운영하는 방식).
 * - 연결은 기기끼리 WebRTC 로 하고, 서로를 찾는 신호(offer/answer/후보)는 calls/{id} 문서로 주고받아요.
 * - 회사 방화벽·LTE 처럼 바로 연결이 안 될 때는 직접 띄운 TURN 중계 서버(coturn)를 거쳐요.
 *   TURN_URLS, TURN_SECRET 을 .env 에 넣으면 1시간짜리 임시 계정을 만들어 줍니다. 비워 두면 STUN 만 써요.
 * - 대화를 수락한 사이(active)에서만, 차단하지 않은 상대에게만 걸 수 있어요.
 */
const TURN_URLS = defineString('TURN_URLS', { default: '' }); // 예: turn:turn.example.com:3478,turns:turn.example.com:5349
const TURN_SECRET = defineString('TURN_SECRET', { default: '' }); // coturn 의 static-auth-secret 과 같은 값
export const RING_SECONDS = 40;

type IceServer = { urls: string[]; username?: string; credential?: string };

/** coturn REST 방식 임시 계정: username = 만료시각:uid, credential = base64(HMAC-SHA1(secret, username)) */
export function turnCredential(secret: string, uid: string, now = Date.now(), ttl = 3600): { username: string; credential: string } {
  const username = `${Math.floor(now / 1000) + ttl}:${uid}`;
  return { username, credential: createHmac('sha1', secret).update(username).digest('base64') };
}

function iceServers(uid: string): IceServer[] {
  const out: IceServer[] = [{ urls: ['stun:stun.l.google.com:19302'] }];
  const urls = TURN_URLS.value().split(',').map((s) => s.trim()).filter(Boolean);
  if (urls.length && TURN_SECRET.value()) out.push({ urls, ...turnCredential(TURN_SECRET.value(), uid) });
  return out;
}

const callRef = (id: string) => db.collection('calls').doc(id);

/** 통화 걸기 */
export const startCall = onCall({ region: REGION }, async (req) => {
  const uid = requireAuth(req);
  const { matchId, video } = (req.data ?? {}) as { matchId?: string; video?: boolean };
  if (!matchId) throw new HttpsError('invalid-argument', '대화를 알 수 없어요.');
  const m = await matchRef(matchId).get();
  const users = (m.get('users') as string[] | undefined) ?? [];
  if (!m.exists || !users.includes(uid)) throw new HttpsError('not-found', '대화를 찾을 수 없어요.');
  if (m.get('status') !== 'active') throw new HttpsError('failed-precondition', '대화를 수락한 사이에서만 통화할 수 있어요.');
  const other = users.find((u) => u !== uid)!;
  const [b1, b2] = await Promise.all([
    privateRef(other).collection('blocks').doc(uid).get(),
    privateRef(uid).collection('blocks').doc(other).get(),
  ]);
  if (b1.exists || b2.exists) throw new HttpsError('permission-denied', '통화할 수 없는 상대예요.');

  // 상대가 이미 다른 통화 중이면 걸지 않아요
  const busy = await db.collection('calls').where('users', 'array-contains', other).where('status', 'in', ['ringing', 'active']).get();
  const fresh = busy.docs.filter((d) => {
    const at = d.get('createdAt') as Timestamp | undefined;
    return d.get('status') === 'active' || (at && Date.now() - at.toMillis() < RING_SECONDS * 1000);
  });
  if (fresh.length) throw new HttpsError('failed-precondition', '상대가 지금 통화 중이에요.');

  const ref = callRef(db.collection('calls').doc().id);
  await ref.set({
    matchId, caller: uid, callee: other, users: [uid, other], video: video === true,
    status: 'ringing', createdAt: FieldValue.serverTimestamp(),
  });
  const name = ((await userRef(uid).get()).get('nick') as string | undefined) ?? '누군가';
  await notify(other, `${name}님의 ${video ? '영상' : '음성'} 통화`, '눌러서 받기', { type: 'call', callId: ref.id, matchId })
    .catch(() => undefined);
  return { callId: ref.id, iceServers: iceServers(uid) };
});

/** 받는 쪽이 연결에 쓸 서버 정보 */
export const callConfig = onCall({ region: REGION }, async (req) => {
  const uid = requireAuth(req);
  return { iceServers: iceServers(uid) };
});

/** 통화 끝내기 · 거절 · 받지 않음. 끝난 통화는 채팅에 한 줄 남겨요. */
export const endCall = onCall({ region: REGION }, async (req) => {
  const uid = requireAuth(req);
  const { callId } = (req.data ?? {}) as { callId?: string };
  if (!callId) throw new HttpsError('invalid-argument', '통화를 알 수 없어요.');
  const ref = callRef(callId);
  const summary = await db.runTransaction(async (tx) => {
    const c = await tx.get(ref);
    if (!c.exists || !(c.get('users') as string[]).includes(uid)) throw new HttpsError('not-found', '통화를 찾을 수 없어요.');
    const status = c.get('status') as string;
    if (status === 'ended' || status === 'declined' || status === 'missed') return null;
    const next = status === 'active' ? 'ended' : uid === c.get('callee') ? 'declined' : 'missed';
    const startedAt = c.get('answeredAt') as Timestamp | undefined;
    const secs = next === 'ended' && startedAt ? Math.max(0, Math.round((Date.now() - startedAt.toMillis()) / 1000)) : 0;
    tx.update(ref, { status: next, endedAt: FieldValue.serverTimestamp(), seconds: secs, endedBy: uid });
    return { next, secs, video: c.get('video') === true, matchId: c.get('matchId') as string, caller: c.get('caller') as string };
  });
  if (summary) {
    const kind = summary.video ? '영상 통화' : '음성 통화';
    const text = summary.next === 'ended'
      ? `📞 ${kind} · ${Math.floor(summary.secs / 60)}분 ${summary.secs % 60}초`
      : `📞 ${kind} · ${summary.next === 'declined' ? '거절됨' : '받지 않음'}`;
    await matchRef(summary.matchId).collection('messages').add({ sender: summary.caller, text, sentAt: FieldValue.serverTimestamp() });
  }
  return { ok: true };
});

/** 받기: 받는 사람만, 울리는 중일 때만 */
export const answerCall = onCall({ region: REGION }, async (req) => {
  const uid = requireAuth(req);
  const { callId } = (req.data ?? {}) as { callId?: string };
  if (!callId) throw new HttpsError('invalid-argument', '통화를 알 수 없어요.');
  await db.runTransaction(async (tx) => {
    const c = await tx.get(callRef(callId));
    if (!c.exists || c.get('callee') !== uid) throw new HttpsError('not-found', '통화를 찾을 수 없어요.');
    const at = c.get('createdAt') as Timestamp | undefined;
    if (c.get('status') !== 'ringing' || (at && Date.now() - at.toMillis() > RING_SECONDS * 1000)) {
      throw new HttpsError('failed-precondition', '이미 끝난 통화예요.');
    }
    tx.update(callRef(callId), { status: 'active', answeredAt: FieldValue.serverTimestamp() });
  });
  return { iceServers: iceServers(uid) };
});
