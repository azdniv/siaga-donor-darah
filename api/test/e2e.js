'use strict';
/**
 * Uji ujung ke ujung (butuh MySQL/MariaDB yang sudah diisi schema.sql + seed.sql).
 * PERINGATAN: tes ini menambah data di database yang dipakai. Jalankan ulang schema.sql + seed.sql
 * sebelum dan sesudahnya, dan jangan arahkan ke database yang datanya penting.
 *   DATABASE_URL=mysql://root@localhost:3306/siaga_donor STAGE_TIMEOUT_MIN=0 node test/e2e.js
 * Memanggil API lewat HTTP dan menjalankan perluasan radius (isi cron) secara langsung.
 */
const assert = require('node:assert/strict');
const app = require('../src/app');
const db = require('../src/db');
const { escalateRequests } = require('../src/services/dispatch');

let passed = 0;
const ok = (name) => { passed++; console.log('  ok -', name); };

async function main() {
  const server = app.listen(0);
  const base = `http://127.0.0.1:${server.address().port}`;
  const call = async (method, path, token, body) => {
    const res = await fetch(base + path, {
      method,
      headers: { 'Content-Type': 'application/json', ...(token ? { Authorization: `Bearer ${token}` } : {}) },
      body: body ? JSON.stringify(body) : undefined,
    });
    return { status: res.status, body: await res.json() };
  };
  const login = async (email, password = '12345678') => {
    const r = await call('POST', '/auth/login', null, { email, password });
    assert.equal(r.status, 200, `login ${email}`);
    return r.body.token;
  };

  const admin = await login('admin@siagadarah.id', 'admin123');
  const budi = await login('raka@siagadarah.id');
  const sari = await login('nayla@siagadarah.id');   // O+, ~1 km
  const dimas = await login('arya@siagadarah.id'); // A+, masih masa jeda
  const lina = await login('keysha@siagadarah.id');   // O-, ~5.3 km

  // --- Autentikasi & validasi ---
  assert.equal((await call('POST', '/auth/login', null, { email: 'raka@siagadarah.id', password: 'salah' })).status, 401);
  assert.equal((await call('GET', '/auth/me')).status, 401);
  assert.equal((await call('POST', '/auth/register', null, { email: 'x@y.z' })).status, 400);
  assert.equal((await call('POST', '/auth/register', null, { name: 'Dup', email: 'raka@siagadarah.id', password: 'abcdef' })).status, 409);
  ok('login salah / tanpa token / validasi register / email ganda ditolak');

  const reg = await call('POST', '/auth/register', null, { name: 'Baru', email: 'baru@siaga.test', password: 'abcdef' });
  assert.equal(reg.status, 201);
  const baru = reg.body.token;
  const prof = await call('PUT', '/donors/me', baru, { blood_type: 'A', rhesus: '+', latitude: -7.26, longitude: 112.75 });
  assert.equal(prof.status, 200);
  assert.equal((await call('PUT', '/donors/me', baru, { blood_type: 'Z', rhesus: '+', latitude: 0, longitude: 0 })).status, 400);
  assert.equal((await call('PUT', '/donors/me', baru, { blood_type: 'A', rhesus: '+', latitude: 0, longitude: 0, last_donation_date: '21/11/2026' })).status, 400);
  // Ubah profil (upsert) dan ketersediaan tetap terjaga bila is_available tidak dikirim
  const again = await call('PUT', '/donors/me', baru, { blood_type: 'A', rhesus: '+', latitude: -7.26, longitude: 112.75, last_donation_date: null });
  assert.equal(again.status, 200);
  assert.equal(Number(again.body.is_available), 1);
  const off = await call('PATCH', '/donors/me/availability', baru, { is_available: false });
  assert.equal(Number(off.body.is_available), 0);
  const kept = await call('PUT', '/donors/me', baru, { blood_type: 'A', rhesus: '+', latitude: -7.26, longitude: 112.75 });
  assert.equal(Number(kept.body.is_available), 0, 'PUT tanpa is_available tidak mengubah ketersediaan');
  await call('PATCH', '/donors/me/availability', baru, { is_available: true });
  assert.equal((await call('PATCH', '/donors/me/availability', budi, { is_available: true })).status, 404);
  ok('register + profil pendonor (upsert), ketersediaan, golongan/tanggal tidak valid ditolak');

  // --- Permintaan darah: A+, 2 kantong ---
  const bad = await call('POST', '/requests', budi, { patient_name: 'P', blood_type: 'A', rhesus: '+', units_needed: 0, hospital_name: 'RS', latitude: 1, longitude: 1 });
  assert.equal(bad.status, 400);
  const created = await call('POST', '/requests', budi, {
    patient_name: 'Ibu Ani', blood_type: 'A', rhesus: '+', units_needed: 2,
    hospital_name: 'RS Pusat Surabaya', latitude: -7.2575, longitude: 112.7521,
  });
  assert.equal(created.status, 201);
  assert.equal(created.body.status, 'pending_verification');
  const rid = created.body.id;
  ok('permintaan dibuat dengan status menunggu verifikasi');

  // Belum diverifikasi: tidak ada undangan sama sekali
  let inv = await call('GET', '/donors/me/invitations', sari);
  assert.equal(inv.body.length, 0);
  ok('sebelum diverifikasi admin, belum ada pendonor yang diundang');

  // --- Hak akses admin ---
  assert.equal((await call('PATCH', `/admin/requests/${rid}/verify`, budi, { approve: true })).status, 403);
  assert.equal((await call('GET', `/requests/${rid}`, sari)).status, 403);
  ok('non-admin tidak bisa verifikasi, orang lain tidak bisa lihat detail');

  // --- Verifikasi: tahap 1 (3 km) ---
  const ver = await call('PATCH', `/admin/requests/${rid}/verify`, admin, { approve: true });
  assert.equal(ver.status, 200);
  assert.equal(ver.body.status, 'active');
  assert.equal(ver.body.invited, 2, 'tahap 3 km: Sari (O+) dan "Baru" (A+, belum pernah donor)');
  inv = await call('GET', '/donors/me/invitations', sari);
  assert.equal(inv.body.length, 1);
  assert.ok(Number(inv.body[0].distance_km) < 3);
  // Dimas (A+) kompatibel & dekat tapi masih masa jeda -> tidak diundang
  assert.equal((await call('GET', '/donors/me/invitations', dimas)).body.length, 0);
  // Pemohon sendiri tidak diundang walau tidak punya profil; donor O+/A- jauh belum diundang
  const seed = await db.query('SELECT donor_id FROM request_matches WHERE request_id = ?', [rid]);
  assert.deepEqual(seed.map((r) => r.donor_id).sort((a, b) => a - b), [3, reg.body.user.id]);
  ok('tahap 3 km: hanya pendonor kompatibel + lewat masa jeda + terdekat yang diundang');

  // Verifikasi dua kali ditolak
  assert.equal((await call('PATCH', `/admin/requests/${rid}/verify`, admin, { approve: true })).status, 404);

  // --- Sari menyanggupi; notifikasi sampai ke pemohon ---
  assert.equal((await call('POST', `/requests/${rid}/respond`, dimas, { response: 'accepted' })).status, 404);
  assert.equal((await call('POST', `/requests/${rid}/respond`, sari, { response: 'mungkin' })).status, 400);
  const acc = await call('POST', `/requests/${rid}/respond`, sari, { response: 'accepted' });
  assert.equal(acc.status, 200);
  assert.equal((await call('POST', `/requests/${rid}/respond`, sari, { response: 'accepted' })).status, 404);
  const notifBudi = await call('GET', '/notifications', budi);
  assert.ok(notifBudi.body.items.some((n) => n.title === 'Ada pendonor yang menyanggupi'));
  const mine = await call('GET', '/requests/mine', budi);
  assert.equal(Number(mine.body[0].committed), 1);
  // Tandai dibaca: dua kali berturut-turut tetap sukses, notifikasi orang lain tidak bisa diubah
  const nid = notifBudi.body.items[0].id;
  assert.equal((await call('PATCH', `/notifications/${nid}/read`, budi)).status, 200);
  assert.equal((await call('PATCH', `/notifications/${nid}/read`, budi)).status, 200);
  assert.equal((await call('PATCH', `/notifications/${nid}/read`, sari)).status, 404);
  assert.equal((await call('PATCH', '/notifications/read-all', budi)).status, 200);
  assert.equal((await call('GET', '/notifications', budi)).body.unread, 0);
  ok('pendonor menyanggupi, pemohon dapat notifikasi, jumlah penyanggup tercatat');

  // --- Perluasan radius: 1 dari 2 kantong -> terus diperluas ---
  let n = await escalateRequests(); // -> 5 km (tidak ada donor baru)
  assert.equal(n, 1);
  let r = (await db.query('SELECT stage_index FROM blood_requests WHERE id = ?', [rid]))[0];
  assert.equal(r.stage_index, 1);
  assert.equal((await call('GET', '/donors/me/invitations', lina)).body.length, 0, 'Lina 5,3 km belum terjangkau 5 km');
  const expandNotif = async () =>
    (await db.query("SELECT COUNT(*) AS c FROM notifications WHERE request_id = ? AND title = 'Pencarian diperluas'", [rid]))[0].c;
  assert.equal(Number(await expandNotif()), 0, 'perluasan tanpa pendonor baru tidak mengirim notifikasi');
  await escalateRequests(); // -> 10 km, Lina (O-) masuk
  r = (await db.query('SELECT stage_index FROM blood_requests WHERE id = ?', [rid]))[0];
  assert.equal(r.stage_index, 2);
  const linaInv = await call('GET', '/donors/me/invitations', lina);
  assert.equal(linaInv.body.length, 1);
  assert.equal(Number(await expandNotif()), 1, 'perluasan dengan pendonor baru memberi tahu pemohon');
  ok('radius diperluas bertahap (3 -> 5 -> 10 km) dan pendonor baru diundang');

  // --- Konfirmasi donor + masa jeda ---
  assert.equal((await call('POST', `/requests/${rid}/confirm-donation`, budi, { donor_id: 5 })).status, 409, 'Lina belum menyanggupi');
  assert.equal((await call('POST', `/requests/${rid}/confirm-donation`, sari, { donor_id: 3 })).status, 403, 'bukan pemilik');
  const c1 = await call('POST', `/requests/${rid}/confirm-donation`, budi, { donor_id: 3 });
  assert.equal(c1.status, 200);
  assert.equal(c1.body.request_fulfilled, false);
  const last = (await db.query('SELECT (last_donation_date = CURDATE()) AS today FROM donor_profiles WHERE user_id = 3'))[0];
  assert.equal(Number(last.today), 1);
  ok('konfirmasi donor memperbarui masa jeda dan belum menandai terpenuhi (1 dari 2)');

  await call('POST', `/requests/${rid}/respond`, lina, { response: 'accepted' });
  const c2 = await call('POST', `/requests/${rid}/confirm-donation`, admin, { donor_id: 5 });
  assert.equal(c2.body.request_fulfilled, true);
  const done = (await db.query('SELECT status FROM blood_requests WHERE id = ?', [rid]))[0];
  assert.equal(done.status, 'fulfilled');
  assert.equal((await call('GET', '/donors/me/history', sari)).body.length, 1);
  ok('2 dari 2 kantong terkonfirmasi -> permintaan terpenuhi, riwayat donor tercatat');

  // --- Sari baru donor, jadi tidak boleh diundang lagi (masa jeda) ---
  const second = await call('POST', '/requests', budi, {
    patient_name: 'Pak Eko', blood_type: 'O', rhesus: '+', units_needed: 1,
    hospital_name: 'RS Pusat Surabaya', latitude: -7.2575, longitude: 112.7521,
  });
  await call('PATCH', `/admin/requests/${second.body.id}/verify`, admin, { approve: true });
  assert.equal((await call('GET', '/donors/me/invitations', sari)).body.filter((i) => i.request_id === second.body.id).length, 0);
  ok('pendonor yang baru donor tidak diundang lagi (masa jeda aktif)');

  // --- Penolakan admin & pembatalan ---
  const third = await call('POST', '/requests', budi, {
    patient_name: 'Tes', blood_type: 'B', rhesus: '+', units_needed: 1, hospital_name: 'RS X', latitude: -7.3, longitude: 112.7,
  });
  assert.equal((await call('PATCH', `/admin/requests/${third.body.id}/verify`, admin, { approve: false })).status, 400);
  const rej = await call('PATCH', `/admin/requests/${third.body.id}/verify`, admin, { approve: false, reason: 'Data tidak lengkap' });
  assert.equal(rej.body.status, 'rejected');
  assert.ok((await call('GET', '/notifications', budi)).body.items.some((x) => x.title === 'Permintaan ditolak'));
  ok('admin menolak permintaan dengan alasan, pemohon diberi tahu');

  // --- Kedaluwarsa setelah radius terakhir ---
  for (let i = 0; i < 6; i++) await escalateRequests();
  const exp = (await db.query('SELECT status FROM blood_requests WHERE id = ?', [second.body.id]))[0];
  assert.equal(exp.status, 'expired');
  ok('radius terakhir habis dan kantong belum terpenuhi -> permintaan kedaluwarsa');

  // --- Urgensi dan batas waktu ---
  const reqBody = (extra = {}) => ({
    patient_name: 'Pak Dedi', blood_type: 'O', rhesus: '+', units_needed: 1,
    hospital_name: 'RS Pusat Surabaya', latitude: -7.2575, longitude: 112.7521, ...extra,
  });
  assert.equal((await call('POST', '/requests', budi, reqBody({ urgency: 'darurat' }))).status, 400);
  assert.equal((await call('POST', '/requests', budi, reqBody({ needed_by: 'bukan-tanggal' }))).status, 400);
  assert.equal((await call('POST', '/requests', budi, reqBody({ needed_by: new Date(Date.now() - 3600000).toISOString() }))).status, 400);
  assert.equal((await call('POST', '/requests', budi, reqBody({ needed_by: new Date(Date.now() + 40 * 86400000).toISOString() }))).status, 400);
  assert.equal(created.body.urgency, 'normal', 'urgensi bawaan = normal');
  ok('urgensi/batas waktu tidak valid ditolak, urgensi bawaan normal');

  const crit = await call('POST', '/requests', budi, reqBody({
    blood_type: 'A', rhesus: '+', urgency: 'critical', needed_by: new Date(Date.now() + 2 * 3600000).toISOString(),
  }));
  assert.equal(crit.status, 201);
  assert.equal(crit.body.urgency, 'critical');
  assert.ok(crit.body.needed_by);
  const pendingList = await call('GET', '/admin/requests?status=pending_verification', admin);
  assert.equal(pendingList.body[0].id, crit.body.id, 'yang kritis tampil paling atas bagi admin');
  ok('permintaan kritis dengan batas waktu tersimpan dan diprioritaskan di daftar admin');

  const critApprove = await call('PATCH', `/admin/requests/${crit.body.id}/verify`, admin, { approve: true });
  assert.equal(critApprove.status, 200);
  const critNotif = await call('GET', '/notifications', baru);
  assert.ok(critNotif.body.items.some((n) => n.title.startsWith('[KRITIS]')), 'notifikasi diberi tanda KRITIS');
  const baruInv = await call('GET', '/donors/me/invitations', baru);
  assert.ok(baruInv.body.some((i) => i.urgency === 'critical' && i.needed_by), 'undangan memuat urgensi dan batas waktu');
  ok('notifikasi dan undangan pendonor memuat tanda urgensi dan batas waktu');

  await db.query('UPDATE blood_requests SET needed_by = NOW() - INTERVAL 1 MINUTE WHERE id = ?', [crit.body.id]);
  await escalateRequests();
  const overdue = (await db.query('SELECT status FROM blood_requests WHERE id = ?', [crit.body.id]))[0];
  assert.equal(overdue.status, 'expired');
  const ownerNotif = await call('GET', '/notifications', budi);
  assert.ok(ownerNotif.body.items.some((n) => n.request_id === crit.body.id && n.title === 'Permintaan kedaluwarsa'));
  ok('batas waktu terlewati -> permintaan kedaluwarsa dan pemohon diberi tahu');

  // --- Jadwal donor (perkiraan waktu tiba) ---
  const etaReq = await call('POST', '/requests', budi, reqBody({
    blood_type: 'A', rhesus: '+', urgency: 'urgent', needed_by: new Date(Date.now() + 4 * 3600000).toISOString(),
  }));
  assert.equal(etaReq.status, 201);
  assert.equal((await call('PATCH', `/admin/requests/${etaReq.body.id}/verify`, admin, { approve: true })).status, 200);
  const hours = (h) => new Date(Date.now() + h * 3600000).toISOString();

  assert.equal((await call('POST', `/requests/${etaReq.body.id}/respond`, baru, { response: 'accepted', eta_at: 'bukan-waktu' })).status, 400);
  assert.equal((await call('POST', `/requests/${etaReq.body.id}/respond`, baru, { response: 'accepted', eta_at: hours(6) })).status, 400, 'ETA tidak boleh melewati batas waktu');
  assert.equal((await call('POST', `/requests/${etaReq.body.id}/respond`, baru, { response: 'accepted', eta_at: hours(-3) })).status, 400, 'ETA tidak boleh di masa lalu');
  ok('perkiraan waktu tiba yang tidak valid atau melewati batas waktu ditolak');

  const accEta = await call('POST', `/requests/${etaReq.body.id}/respond`, baru, { response: 'accepted', eta_at: hours(1) });
  assert.equal(accEta.status, 200);
  assert.ok(accEta.body.eta_at, 'ETA tersimpan');
  const detailEta = await call('GET', `/requests/${etaReq.body.id}`, budi);
  assert.ok(detailEta.body.committed_donors.every((d) => d.eta_at), 'pemohon melihat jam tiba pendonor');
  const invEta = await call('GET', '/donors/me/invitations', baru);
  assert.ok(invEta.body.some((i) => i.request_id === etaReq.body.id && i.eta_at), 'undangan memuat eta_at');
  ok('menyanggupi dengan ETA: tampil di detail pemohon dan di daftar undangan pendonor');

  assert.equal((await call('PATCH', `/requests/${etaReq.body.id}/eta`, baru, {})).status, 400);
  assert.equal((await call('PATCH', `/requests/${etaReq.body.id}/eta`, budi, { eta_at: hours(2) })).status, 404, 'hanya pendonor yang menyanggupi');
  const upEta = await call('PATCH', `/requests/${etaReq.body.id}/eta`, baru, { eta_at: hours(2) });
  assert.equal(upEta.status, 200);
  assert.notEqual(upEta.body.eta_at, accEta.body.eta_at);
  const upNotif = await call('GET', '/notifications', budi);
  assert.ok(upNotif.body.items.some((n) => n.title === 'Jadwal pendonor diperbarui'));
  ok('pendonor bisa mengubah ETA dan pemohon diberi tahu');

  const wd = await call('PATCH', `/requests/${etaReq.body.id}/withdraw`, baru);
  assert.equal(wd.status, 200);
  assert.equal(wd.body.status, 'declined');
  assert.equal(wd.body.eta_at, null);
  assert.equal((await call('PATCH', `/requests/${etaReq.body.id}/withdraw`, baru)).status, 404);
  const wdNotif = await call('GET', '/notifications', budi);
  assert.ok(wdNotif.body.items.some((n) => n.title === 'Pendonor membatalkan'));
  ok('pendonor bisa membatalkan kesanggupan dan pemohon diberi tahu');

  // --- Level, lencana, dan papan peringkat ---
  const sariStats = await call('GET', '/donors/me/stats', sari);
  assert.equal(sariStats.status, 200);
  assert.ok(sariStats.body.donations >= 1);
  assert.ok(sariStats.body.level.number >= 2, 'sudah donor sekali -> minimal level 2');
  assert.ok(sariStats.body.badges.find((b) => b.key === 'first_donation').earned);
  assert.ok(sariStats.body.rank >= 1);
  const baruStats = await call('GET', '/donors/me/stats', baru);
  assert.equal(baruStats.body.level.number, 1);
  assert.equal(baruStats.body.rank, null);
  assert.equal(baruStats.body.badges.find((b) => b.key === 'first_donation').earned, false);
  assert.equal(baruStats.body.badges.find((b) => b.key === 'first_donation').current, 0);
  ok('statistik donor: level, lencana, dan peringkat sesuai riwayat donor');

  const lb1 = await call('GET', '/donors/leaderboard', budi);
  assert.equal(lb1.status, 200);
  assert.ok(lb1.body.items.length >= 2);
  assert.ok(lb1.body.items.every((r) => typeof r.name === 'string' && !('donor_id' in r)));
  ok('papan peringkat menampilkan nama dan tidak membocorkan id pengguna');

  assert.equal((await call('PATCH', '/donors/me/privacy', sari, { leaderboard_anonymous: 'ya' })).status, 400);
  assert.equal((await call('PATCH', '/donors/me/privacy', admin, { leaderboard_anonymous: true })).status, 404);
  assert.equal((await call('PATCH', '/donors/me/privacy', sari, { leaderboard_anonymous: true })).status, 200);
  const lb2 = await call('GET', '/donors/leaderboard', lina);
  const sariRow = lb2.body.items.find((r) => r.anonymous);
  assert.ok(sariRow && sariRow.name === null && sariRow.is_me === false, 'nama Sari disembunyikan dari orang lain');
  const lb3 = await call('GET', '/donors/leaderboard', sari);
  const own = lb3.body.items.find((r) => r.is_me);
  assert.ok(own && own.anonymous && typeof own.name === 'string', 'Sari tetap melihat namanya sendiri');
  assert.equal((await call('GET', '/donors/me/stats', sari)).body.anonymous, true);
  assert.equal((await call('PATCH', '/donors/me/privacy', sari, { leaderboard_anonymous: false })).status, 200);
  ok('opsi anonim: disembunyikan dari orang lain, tetap terlihat oleh pemiliknya');

  // --- Pengaturan akun ---
  const akn = await call('POST', '/auth/register', null, { name: 'Akun Uji', email: 'akun@siaga.test', password: 'lama123' });
  assert.equal(akn.status, 201);
  assert.match(akn.body.recovery_code, /^[A-Z2-9]{4}-[A-Z2-9]{4}$/, 'kode pemulihan diberikan saat daftar');
  let accToken = akn.body.token;
  assert.equal((await call('GET', '/auth/me', accToken)).body.has_recovery_code, true);
  ok('daftar memberi kode pemulihan 8 karakter');

  assert.equal((await call('PATCH', '/auth/me', accToken, { name: '  ' })).status, 400);
  assert.equal((await call('PATCH', '/auth/me', accToken, { name: 'Akun', phone: 'abc' })).status, 400);
  const edit = await call('PATCH', '/auth/me', accToken, { name: 'Akun Baru', phone: '0812 3456 789' });
  assert.equal(edit.status, 200);
  assert.equal(edit.body.name, 'Akun Baru');
  ok('ubah nama dan nomor HP dengan validasi');

  assert.equal((await call('POST', '/auth/change-password', accToken, { current_password: 'salah!', new_password: 'baru1234' })).status, 403);
  assert.equal((await call('POST', '/auth/change-password', accToken, { current_password: 'lama123', new_password: 'lama123' })).status, 400);
  assert.equal((await call('POST', '/auth/change-password', accToken, { current_password: 'lama123', new_password: '123' })).status, 400);
  assert.equal((await call('POST', '/auth/change-password', accToken, { current_password: 'lama123', new_password: 'baru1234' })).status, 200);
  assert.equal((await call('POST', '/auth/login', null, { email: 'akun@siaga.test', password: 'lama123' })).status, 401);
  const relog = await call('POST', '/auth/login', null, { email: 'akun@siaga.test', password: 'baru1234' });
  assert.equal(relog.status, 200);
  assert.ok(!('recovery_hash' in relog.body.user) && !('password_hash' in relog.body.user), 'hash tidak bocor');
  accToken = relog.body.token;
  ok('ganti kata sandi: validasi, sandi lama tidak berlaku, hash tidak bocor');

  assert.equal((await call('POST', '/auth/recovery-code', accToken, { password: 'salah!' })).status, 403);
  const rc1 = await call('POST', '/auth/recovery-code', accToken, { password: 'baru1234' });
  assert.equal(rc1.status, 200);
  assert.notEqual(rc1.body.recovery_code, akn.body.recovery_code);
  assert.equal((await call('POST', '/auth/reset-password', null, { email: 'akun@siaga.test', recovery_code: akn.body.recovery_code, new_password: 'xyz12345' })).status, 401, 'kode lama tidak berlaku');
  ok('membuat ulang kode pemulihan membatalkan yang lama');

  assert.equal((await call('POST', '/auth/reset-password', null, { email: 'akun@siaga.test', recovery_code: 'AAAA-BBBB', new_password: 'xyz12345' })).status, 401);
  assert.equal((await call('POST', '/auth/reset-password', null, { email: 'akun@siaga.test', recovery_code: rc1.body.recovery_code, new_password: '12' })).status, 400);
  const compact = rc1.body.recovery_code.replace('-', '').toLowerCase();
  assert.equal((await call('POST', '/auth/reset-password', null, { email: 'akun@siaga.test', recovery_code: compact, new_password: 'reset9876' })).status, 200, 'huruf kecil dan tanpa tanda hubung diterima');
  assert.equal((await call('POST', '/auth/login', null, { email: 'akun@siaga.test', password: 'reset9876' })).status, 200);
  assert.equal((await call('POST', '/auth/reset-password', null, { email: 'akun@siaga.test', recovery_code: rc1.body.recovery_code, new_password: 'ulang1234' })).status, 401, 'kode sekali pakai');
  const afterReset = await call('POST', '/auth/login', null, { email: 'akun@siaga.test', password: 'reset9876' });
  assert.equal((await call('GET', '/auth/me', afterReset.body.token)).body.has_recovery_code, false);
  accToken = afterReset.body.token;
  ok('lupa kata sandi lewat kode pemulihan: sekali pakai dan tidak peka huruf besar-kecil');

  for (let i = 0; i < 5; i++) {
    assert.equal((await call('POST', '/auth/reset-password', null, { email: 'tidakada@siaga.test', recovery_code: 'AAAA-BBBB', new_password: 'abcdef12' })).status, 401);
  }
  assert.equal((await call('POST', '/auth/reset-password', null, { email: 'tidakada@siaga.test', recovery_code: 'AAAA-BBBB', new_password: 'abcdef12' })).status, 429);
  for (let i = 0; i < 8; i++) {
    assert.equal((await call('POST', '/auth/login', null, { email: 'spam@siaga.test', password: 'x' })).status, 401);
  }
  assert.equal((await call('POST', '/auth/login', null, { email: 'spam@siaga.test', password: 'x' })).status, 429);
  ok('percobaan login dan reset sandi yang gagal berulang diblokir (429)');

  assert.equal((await call('PATCH', '/donors/me/preferences', accToken, { max_distance_km: 10 })).status, 404, 'belum punya profil pendonor');
  assert.equal((await call('PUT', '/donors/me', accToken, { blood_type: 'B', rhesus: '+', latitude: -7.26, longitude: 112.75 })).status, 200);
  assert.equal((await call('PATCH', '/donors/me/preferences', accToken, { max_distance_km: 0 })).status, 400);
  assert.equal((await call('PATCH', '/donors/me/preferences', accToken, { max_distance_km: 'dekat' })).status, 400);
  assert.equal((await call('PATCH', '/donors/me/preferences', accToken, { max_distance_km: 10 })).status, 200);
  assert.equal((await call('GET', '/donors/me', accToken)).body.max_distance_km, 10);
  assert.equal((await call('PATCH', '/donors/me/preferences', accToken, { max_distance_km: null })).status, 200);
  assert.equal((await call('GET', '/donors/me', accToken)).body.max_distance_km, null);
  ok('preferensi jarak maksimal undangan tersimpan, divalidasi, dan bisa dikosongkan');

  assert.equal((await call('DELETE', '/auth/me', admin, { password: 'admin123' })).status, 403, 'admin tidak bisa dihapus');
  assert.equal((await call('DELETE', '/auth/me', accToken, { password: 'salah!' })).status, 403);
  assert.equal((await call('DELETE', '/auth/me', accToken, { password: 'reset9876' })).status, 200);
  assert.equal((await call('POST', '/auth/login', null, { email: 'akun@siaga.test', password: 'reset9876' })).status, 401);
  ok('hapus akun: butuh kata sandi, admin dilindungi, login setelahnya gagal');

  // --- Lokasi dan acara donor ---
  const ev_iso = (days, hours = 0) => new Date(Date.now() + days * 86400000 + hours * 3600000).toISOString();
  const ev_sites = await call('GET', '/sites', sari);
  assert.equal(ev_sites.status, 200);
  assert.ok(ev_sites.body.length >= 2);
  assert.ok(ev_sites.body.every((x) => typeof x.distance_km === 'number'), 'jarak dihitung dari profil pendonor');
  assert.deepEqual(ev_sites.body.map((x) => x.distance_km), ev_sites.body.map((x) => x.distance_km).slice().sort((a, b) => a - b), 'terdekat lebih dulu');
  const ev_siteBody = { name: 'Lokasi Uji', kind: 'pmi', address: 'Jl. Uji 1', latitude: -7.27, longitude: 112.75, phone: '031-123456', hours: '08.00-12.00' };
  assert.equal((await call('POST', '/sites', sari, ev_siteBody)).status, 403);
  assert.equal((await call('POST', '/sites', admin, { ...ev_siteBody, name: '' })).status, 400);
  assert.equal((await call('POST', '/sites', admin, { ...ev_siteBody, latitude: 'x' })).status, 400);
  assert.equal((await call('POST', '/sites', admin, { ...ev_siteBody, kind: 'lain' })).status, 400);
  const ev_newSite = await call('POST', '/sites', admin, ev_siteBody);
  assert.equal(ev_newSite.status, 201);
  assert.equal((await call('PUT', '/sites/' + ev_newSite.body.id, admin, { ...ev_siteBody, name: 'Lokasi Uji 2' })).body.name, 'Lokasi Uji 2');
  assert.equal((await call('DELETE', '/sites/' + ev_newSite.body.id, admin)).status, 200);
  assert.ok(!(await call('GET', '/sites', sari)).body.some((x) => x.id === ev_newSite.body.id), 'lokasi nonaktif tidak tampil');
  assert.equal((await call('PUT', '/sites/99999', admin, ev_siteBody)).status, 404);
  ok('lokasi donor: daftar terdekat, hanya admin yang mengelola, validasi, nonaktif');

  assert.equal((await call('GET', '/events', sari)).body.length, 0, 'tanpa seed, daftar acara kosong');
  const ev_seedSite = (await db.query("SELECT id FROM donation_sites WHERE name = 'UDD PMI Kota Surabaya' ORDER BY id LIMIT 1"))[0].id;
  for (const t of ['Donor Awal Satu', 'Donor Awal Dua']) {
    const made = await call('POST', '/events', admin, { title: t, description: 'x', site_id: ev_seedSite, starts_at: ev_iso(3), ends_at: ev_iso(3, 4), organizer: 'Panitia', quota: 50 });
    assert.equal(made.status, 201, JSON.stringify(made.body));
  }
  const ev_evList = await call('GET', '/events', sari);
  assert.equal(ev_evList.status, 200);
  assert.ok(ev_evList.body.length >= 2);
  const ev_ev1 = ev_evList.body[0];
  assert.equal(ev_ev1.going_count, 0);
  assert.equal(ev_ev1.i_am_going, false);
  assert.equal(typeof ev_ev1.distance_km, 'number');
  const ev_joined = await call('POST', '/events/' + ev_ev1.id + '/rsvp', sari);
  assert.equal(ev_joined.status, 200);
  assert.equal(ev_joined.body.i_am_going, true);
  assert.equal(ev_joined.body.going_count, 1);
  assert.equal((await call('POST', '/events/' + ev_ev1.id + '/rsvp', sari)).body.going_count, 1, 'daftar dua kali tidak menggandakan');
  assert.equal((await call('GET', '/events/mine', sari)).body.length, 1);
  const ev_detailUser = await call('GET', '/events/' + ev_ev1.id, sari);
  assert.ok(!('attendees' in ev_detailUser.body), 'peserta tidak terlihat oleh pengguna biasa');
  const ev_detailAdmin = await call('GET', '/events/' + ev_ev1.id, admin);
  assert.equal(ev_detailAdmin.body.attendees.length, 1);
  assert.equal((await call('DELETE', '/events/' + ev_ev1.id + '/rsvp', sari)).body.going_count, 0);
  assert.equal((await call('GET', '/events/mine', sari)).body.length, 0);
  assert.equal((await call('POST', '/events/99999/rsvp', sari)).status, 404);
  ok('acara donor: daftar, ikut, batal ikut, peserta hanya terlihat admin');

  const ev_siteId = (await db.query("SELECT id FROM donation_sites WHERE name = 'UDD PMI Kota Surabaya' ORDER BY id LIMIT 1"))[0].id;
  const ev_evBody = { title: 'Donor Uji', description: 'x', site_id: ev_siteId, starts_at: ev_iso(2), ends_at: ev_iso(2, 4), organizer: 'Panitia', quota: 1 };
  assert.equal((await call('POST', '/events', sari, ev_evBody)).status, 403);
  assert.equal((await call('POST', '/events', admin, { ...ev_evBody, title: 'ab' })).status, 400);
  assert.equal((await call('POST', '/events', admin, { ...ev_evBody, ends_at: ev_iso(1) })).status, 400, 'selesai sebelum mulai');
  assert.equal((await call('POST', '/events', admin, { ...ev_evBody, starts_at: ev_iso(-3), ends_at: ev_iso(-2) })).status, 400, 'sudah lewat');
  assert.equal((await call('POST', '/events', admin, { ...ev_evBody, quota: 0 })).status, 400);
  assert.equal((await call('POST', '/events', admin, { ...ev_evBody, site_id: 99999 })).status, 400);
  assert.equal((await call('POST', '/events', admin, { ...ev_evBody, site_id: undefined, location_name: 'Balai', latitude: 'a', longitude: 1 })).status, 400);
  const ev_created = await call('POST', '/events', admin, ev_evBody);
  assert.equal(ev_created.status, 201);
  assert.equal(ev_created.body.location_name, 'UDD PMI Kota Surabaya', 'lokasi disalin dari site_id');
  const ev_evId = ev_created.body.id;
  const ev_sariNotifs = (await call('GET', '/notifications', sari)).body.items;
  assert.ok(ev_sariNotifs.some((n) => n.title === 'Acara donor baru: Donor Uji'), 'pendonor terdekat diberi tahu');
  ok('acara baru: hanya admin, validasi waktu/kuota/lokasi, lokasi dari site_id, pendonor sekitar diberi tahu');

  assert.equal((await call('POST', '/events/' + ev_evId + '/rsvp', sari)).status, 200);
  assert.equal((await call('POST', '/events/' + ev_evId + '/rsvp', lina)).status, 409, 'kuota penuh');
  const ev_full = await call('GET', '/events/' + ev_evId, lina);
  assert.equal(ev_full.body.is_full, true);
  assert.equal((await call('PUT', '/events/' + ev_evId, admin, { ...ev_evBody, quota: 1, title: 'Donor Uji' })).status, 200);
  assert.equal((await call('POST', '/events', admin, { ...ev_evBody, quota: 5 })).status, 201);
  ok('kuota acara dihormati');

  const ev_upd = await call('PUT', '/events/' + ev_evId, admin, { ...ev_evBody, starts_at: ev_iso(3), ends_at: ev_iso(3, 4), quota: 3 });
  assert.equal(ev_upd.status, 200);
  assert.ok((await call('GET', '/notifications', sari)).body.items.some((n) => n.title === 'Acara donor diperbarui'), 'peserta diberi tahu perubahan jadwal');
  assert.equal((await call('PUT', '/events/' + ev_evId, admin, { ...ev_evBody, quota: 1, starts_at: ev_iso(3), ends_at: ev_iso(3, 4), site_id: ev_siteId })).status, 200);
  await call('POST', '/events/' + ev_evId + '/rsvp', sari);
  ok('mengubah acara memberi tahu peserta');

  assert.equal((await call('POST', '/events/' + ev_evId + '/cancel', sari)).status, 403);
  const ev_cancelled = await call('POST', '/events/' + ev_evId + '/cancel', admin);
  assert.equal(ev_cancelled.status, 200);
  assert.equal(ev_cancelled.body.status, 'cancelled');
  assert.ok((await call('GET', '/notifications', sari)).body.items.some((n) => n.title === 'Acara donor dibatalkan'));
  assert.equal((await call('POST', '/events/' + ev_evId + '/cancel', admin)).status, 409);
  assert.equal((await call('POST', '/events/' + ev_evId + '/rsvp', lina)).status, 409, 'tidak bisa ikut acara batal');
  assert.equal((await call('PUT', '/events/' + ev_evId, admin, ev_evBody)).status, 409);
  assert.ok(!(await call('GET', '/events', sari)).body.some((e) => e.id === ev_evId), 'acara batal tidak muncul di daftar aktif');
  assert.ok((await call('GET', '/events?past=1', sari)).body.some((e) => e.id === ev_evId), 'acara batal muncul di riwayat');
  ok('membatalkan acara: peserta diberi tahu, tidak bisa diikuti, pindah ke riwayat');

  // --- Ganti email ---
  const em_a = await call('POST', '/auth/register', null, { name: 'Ganti Email', email: 'gantiemail@siaga.test', password: 'abcdef' });
  const em_tok = em_a.body.token;
  assert.equal((await call('PATCH', '/auth/email', null, { email: 'x@y.id', password: 'abcdef' })).status, 401);
  assert.equal((await call('PATCH', '/auth/email', em_tok, { email: 'x@y.id' })).status, 400, 'password wajib');
  assert.equal((await call('PATCH', '/auth/email', em_tok, { email: 'bukan-email', password: 'abcdef' })).status, 400);
  assert.equal((await call('PATCH', '/auth/email', em_tok, { email: 'baru@siagadarah.id', password: 'salah' })).status, 403);
  assert.equal((await call('PATCH', '/auth/email', em_tok, { email: 'GantiEmail@siaga.test', password: 'abcdef' })).status, 400, 'sama dengan lama');
  assert.equal((await call('PATCH', '/auth/email', em_tok, { email: 'raka@siagadarah.id', password: 'abcdef' })).status, 409, 'dipakai orang lain');
  const em_ok = await call('PATCH', '/auth/email', em_tok, { email: ' Email.Baru@siagadarah.id ', password: 'abcdef' });
  assert.equal(em_ok.status, 200);
  assert.equal(em_ok.body.email, 'email.baru@siagadarah.id');
  assert.equal((await call('POST', '/auth/login', null, { email: 'gantiemail@siaga.test', password: 'abcdef' })).status, 401, 'email lama tidak berlaku');
  assert.equal((await call('POST', '/auth/login', null, { email: 'email.baru@siagadarah.id', password: 'abcdef' })).status, 200);
  ok('ganti email: butuh sandi, format dicek, tidak boleh bentrok, login pakai email baru');

  // --- Manajemen pengguna admin ---
  assert.equal((await call('GET', '/admin/users', budi)).status, 403);
  const um_list = await call('GET', '/admin/users?q=nayla', admin);
  assert.equal(um_list.status, 200);
  assert.ok(um_list.body.items.length >= 1 && um_list.body.items.every((u) => /nayla/i.test(u.name + u.email)));
  assert.equal(um_list.body.items[0].blood_group, 'O+');
  assert.ok(!('password_hash' in um_list.body.items[0]), 'hash tidak bocor');
  const um_all = await call('GET', '/admin/users?role=admin', admin);
  assert.ok(um_all.body.items.every((u) => u.role === 'admin'));
  const um_sari = um_list.body.items[0].id;
  const um_detail = await call('GET', '/admin/users/' + um_sari, admin);
  assert.equal(um_detail.status, 200);
  assert.equal(typeof um_detail.body.summary.donations, 'number');
  assert.equal((await call('GET', '/admin/users/99999', admin)).status, 404);
  ok('daftar & detail pengguna: hanya admin, filter jalan, data sensitif tidak bocor');

  const um_adminId = (await call('GET', '/admin/users?role=admin', admin)).body.items[0].id;
  assert.equal((await call('PATCH', '/admin/users/' + um_sari + '/block', budi, { blocked: true, reason: 'tes' })).status, 403);
  assert.equal((await call('PATCH', '/admin/users/' + um_sari + '/block', admin, { blocked: true })).status, 400, 'alasan wajib');
  assert.equal((await call('PATCH', '/admin/users/' + um_adminId + '/block', admin, { blocked: true, reason: 'diri sendiri' })).status, 400);
  const um_baruId = (await call('GET', '/admin/users?q=baru@siaga.test', admin)).body.items[0].id;
  const um_reqBaru = await call('POST', '/requests', baru, { patient_name: 'Pasien Blokir', blood_type: 'O', rhesus: '+', units_needed: 1, hospital_name: 'RS Uji', latitude: -7.26, longitude: 112.75 });
  assert.equal(um_reqBaru.status, 201);
  const um_blk = await call('PATCH', '/admin/users/' + um_baruId + '/block', admin, { blocked: true, reason: 'Data palsu' });
  assert.equal(um_blk.status, 200);
  assert.equal(um_blk.body.requests_closed, 1, 'permintaan terbuka ikut ditutup');
  assert.equal((await call('GET', '/auth/me', baru)).status, 403, 'token lama langsung ditolak');
  const um_loginBlocked = await call('POST', '/auth/login', null, { email: 'baru@siaga.test', password: 'abcdef' });
  assert.equal(um_loginBlocked.status, 403);
  assert.equal(um_loginBlocked.body.blocked, true);
  assert.equal((await call('PATCH', '/admin/users/' + um_baruId + '/block', admin, { blocked: true, reason: 'lagi' })).status, 409);
  assert.equal((await call('GET', '/admin/users?status=blocked', admin)).body.items.some((u) => u.id === um_baruId && u.blocked_reason === 'Data palsu'), true);
  ok('blokir akun: alasan wajib, admin tak bisa diblokir, token lama & login ditolak, permintaan terbuka ditutup');
  assert.equal((await call('PATCH', '/admin/users/' + um_baruId + '/block', admin, { blocked: false })).status, 200);
  assert.equal((await call('GET', '/auth/me', baru)).status, 200, 'akun bisa dipakai lagi setelah dibuka');
  ok('buka blokir mengembalikan akses');

  const um_logs = await call('GET', '/admin/logs', admin);
  assert.equal(um_logs.status, 200);
  const um_actions = um_logs.body.map((l) => l.action);
  assert.ok(um_actions.includes('user_blocked') && um_actions.includes('user_unblocked') && um_actions.includes('request_approved'));
  assert.equal((await call('GET', '/admin/logs', budi)).status, 403);
  ok('log aktivitas admin mencatat verifikasi dan blokir');

  const um_csvRes = await fetch(base + '/admin/export/requests', { headers: { Authorization: `Bearer ${admin}` } });
  assert.equal(um_csvRes.status, 200);
  assert.match(um_csvRes.headers.get('content-type'), /text\/csv/);
  const um_bytes = Buffer.from(await um_csvRes.arrayBuffer());
  assert.deepEqual([...um_bytes.subarray(0, 3)], [0xef, 0xbb, 0xbf], 'BOM UTF-8 untuk Excel');
  const um_csv = um_bytes.toString('utf8');
  assert.ok(um_csv.startsWith('\uFEFFID,Dibuat,Pasien'), 'header CSV');
  assert.ok(um_csv.split('\r\n').length > 3);
  const um_usersCsv = await (await fetch(base + '/admin/export/users', { headers: { Authorization: `Bearer ${admin}` } })).text();
  assert.ok(!/\$2[aby]\$/.test(um_usersCsv), 'hash tidak ikut diekspor');
  assert.equal((await fetch(base + '/admin/export/users', { headers: { Authorization: `Bearer ${budi}` } })).status, 403);
  assert.equal((await fetch(base + '/admin/export/xyz', { headers: { Authorization: `Bearer ${admin}` } })).status, 404);
  assert.equal((await fetch(base + '/admin/export/donations', { headers: { Authorization: `Bearer ${admin}` } })).status, 200);
  ok('ekspor CSV: pengguna/permintaan/donasi, hanya admin, tanpa hash sandi');

  // --- Statistik admin v2, ringkasan, daftar verifikasi ---
  assert.equal((await call('GET', '/admin/overview', budi)).status, 403);
  const v2_ov = await call('GET', '/admin/overview', admin);
  assert.equal(v2_ov.status, 200);
  for (const k of ['pending', 'active', 'new_users_24h', 'blocked', 'upcoming_events']) assert.equal(typeof v2_ov.body[k], 'number', k);
  assert.ok(Array.isArray(v2_ov.body.recent_activity) && Array.isArray(v2_ov.body.oldest_pending));
  const v2_st = await call('GET', '/admin/stats?period=7', admin);
  assert.equal(v2_st.status, 200);
  assert.equal(v2_st.body.period, '7');
  assert.equal(v2_st.body.trend.length, 7);
  assert.equal(v2_st.body.shortage.length, 8);
  assert.ok(v2_st.body.shortage.every((x) => typeof x.gap === 'number' && typeof x.golongan === 'string'));
  assert.ok(Array.isArray(v2_st.body.requests_by_urgency));
  assert.equal((await call('GET', '/admin/stats?period=all', admin)).body.trend.length, 30);
  assert.equal((await call('GET', '/admin/stats?period=ngawur', admin)).body.period, '30', 'periode tak dikenal -> 30');
  const v2_sum = await call('GET', '/admin/requests-summary', admin);
  assert.equal(v2_sum.status, 200);
  assert.equal(typeof v2_sum.body.pending, 'number');
  const v2_app = await call('GET', '/admin/requests?group=approved', admin);
  assert.ok(v2_app.body.length >= 1 && v2_app.body.every((r) => r.verified_at && r.status !== 'rejected'));
  assert.ok('verifier_name' in v2_app.body[0] && 'accepted_count' in v2_app.body[0]);
  assert.equal((await call('GET', '/admin/requests?q=zzz-tidak-ada', admin)).body.length, 0);
  assert.ok((await call('GET', '/admin/requests?urgency=critical', admin)).body.every((r) => r.urgency === 'critical'));
  ok('statistik admin v2 (periode, tren, kekurangan golongan), ringkasan, dan daftar verifikasi per kelompok');

  // --- Pendonor belum tahu golongan darah ---
  const ub_reg = await call('POST', '/auth/register', null, { name: 'Belum Tahu', email: 'belumtahu@siaga.test', password: 'abcdef' });
  const ub_tok = ub_reg.body.token;
  const ub_put = await call('PUT', '/donors/me', ub_tok, { blood_type: null, rhesus: null, latitude: -7.2575, longitude: 112.7521 });
  assert.equal(ub_put.status, 200);
  assert.equal(ub_put.body.blood_type, null);
  assert.equal((await call('PUT', '/donors/me', ub_tok, { blood_type: 'A', rhesus: null, latitude: -7.25, longitude: 112.75 })).status, 400, 'setengah kosong ditolak');
  const ub_req = await call('POST', '/requests', budi, { patient_name: 'Pasien Uji', blood_type: 'O', rhesus: '-', units_needed: 1, hospital_name: 'RS Uji', latitude: -7.2575, longitude: 112.7521 });
  assert.equal(ub_req.status, 201);
  const ub_ver = await call('PATCH', `/admin/requests/${ub_req.body.id}/verify`, admin, { approve: true });
  assert.equal(ub_ver.status, 200);
  assert.equal((await call('GET', '/donors/me/invitations', ub_tok)).body.length, 0, 'yang belum tahu golongan tidak diundang');
  assert.ok((await call('GET', '/admin/stats', admin)).body.donors_by_blood_type.some((x) => x.golongan === 'Belum tahu'));
  const ub_me = await call('GET', '/auth/me', ub_tok);
  assert.equal(ub_me.body.donor_profile.blood_type, null);
  ok('belum tahu golongan: profil tersimpan, tidak diundang, tampil di statistik');

  // --- Statistik admin ---
  const stats = await call('GET', '/admin/stats', admin);
  assert.equal(stats.status, 200);
  assert.ok(stats.body.totals.donations >= 2);
  assert.equal((await call('GET', '/admin/stats', budi)).status, 403);
  ok('statistik admin tersedia dan hanya untuk admin');

  console.log(`\n${passed} kelompok pengujian lulus`);
  server.close();
  await db.pool.end();
}

main().catch(async (e) => {
  console.error('GAGAL:', e);
  await db.pool.end().catch(() => {});
  process.exit(1);
});
