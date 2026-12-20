import { test } from 'node:test';
import assert from 'node:assert/strict';
import { kstDay, pairId, responseRate } from './core';

test('pairId는 순서와 상관없이 같다', () => {
  assert.equal(pairId('b', 'a'), 'a_b');
  assert.equal(pairId('a', 'b'), 'a_b');
});

test('kstDay는 한국 시간 자정에 바뀐다', () => {
  assert.equal(kstDay(new Date('2026-12-20T14:59:00Z')), '2026-12-20');
  assert.equal(kstDay(new Date('2026-12-20T15:00:00Z')), '2026-12-21');
});

test('응답률', () => {
  assert.equal(responseRate(0, 0), 100);
  assert.equal(responseRate(3, 2), 67);
});
