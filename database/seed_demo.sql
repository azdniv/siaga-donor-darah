USE siaga_donor;
-- Data tambahan untuk demo/presentasi (OPSIONAL): 2 acara donor mendatang beserta peserta.
-- Jalankan paling akhir, setelah schema.sql, seed.sql, seed_events.sql, dan seed_history.sql.
-- Tanggal dihitung dari hari ini (UTC), jadi acara selalu "mendatang" setiap kali di-seed ulang.
-- Jangan dijalankan sebelum uji e2e (npm run test:e2e), karena uji itu butuh data bersih.

SET @pmi = (SELECT id FROM donation_sites WHERE kind = 'pmi' ORDER BY id LIMIT 1);
SET @soetomo = (SELECT id FROM donation_sites WHERE name LIKE 'UTD RSUD Dr. Soetomo%' LIMIT 1);

-- 08.00-13.00 WIB = 01.00-06.00 UTC
INSERT INTO donor_events (title, description, site_id, location_name, address, latitude, longitude, starts_at, ends_at, organizer, quota, status, created_by) VALUES
  ('Donor Darah Rutin PMI Surabaya',
   'Donor darah rutin di UDD PMI Kota Surabaya. Bawa KTP dan sarapan dulu sebelum datang.',
   @pmi, 'UDD PMI Kota Surabaya', 'Jl. Embong Ploso No. 7-15, Embong Kaliasin, Surabaya 60271',
   -7.2635, 112.7390,
   DATE_ADD(UTC_DATE(), INTERVAL '5 1:00' DAY_MINUTE), DATE_ADD(UTC_DATE(), INTERVAL '5 6:00' DAY_MINUTE),
   'UDD PMI Kota Surabaya', 50, 'active', 1);
SET @e1 = LAST_INSERT_ID();

INSERT INTO donor_events (title, description, site_id, location_name, address, latitude, longitude, starts_at, ends_at, organizer, quota, status, created_by) VALUES
  ('Aksi Donor Darah Bersama',
   'Ajak teman dan keluarga donor bersama di UTD RSUD Dr. Soetomo. Stok golongan O dan B sedang dibutuhkan.',
   @soetomo, 'UTD RSUD Dr. Soetomo', 'Jl. Mayjen Prof. Dr. Moestopo No. 6-8, Surabaya',
   -7.2692, 112.7587,
   DATE_ADD(UTC_DATE(), INTERVAL '12 1:00' DAY_MINUTE), DATE_ADD(UTC_DATE(), INTERVAL '12 6:00' DAY_MINUTE),
   'UTD RSUD Dr. Soetomo', 40, 'active', 1);
SET @e2 = LAST_INSERT_ID();

INSERT INTO event_rsvps (event_id, user_id) VALUES
  (@e1, 3), (@e1, 5), (@e1, 6),
  (@e2, 3), (@e2, 4);
