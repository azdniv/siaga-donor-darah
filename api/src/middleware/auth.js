'use strict';
const jwt = require('jsonwebtoken');
const config = require('../config');

const db = require('../db');

async function auth(req, res, next) {
  const header = req.headers.authorization || '';
  const token = header.startsWith('Bearer ') ? header.slice(7) : null;
  if (!token) return res.status(401).json({ error: 'Token tidak ada' });
  try {
    const payload = jwt.verify(token, config.jwtSecret);
    // Status akun dicek ke database supaya akun yang diblokir langsung tidak bisa memakai token lama.
    const rows = await db.query('SELECT id, role, is_blocked FROM users WHERE id = ?', [payload.id]);
    if (!rows.length) return res.status(401).json({ error: 'Akun tidak ditemukan' });
    if (rows[0].is_blocked) return res.status(403).json({ error: 'Akun diblokir. Hubungi admin.', blocked: true });
    req.user = { id: rows[0].id, role: rows[0].role };
    next();
  } catch (e) {
    if (e && (e.name === 'JsonWebTokenError' || e.name === 'TokenExpiredError' || e.name === 'NotBeforeError')) {
      return res.status(401).json({ error: 'Token tidak valid atau kedaluwarsa' });
    }
    next(e);
  }
}

const requireAdmin = (req, res, next) =>
  req.user && req.user.role === 'admin'
    ? next()
    : res.status(403).json({ error: 'Hanya admin yang boleh mengakses' });

module.exports = { auth, requireAdmin };
