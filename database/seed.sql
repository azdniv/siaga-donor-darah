-- Data contoh untuk demo (sekitar Surabaya). Jalankan setelah schema.sql.
-- Password contoh: admin -> admin123, semua akun lain -> 12345678
-- (nilai di bawah adalah hash bcrypt, bukan password asli)
USE siaga_donor;

INSERT INTO users (name, email, password_hash, phone, role) VALUES
  ('Admin Siaga', 'admin@siagadarah.id', '$2a$10$gZm9hlXWdKgRqAfZrCOA5OAXISY5KeTa7ZFcPJXXUT47d4Q218QaC', '081234560001', 'admin'),
  ('Raka', 'raka@siagadarah.id', '$2a$10$OY0hOrRihmWG9qSb6suY5.qVRpR81tfHkZ8i6hEWOh.t3ch39VR7S', '081334217802', 'user'),
  ('Nayla', 'nayla@siagadarah.id', '$2a$10$OY0hOrRihmWG9qSb6suY5.qVRpR81tfHkZ8i6hEWOh.t3ch39VR7S', '085732190453', 'user'),
  ('Arya', 'arya@siagadarah.id', '$2a$10$OY0hOrRihmWG9qSb6suY5.qVRpR81tfHkZ8i6hEWOh.t3ch39VR7S', '081918276634', 'user'),
  ('Keysha', 'keysha@siagadarah.id', '$2a$10$OY0hOrRihmWG9qSb6suY5.qVRpR81tfHkZ8i6hEWOh.t3ch39VR7S', '087855120975', 'user'),
  ('Fikri', 'fikri@siagadarah.id', '$2a$10$OY0hOrRihmWG9qSb6suY5.qVRpR81tfHkZ8i6hEWOh.t3ch39VR7S', '082139604816', 'user'),
  ('Alya', 'alya@siagadarah.id', '$2a$10$OY0hOrRihmWG9qSb6suY5.qVRpR81tfHkZ8i6hEWOh.t3ch39VR7S', '081230758297', 'user'),
  ('Bagas', 'bagas@siagadarah.id', '$2a$10$OY0hOrRihmWG9qSb6suY5.qVRpR81tfHkZ8i6hEWOh.t3ch39VR7S', '085648312068', 'user'),
  ('Zahra', 'zahra@siagadarah.id', '$2a$10$OY0hOrRihmWG9qSb6suY5.qVRpR81tfHkZ8i6hEWOh.t3ch39VR7S', '081357926419', 'user'),
  ('Dika', 'dika@siagadarah.id', '$2a$10$OY0hOrRihmWG9qSb6suY5.qVRpR81tfHkZ8i6hEWOh.t3ch39VR7S', '082245871300', 'user');

-- Pendonor tersebar dari dekat sampai jauh dari RS di pusat Surabaya (-7.2575, 112.7521).
-- Ada yang masih dalam masa jeda donor dan ada yang sedang tidak tersedia, untuk didemokan.
INSERT INTO donor_profiles (user_id, blood_type, rhesus, latitude, longitude, is_available, last_donation_date) VALUES
  (3,  'O',  '+', -7.2650, 112.7480, 1, DATE_SUB(CURDATE(), INTERVAL 200 DAY)),  -- sangat dekat, eligible
  (4,  'A',  '+', -7.2800, 112.7600, 1, DATE_SUB(CURDATE(), INTERVAL 30 DAY)),   -- masih masa jeda
  (5,  'O',  '-', -7.3000, 112.7300, 1, NULL),                                   -- donor universal, belum pernah donor
  (6,  'B',  '+', -7.3200, 112.7900, 1, DATE_SUB(CURDATE(), INTERVAL 120 DAY)),
  (7,  'A',  '-', -7.4500, 112.7200, 1, DATE_SUB(CURDATE(), INTERVAL 100 DAY)),  -- ~22 km
  (8,  'AB', '+', -7.2400, 112.7400, 0, DATE_SUB(CURDATE(), INTERVAL 365 DAY)),  -- sedang tidak tersedia
  (9,  'O',  '+', -7.5300, 112.6900, 1, DATE_SUB(CURDATE(), INTERVAL 300 DAY)),  -- ~32 km
  (10, 'B',  '-', -7.9800, 112.6300, 1, DATE_SUB(CURDATE(), INTERVAL 150 DAY));  -- Malang, jauh

-- Lokasi donor (data nyata, sumber: situs resmi UDD PMI Kota Surabaya, direktori Kemenkes, pmi.or.id).
-- Koordinat pin adalah perkiraan; sesuaikan lewat akun admin (Ubah lokasi > Pilih di peta).
DELETE FROM event_rsvps;
DELETE FROM donor_events;
DELETE FROM donation_sites;

INSERT INTO donation_sites (name, kind, address, latitude, longitude, phone, hours) VALUES
  ('UDD PMI Kota Surabaya', 'pmi', 'Jl. Embong Ploso No. 7-15, Embong Kaliasin, Surabaya 60271', -7.2635, 112.7390, '031-5313289', 'Setiap hari 07.00-20.30');
SET @site_pmi = LAST_INSERT_ID();

INSERT INTO donation_sites (name, kind, address, latitude, longitude, phone, hours) VALUES
  ('UTD RSUD Dr. Soetomo', 'hospital', 'Jl. Mayjen Prof. Dr. Moestopo No. 6-8, Surabaya', -7.2692, 112.7587, '031-5501001', NULL);
SET @site_soetomo = LAST_INSERT_ID();

-- Acara di bawah ini hanya CONTOH untuk demo (bukan acara resmi). Buat acara baru lewat akun admin.
INSERT INTO donor_events (title, description, site_id, location_name, address, latitude, longitude, starts_at, ends_at, organizer, quota, created_by)
SELECT 'Donor Darah Bersama (contoh)', 'Contoh acara untuk demo. Bawa kartu identitas dan makan dulu sebelum datang.', id, name, address, latitude, longitude,
       DATE_ADD(NOW(), INTERVAL 5 DAY), DATE_ADD(DATE_ADD(NOW(), INTERVAL 5 DAY), INTERVAL 5 HOUR), 'Panitia contoh', 100, (SELECT id FROM users WHERE role = 'admin' ORDER BY id LIMIT 1)
  FROM donation_sites WHERE id = @site_pmi;

INSERT INTO donor_events (title, description, site_id, location_name, address, latitude, longitude, starts_at, ends_at, organizer, quota, created_by)
SELECT 'Aksi Donor Peduli Sesama (contoh)', 'Contoh acara donor rutin untuk demo.', id, name, address, latitude, longitude,
       DATE_ADD(NOW(), INTERVAL 12 DAY), DATE_ADD(DATE_ADD(NOW(), INTERVAL 12 DAY), INTERVAL 4 HOUR), 'Komunitas contoh', NULL, (SELECT id FROM users WHERE role = 'admin' ORDER BY id LIMIT 1)
  FROM donation_sites WHERE id = @site_soetomo;
