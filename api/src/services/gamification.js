'use strict';
const db = require('../db');

/** Ambang jumlah donor untuk level 1 sampai 5. */
const LEVEL_THRESHOLDS = [0, 1, 3, 5, 10];

/** Menit maksimal dari undangan sampai dijawab agar dihitung "sigap". */
const QUICK_RESPONSE_MINUTES = 10;

/** Lencana: target dihitung dari statistik donor. */
const BADGES = [
  { key: 'first_donation', stat: 'donations', target: 1 },
  { key: 'five_donations', stat: 'donations', target: 5 },
  { key: 'ten_donations', stat: 'donations', target: 10 },
  { key: 'quick_responder', stat: 'quick_responses', target: 1 },
  { key: 'critical_hero', stat: 'critical_donations', target: 1 },
  { key: 'reliable', stat: 'commitments', target: 3 },
];

function levelFor(donations) {
  let level = 1;
  LEVEL_THRESHOLDS.forEach((min, i) => {
    if (donations >= min) level = i + 1;
  });
  const next = level < LEVEL_THRESHOLDS.length ? LEVEL_THRESHOLDS[level] : null;
  return {
    number: level,
    next_level_at: next,
    current_min: LEVEL_THRESHOLDS[level - 1],
    remaining: next === null ? 0 : next - donations,
    max_level: next === null,
  };
}

async function rawStats(userId) {
  const [don] = await db.query(
    `SELECT COUNT(*) AS donations, MAX(donated_at) AS last_donated_at
       FROM donations WHERE donor_id = ?`,
    [userId]
  );
  const [crit] = await db.query(
    `SELECT COUNT(*) AS n FROM donations d
       JOIN blood_requests r ON r.id = d.request_id
      WHERE d.donor_id = ? AND r.urgency = 'critical'`,
    [userId]
  );
  const [quick] = await db.query(
    `SELECT COUNT(*) AS n FROM request_matches
      WHERE donor_id = ? AND status IN ('accepted','donated')
        AND responded_at IS NOT NULL
        AND TIMESTAMPDIFF(MINUTE, notified_at, responded_at) <= ?`,
    [userId, QUICK_RESPONSE_MINUTES]
  );
  const [commit] = await db.query(
    `SELECT COUNT(*) AS n FROM request_matches
      WHERE donor_id = ? AND status IN ('accepted','donated')`,
    [userId]
  );
  return {
    donations: Number(don.donations),
    last_donated_at: don.last_donated_at,
    critical_donations: Number(crit.n),
    quick_responses: Number(quick.n),
    commitments: Number(commit.n),
  };
}

/** Urutan papan peringkat: donor terbanyak, lalu yang lebih dulu mendonor. */
async function rankedDonors() {
  return db.query(
    `SELECT d.donor_id, COUNT(*) AS total, u.name,
            COALESCE(p.leaderboard_anonymous, 0) AS anonymous
       FROM donations d
       JOIN users u ON u.id = d.donor_id
       LEFT JOIN donor_profiles p ON p.user_id = d.donor_id
      GROUP BY d.donor_id, u.name, p.leaderboard_anonymous
      ORDER BY total DESC, MIN(d.donated_at) ASC, d.donor_id ASC`
  );
}

async function donorStats(userId) {
  const s = await rawStats(userId);
  const [profile] = await db.query(
    'SELECT leaderboard_anonymous FROM donor_profiles WHERE user_id = ?',
    [userId]
  );
  const ranked = await rankedDonors();
  const idx = ranked.findIndex((r) => r.donor_id === userId);
  return {
    donations: s.donations,
    last_donated_at: s.last_donated_at,
    level: levelFor(s.donations),
    badges: BADGES.map((b) => ({
      key: b.key,
      current: Math.min(s[b.stat], b.target),
      target: b.target,
      earned: s[b.stat] >= b.target,
    })),
    rank: idx >= 0 ? idx + 1 : null,
    anonymous: profile ? Boolean(profile.leaderboard_anonymous) : false,
  };
}

async function leaderboard(userId, limit = 10) {
  const ranked = await rankedDonors();
  const top = ranked.slice(0, limit).map((r, i) => {
    const me = r.donor_id === userId;
    const anonymous = Boolean(r.anonymous);
    return {
      rank: i + 1,
      total: Number(r.total),
      level: levelFor(Number(r.total)).number,
      is_me: me,
      anonymous,
      // Nama orang lain disembunyikan bila memilih anonim; nama sendiri selalu tampil.
      name: anonymous && !me ? null : r.name,
    };
  });
  const idx = ranked.findIndex((r) => r.donor_id === userId);
  const me =
    idx >= 0 && idx >= limit
      ? { rank: idx + 1, total: Number(ranked[idx].total), level: levelFor(Number(ranked[idx].total)).number }
      : null;
  return { items: top, me_outside_top: me };
}

module.exports = { donorStats, leaderboard, levelFor, LEVEL_THRESHOLDS, BADGES };
