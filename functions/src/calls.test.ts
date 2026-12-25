import { test } from 'node:test';
import assert from 'node:assert/strict';
import { createHmac } from 'node:crypto';
import { turnCredential } from './calls';

test('TURN 임시 계정: 만료시각:uid, HMAC-SHA1', () => {
  const c = turnCredential('s3cret', 'u1', 1_000_000, 3600);
  assert.equal(c.username, `${1000 + 3600}:u1`);
  assert.equal(c.credential, createHmac('sha1', 's3cret').update(c.username).digest('base64'));
});
