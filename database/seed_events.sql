USE siaga_donor;
-- Mengganti data lokasi donor dengan data PMI Surabaya yang asli (acara dikosongkan).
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

-- Acara donor tidak diisi di sini. Buat lewat akun admin (tab Akun > Kelola acara) saat dibutuhkan.
