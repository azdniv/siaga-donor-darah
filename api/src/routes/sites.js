'use strict';
const router = require('express').Router();
const db = require('../db');
const { auth, requireAdmin } = require('../middleware/auth');
const { originFor } = require('../services/events');
const { haversineKm } = require('../services/matching');

router.use(auth);

const KINDS = ['pmi', 'hospital', 'other'];

/** Validasi isi lokasi. Mengembalikan { error } atau { value }. */
function parseSite(body) {
  const name = typeof body.name === 'string' ? body.name.trim() : '';
  const address = typeof body.address === 'string' ? body.address.trim() : '';
  if (!name || name.length > 150) return { error: 'Nama lokasi wajib diisi (maksimal 150 karakter)' };
  if (!address || address.length > 255) return { error: 'Alamat wajib diisi (maksimal 255 karakter)' };
  const kind = body.kind === undefined ? 'pmi' : body.kind;
  if (!KINDS.includes(kind)) return { error: "kind harus 'pmi', 'hospital', atau 'other'" };
  const latitude = Number(body.latitude);
  const longitude = Number(body.longitude);
  if (!Number.isFinite(latitude) || !Number.isFinite(longitude) || body.latitude === '' || body.longitude === '') {
    return { error: 'latitude dan longitude harus angka' };
  }
  if (latitude < -90 || latitude > 90 || longitude < -180 || longitude > 180) {
    return { error: 'latitude dan longitude di luar jangkauan' };
  }
  const phone = body.phone ? String(body.phone).trim() : null;
  if (phone && !/^[0-9+\-\s]{6,30}$/.test(phone)) return { error: 'Nomor HP tidak valid' };
  const hours = body.hours ? String(body.hours).trim().slice(0, 150) : null;
  return { value: { name, kind, address, latitude, longitude, phone, hours } };
}

// Daftar lokasi aktif, terdekat lebih dulu bila posisi diketahui.
router.get('/', async (req, res, next) => {
  try {
    const sites = await db.query('SELECT * FROM donation_sites WHERE is_active = 1 ORDER BY name');
    const origin = await originFor(req.user.id, req.query);
    const out = sites.map((s) => ({
      ...s,
      distance_km: origin
        ? Math.round(haversineKm(origin.latitude, origin.longitude, s.latitude, s.longitude) * 10) / 10
        : null,
    }));
    if (origin) out.sort((a, b) => a.distance_km - b.distance_km);
    res.json(out);
  } catch (e) {
    next(e);
  }
});

router.post('/', requireAdmin, async (req, res, next) => {
  try {
    const p = parseSite(req.body);
    if (p.error) return res.status(400).json({ error: p.error });
    const v = p.value;
    const r = await db.query(
      `INSERT INTO donation_sites (name, kind, address, latitude, longitude, phone, hours)
       VALUES (?,?,?,?,?,?,?)`,
      [v.name, v.kind, v.address, v.latitude, v.longitude, v.phone, v.hours]
    );
    const rows = await db.query('SELECT * FROM donation_sites WHERE id = ?', [r.insertId]);
    res.status(201).json(rows[0]);
  } catch (e) {
    next(e);
  }
});

router.put('/:id', requireAdmin, async (req, res, next) => {
  try {
    const p = parseSite(req.body);
    if (p.error) return res.status(400).json({ error: p.error });
    const v = p.value;
    const r = await db.query(
      `UPDATE donation_sites SET name=?, kind=?, address=?, latitude=?, longitude=?, phone=?, hours=?
        WHERE id = ?`,
      [v.name, v.kind, v.address, v.latitude, v.longitude, v.phone, v.hours, req.params.id]
    );
    if (!r.affectedRows) return res.status(404).json({ error: 'Lokasi tidak ditemukan' });
    const rows = await db.query('SELECT * FROM donation_sites WHERE id = ?', [req.params.id]);
    res.json(rows[0]);
  } catch (e) {
    next(e);
  }
});

// Dinonaktifkan (bukan dihapus) agar acara lama tetap utuh.
router.delete('/:id', requireAdmin, async (req, res, next) => {
  try {
    const r = await db.query('UPDATE donation_sites SET is_active = 0 WHERE id = ?', [req.params.id]);
    if (!r.affectedRows) return res.status(404).json({ error: 'Lokasi tidak ditemukan' });
    res.json({ deleted: true });
  } catch (e) {
    next(e);
  }
});

module.exports = router;
