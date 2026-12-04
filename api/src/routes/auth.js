'use strict';
const router = require('express').Router();
const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const db = require('../db');
const config = require('../config');
const crypto = require('crypto');
const { auth } = require('../middleware/auth');
const { makeLimiter } = require('../middleware/rateLimit');

// Percobaan gagal dibatasi per email: login 8x dan reset sandi 5x per 15 menit.
const WINDOW_MS = 15 * 60 * 1000;
const loginLimiter = makeLimiter({ windowMs: WINDOW_MS, max: Number(process.env.LOGIN_MAX_FAILS) || 8 });
const resetLimiter = makeLimiter({ windowMs: WINDOW_MS, max: 5 });

const tooMany = (res, seconds) =>
  res.status(429).json({ error: `Terlalu banyak percobaan. Coba lagi dalam ${Math.ceil(seconds / 60)} menit.` });

// Kode pemulihan: 8 karakter tanpa huruf yang mirip angka (O/0, I/1).
const CODE_ALPHABET = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
function newRecoveryCode() {
  let raw = '';
  for (let i = 0; i < 8; i++) raw += CODE_ALPHABET[crypto.randomInt(CODE_ALPHABET.length)];
  return `${raw.slice(0, 4)}-${raw.slice(4)}`;
}
const normalizeCode = (c) => String(c || '').toUpperCase().replace(/[^A-Z0-9]/g, '');

const sign = (u) =>
  jwt.sign({ id: u.id, role: u.role }, config.jwtSecret, { expiresIn: config.jwtExpiresIn });

router.post('/register', async (req, res, next) => {
  try {
    const { name, email, password, phone } = req.body;
    if (!name || !email || !password) {
      return res.status(400).json({ error: 'name, email, dan password wajib diisi' });
    }
    if (String(password).length < 6) {
      return res.status(400).json({ error: 'Password minimal 6 karakter' });
    }
    const hash = await bcrypt.hash(password, 10);
    const recoveryCode = newRecoveryCode();
    const recoveryHash = await bcrypt.hash(normalizeCode(recoveryCode), 10);
    const result = await db.query(
      'INSERT INTO users (name, email, password_hash, recovery_hash, phone) VALUES (?, LOWER(?), ?, ?, ?)',
      [name, email, hash, recoveryHash, phone || null]
    );
    const rows = await db.query('SELECT id, name, email, phone, role FROM users WHERE id = ?', [result.insertId]);
    // Kode pemulihan hanya ditampilkan sekali ini.
    res.status(201).json({ user: rows[0], token: sign(rows[0]), recovery_code: recoveryCode });
  } catch (e) {
    if (e.code === 'ER_DUP_ENTRY') return res.status(409).json({ error: 'Email sudah terdaftar' });
    next(e);
  }
});

router.post('/login', async (req, res, next) => {
  try {
    const { email, password } = req.body;
    if (!email || !password) return res.status(400).json({ error: 'email dan password wajib diisi' });
    const key = String(email).toLowerCase();
    const wait = loginLimiter.blockedFor(key);
    if (wait) return tooMany(res, wait);
    const rows = await db.query('SELECT * FROM users WHERE email = LOWER(?)', [email]);
    const user = rows[0];
    if (!user || !(await bcrypt.compare(password, user.password_hash))) {
      loginLimiter.fail(key);
      return res.status(401).json({ error: 'Email atau password salah' });
    }
    loginLimiter.reset(key);
    if (user.is_blocked) {
      return res.status(403).json({ error: 'Akun diblokir. Hubungi admin.', blocked: true });
    }
    await db.query('UPDATE users SET last_login_at = NOW() WHERE id = ?', [user.id]);
    delete user.password_hash;
    delete user.recovery_hash;
    res.json({ user, token: sign(user) });
  } catch (e) {
    next(e);
  }
});

router.get('/me', auth, async (req, res, next) => {
  try {
    const users = await db.query(
      'SELECT id, name, email, phone, role, (recovery_hash IS NOT NULL) AS has_recovery_code FROM users WHERE id = ?',
      [req.user.id]
    );
    if (!users.length) return res.status(404).json({ error: 'User tidak ditemukan' });
    const profiles = await db.query('SELECT * FROM donor_profiles WHERE user_id = ?', [req.user.id]);
    res.json({ ...users[0], has_recovery_code: !!users[0].has_recovery_code, donor_profile: profiles[0] ? { ...profiles[0], is_available: !!profiles[0].is_available, leaderboard_anonymous: !!profiles[0].leaderboard_anonymous } : null });
  } catch (e) {
    next(e);
  }
});

// Ubah nama dan nomor HP.
router.patch('/me', auth, async (req, res, next) => {
  try {
    const name = typeof req.body.name === 'string' ? req.body.name.trim() : '';
    if (!name || name.length > 100) return res.status(400).json({ error: 'Nama wajib diisi (maksimal 100 karakter)' });
    let phone = req.body.phone;
    if (phone === undefined || phone === null || phone === '') phone = null;
    else if (typeof phone !== 'string' || !/^[0-9+\-\s]{6,20}$/.test(phone.trim())) {
      return res.status(400).json({ error: 'Nomor HP tidak valid' });
    } else phone = phone.trim();
    await db.query('UPDATE users SET name = ?, phone = ? WHERE id = ?', [name, phone, req.user.id]);
    const rows = await db.query('SELECT id, name, email, phone, role FROM users WHERE id = ?', [req.user.id]);
    res.json(rows[0]);
  } catch (e) {
    next(e);
  }
});

// Ganti email (butuh kata sandi). Email hanya dipakai sebagai ID login.
router.patch('/email', auth, async (req, res, next) => {
  try {
    const { password } = req.body;
    const email = typeof req.body.email === 'string' ? req.body.email.trim().toLowerCase() : '';
    if (!password) return res.status(400).json({ error: 'password wajib diisi' });
    if (!/^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/.test(email) || email.length > 150) {
      return res.status(400).json({ error: 'Format email tidak valid' });
    }
    const rows = await db.query('SELECT password_hash, email FROM users WHERE id = ?', [req.user.id]);
    if (!rows.length) return res.status(404).json({ error: 'User tidak ditemukan' });
    if (!(await bcrypt.compare(password, rows[0].password_hash))) {
      return res.status(403).json({ error: 'Password saat ini salah' });
    }
    if (rows[0].email === email) return res.status(400).json({ error: 'Email baru sama dengan yang lama' });
    await db.query('UPDATE users SET email = ? WHERE id = ?', [email, req.user.id]);
    const out = await db.query('SELECT id, name, email, phone, role FROM users WHERE id = ?', [req.user.id]);
    res.json(out[0]);
  } catch (e) {
    if (e.code === 'ER_DUP_ENTRY') return res.status(409).json({ error: 'Email sudah terdaftar' });
    next(e);
  }
});

// Ganti kata sandi (butuh kata sandi lama).
router.post('/change-password', auth, async (req, res, next) => {
  try {
    const { current_password, new_password } = req.body;
    if (!current_password || !new_password) {
      return res.status(400).json({ error: 'current_password dan new_password wajib diisi' });
    }
    if (String(new_password).length < 6) return res.status(400).json({ error: 'Password minimal 6 karakter' });
    const rows = await db.query('SELECT password_hash FROM users WHERE id = ?', [req.user.id]);
    if (!rows.length) return res.status(404).json({ error: 'User tidak ditemukan' });
    if (!(await bcrypt.compare(current_password, rows[0].password_hash))) {
      return res.status(403).json({ error: 'Password saat ini salah' });
    }
    if (current_password === new_password) {
      return res.status(400).json({ error: 'Password baru harus berbeda dari yang lama' });
    }
    await db.query('UPDATE users SET password_hash = ? WHERE id = ?', [await bcrypt.hash(new_password, 10), req.user.id]);
    res.json({ changed: true });
  } catch (e) {
    next(e);
  }
});

// Buat kode pemulihan baru (yang lama tidak berlaku lagi). Ditampilkan sekali.
router.post('/recovery-code', auth, async (req, res, next) => {
  try {
    const { password } = req.body;
    if (!password) return res.status(400).json({ error: 'password wajib diisi' });
    const rows = await db.query('SELECT password_hash FROM users WHERE id = ?', [req.user.id]);
    if (!rows.length) return res.status(404).json({ error: 'User tidak ditemukan' });
    if (!(await bcrypt.compare(password, rows[0].password_hash))) {
      return res.status(403).json({ error: 'Password saat ini salah' });
    }
    const code = newRecoveryCode();
    await db.query('UPDATE users SET recovery_hash = ? WHERE id = ?', [
      await bcrypt.hash(normalizeCode(code), 10),
      req.user.id,
    ]);
    res.json({ recovery_code: code });
  } catch (e) {
    next(e);
  }
});

// Lupa kata sandi: email + kode pemulihan -> kata sandi baru.
router.post('/reset-password', async (req, res, next) => {
  try {
    const { email, recovery_code, new_password } = req.body;
    if (!email || !recovery_code || !new_password) {
      return res.status(400).json({ error: 'email, recovery_code, dan new_password wajib diisi' });
    }
    if (String(new_password).length < 6) return res.status(400).json({ error: 'Password minimal 6 karakter' });
    const key = String(email).toLowerCase();
    const wait = resetLimiter.blockedFor(key);
    if (wait) return tooMany(res, wait);

    const rows = await db.query('SELECT id, recovery_hash FROM users WHERE email = LOWER(?)', [email]);
    const user = rows[0];
    const ok = user && user.recovery_hash && (await bcrypt.compare(normalizeCode(recovery_code), user.recovery_hash));
    if (!ok) {
      resetLimiter.fail(key);
      return res.status(401).json({ error: 'Email atau kode pemulihan salah' });
    }
    resetLimiter.reset(key);
    loginLimiter.reset(key);
    // Kode sekali pakai: dihapus agar harus dibuat ulang setelah masuk.
    await db.query('UPDATE users SET password_hash = ?, recovery_hash = NULL WHERE id = ?', [
      await bcrypt.hash(new_password, 10),
      user.id,
    ]);
    res.json({ reset: true });
  } catch (e) {
    next(e);
  }
});

// Hapus akun sendiri (butuh kata sandi). Akun admin tidak bisa dihapus dari sini.
router.delete('/me', auth, async (req, res, next) => {
  try {
    if (req.user.role === 'admin') {
      return res.status(403).json({ error: 'Akun admin tidak bisa dihapus dari aplikasi' });
    }
    const { password } = req.body || {};
    if (!password) return res.status(400).json({ error: 'password wajib diisi' });
    const rows = await db.query('SELECT password_hash FROM users WHERE id = ?', [req.user.id]);
    if (!rows.length) return res.status(404).json({ error: 'User tidak ditemukan' });
    if (!(await bcrypt.compare(password, rows[0].password_hash))) {
      return res.status(403).json({ error: 'Password saat ini salah' });
    }
    await db.query('DELETE FROM users WHERE id = ?', [req.user.id]);
    res.json({ deleted: true });
  } catch (e) {
    next(e);
  }
});

module.exports = router;
