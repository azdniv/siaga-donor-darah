'use strict';
const db = require('../db');
const { haversineKm } = require('./matching');

const EVENT_COLUMNS = `
  e.id, e.title, e.description, e.site_id, e.location_name, e.address,
  e.latitude, e.longitude, e.starts_at, e.ends_at, e.organizer, e.quota, e.status,
  (SELECT COUNT(*) FROM event_rsvps r WHERE r.event_id = e.id) AS going_count`;

/** Lengkapi acara dengan status daftar pengguna dan jarak dari lokasi pengguna. */
async function decorate(events, userId, origin) {
  if (!events.length) return events;
  const ids = events.map((e) => e.id);
  const mine = await db.query(
    'SELECT event_id FROM event_rsvps WHERE user_id = ? AND event_id IN (?)',
    [userId, ids]
  );
  const going = new Set(mine.map((r) => r.event_id));
  return events.map((e) => {
    const out = { ...e, going_count: Number(e.going_count), i_am_going: going.has(e.id) };
    out.is_full = e.quota != null && out.going_count >= e.quota;
    out.distance_km = origin
      ? Math.round(haversineKm(origin.latitude, origin.longitude, e.latitude, e.longitude) * 10) / 10
      : null;
    return out;
  });
}

/** Titik asal jarak: ?lat&lng bila ada, jika tidak lokasi profil pendonor. */
async function originFor(userId, query) {
  const lat = Number(query.lat);
  const lng = Number(query.lng);
  if (query.lat !== undefined && query.lng !== undefined && Number.isFinite(lat) && Number.isFinite(lng)) {
    return { latitude: lat, longitude: lng };
  }
  const rows = await db.query('SELECT latitude, longitude FROM donor_profiles WHERE user_id = ?', [userId]);
  return rows[0] || null;
}

module.exports = { EVENT_COLUMNS, decorate, originFor };
