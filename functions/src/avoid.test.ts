import { test } from 'node:test';
import assert from 'node:assert/strict';
import { pepper, phoneDigest } from './avoid';

test('번호 해시: 같은 번호는 같은 값, 키가 다르면 다른 값', () => {
  const d = phoneDigest('+821012345678');
  assert.match(d, /^[0-9a-f]{64}$/);
  assert.equal(pepper(d, 'k1'), pepper(phoneDigest('+821012345678'), 'k1'));
  assert.notEqual(pepper(d, 'k1'), pepper(d, 'k2'));
  assert.notEqual(pepper(d, 'k1'), d.slice(0, 40));
});
