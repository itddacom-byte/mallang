import { test } from 'node:test';
import assert from 'node:assert/strict';
import { Timestamp } from 'firebase-admin/firestore';
import { plusActive } from './interest';

test('plusActive: 만료 시각이 지나면 꺼짐', () => {
  const now = Date.now();
  assert.equal(plusActive(undefined, now), false);
  assert.equal(plusActive({}, now), false);
  assert.equal(plusActive({ until: Timestamp.fromMillis(now + 1000) }, now), true);
  assert.equal(plusActive({ until: Timestamp.fromMillis(now - 1000) }, now), false);
});
