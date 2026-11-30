USE siaga_donor;
-- Mengganti data lokasi dan acara donor dengan data PMI Surabaya yang asli.
-- Jalankan SESUDAH migrasi 005_events.sql. Aman diulang; menghapus semua acara dan lokasi lama.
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
