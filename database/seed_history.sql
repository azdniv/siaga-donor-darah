USE siaga_donor;
-- Riwayat contoh supaya statistik dan beranda admin tidak kosong saat demo (OPSIONAL).
-- Jalankan paling akhir, setelah schema.sql, seed.sql, dan seed_events.sql.
-- Waktu memakai UTC (sama dengan yang dipakai API). Tanggal dihitung dari waktu sekarang, jadi grafik tren selalu terisi 3 minggu terakhir.
-- Jangan dijalankan sebelum uji e2e (npm run test:e2e), karena uji itu butuh data bersih.
-- Catatan: data ini hanya untuk demo; nama pasien dan kejadian rekaan.

-- Akun: 1 admin, 2 Raka, 3 Nayla, 4 Arya, 5 Keysha, 6 Fikri, 7 Alya, 8 Bagas, 9 Zahra, 10 Dika

-- 1) Terpenuhi (4) -------------------------------------------------------------------------
INSERT INTO blood_requests (requester_id, patient_name, blood_type, rhesus, units_needed, hospital_name, latitude, longitude, note, urgency, status, verified_by, verified_at, stage_index, stage_started_at, created_at)
VALUES (2, 'Bu Ratna', 'A', '+', 2, 'RSUD Dr. Soetomo', -7.2692, 112.7587, 'Operasi besok pagi.', 'urgent', 'fulfilled', 1,
        DATE_SUB(UTC_TIMESTAMP(), INTERVAL '21 0:20' DAY_MINUTE), 0, DATE_SUB(UTC_TIMESTAMP(), INTERVAL '21 0:20' DAY_MINUTE), DATE_SUB(UTC_TIMESTAMP(), INTERVAL 21 DAY));
SET @r1 = LAST_INSERT_ID();
INSERT INTO blood_requests (requester_id, patient_name, blood_type, rhesus, units_needed, hospital_name, latitude, longitude, note, urgency, status, verified_by, verified_at, stage_index, stage_started_at, created_at)
VALUES (8, 'Pak Hendra', 'B', '+', 1, 'RS Adi Husada Undaan Wetan', -7.2578, 112.7448, NULL, 'normal', 'fulfilled', 1,
        DATE_SUB(UTC_TIMESTAMP(), INTERVAL '15 0:35' DAY_MINUTE), 0, DATE_SUB(UTC_TIMESTAMP(), INTERVAL '15 0:35' DAY_MINUTE), DATE_SUB(UTC_TIMESTAMP(), INTERVAL 15 DAY));
SET @r2 = LAST_INSERT_ID();
INSERT INTO blood_requests (requester_id, patient_name, blood_type, rhesus, units_needed, hospital_name, latitude, longitude, note, urgency, status, verified_by, verified_at, stage_index, stage_started_at, created_at)
VALUES (9, 'Adik Naufal', 'B', '-', 1, 'RSU Haji Surabaya', -7.3138, 112.7792, 'Pasien anak, butuh segera.', 'critical', 'fulfilled', 1,
        DATE_SUB(UTC_TIMESTAMP(), INTERVAL '9 0:10' DAY_MINUTE), 1, DATE_SUB(UTC_TIMESTAMP(), INTERVAL '9 0:10' DAY_MINUTE), DATE_SUB(UTC_TIMESTAMP(), INTERVAL 9 DAY));
SET @r3 = LAST_INSERT_ID();
INSERT INTO blood_requests (requester_id, patient_name, blood_type, rhesus, units_needed, hospital_name, latitude, longitude, note, urgency, status, verified_by, verified_at, stage_index, stage_started_at, created_at)
VALUES (10, 'Pak Wahyu', 'AB', '+', 1, 'RS Premier Surabaya', -7.2965, 112.7583, NULL, 'urgent', 'fulfilled', 1,
        DATE_SUB(UTC_TIMESTAMP(), INTERVAL '5 0:25' DAY_MINUTE), 0, DATE_SUB(UTC_TIMESTAMP(), INTERVAL '5 0:25' DAY_MINUTE), DATE_SUB(UTC_TIMESTAMP(), INTERVAL 5 DAY));
SET @r4 = LAST_INSERT_ID();

INSERT INTO request_matches (request_id, donor_id, distance_km, stage_index, status, notified_at, responded_at, eta_at) VALUES
  (@r1, 7, 2.40, 0, 'donated', DATE_SUB(UTC_TIMESTAMP(), INTERVAL '20 23:40' DAY_MINUTE), DATE_SUB(UTC_TIMESTAMP(), INTERVAL '20 23:15' DAY_MINUTE), DATE_SUB(UTC_TIMESTAMP(), INTERVAL '20 22:30' DAY_MINUTE)),
  (@r1, 9, 5.10, 0, 'donated', DATE_SUB(UTC_TIMESTAMP(), INTERVAL '20 23:40' DAY_MINUTE), DATE_SUB(UTC_TIMESTAMP(), INTERVAL '20 22:50' DAY_MINUTE), DATE_SUB(UTC_TIMESTAMP(), INTERVAL '20 21:30' DAY_MINUTE)),
  (@r2, 6, 4.20, 0, 'donated', DATE_SUB(UTC_TIMESTAMP(), INTERVAL '14 23:25' DAY_MINUTE), DATE_SUB(UTC_TIMESTAMP(), INTERVAL '14 22:45' DAY_MINUTE), DATE_SUB(UTC_TIMESTAMP(), INTERVAL '14 21:45' DAY_MINUTE)),
  (@r3, 10, 8.00, 1, 'donated', DATE_SUB(UTC_TIMESTAMP(), INTERVAL '8 23:50' DAY_MINUTE), DATE_SUB(UTC_TIMESTAMP(), INTERVAL '8 23:35' DAY_MINUTE), DATE_SUB(UTC_TIMESTAMP(), INTERVAL '8 22:50' DAY_MINUTE)),
  (@r4, 8, 3.30, 0, 'donated', DATE_SUB(UTC_TIMESTAMP(), INTERVAL '4 23:35' DAY_MINUTE), DATE_SUB(UTC_TIMESTAMP(), INTERVAL '4 23:00' DAY_MINUTE), DATE_SUB(UTC_TIMESTAMP(), INTERVAL '4 22:00' DAY_MINUTE));

INSERT INTO donations (request_id, donor_id, confirmed_by, donated_at) VALUES
  (@r1, 7, 2, DATE_SUB(UTC_DATE(), INTERVAL 20 DAY)),
  (@r1, 9, 2, DATE_SUB(UTC_DATE(), INTERVAL 20 DAY)),
  (@r2, 6, 8, DATE_SUB(UTC_DATE(), INTERVAL 14 DAY)),
  (@r3, 10, 9, DATE_SUB(UTC_DATE(), INTERVAL 9 DAY)),
  (@r4, 8, 10, DATE_SUB(UTC_DATE(), INTERVAL 5 DAY));

-- Tanggal donor terakhir disesuaikan agar masa jeda pendonor konsisten dengan riwayat di atas.
UPDATE donor_profiles SET last_donation_date = DATE_SUB(UTC_DATE(), INTERVAL 20 DAY) WHERE user_id IN (7, 9);
UPDATE donor_profiles SET last_donation_date = DATE_SUB(UTC_DATE(), INTERVAL 14 DAY) WHERE user_id = 6;
UPDATE donor_profiles SET last_donation_date = DATE_SUB(UTC_DATE(), INTERVAL 9 DAY)  WHERE user_id = 10;
UPDATE donor_profiles SET last_donation_date = DATE_SUB(UTC_DATE(), INTERVAL 5 DAY)  WHERE user_id = 8;

-- 2) Masih berjalan (2) --------------------------------------------------------------------
INSERT INTO blood_requests (requester_id, patient_name, blood_type, rhesus, units_needed, hospital_name, latitude, longitude, note, urgency, status, verified_by, verified_at, stage_index, stage_started_at, created_at)
VALUES (6, 'Bu Dewi', 'A', '+', 2, 'RSUD Dr. Soetomo', -7.2692, 112.7587, 'Perdarahan setelah melahirkan.', 'critical', 'active', 1,
        DATE_SUB(UTC_TIMESTAMP(), INTERVAL 50 MINUTE), 1, DATE_SUB(UTC_TIMESTAMP(), INTERVAL 6 MINUTE), DATE_SUB(UTC_TIMESTAMP(), INTERVAL 1 HOUR));
SET @a1 = LAST_INSERT_ID();
INSERT INTO blood_requests (requester_id, patient_name, blood_type, rhesus, units_needed, hospital_name, latitude, longitude, note, urgency, status, verified_by, verified_at, stage_index, stage_started_at, created_at)
VALUES (2, 'Bayi Aisyah', 'O', '-', 1, 'RS Husada Utama', -7.2689, 112.7484, NULL, 'urgent', 'active', 1,
        DATE_SUB(UTC_TIMESTAMP(), INTERVAL 3 HOUR), 0, DATE_SUB(UTC_TIMESTAMP(), INTERVAL 3 HOUR), DATE_SUB(UTC_TIMESTAMP(), INTERVAL 1 DAY));
SET @a2 = LAST_INSERT_ID();
INSERT INTO request_matches (request_id, donor_id, distance_km, stage_index, status, notified_at, responded_at, eta_at) VALUES
  (@a1, 3, 1.90, 0, 'accepted', DATE_SUB(UTC_TIMESTAMP(), INTERVAL 50 MINUTE), DATE_SUB(UTC_TIMESTAMP(), INTERVAL 38 MINUTE), DATE_ADD(UTC_TIMESTAMP(), INTERVAL 20 MINUTE)),
  (@a2, 5, 4.60, 0, 'notified', DATE_SUB(UTC_TIMESTAMP(), INTERVAL 3 HOUR), NULL, NULL);

-- 3) Menunggu verifikasi (2) ---------------------------------------------------------------
INSERT INTO blood_requests (requester_id, patient_name, blood_type, rhesus, units_needed, hospital_name, latitude, longitude, note, urgency, status, created_at) VALUES
  (9, 'Pak Joko', 'B', '+', 1, 'RSU Haji Surabaya', -7.3138, 112.7792, 'Persiapan operasi lusa.', 'urgent', 'pending_verification', DATE_SUB(UTC_TIMESTAMP(), INTERVAL 3 HOUR)),
  (10, 'Bu Marni', 'O', '+', 2, 'RS Premier Surabaya', -7.2965, 112.7583, 'Anemia berat.', 'critical', 'pending_verification', DATE_SUB(UTC_TIMESTAMP(), INTERVAL 40 MINUTE));

-- 4) Ditolak (2), kedaluwarsa (2), dibatalkan (1) -------------------------------------------
INSERT INTO blood_requests (requester_id, patient_name, blood_type, rhesus, units_needed, hospital_name, latitude, longitude, note, urgency, status, reject_reason, verified_by, verified_at, stage_index, stage_started_at, created_at) VALUES
  (8, 'Pasien A', 'O', '+', 3, 'RS', -7.2575, 112.7521, NULL, 'normal', 'rejected', 'Nama rumah sakit belum jelas. Ajukan ulang dengan data lengkap.', 1, DATE_SUB(UTC_TIMESTAMP(), INTERVAL '12 0:30' DAY_MINUTE), 0, NULL, DATE_SUB(UTC_TIMESTAMP(), INTERVAL 12 DAY)),
  (2, 'Bu Ratna', 'A', '+', 2, 'RSUD Dr. Soetomo', -7.2692, 112.7587, NULL, 'urgent', 'rejected', 'Permintaan ganda dengan yang sudah ada.', 1, DATE_SUB(UTC_TIMESTAMP(), INTERVAL '4 0:15' DAY_MINUTE), 0, NULL, DATE_SUB(UTC_TIMESTAMP(), INTERVAL 4 DAY));
INSERT INTO blood_requests (requester_id, patient_name, blood_type, rhesus, units_needed, hospital_name, latitude, longitude, note, urgency, status, verified_by, verified_at, stage_index, stage_started_at, created_at) VALUES
  (7, 'Pak Anton', 'AB', '-', 1, 'RS Adi Husada Undaan Wetan', -7.2578, 112.7448, NULL, 'normal', 'expired', 1, DATE_SUB(UTC_TIMESTAMP(), INTERVAL '18 0:40' DAY_MINUTE), 4, DATE_SUB(UTC_TIMESTAMP(), INTERVAL '17 20:00' DAY_MINUTE), DATE_SUB(UTC_TIMESTAMP(), INTERVAL 18 DAY)),
  (6, 'Bu Lilik', 'A', '-', 2, 'RSU Haji Surabaya', -7.3138, 112.7792, NULL, 'urgent', 'expired', 1, DATE_SUB(UTC_TIMESTAMP(), INTERVAL '8 0:20' DAY_MINUTE), 4, DATE_SUB(UTC_TIMESTAMP(), INTERVAL '7 22:00' DAY_MINUTE), DATE_SUB(UTC_TIMESTAMP(), INTERVAL 8 DAY));
INSERT INTO blood_requests (requester_id, patient_name, blood_type, rhesus, units_needed, hospital_name, latitude, longitude, note, urgency, status, verified_by, verified_at, stage_index, stage_started_at, created_at) VALUES
  (9, 'Pak Bambang', 'O', '+', 1, 'RS Premier Surabaya', -7.2965, 112.7583, 'Dibatalkan karena stok dari PMI sudah cukup.', 'normal', 'cancelled', 1, DATE_SUB(UTC_TIMESTAMP(), INTERVAL '7 0:30' DAY_MINUTE), 0, DATE_SUB(UTC_TIMESTAMP(), INTERVAL '7 0:30' DAY_MINUTE), DATE_SUB(UTC_TIMESTAMP(), INTERVAL 7 DAY));

-- 5) Log aktivitas admin --------------------------------------------------------------------
INSERT INTO activity_logs (actor_id, action, target_type, target_id, detail, created_at) VALUES
  (1, 'request_approved', 'request', @r1, 'Bu Ratna (A+)', DATE_SUB(UTC_TIMESTAMP(), INTERVAL '21 0:20' DAY_MINUTE)),
  (1, 'request_approved', 'request', @r3, 'Adik Naufal (B-)', DATE_SUB(UTC_TIMESTAMP(), INTERVAL '9 0:10' DAY_MINUTE)),
  (1, 'request_rejected', 'request', NULL, 'Pasien A (O+): nama rumah sakit belum jelas', DATE_SUB(UTC_TIMESTAMP(), INTERVAL '12 0:30' DAY_MINUTE)),
  (1, 'request_approved', 'request', @a2, 'Bayi Aisyah (O-)', DATE_SUB(UTC_TIMESTAMP(), INTERVAL 3 HOUR)),
  (1, 'request_approved', 'request', @a1, 'Bu Dewi (A+)', DATE_SUB(UTC_TIMESTAMP(), INTERVAL 50 MINUTE));
