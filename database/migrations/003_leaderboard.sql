-- Pilihan tampil anonim di papan peringkat donor.
-- Jalankan sekali pada database yang sudah ada:
--   mysql -u root siaga_donor < database/migrations/003_leaderboard.sql
ALTER TABLE donor_profiles
  ADD COLUMN leaderboard_anonymous TINYINT(1) NOT NULL DEFAULT 0 AFTER last_donation_date;
