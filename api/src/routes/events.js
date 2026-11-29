'use strict';
const router = require('express').Router();
const db = require('../db');
const { HttpError } = require('../errors');
const { auth, requireAdmin } = require('../middleware/auth');
const { EVENT_COLUMNS, decorate, originFor } = require('../services/events');
const { haversineKm } = require('../services/matching');

router.use(auth);

const NOTIFY_RADIUS_KM = 25;
const MAX_AHEAD_DAYS = 365;

function fmtDate(d) {
  // Teks tanggal untuk notifikasi (WIB), mis. "29 Nov 2026 09.00".
  const wib = new Date(new Date(d).getTime() + 7 * 3600 * 1000);
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];
  const pad = (n) => String(n).padStart(2, '0');
  return `${wib.getUTCDate()} ${months[wib.getUTCMonth()]} ${wib.getUTCFullYear()} ${pad(wib.getUTCHours())}.${pad(wib.getUTCMinutes())}`;
}

/** Validasi isi acara. Bila site_id ada, lokasi diambil dari situ. */
async function parseEvent(body, { requireFuture }) {
  const title = typeof body.title === 'string' ? body.title.trim() : '';
  if (title.length < 3 || title.length > 150) return { error: 'Judul acara wajib diisi (3-150 karakter)' };
  const description = body.description ? String(body.description).trim().slice(0, 2000) : null;
  const organizer = body.organizer ? String(body.organizer).trim().slice(0, 120) : null;

  const starts = new Date(body.starts_at);
  const ends = new Date(body.ends_at);
  if (!body.starts_at || !body.ends_at || Number.isNaN(starts.getTime()) || Number.isNaN(ends.getTime())) {
    return { error: 'starts_at dan ends_at harus berupa tanggal dan jam yang valid' };
  }
  if (ends.getTime() <= starts.getTime()) return { error: 'Waktu selesai harus setelah waktu mulai' };
  if (requireFuture && ends.getTime() <= Date.now()) return { error: 'Acara harus berakhir di masa depan' };
  if (starts.getTime() > Date.now() + MAX_AHEAD_DAYS * 86400000) {
    return { error: `Acara maksimal ${MAX_AHEAD_DAYS} hari dari sekarang` };
  }

  let quota = null;
  if (body.quota !== undefined && body.quota !== null && body.quota !== '') {
    quota = Number(body.quota);
    if (!Number.isInteger(quota) || quota < 1 || quota > 10000) return { error: 'quota harus bilangan bulat 1-10000 atau kosong' };
  }

  let siteId = null;
  let location_name = typeof body.location_name === 'string' ? body.location_name.trim() : '';
  let address = body.address ? String(body.address).trim() : null;
  let latitude = body.latitude;
  let longitude = body.longitude;
  if (body.site_id !== undefined && body.site_id !== null && body.site_id !== '') {
    const rows = await db.query('SELECT * FROM donation_sites WHERE id = ? AND is_active = 1', [body.site_id]);
    if (!rows.length) return { error: 'Lokasi tidak ditemukan' };
    siteId = rows[0].id;
    location_name = rows[0].name;
    address = rows[0].address;
    latitude = rows[0].latitude;
    longitude = rows[0].longitude;
  }
  if (!location_name || location_name.length > 150) return { error: 'Nama lokasi wajib diisi (maksimal 150 karakter)' };
  const lat = Number(latitude);
  const lng = Number(longitude);
  if (latitude === undefined || longitude === undefined || latitude === '' || longitude === '' ||
      !Number.isFinite(lat) || !Number.isFinite(lng)) {
    return { error: 'latitude dan longitude harus angka' };
  }
  if (lat < -90 || lat > 90 || lng < -180 || lng > 180) return { error: 'latitude dan longitude di luar jangkauan' };

  return {
    value: {
      title, description, organizer, quota, site_id: siteId, location_name, address,
      latitude: lat, longitude: lng, starts_at: starts, ends_at: ends,
    },
  };
}

async function loadEvent(id) {
  const rows = await db.query(`SELECT ${EVENT_COLUMNS} FROM donor_events e WHERE e.id = ?`, [id]);
  return rows[0] || null;
}

// Daftar acara. Default: acara aktif yang belum selesai. ?past=1 untuk yang sudah lewat.
router.get('/', async (req, res, next) => {
  try {
    const past = req.query.past === '1';
    const rows = await db.query(
      `SELECT ${EVENT_COLUMNS} FROM donor_events e
        WHERE ${past ? "(e.ends_at < NOW() OR e.status = 'cancelled')" : "e.ends_at >= NOW() AND e.status = 'active'"}
        ORDER BY ${past ? 'e.starts_at DESC' : 'e.starts_at ASC'}, e.id
        LIMIT 100`
    );
    const origin = await originFor(req.user.id, req.query);
    res.json(await decorate(rows, req.user.id, origin));
  } catch (e) {
    next(e);
  }
});

// Acara yang kuikuti dan masih akan datang.
router.get('/mine', async (req, res, next) => {
  try {
    const rows = await db.query(
      `SELECT ${EVENT_COLUMNS} FROM donor_events e
         JOIN event_rsvps r ON r.event_id = e.id AND r.user_id = ?
        WHERE e.ends_at >= NOW() AND e.status = 'active'
        ORDER BY e.starts_at ASC`,
      [req.user.id]
    );
    const origin = await originFor(req.user.id, req.query);
    res.json(await decorate(rows, req.user.id, origin));
  } catch (e) {
    next(e);
  }
});

router.get('/:id', async (req, res, next) => {
  try {
    const event = await loadEvent(req.params.id);
    if (!event) return res.status(404).json({ error: 'Acara tidak ditemukan' });
    const origin = await originFor(req.user.id, req.query);
    const [out] = await decorate([event], req.user.id, origin);
    if (req.user.role === 'admin') {
      out.attendees = await db.query(
        `SELECT u.id, u.name, r.created_at FROM event_rsvps r JOIN users u ON u.id = r.user_id
          WHERE r.event_id = ? ORDER BY r.created_at`,
        [event.id]
      );
    }
    res.json(out);
  } catch (e) {
    next(e);
  }
});

// Ikut acara. Ditolak bila acara batal, sudah selesai, atau kuota penuh.
router.post('/:id/rsvp', async (req, res, next) => {
  try {
    await db.withTx(async (conn) => {
      const rows = await db.q(conn, 'SELECT * FROM donor_events WHERE id = ? FOR UPDATE', [req.params.id]);
      const event = rows[0];
      if (!event) throw new HttpError(404, 'Acara tidak ditemukan');
      if (event.status !== 'active') throw new HttpError(409, 'Acara sudah dibatalkan');
      if (new Date(event.ends_at).getTime() <= Date.now()) throw new HttpError(409, 'Acara sudah selesai');
      const already = await db.q(conn, 'SELECT 1 FROM event_rsvps WHERE event_id = ? AND user_id = ?', [event.id, req.user.id]);
      if (already.length) return;
      if (event.quota != null) {
        const c = await db.q(conn, 'SELECT COUNT(*) AS n FROM event_rsvps WHERE event_id = ?', [event.id]);
        if (Number(c[0].n) >= event.quota) throw new HttpError(409, 'Kuota acara sudah penuh');
      }
      await db.q(conn, 'INSERT INTO event_rsvps (event_id, user_id) VALUES (?, ?)', [event.id, req.user.id]);
    });
    const event = await loadEvent(req.params.id);
    const origin = await originFor(req.user.id, req.query);
    res.json((await decorate([event], req.user.id, origin))[0]);
  } catch (e) {
    next(e);
  }
});

router.delete('/:id/rsvp', async (req, res, next) => {
  try {
    const event = await loadEvent(req.params.id);
    if (!event) return res.status(404).json({ error: 'Acara tidak ditemukan' });
    await db.query('DELETE FROM event_rsvps WHERE event_id = ? AND user_id = ?', [event.id, req.user.id]);
    const origin = await originFor(req.user.id, req.query);
    res.json((await decorate([await loadEvent(event.id)], req.user.id, origin))[0]);
  } catch (e) {
    next(e);
  }
});

// --- Khusus admin ---

// Acara baru; pendonor dalam radius tertentu diberi tahu.
router.post('/', requireAdmin, async (req, res, next) => {
  try {
    const p = await parseEvent(req.body, { requireFuture: true });
    if (p.error) return res.status(400).json({ error: p.error });
    const v = p.value;
    const r = await db.query(
      `INSERT INTO donor_events
         (title, description, site_id, location_name, address, latitude, longitude,
          starts_at, ends_at, organizer, quota, created_by)
       VALUES (?,?,?,?,?,?,?,?,?,?,?,?)`,
      [v.title, v.description, v.site_id, v.location_name, v.address, v.latitude, v.longitude,
        v.starts_at, v.ends_at, v.organizer, v.quota, req.user.id]
    );
    const donors = await db.query('SELECT user_id, latitude, longitude FROM donor_profiles WHERE is_available = 1');
    for (const d of donors) {
      const km = haversineKm(v.latitude, v.longitude, d.latitude, d.longitude);
      if (km > NOTIFY_RADIUS_KM) continue;
      await db.query('INSERT INTO notifications (user_id, title, message) VALUES (?,?,?)', [
        d.user_id,
        `Acara donor baru: ${v.title}`,
        `${v.title} di ${v.location_name} pada ${fmtDate(v.starts_at)}. Jarak sekitar ${km.toFixed(1)} km dari lokasimu.`,
      ]);
    }
    res.status(201).json(await loadEvent(r.insertId));
  } catch (e) {
    next(e);
  }
});

// Ubah acara. Peserta diberi tahu bila waktu atau lokasi berubah.
router.put('/:id', requireAdmin, async (req, res, next) => {
  try {
    const old = await loadEvent(req.params.id);
    if (!old) return res.status(404).json({ error: 'Acara tidak ditemukan' });
    if (old.status === 'cancelled') return res.status(409).json({ error: 'Acara sudah dibatalkan' });
    const p = await parseEvent(req.body, { requireFuture: false });
    if (p.error) return res.status(400).json({ error: p.error });
    const v = p.value;
    if (v.quota != null && v.quota < Number(old.going_count)) {
      return res.status(400).json({ error: 'Kuota tidak boleh lebih kecil dari jumlah peserta saat ini' });
    }
    await db.query(
      `UPDATE donor_events SET title=?, description=?, site_id=?, location_name=?, address=?,
              latitude=?, longitude=?, starts_at=?, ends_at=?, organizer=?, quota=? WHERE id = ?`,
      [v.title, v.description, v.site_id, v.location_name, v.address, v.latitude, v.longitude,
        v.starts_at, v.ends_at, v.organizer, v.quota, old.id]
    );
    const changed =
      new Date(old.starts_at).getTime() !== v.starts_at.getTime() ||
      new Date(old.ends_at).getTime() !== v.ends_at.getTime() ||
      Number(old.latitude) !== v.latitude || Number(old.longitude) !== v.longitude ||
      old.location_name !== v.location_name;
    if (changed) {
      await db.query(
        `INSERT INTO notifications (user_id, title, message)
         SELECT user_id, 'Acara donor diperbarui', ? FROM event_rsvps WHERE event_id = ?`,
        [`${v.title} diperbarui. Cek waktu dan lokasi terbaru.`, old.id]
      );
    }
    res.json(await loadEvent(old.id));
  } catch (e) {
    next(e);
  }
});

// Batalkan acara; peserta diberi tahu.
router.post('/:id/cancel', requireAdmin, async (req, res, next) => {
  try {
    const old = await loadEvent(req.params.id);
    if (!old) return res.status(404).json({ error: 'Acara tidak ditemukan' });
    if (old.status === 'cancelled') return res.status(409).json({ error: 'Acara sudah dibatalkan' });
    await db.query("UPDATE donor_events SET status = 'cancelled' WHERE id = ?", [old.id]);
    await db.query(
      `INSERT INTO notifications (user_id, title, message)
       SELECT user_id, 'Acara donor dibatalkan', ? FROM event_rsvps WHERE event_id = ?`,
      [`${old.title} dibatalkan oleh penyelenggara.`, old.id]
    );
    res.json(await loadEvent(old.id));
  } catch (e) {
    next(e);
  }
});

module.exports = router;
