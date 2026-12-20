import { onCall, HttpsError } from 'firebase-functions/v2/https';
import { defineSecret, defineString } from 'firebase-functions/params';
import { logger } from 'firebase-functions/v2';
import { FieldValue } from 'firebase-admin/firestore';
import { androidpublisher, auth as gauth } from '@googleapis/androidpublisher';
import { AppStoreServerAPIClient, Environment, SignedDataVerifier } from '@apple/app-store-server-library';
import { readFileSync, readdirSync } from 'node:fs';
import { join } from 'node:path';
import { PRODUCTS, REGION, addHearts, db, requireAuth } from './core';

// 배포 전에 `firebase functions:secrets:set` 과 .env 로 채웁니다. README의 "인앱 결제" 참고.
const ANDROID_PACKAGE = defineString('ANDROID_PACKAGE', { default: 'com.mallang.mallang' });
const IOS_BUNDLE_ID = defineString('IOS_BUNDLE_ID', { default: 'com.mallang.mallang' });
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

let verifier: SignedDataVerifier | null = null;
async function verifyIos(transactionId: string): Promise<Verified> {
  const env = APPLE_ENV.value() === 'Production' ? Environment.PRODUCTION : Environment.SANDBOX;
  const api = new AppStoreServerAPIClient(
    APPLE_PRIVATE_KEY.value(), APPLE_KEY_ID.value(), APPLE_ISSUER_ID.value(), IOS_BUNDLE_ID.value(), env,
  );
  if (!verifier) {
    // Apple 루트 인증서(.cer)를 functions/certs 에 넣어 두세요.
    const dir = join(__dirname, '..', 'certs');
    const roots = readdirSync(dir).filter((f) => f.endsWith('.cer')).map((f) => readFileSync(join(dir, f)));
    const appId = APPLE_APP_ID.value() ? Number(APPLE_APP_ID.value()) : undefined;
    verifier = new SignedDataVerifier(roots, true, env, IOS_BUNDLE_ID.value(), appId);
  }
  const info = await api.getTransactionInfo(transactionId);
  if (!info.signedTransactionInfo) throw new HttpsError('not-found', '결제 기록을 찾을 수 없어요.');
  const tx = await verifier.verifyAndDecodeTransaction(info.signedTransactionInfo);
  if (tx.revocationDate) throw new HttpsError('failed-precondition', '환불된 결제예요.');
  return { id: `ios_${tx.originalTransactionId ?? tx.transactionId}_${tx.transactionId}`, productId: tx.productId ?? '' };
}

/**
 * 앱에서 결제가 끝나면 부릅니다. 스토어 서버에 직접 확인한 뒤에만 하트를 주고,
 * 같은 결제로 두 번 받지 못하게 purchases/{id} 로 막습니다.
 */
export const verifyPurchase = onCall(
  { region: REGION, secrets: [APPLE_KEY_ID, APPLE_ISSUER_ID, APPLE_PRIVATE_KEY] },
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
