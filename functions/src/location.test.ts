import { test } from 'node:test';
import assert from 'node:assert/strict';
import { distanceKm, roughKm } from './location';

test('서울시청과 강남역은 약 9km', () => {
  const d = distanceKm({ lat: 37.5663, lng: 126.9779 }, { lat: 37.4979, lng: 127.0276 });
  assert.ok(d > 8 && d < 10, String(d));
});

test('거리는 대략적으로만 보여준다', () => {
  assert.equal(roughKm(0.2), 1);
  assert.equal(roughKm(3.4), 3);
  assert.equal(roughKm(12), 10);
  assert.equal(roughKm(13), 15);
  assert.equal(roughKm(900), 300);
});
