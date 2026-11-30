-- Manajemen pengguna (blokir akun) dan log aktivitas admin.
-- Jalankan sekali pada database yang sudah ada.
ALTER TABLE users
  ADD COLUMN is_blocked     TINYINT(1)   NOT NULL DEFAULT 0,
  ADD COLUMN blocked_reason VARCHAR(255) NULL,
  ADD COLUMN blocked_at     DATETIME     NULL,
  ADD COLUMN last_login_at  DATETIME     NULL;

CREATE TABLE activity_logs (
  id          INT AUTO_INCREMENT PRIMARY KEY,
  actor_id    INT NOT NULL,
  action      VARCHAR(40)  NOT NULL,
  target_type VARCHAR(20)  NULL,
  target_id   INT NULL,
  detail      VARCHAR(255) NULL,
  created_at  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_log_actor FOREIGN KEY (actor_id) REFERENCES users(id) ON DELETE CASCADE,
  INDEX idx_log_time (created_at)
) ENGINE = InnoDB;
