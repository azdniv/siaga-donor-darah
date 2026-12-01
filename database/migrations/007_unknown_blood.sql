-- Pendonor boleh mendaftar tanpa tahu golongan darahnya (diperiksa saat donor pertama di PMI).
-- Jalankan sekali pada database yang sudah ada.
ALTER TABLE donor_profiles
  MODIFY blood_type VARCHAR(2) NULL,
  MODIFY rhesus     CHAR(1)    NULL;
