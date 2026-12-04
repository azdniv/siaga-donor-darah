'use strict';
const router = require('express').Router();
const db = require('../db');
const { HttpError } = require('../errors');
const { auth, requireAdmin } = require('../middleware/auth');
const { activateRequest } = require('../services/dispatch');
const { canDonate, isPastDonationInterval } = require('../services/matching');
const { logActivity, toCsv } = require('../services/activity');

router.use(auth, requireAdmin);

// Daftar permintaan. Filter: ?status=  ?group=pending|approved|rejected  ?urgency=  ?q=pasien/RS/pemohon
router.get('/requests', async (req, res, next) => {
  try {
    const where = [];
    const params = [];
    if (req.query.status) {
      where.push('r.status = ?');
      params.push(req.query.status);
    }
    if (req.query.group === 'pending') where.push("r.status = 'pending_verification'");
    if (req.query.group === 'approved') where.push("r.verified_at IS NOT NULL AND r.status <> 'rejected'");
    if (req.query.group === 'rejected') where.push("r.status = 'rejected'");
    if (['critical', 'urgent', 'normal'].includes(req.query.urgency)) {
      where.push('r.urgency = ?');
      params.push(req.query.urgency);
    }
    const q = String(req.query.q || '').trim();
    if (q) {
      where.push('(r.patient_name LIKE ? OR r.hospital_name LIKE ? OR u.name LIKE ?)');
      params.push(`%${q}%`, `%${q}%`, `%${q}%`);
    }
    const limit = Math.min(Math.max(parseInt(req.query.limit, 10) || 100, 1), 300);
    const rows = await db.query(
      `SELECT r.*, u.name AS requester_name, u.phone AS requester_phone, v.name AS verifier_name,
              (SELECT COUNT(*) FROM request_matches m WHERE m.request_id = r.id AND m.status IN ('accepted','donated')) AS accepted_count
         FROM blood_requests r
         JOIN users u ON u.id = r.requester_id
         LEFT JOIN users v ON v.id = r.verified_by
         ${where.length ? 'WHERE ' + where.join(' AND ') : ''}
        ORDER BY ${req.query.group === 'pending' || !req.query.group ? "FIELD(r.urgency, 'critical', 'urgent', 'normal')," : ''} r.created_at DESC, r.id DESC
        LIMIT ?`,
      [...params, limit]
    );
    res.json(rows);
  } catch (e) {
    next(e);
  }
});

// Jumlah permintaan per kelompok verifikasi (untuk lencana tab).
router.get('/requests-summary', async (req, res, next) => {
  try {
    const r = await db.query(
      `SELECT SUM(status = 'pending_verification') AS pending,
              SUM(verified_at IS NOT NULL AND status <> 'rejected') AS approved,
              SUM(status = 'rejected') AS rejected,
              SUM(status = 'pending_verification' AND urgency = 'critical') AS pending_critical
         FROM blood_requests`
    );
    const row = r[0];
    res.json({
      pending: Number(row.pending || 0),
      approved: Number(row.approved || 0),
      rejected: Number(row.rejected || 0),
      pending_critical: Number(row.pending_critical || 0),
    });
  } catch (e) {
    next(e);
  }
});

// Setujui / tolak permintaan. Bila disetujui, penyebaran ke pendonor dimulai.
router.patch('/requests/:id/verify', async (req, res, next) => {
  try {
    const { approve, reason } = req.body;
    if (typeof approve !== 'boolean') return res.status(400).json({ error: 'approve harus true/false' });
    if (!approve && !reason) return res.status(400).json({ error: 'Alasan penolakan wajib diisi' });

    const result = await db.withTx(async (conn) => {
      const rows = await db.q(
        conn,
        `SELECT * FROM blood_requests WHERE id = ? AND status = 'pending_verification' FOR UPDATE`,
        [req.params.id]
      );
      const request = rows[0];
      if (!request) throw new HttpError(404, 'Permintaan tidak ditemukan atau sudah diverifikasi');

      await db.q(
        conn,
        'UPDATE blood_requests SET verified_by = ?, verified_at = NOW(), reject_reason = ? WHERE id = ?',
        [req.user.id, approve ? null : reason, request.id]
      );
      let invited = 0;
      if (approve) {
        invited = await activateRequest(conn, request);
        await db.q(conn, 'INSERT INTO notifications (user_id, request_id, title, message) VALUES (?,?,?,?)', [
          request.requester_id, request.id, 'Permintaan disetujui',
          `Permintaanmu aktif dan ${invited} pendonor terdekat sudah diundang.`,
        ]);
      } else {
        await db.q(conn, "UPDATE blood_requests SET status = 'rejected' WHERE id = ?", [request.id]);
        await db.q(conn, 'INSERT INTO notifications (user_id, request_id, title, message) VALUES (?,?,?,?)', [
          request.requester_id, request.id, 'Permintaan ditolak', `Alasan: ${reason}`,
        ]);
      }
      await logActivity(conn, req.user.id, approve ? 'request_approved' : 'request_rejected', 'request', request.id,
        approve ? `${request.patient_name} (${invited} diundang)` : `${request.patient_name}: ${reason}`);
      return { id: request.id, status: approve ? 'active' : 'rejected', invited };
    });
    res.json(result);
  } catch (e) {
    next(e);
  }
});

// Statistik dashboard. ?period=7|30|all (default 30). Mengisi juga field lama agar kompatibel.
router.get('/stats', async (req, res, next) => {
  try {
    const period = ['7', '30', 'all'].includes(String(req.query.period)) ? String(req.query.period) : '30';
    const since = period === 'all' ? null : Number(period);
    const sinceSql = since ? `AND r.created_at >= DATE_SUB(NOW(), INTERVAL ${since} DAY)` : '';
    const sinceReq = since ? `WHERE created_at >= DATE_SUB(NOW(), INTERVAL ${since} DAY)` : '';

    const byStatus = await db.query(`SELECT status, COUNT(*) AS total FROM blood_requests ${sinceReq} GROUP BY status`);
    const byUrgency = await db.query(`SELECT urgency, COUNT(*) AS total FROM blood_requests ${sinceReq} GROUP BY urgency`);
    const donorsByType = await db.query(
      `SELECT COALESCE(CONCAT(blood_type, rhesus), 'Belum tahu') AS golongan, COUNT(*) AS total
         FROM donor_profiles GROUP BY blood_type, rhesus ORDER BY golongan`
    );
    const totals = await db.query(
      `SELECT (SELECT COUNT(*) FROM users) AS users,
              (SELECT COUNT(*) FROM users WHERE is_blocked = 1) AS blocked,
              (SELECT COUNT(*) FROM donor_profiles WHERE is_available = 1) AS donors_available,
              (SELECT COUNT(*) FROM donations) AS donations,
              (SELECT COUNT(*) FROM blood_requests ${sinceReq}) AS requests`
    );

    // Tren harian (isi hari kosong dengan 0).
    const days = since || 30;
    const reqDays = await db.query(
      `SELECT DATE_FORMAT(created_at, '%Y-%m-%d') AS d, COUNT(*) AS n FROM blood_requests
        WHERE created_at >= DATE_SUB(CURDATE(), INTERVAL ? DAY) GROUP BY d`, [days - 1]);
    const donDays = await db.query(
      `SELECT DATE_FORMAT(donated_at, '%Y-%m-%d') AS d, COUNT(*) AS n FROM donations
        WHERE donated_at >= DATE_SUB(CURDATE(), INTERVAL ? DAY) GROUP BY d`, [days - 1]);
    const rMap = new Map(reqDays.map((x) => [x.d, Number(x.n)]));
    const dMap = new Map(donDays.map((x) => [x.d, Number(x.n)]));
    const trend = [];
    const today = new Date();
    for (let i = days - 1; i >= 0; i--) {
      const dt = new Date(today.getFullYear(), today.getMonth(), today.getDate() - i);
      const key = `${dt.getFullYear()}-${String(dt.getMonth() + 1).padStart(2, '0')}-${String(dt.getDate()).padStart(2, '0')}`;
      trend.push({ date: key, requests: rMap.get(key) || 0, donations: dMap.get(key) || 0 });
    }

    // Tingkat pemenuhan: dari permintaan yang sudah selesai prosesnya (terpenuhi vs kedaluwarsa).
    const st = Object.fromEntries(byStatus.map((x) => [x.status, Number(x.total)]));
    const closed = (st.fulfilled || 0) + (st.expired || 0);
    const fulfillmentRate = closed ? Math.round(((st.fulfilled || 0) / closed) * 100) : null;

    // Rata-rata menit dari verifikasi sampai penyanggup pertama.
    const resp = await db.query(
      `SELECT AVG(TIMESTAMPDIFF(MINUTE, x.verified_at, x.first_accept)) AS minutes FROM (
         SELECT r.verified_at, MIN(m.responded_at) AS first_accept
           FROM blood_requests r JOIN request_matches m ON m.request_id = r.id AND m.status IN ('accepted','donated')
          WHERE r.verified_at IS NOT NULL ${sinceSql}
          GROUP BY r.id) x WHERE x.first_accept >= x.verified_at`
    );
    const avgResponse = resp[0].minutes === null ? null : Math.round(Number(resp[0].minutes));

    // Kekurangan golongan: kebutuhan kantong dari permintaan yang masih berjalan vs pendonor kompatibel yang siap.
    const demand = await db.query(
      `SELECT blood_type, rhesus, SUM(units_needed) AS units, COUNT(*) AS requests FROM blood_requests
        WHERE status IN ('pending_verification', 'active') GROUP BY blood_type, rhesus`
    );
    const donors = await db.query(
      `SELECT blood_type, rhesus, last_donation_date FROM donor_profiles
        WHERE is_available = 1 AND blood_type IS NOT NULL`
    );
    const ready = donors.filter((d) => isPastDonationInterval(d.last_donation_date));
    const groups = [];
    for (const t of ['A', 'B', 'AB', 'O']) for (const rh of ['+', '-']) groups.push({ blood_type: t, rhesus: rh });
    const shortage = groups.map((g) => {
      const dm = demand.find((x) => x.blood_type === g.blood_type && x.rhesus === g.rhesus);
      const units = dm ? Number(dm.units) : 0;
      const supply = ready.filter((d) => canDonate(d, g)).length;
      return { golongan: `${g.blood_type}${g.rhesus}`, demand_units: units, requests: dm ? Number(dm.requests) : 0, compatible_donors: supply,
               gap: units - supply };
    }).sort((x, y) => y.gap - x.gap || y.demand_units - x.demand_units);

    res.json({
      period,
      requests_by_status: byStatus,
      requests_by_urgency: byUrgency,
      donors_by_blood_type: donorsByType,
      totals: totals[0],
      trend,
      fulfillment_rate: fulfillmentRate,
      avg_response_minutes: avgResponse,
      shortage,
    });
  } catch (e) {
    next(e);
  }
});

// Ringkasan "hari ini" untuk beranda admin.
router.get('/overview', async (req, res, next) => {
  try {
    const c = await db.query(
      `SELECT (SELECT COUNT(*) FROM blood_requests WHERE status = 'pending_verification') AS pending,
              (SELECT COUNT(*) FROM blood_requests WHERE status = 'pending_verification' AND urgency = 'critical') AS pending_critical,
              (SELECT COUNT(*) FROM blood_requests WHERE status = 'active') AS active,
              (SELECT COUNT(*) FROM blood_requests WHERE status = 'active' AND urgency = 'critical') AS active_critical,
              (SELECT COUNT(*) FROM users WHERE created_at >= DATE_SUB(NOW(), INTERVAL 1 DAY)) AS new_users_24h,
              (SELECT COUNT(*) FROM donations WHERE donated_at >= DATE_SUB(CURDATE(), INTERVAL 6 DAY)) AS donations_7d,
              (SELECT COUNT(*) FROM users WHERE is_blocked = 1) AS blocked,
              (SELECT COUNT(*) FROM donor_events WHERE starts_at >= NOW()) AS upcoming_events`
    );
    const oldest = await db.query(
      `SELECT r.id, r.patient_name, r.urgency, r.hospital_name, r.blood_type, r.rhesus,
              TIMESTAMPDIFF(MINUTE, r.created_at, NOW()) AS waiting_minutes
         FROM blood_requests r WHERE r.status = 'pending_verification'
        ORDER BY FIELD(r.urgency, 'critical', 'urgent', 'normal'), r.created_at ASC LIMIT 3`
    );
    const logs = await db.query(
      `SELECT l.id, l.action, l.detail, l.created_at, u.name AS actor_name
         FROM activity_logs l JOIN users u ON u.id = l.actor_id ORDER BY l.id DESC LIMIT 5`
    );
    const out = {};
    for (const [k, v] of Object.entries(c[0])) out[k] = Number(v || 0);
    res.json({ ...out, oldest_pending: oldest, recent_activity: logs });
  } catch (e) {
    next(e);
  }
});

// ---------- Manajemen pengguna ----------

// Daftar pengguna. Filter: ?q=nama/email  ?role=user|admin  ?status=blocked|active  ?limit=&offset=
router.get('/users', async (req, res, next) => {
  try {
    const where = [];
    const params = [];
    const q = String(req.query.q || '').trim();
    if (q) {
      where.push('(u.name LIKE ? OR u.email LIKE ?)');
      params.push(`%${q}%`, `%${q}%`);
    }
    if (req.query.role === 'user' || req.query.role === 'admin') {
      where.push('u.role = ?');
      params.push(req.query.role);
    }
    if (req.query.status === 'blocked') where.push('u.is_blocked = 1');
    if (req.query.status === 'active') where.push('u.is_blocked = 0');
    const limit = Math.min(Math.max(parseInt(req.query.limit, 10) || 50, 1), 200);
    const offset = Math.max(parseInt(req.query.offset, 10) || 0, 0);
    const clause = where.length ? 'WHERE ' + where.join(' AND ') : '';
    const rows = await db.query(
      `SELECT u.id, u.name, u.email, u.phone, u.role, u.is_blocked, u.blocked_reason, u.created_at, u.last_login_at,
              CONCAT(d.blood_type, d.rhesus) AS blood_group,
              (SELECT COUNT(*) FROM donations x WHERE x.donor_id = u.id) AS donations
         FROM users u LEFT JOIN donor_profiles d ON d.user_id = u.id
         ${clause}
        ORDER BY u.created_at DESC, u.id DESC
        LIMIT ? OFFSET ?`,
      [...params, limit, offset]
    );
    const total = await db.query(`SELECT COUNT(*) AS n FROM users u ${clause}`, params);
    res.json({
      total: total[0].n,
      items: rows.map((r) => ({ ...r, is_blocked: !!r.is_blocked })),
    });
  } catch (e) {
    next(e);
  }
});

// Detail satu pengguna beserta ringkasan aktivitasnya.
router.get('/users/:id', async (req, res, next) => {
  try {
    const rows = await db.query(
      `SELECT u.id, u.name, u.email, u.phone, u.role, u.is_blocked, u.blocked_reason, u.blocked_at,
              u.created_at, u.last_login_at, d.blood_type, d.rhesus, d.is_available, d.last_donation_date
         FROM users u LEFT JOIN donor_profiles d ON d.user_id = u.id WHERE u.id = ?`,
      [req.params.id]
    );
    if (!rows.length) throw new HttpError(404, 'Pengguna tidak ditemukan');
    const c = await db.query(
      `SELECT (SELECT COUNT(*) FROM blood_requests WHERE requester_id = ?) AS requests,
              (SELECT COUNT(*) FROM donations WHERE donor_id = ?) AS donations,
              (SELECT COUNT(*) FROM request_matches WHERE donor_id = ? AND status = 'accepted') AS accepted`,
      [req.params.id, req.params.id, req.params.id]
    );
    res.json({ ...rows[0], is_blocked: !!rows[0].is_blocked, is_available: !!rows[0].is_available, summary: c[0] });
  } catch (e) {
    next(e);
  }
});

// Blokir / buka blokir akun. Admin tidak bisa memblokir dirinya sendiri atau admin lain.
router.patch('/users/:id/block', async (req, res, next) => {
  try {
    const { blocked, reason } = req.body;
    if (typeof blocked !== 'boolean') return res.status(400).json({ error: 'blocked harus true/false' });
    const why = typeof reason === 'string' ? reason.trim() : '';
    if (blocked && why.length < 3) return res.status(400).json({ error: 'Alasan blokir wajib diisi' });

    const result = await db.withTx(async (conn) => {
      const rows = await db.q(conn, 'SELECT id, name, role, is_blocked FROM users WHERE id = ? FOR UPDATE', [req.params.id]);
      const target = rows[0];
      if (!target) throw new HttpError(404, 'Pengguna tidak ditemukan');
      if (target.id === req.user.id) throw new HttpError(400, 'Tidak bisa memblokir akun sendiri');
      if (target.role === 'admin') throw new HttpError(403, 'Akun admin tidak bisa diblokir');
      if (!!target.is_blocked === blocked) throw new HttpError(409, blocked ? 'Akun sudah diblokir' : 'Akun tidak sedang diblokir');

      let closed = 0;
      if (blocked) {
        await db.q(conn, 'UPDATE users SET is_blocked = 1, blocked_reason = ?, blocked_at = NOW() WHERE id = ?', [why.slice(0, 255), target.id]);
        // Berhenti menerima undangan dan tutup permintaan yang masih terbuka.
        await db.q(conn, 'UPDATE donor_profiles SET is_available = 0 WHERE user_id = ?', [target.id]);
        const r = await db.q(
          conn,
          `UPDATE blood_requests SET status = 'cancelled'
            WHERE requester_id = ? AND status IN ('pending_verification', 'active')`,
          [target.id]
        );
        closed = r.affectedRows;
        await db.q(conn, "UPDATE request_matches m JOIN blood_requests r ON r.id = m.request_id SET m.status = 'declined' WHERE m.donor_id = ? AND m.status = 'notified' AND r.status = 'active'", [target.id]);
      } else {
        await db.q(conn, 'UPDATE users SET is_blocked = 0, blocked_reason = NULL, blocked_at = NULL WHERE id = ?', [target.id]);
      }
      await logActivity(conn, req.user.id, blocked ? 'user_blocked' : 'user_unblocked', 'user', target.id,
        blocked ? `${target.name}: ${why}` : target.name);
      return { id: target.id, is_blocked: blocked, requests_closed: closed };
    });
    res.json(result);
  } catch (e) {
    next(e);
  }
});

// ---------- Log aktivitas ----------
router.get('/logs', async (req, res, next) => {
  try {
    const limit = Math.min(Math.max(parseInt(req.query.limit, 10) || 50, 1), 200);
    const rows = await db.query(
      `SELECT l.id, l.action, l.target_type, l.target_id, l.detail, l.created_at, u.name AS actor_name
         FROM activity_logs l JOIN users u ON u.id = l.actor_id
        ORDER BY l.id DESC LIMIT ?`,
      [limit]
    );
    res.json(rows);
  } catch (e) {
    next(e);
  }
});

// ---------- Ekspor laporan (CSV) ----------
const EXPORTS = {
  users: {
    columns: [
      { key: 'id', label: 'ID' }, { key: 'name', label: 'Nama' }, { key: 'email', label: 'Email' },
      { key: 'phone', label: 'Telepon' }, { key: 'role', label: 'Peran' }, { key: 'blood_group', label: 'Golongan Darah' },
      { key: 'status', label: 'Status' }, { key: 'created_at', label: 'Terdaftar' },
    ],
    sql: `SELECT u.id, u.name, u.email, u.phone, u.role, CONCAT(d.blood_type, d.rhesus) AS blood_group,
                 IF(u.is_blocked, 'Diblokir', 'Aktif') AS status, u.created_at
            FROM users u LEFT JOIN donor_profiles d ON d.user_id = u.id ORDER BY u.id`,
  },
  requests: {
    columns: [
      { key: 'id', label: 'ID' }, { key: 'created_at', label: 'Dibuat' }, { key: 'patient_name', label: 'Pasien' },
      { key: 'blood_group', label: 'Golongan' }, { key: 'units_needed', label: 'Kantong' }, { key: 'urgency', label: 'Urgensi' },
      { key: 'hospital_name', label: 'Rumah Sakit' }, { key: 'status', label: 'Status' }, { key: 'requester_name', label: 'Pemohon' },
    ],
    sql: `SELECT r.id, r.created_at, r.patient_name, CONCAT(r.blood_type, r.rhesus) AS blood_group, r.units_needed,
                 r.urgency, r.hospital_name, r.status, u.name AS requester_name
            FROM blood_requests r JOIN users u ON u.id = r.requester_id ORDER BY r.id`,
  },
  donations: {
    columns: [
      { key: 'id', label: 'ID' }, { key: 'donated_at', label: 'Tanggal Donor' }, { key: 'donor_name', label: 'Pendonor' },
      { key: 'patient_name', label: 'Pasien' }, { key: 'hospital_name', label: 'Rumah Sakit' },
    ],
    sql: `SELECT n.id, n.donated_at, u.name AS donor_name, r.patient_name, r.hospital_name
            FROM donations n JOIN users u ON u.id = n.donor_id JOIN blood_requests r ON r.id = n.request_id ORDER BY n.id`,
  },
};

router.get('/export/:kind', async (req, res, next) => {
  try {
    const spec = EXPORTS[req.params.kind];
    if (!spec) return res.status(404).json({ error: 'Jenis laporan tidak dikenal' });
    const rows = await db.query(spec.sql);
    await logActivity(db.pool, req.user.id, 'export', 'report', null, `${req.params.kind} (${rows.length} baris)`);
    const stamp = new Date().toISOString().slice(0, 10);
    res.setHeader('Content-Type', 'text/csv; charset=utf-8');
    res.setHeader('Content-Disposition', `attachment; filename="siagadarah-${req.params.kind}-${stamp}.csv"`);
    res.send(toCsv(spec.columns, rows));
  } catch (e) {
    next(e);
  }
});

module.exports = router;
