import { onMessagePublished } from 'firebase-functions/v2/pubsub';
import { onRequest } from 'firebase-functions/v2/https';
import { defineString } from 'firebase-functions/params';
import { logger } from 'firebase-functions/v2';
import { FieldValue, Timestamp } from 'firebase-admin/firestore';
import { REGION, db, privateRef } from './core';
import { ANDROID_SUB_OK, androidClient, androidPackage, androidSubId, appleVerifier } from './purchases';

/**
 * 스토어가 보내는 결제 알림을 받아 서버의 기록을 맞춥니다.
 * - 구독이 자동 갱신되면 private/{uid}.plus.until 을 늘리고
 * - 환불·취소되면 혜택을 거둬들입니다 (하트는 남은 만큼만 빼요).
 * 앱이 꺼져 있어도 서버가 알 수 있게 하는 장치예요. RELEASE.md 4번 참고.
 */

/** Play Console > 수익 창출 설정 > 실시간 개발자 알림에 넣은 Pub/Sub 주제 이름 */
const PLAY_RTDN_TOPIC = defineString('PLAY_RTDN_TOPIC', { default: 'play-billing' });

type PlayNotice = {
  packageName?: string;
  subscriptionNotification?: { purchaseToken: string; subscriptionId: string; notificationType: number };
  voidedPurchaseNotification?: { purchaseToken: string; orderId: string; productType: number };
  testNotification?: unknown;
};

/** 알림 내용을 꺼냅니다. 형식이 맞지 않으면 null. */
export function parsePlayNotice(base64: string | undefined): PlayNotice | null {
  if (!base64) return null;
  try {
    const v = JSON.parse(Buffer.from(base64, 'base64').toString('utf8'));
    return v && typeof v === 'object' ? (v as PlayNotice) : null;
  } catch {
    return null;
  }
}

/** 구독 혜택 끝 시각을 기록에 씁니다. 구독을 등록한 계정을 purchases 문서에서 찾아요. */
async function setPlusUntil(purchaseId: string, until: number, reason: string): Promise<void> {
  const ref = db.collection('purchases').doc(purchaseId);
  await db.runTransaction(async (tx) => {
    const doc = await tx.get(ref);
    if (!doc.exists) {
      // 앱에서 아직 구매 확인을 부르지 않은 구독. 앱이 확인할 때 기록돼요.
      logger.info('알 수 없는 구독 알림', { purchaseId, reason });
      return;
    }
    const uid = doc.get('uid') as string;
    const productId = doc.get('productId') as string;
    const at = Timestamp.fromMillis(until);
    tx.update(ref, { until: at, lastNotice: reason, noticeAt: FieldValue.serverTimestamp() });
    tx.set(privateRef(uid), { plus: { productId, until: at } }, { merge: true });
  });
}

/** 환불된 하트 결제를 거둬들입니다. 이미 쓴 하트는 0 아래로 빼지 않아요. */
async function revokeHearts(purchaseId: string): Promise<void> {
  const ref = db.collection('purchases').doc(purchaseId);
  await db.runTransaction(async (tx) => {
    const doc = await tx.get(ref);
    if (!doc.exists || doc.get('revoked')) return;
    const uid = doc.get('uid') as string;
    const hearts = (doc.get('hearts') as number | undefined) ?? 0;
    const wallet = await tx.get(privateRef(uid));
    const have = (wallet.get('hearts') as number | undefined) ?? 0;
    const take = Math.min(hearts, Math.max(0, have));
    tx.update(ref, { revoked: true, revokedAt: FieldValue.serverTimestamp() });
    if (take > 0) {
      tx.set(privateRef(uid), { hearts: FieldValue.increment(-take) }, { merge: true });
      tx.create(privateRef(uid).collection('ledger').doc(), {
        delta: -take, reason: 'refund', purchaseId, at: FieldValue.serverTimestamp(),
      });
    }
  });
}

/** Google Play 실시간 개발자 알림 (Pub/Sub) */
export const onPlayNotification = onMessagePublished(
  { topic: PLAY_RTDN_TOPIC, region: REGION },
  async (event) => {
    const n = parsePlayNotice(event.data.message.data);
    if (!n || n.testNotification) return;
    if (n.packageName && n.packageName !== androidPackage()) return;

    const sub = n.subscriptionNotification;
    if (sub) {
      // 알림 종류와 상관없이 Google 에 현재 상태를 다시 물어 그대로 따릅니다.
      const { data } = await androidClient().purchases.subscriptionsv2.get({
        packageName: androidPackage(), token: sub.purchaseToken,
      });
      const item = (data.lineItems ?? []).find((l) => l.productId === sub.subscriptionId);
      const expiry = item?.expiryTime ? Date.parse(item.expiryTime) : Date.now();
      const until = ANDROID_SUB_OK.includes(data.subscriptionState ?? '') ? expiry : Math.min(expiry, Date.now());
      await setPlusUntil(androidSubId(sub.purchaseToken), until, `play:${sub.notificationType}`);
      return;
    }

    const voided = n.voidedPurchaseNotification;
    if (voided) {
      if (voided.productType === 1) {
        // 구독 환불: 바로 혜택을 끝냅니다.
        await setPlusUntil(androidSubId(voided.purchaseToken), Date.now(), 'play:voided');
      } else {
        await revokeHearts(`android_${voided.orderId}`);
      }
    }
  },
);

/** App Store Server Notifications V2. App Store Connect > 앱 정보에 이 함수 주소를 넣어요. */
export const appleNotifications = onRequest({ region: REGION }, async (req, res) => {
  if (req.method !== 'POST') {
    res.status(405).end();
    return;
  }
  const signedPayload = (req.body as { signedPayload?: string } | undefined)?.signedPayload;
  if (!signedPayload) {
    res.status(400).end();
    return;
  }
  try {
    const v = appleVerifier();
    const note = await v.verifyAndDecodeNotification(signedPayload);
    const signedTx = note.data?.signedTransactionInfo;
    if (!signedTx) {
      res.status(200).end();
      return;
    }
    const tx = await v.verifyAndDecodeTransaction(signedTx);
    const original = tx.originalTransactionId ?? tx.transactionId;
    const type = String(note.notificationType ?? '');
    if (tx.expiresDate) {
      // 구독: 갱신이면 늘어난 만료일, 환불·취소면 지금 끝냅니다.
      const until = tx.revocationDate ? Math.min(tx.expiresDate, Date.now()) : tx.expiresDate;
      await setPlusUntil(`ios_sub_${original}`, until, `apple:${type}`);
    } else if (type === 'REFUND' || type === 'REVOKE') {
      await revokeHearts(`ios_${original}_${tx.transactionId}`);
    }
    res.status(200).end();
  } catch (e) {
    // 서명이 맞지 않는 요청은 버립니다. Apple 은 200 이 아니면 다시 보내요.
    logger.warn('Apple 알림 처리 실패', e);
    res.status(400).end();
  }
});
