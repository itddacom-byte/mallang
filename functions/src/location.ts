import { onCall, HttpsError } from 'firebase-functions/v2/https';
import { REGION, db, privateRef, requireAuth } from './core';

/** 두 좌표 사이 거리 (km, 하버사인 공식) */
export function distanceKm(a: { lat: number; lng: number }, b: { lat: number; lng: number }): number {
  const rad = (d: number) => (d * Math.PI) / 180;
  const dLat = rad(b.lat - a.lat);
  const dLng = rad(b.lng - a.lng);
  const h = Math.sin(dLat / 2) ** 2 + Math.cos(rad(a.lat)) * Math.cos(rad(b.lat)) * Math.sin(dLng / 2) ** 2;
  return 2 * 6371 * Math.asin(Math.sqrt(h));
}

/**
 * 상대에게 보여줄 대략적인 거리. 정확한 위치를 추측하지 못하게 1km 미만은 1, 10km 넘으면 5km 단위로 뭉갭니다.
 */
export function roughKm(km: number): number {
  if (km < 1) return 1;
  if (km <= 10) return Math.round(km);
  return Math.min(Math.round(km / 5) * 5, 300);
}

type Loc = { lat: number; lng: number };
const locOf = (d: FirebaseFirestore.DocumentData | undefined): Loc | null => {
  const l = d?.loc;
  return l && typeof l.lat === 'number' && typeof l.lng === 'number' ? { lat: l.lat, lng: l.lng } : null;
};

/**
 * 둘러보기 카드에 붙일 거리. 좌표는 서버만 읽고, 앱에는 대략적인 km 만 돌려줍니다.
 * 위치 이용에 동의하지 않았거나 위치가 없는 사람은 결과에서 빠집니다.
 */
export const distances = onCall({ region: REGION }, async (req) => {
  const uid = requireAuth(req);
  const uids = (req.data as { uids?: unknown } | undefined)?.uids;
  if (!Array.isArray(uids) || uids.length > 60 || !uids.every((u) => typeof u === 'string' && u.length > 0 && u.length < 128)) {
    throw new HttpsError('invalid-argument', '요청이 올바르지 않아요.');
  }
  const mine = await privateRef(uid).get();
  const me = mine.data()?.consents?.location === true ? locOf(mine.data()) : null;
  if (!me || uids.length === 0) return { km: {} };
  const docs = await db.getAll(...(uids as string[]).map((u) => privateRef(u)));
  const km: Record<string, number> = {};
  for (const d of docs) {
    const data = d.data();
    if (data?.consents?.location !== true) continue;
    const loc = locOf(data);
    if (loc) km[d.id] = roughKm(distanceKm(me, loc));
  }
  return { km };
});
