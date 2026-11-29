'use strict';

/**
 * Pembatas percobaan gagal sederhana (disimpan di memori proses).
 * Dipakai untuk login dan reset kata sandi agar tidak bisa ditebak berulang.
 */
function makeLimiter({ windowMs, max }) {
  const hits = new Map(); // key -> { count, resetAt }

  function entry(key) {
    const now = Date.now();
    const e = hits.get(key);
    if (!e || e.resetAt <= now) {
      hits.delete(key);
      return null;
    }
    return e;
  }

  return {
    /** Detik tersisa bila diblokir, atau 0 bila boleh mencoba. */
    blockedFor(key) {
      const e = entry(key);
      if (!e || e.count < max) return 0;
      return Math.ceil((e.resetAt - Date.now()) / 1000);
    },
    fail(key) {
      const e = entry(key) || { count: 0, resetAt: Date.now() + windowMs };
      e.count += 1;
      hits.set(key, e);
    },
    reset(key) {
      hits.delete(key);
    },
  };
}

module.exports = { makeLimiter };
