import { onCall, HttpsError } from 'firebase-functions/v2/https';
import { defineSecret, defineString } from 'firebase-functions/params';
import { logger } from 'firebase-functions/v2';
import { FieldValue, Timestamp } from 'firebase-admin/firestore';
import { androidpublisher, auth as gauth } from '@googleapis/androidpublisher';
import { AppStoreServerAPIClient, Environment, SignedDataVerifier } from '@apple/app-store-server-library';
import { readFileSync, readdirSync } from 'node:fs';
import { join } from 'node:path';
import { createHash } from 'node:crypto';
import { PRODUCTS, addHearts, db, privateRef, requireAuth, CALLABLE } from './core';
import { PLUS_PRODUCTS } from './interest';

// 배포 전에 `firebase functions:secrets:set` 과 .env 로 채웁니다. README의 "인앱 결제" 참고.
const ANDROID_PACKAGE = defineString('ANDROID_PACKAGE', { default: 'com.jaemcheo.ttobom' });
const IOS_BUNDLE_ID = defineString('IOS_BUNDLE_ID', { default: 'com.jaemcheo.ttobom' });
const APPLE_APP_ID = defineString('APPLE_APP_ID', { default: '' });
const APPLE_ENV = defineString('APPLE_ENV', { default: 'Sandbox' }); // 출시 후 Production
const APPLE_KEY_ID = defineSecret('APPLE_KEY_ID');
const APPLE_ISSUER_ID = defineSecret('APPLE_ISSUER_ID');
const APPLE_PRIVATE_KEY = defineSecret('APPLE_PRIVATE_KEY');

type Verified = { id: string; productId: string };

async function verifyAndroid(productId: string, token: string): Promise<Verified> {
  const client = androidpublisher({
    version: 'v3',
    auth: new gauth.GoogleAuth({ scopes: ['https://www.googleapis.com/auth/androidpublisher'] }),
  });
  const packageName = ANDROID_PACKAGE.value();
  const { data } = await client.purchases.products.get({ packageName, productId, token });
  if (data.purchaseState !== 0) throw new HttpsError('failed-precondition', '결제가 완료되지 않았어요.');
  if (data.consumptionState !== 1) {
    // 소모 처리해야 같은 상품을 다시 살 수 있습니다.
    await client.purchases.products.consume({ packageName, productId, token });
  }
  return { id: `android_${data.orderId ?? token}`, productId };
}

type VerifiedSub = { id: string; productId: string; until: number };

/** 정기결제: subscriptionsv2 로 만료 시각을 확인하고, 처음 확인할 때 승인(acknowledge)합니다. */
/** 구독이 아직 혜택을 받는 상태인지 (해지 예약·유예 기간 포함) */
export const ANDROID_SUB_OK = ['SUBSCRIPTION_STATE_ACTIVE', 'SUBSCRIPTION_STATE_IN_GRACE_PERIOD', 'SUBSCRIPTION_STATE_CANCELED'];

export function androidClient() {
  return androidpublisher({
    version: 'v3',
    auth: new gauth.GoogleAuth({ scopes: ['https://www.googleapis.com/auth/androidpublisher'] }),
  });
}
export const androidPackage = () => ANDROID_PACKAGE.value();

/** 구매 토큰은 갱신돼도 그대로라서, 한 구독을 한 계정에 묶는 열쇠로 씁니다. */
export function androidSubId(token: string): string {
  return `android_sub_${createHash('sha256').update(token).digest('hex').slice(0, 40)}`;
}

async function verifyAndroidSub(productId: string, token: string): Promise<VerifiedSub> {
  const client = androidClient();
  const packageName = ANDROID_PACKAGE.value();
  const { data } = await client.purchases.subscriptionsv2.get({ packageName, token });
  const item = (data.lineItems ?? []).find((l) => l.productId === productId);
  if (!item?.expiryTime) throw new HttpsError('failed-precondition', '구독 정보를 찾을 수 없어요.');
  if (!ANDROID_SUB_OK.includes(data.subscriptionState ?? '')) throw new HttpsError('failed-precondition', '유효한 구독이 아니에요.');
  if (data.acknowledgementState === 'ACKNOWLEDGEMENT_STATE_PENDING') {
    // 3일 안에 승인하지 않으면 Google이 자동 환불합니다.
    await client.purchases.subscriptions.acknowledge({ packageName, subscriptionId: productId, token, requestBody: {} });
  }
  return { id: androidSubId(token), productId, until: Date.parse(item.expiryTime) };
}

let verifier: SignedDataVerifier | null = null;
/** Apple 이 서명한 결제·알림을 확인하는 도구. 루트 인증서는 functions/certs 에 둡니다. */
export function appleVerifier(): SignedDataVerifier {
  if (!verifier) {
    const env = APPLE_ENV.value() === 'Production' ? Environment.PRODUCTION : Environment.SANDBOX;
    const dir = join(__dirname, '..', 'certs');
    const roots = readdirSync(dir).filter((f) => f.endsWith('.cer')).map((f) => readFileSync(join(dir, f)));
    const appId = APPLE_APP_ID.value() ? Number(APPLE_APP_ID.value()) : undefined;
    verifier = new SignedDataVerifier(roots, true, env, IOS_BUNDLE_ID.value(), appId);
  }
  return verifier;
}

async function verifyIos(transactionId: string): Promise<Verified & { until?: number }> {
  const env = APPLE_ENV.value() === 'Production' ? Environment.PRODUCTION : Environment.SANDBOX;
  const api = new AppStoreServerAPIClient(
    APPLE_PRIVATE_KEY.value(), APPLE_KEY_ID.value(), APPLE_ISSUER_ID.value(), IOS_BUNDLE_ID.value(), env,
  );
  const info = await api.getTransactionInfo(transactionId);
  if (!info.signedTransactionInfo) throw new HttpsError('not-found', '결제 기록을 찾을 수 없어요.');
  const tx = await appleVerifier().verifyAndDecodeTransaction(info.signedTransactionInfo);
  if (tx.revocationDate) throw new HttpsError('failed-precondition', '환불된 결제예요.');
  return {
    id: `ios_${tx.originalTransactionId ?? tx.transactionId}_${tx.transactionId}`,
    productId: tx.productId ?? '',
    until: tx.expiresDate,
  };
}

/**
 * 앱에서 결제가 끝나면 부릅니다. 스토어 서버에 직접 확인한 뒤에만 하트를 주고,
 * 같은 결제로 두 번 받지 못하게 purchases/{id} 로 막습니다.
 */
export const verifyPurchase = onCall(
  { ...CALLABLE, secrets: [APPLE_KEY_ID, APPLE_ISSUER_ID, APPLE_PRIVATE_KEY] },
  async (req) => {
    const uid = requireAuth(req);
    const { platform, productId, token } = (req.data ?? {}) as { platform?: string; productId?: string; token?: string };
    if (!token || !productId || !(productId in PRODUCTS)) throw new HttpsError('invalid-argument', '알 수 없는 상품이에요.');

    let v: Verified;
    try {
      v = platform === 'android' ? await verifyAndroid(productId, token)
        : platform === 'ios' ? await verifyIos(token)
        : (() => { throw new HttpsError('invalid-argument', '지원하지 않는 플랫폼이에요.'); })();
    } catch (e) {
      if (e instanceof HttpsError) throw e;
      logger.error('결제 확인 실패', e);
      throw new HttpsError('internal', '결제를 확인하지 못했어요. 잠시 후 다시 시도해 주세요.');
    }
    if (v.productId !== productId) throw new HttpsError('failed-precondition', '상품 정보가 맞지 않아요.');

    const hearts = PRODUCTS[productId];
    const ref = db.collection('purchases').doc(v.id);
    const granted = await db.runTransaction(async (tx) => {
      if ((await tx.get(ref)).exists) return false;
      tx.create(ref, { uid, platform, productId, hearts, at: FieldValue.serverTimestamp() });
      addHearts(tx, uid, hearts, 'purchase', { purchaseId: v.id, productId });
      return true;
    });
    return { granted, hearts };
  },
);

/**
 * "나에게 관심 있는 사람 보기" 구독. 스토어에서 만료 시각을 받아 private/{uid}.plus.until 에 씁니다.
 * 갱신될 때마다 앱이 다시 부르면 만료 시각이 늘어납니다. 같은 결제를 다른 계정에 쓰지 못하게 막습니다.
 */
export const verifySubscription = onCall(
  { ...CALLABLE, secrets: [APPLE_KEY_ID, APPLE_ISSUER_ID, APPLE_PRIVATE_KEY] },
  async (req) => {
    const uid = requireAuth(req);
    const { platform, productId, token } = (req.data ?? {}) as { platform?: string; productId?: string; token?: string };
    if (!token || !productId || !PLUS_PRODUCTS.includes(productId)) throw new HttpsError('invalid-argument', '알 수 없는 상품이에요.');

    let v: VerifiedSub;
    try {
      if (platform === 'android') {
        v = await verifyAndroidSub(productId, token);
      } else if (platform === 'ios') {
        const t = await verifyIos(token);
        if (!t.until) throw new HttpsError('failed-precondition', '구독 정보를 찾을 수 없어요.');
        v = { id: `ios_sub_${t.id.split('_')[1]}`, productId: t.productId, until: t.until };
      } else {
        throw new HttpsError('invalid-argument', '지원하지 않는 플랫폼이에요.');
      }
    } catch (e) {
      if (e instanceof HttpsError) throw e;
      logger.error('구독 확인 실패', e);
      throw new HttpsError('internal', '구독을 확인하지 못했어요. 잠시 후 다시 시도해 주세요.');
    }
    if (v.productId !== productId) throw new HttpsError('failed-precondition', '상품 정보가 맞지 않아요.');
    if (v.until <= Date.now()) throw new HttpsError('failed-precondition', '이미 끝난 구독이에요.');

    const ref = db.collection('purchases').doc(v.id);
    await db.runTransaction(async (tx) => {
      const prev = await tx.get(ref);
      if (prev.exists && prev.get('uid') !== uid) throw new HttpsError('permission-denied', '다른 계정의 구독이에요.');
      tx.set(ref, { uid, platform, productId, until: Timestamp.fromMillis(v.until), at: FieldValue.serverTimestamp() });
      tx.set(privateRef(uid), { plus: { productId, until: Timestamp.fromMillis(v.until) } }, { merge: true });
    });
    return { plus: true, until: v.until };
  },
);
