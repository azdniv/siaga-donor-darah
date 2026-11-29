-- Kode pemulihan kata sandi dan batas jarak undangan pendonor.
-- Jalankan sekali pada database yang sudah ada:
--   mysql -u root siaga_donor < database/migrations/004_account.sql
ALTER TABLE users
  ADD COLUMN recovery_hash VARCHAR(255) NULL AFTER password_hash;
ALTER TABLE donor_profiles
  ADD COLUMN max_distance_km INT NULL AFTER leaderboard_anonymous;
