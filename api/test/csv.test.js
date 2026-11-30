'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const { toCsv } = require('../src/services/activity');

const cols = [{ key: 'a', label: 'A' }, { key: 'b', label: 'B' }];

test('toCsv memberi BOM dan header', () => {
  assert.equal(toCsv(cols, []), '\uFEFFA,B\r\n');
});

test('toCsv mengutip koma, tanda kutip, dan baris baru', () => {
  const out = toCsv(cols, [{ a: 'x,y', b: 'ia "bilang"\nhalo' }]);
  assert.ok(out.includes('"x,y","ia ""bilang""\nhalo"'));
});

test('toCsv menetralkan awalan rumus', () => {
  const out = toCsv(cols, [{ a: '=1+1', b: '@cmd' }]);
  assert.ok(out.includes("'=1+1,'@cmd"));
});

test('toCsv: null jadi kosong, tanggal jadi ISO', () => {
  const out = toCsv(cols, [{ a: null, b: new Date('2026-01-02T03:04:05Z') }]);
  assert.ok(out.includes(',2026-01-02T03:04:05.000Z'));
});
