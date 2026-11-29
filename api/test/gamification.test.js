'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const { levelFor, LEVEL_THRESHOLDS, BADGES } = require('../src/services/gamification');

test('level naik sesuai jumlah donor', () => {
  assert.equal(levelFor(0).number, 1);
  assert.equal(levelFor(1).number, 2);
  assert.equal(levelFor(2).number, 2);
  assert.equal(levelFor(3).number, 3);
  assert.equal(levelFor(5).number, 4);
  assert.equal(levelFor(10).number, 5);
  assert.equal(levelFor(99).number, 5);
});

test('sisa donor menuju level berikutnya benar', () => {
  assert.equal(levelFor(0).remaining, 1);
  assert.equal(levelFor(2).remaining, 1);
  assert.equal(levelFor(4).remaining, 1);
  assert.equal(levelFor(7).remaining, 3);
  assert.equal(levelFor(10).max_level, true);
  assert.equal(levelFor(10).remaining, 0);
});

test('ambang level berurutan naik dan setiap lencana punya target', () => {
  for (let i = 1; i < LEVEL_THRESHOLDS.length; i++) {
    assert.ok(LEVEL_THRESHOLDS[i] > LEVEL_THRESHOLDS[i - 1]);
  }
  assert.ok(BADGES.every((b) => b.key && b.stat && b.target >= 1));
});
