'use strict';
const db = require('../db');

/** Catat aksi admin. executor boleh pool atau koneksi transaksi. */
function logActivity(executor, actorId, action, targetType, targetId, detail) {
  return db.q(
    executor,
    'INSERT INTO activity_logs (actor_id, action, target_type, target_id, detail) VALUES (?,?,?,?,?)',
    [actorId, action, targetType || null, targetId || null, detail ? String(detail).slice(0, 255) : null]
  );
}

/** Ubah baris-baris data jadi teks CSV (dengan BOM agar Excel membaca UTF-8). */
function toCsv(columns, rows) {
  const esc = (v) => {
    if (v === null || v === undefined) return '';
    let s = v instanceof Date ? v.toISOString() : String(v);
    // Cegah sel diperlakukan sebagai rumus oleh Excel/Sheets.
    if (/^[=+\-@\t\r]/.test(s)) s = "'" + s;
    return /[",\n\r]/.test(s) ? `"${s.replace(/"/g, '""')}"` : s;
  };
  const head = columns.map((c) => esc(c.label)).join(',');
  const body = rows.map((r) => columns.map((c) => esc(r[c.key])).join(','));
  return '﻿' + [head, ...body].join('\r\n') + '\r\n';
}

module.exports = { logActivity, toCsv };
