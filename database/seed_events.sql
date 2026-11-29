-- Data contoh lokasi dan acara untuk demo. Jalankan SESUDAH migrasi 005_events.sql.
-- Ganti dengan data asli (PMI setempat) lewat akun admin sebelum demo.
INSERT INTO donation_sites (name, kind, address, latitude, longitude, phone, hours) VALUES
  ('Unit Donor Darah PMI (contoh)', 'pmi', 'Pusat kota Surabaya (data contoh)', -7.2620, 112.7450, '031-0000001', 'Senin-Sabtu 08.00-15.00'),
  ('Layanan Donor RS Pusat (contoh)', 'hospital', 'Dekat RS Pusat, Surabaya (data contoh)', -7.2575, 112.7521, NULL, 'Setiap hari 08.00-14.00'),
  ('Unit Donor Darah Surabaya Selatan (contoh)', 'pmi', 'Surabaya Selatan (data contoh)', -7.3300, 112.7400, '031-0000003', 'Senin-Jumat 08.00-14.00');

INSERT INTO donor_events (title, description, site_id, location_name, address, latitude, longitude, starts_at, ends_at, organizer, quota, created_by) VALUES
  ('Donor Darah Bersama Kampus (contoh)', 'Acara donor darah terbuka untuk umum. Bawa kartu identitas dan makan dulu sebelum datang.', 1, 'Unit Donor Darah PMI (contoh)', 'Pusat kota Surabaya (data contoh)', -7.2620, 112.7450,
    DATE_ADD(NOW(), INTERVAL 5 DAY), DATE_ADD(NOW(), INTERVAL 5 DAY) + INTERVAL 5 HOUR, 'Panitia contoh', 100, 1),
  ('Aksi Donor Peduli Sesama (contoh)', 'Donor darah rutin bulanan bersama komunitas.', 3, 'Unit Donor Darah Surabaya Selatan (contoh)', 'Surabaya Selatan (data contoh)', -7.3300, 112.7400,
    DATE_ADD(NOW(), INTERVAL 12 DAY), DATE_ADD(NOW(), INTERVAL 12 DAY) + INTERVAL 4 HOUR, 'Komunitas contoh', NULL, 1);
