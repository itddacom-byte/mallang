import { initializeApp, getApps } from 'firebase-admin/app';
import { getFirestore, FieldValue, Firestore, Transaction } from 'firebase-admin/firestore';
import { HttpsError, CallableRequest } from 'firebase-functions/v2/https';

if (getApps().length === 0) initializeApp();

export const db: Firestore = getFirestore();
export const REGION = 'asia-northeast3'; // 서울

/**
 * 앱에서 부르는 함수 공통 설정. functions/.env 에 ENFORCE_APP_CHECK=true 를 넣고 배포하면
 * 진짜 첫닿음 앱(App Check 토큰이 있는 요청)만 받아요. 콘솔에서 앱 등록을 마친 뒤에 켜세요.
 */
export const CALLABLE = {
  region: REGION,
  enforceAppCheck: process.env.ENFORCE_APP_CHECK === 'true',
};

/** 대화 신청 1회에 드는 하트 */
export const REQUEST_COST = 3;
/** 하루 대화 신청 한도 */
export const DAILY_LIMIT = 5;
/** 답이 없으면 만료되고 환불되는 시간 */
export const EXPIRE_HOURS = 48;
/** 가입 축하 하트 */
export const WELCOME_HEARTS = 9;
/** 서로 다른 사람에게 이만큼 신고되면 둘러보기에서 숨김 */
export const HIDE_AFTER_REPORTS = 3;

/** 스토어 상품 id → 지급할 하트 수. 스토어 콘솔에 같은 id로 소모성 상품을 만드세요. */
export const PRODUCTS: Record<string, number> = {
  hearts_15: 15,
  hearts_45: 45,
  hearts_100: 100,
};

export function pairId(a: string, b: string): string {
  return a < b ? `${a}_${b}` : `${b}_${a}`;
}

/** 한국 시간 기준 날짜 (하루 신청 한도 계산용), 예: 2026-12-21 */
export function kstDay(now: Date = new Date()): string {
  return new Date(now.getTime() + 9 * 3600 * 1000).toISOString().slice(0, 10);
}

export function responseRate(received: number, responded: number): number {
  if (received <= 0) return 100;
  return Math.round((responded / received) * 100);
}

export function requireAuth(req: CallableRequest<unknown>): string {
  if (!req.auth) throw new HttpsError('unauthenticated', '로그인이 필요해요.');
  return req.auth.uid;
}

export const userRef = (uid: string) => db.collection('users').doc(uid);
export const privateRef = (uid: string) => db.collection('private').doc(uid);
export const matchRef = (id: string) => db.collection('matches').doc(id);

/** 하트를 더하거나 빼고 내역을 남깁니다. 반드시 트랜잭션 안에서 부르세요. */
export function addHearts(
  tx: Transaction,
  uid: string,
  delta: number,
  reason: string,
  extra: Record<string, unknown> = {},
): void {
  tx.set(privateRef(uid), { hearts: FieldValue.increment(delta) }, { merge: true });
  tx.create(privateRef(uid).collection('ledger').doc(), {
    delta,
    reason,
    ...extra,
    at: FieldValue.serverTimestamp(),
  });
}

/**
 * 받은 신청에 답했는지(수락·거절) 또는 놓쳤는지(만료)를 기록하고
 * 공개 프로필의 응답률을 다시 계산합니다. 트랜잭션 안에서 읽기를 마친 뒤 부르세요.
 */
export function recordResponse(
  tx: Transaction,
  uid: string,
  stats: { received?: number; responded?: number } | undefined,
  responded: boolean,
): void {
  const received = (stats?.received ?? 0) + 1;
  const done = (stats?.responded ?? 0) + (responded ? 1 : 0);
  tx.set(privateRef(uid), { stats: { received, responded: done } }, { merge: true });
  tx.set(userRef(uid), { responseRate: responseRate(received, done) }, { merge: true });
}
