-- Perkiraan waktu tiba pendonor di rumah sakit.
-- Jalankan sekali pada database yang sudah ada:
--   mysql -u root siaga_donor < database/migrations/002_eta.sql
ALTER TABLE request_matches
  ADD COLUMN eta_at DATETIME NULL AFTER responded_at;
