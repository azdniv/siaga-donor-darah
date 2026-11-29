-- Migrasi 001: tingkat urgensi dan batas waktu pada permintaan darah.
-- Jalankan SEKALI pada database yang sudah ada (data lama tetap aman):
--   mysql -u root siaga_donor < database/migrations/001_urgency.sql
-- Database baru dari schema.sql sudah memuat kolom ini, jadi tidak perlu migrasi.
ALTER TABLE blood_requests
  ADD COLUMN urgency   VARCHAR(10) NOT NULL DEFAULT 'normal' AFTER note,
  ADD COLUMN needed_by DATETIME NULL AFTER urgency,
  ADD CONSTRAINT chk_req_urgency CHECK (urgency IN ('critical', 'urgent', 'normal'));
