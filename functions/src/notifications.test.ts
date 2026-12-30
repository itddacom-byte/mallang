import { test } from 'node:test';
import assert from 'node:assert/strict';
import { parsePlayNotice } from './notifications';

test('Play 알림 내용을 꺼낸다', () => {
  const body = { packageName: 'com.jaemcheo.ttobom', subscriptionNotification: { purchaseToken: 't', subscriptionId: 'plus_monthly', notificationType: 2 } };
  const n = parsePlayNotice(Buffer.from(JSON.stringify(body)).toString('base64'));
  assert.equal(n?.subscriptionNotification?.subscriptionId, 'plus_monthly');
  assert.equal(parsePlayNotice('!!!'), null);
  assert.equal(parsePlayNotice(undefined), null);
});
