-- Lokasi donor darah dan acara donor (dikelola admin), beserta pendaftaran peserta.
-- Jalankan sekali pada database yang sudah ada.
CREATE TABLE donation_sites (
  id         INT AUTO_INCREMENT PRIMARY KEY,
  name       VARCHAR(150) NOT NULL,
  kind       ENUM('pmi','hospital','other') NOT NULL DEFAULT 'pmi',
  address    VARCHAR(255) NOT NULL,
  latitude   DECIMAL(10,7) NOT NULL,
  longitude  DECIMAL(10,7) NOT NULL,
  phone      VARCHAR(30) NULL,
  hours      VARCHAR(150) NULL,
  is_active  TINYINT(1) NOT NULL DEFAULT 1,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  INDEX idx_site_active (is_active)
) ENGINE = InnoDB;

CREATE TABLE donor_events (
  id            INT AUTO_INCREMENT PRIMARY KEY,
  title         VARCHAR(150) NOT NULL,
  description   TEXT NULL,
  site_id       INT NULL,
  location_name VARCHAR(150) NOT NULL,
  address       VARCHAR(255) NULL,
  latitude      DECIMAL(10,7) NOT NULL,
  longitude     DECIMAL(10,7) NOT NULL,
  starts_at     DATETIME NOT NULL,
  ends_at       DATETIME NOT NULL,
  organizer     VARCHAR(120) NULL,
  quota         INT NULL,
  status        ENUM('active','cancelled') NOT NULL DEFAULT 'active',
  created_by    INT NULL,
  created_at    DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_event_site    FOREIGN KEY (site_id)    REFERENCES donation_sites(id) ON DELETE SET NULL,
  CONSTRAINT fk_event_creator FOREIGN KEY (created_by) REFERENCES users(id) ON DELETE SET NULL,
  INDEX idx_event_time (status, ends_at)
) ENGINE = InnoDB;

CREATE TABLE event_rsvps (
  event_id   INT NOT NULL,
  user_id    INT NOT NULL,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (event_id, user_id),
  CONSTRAINT fk_rsvp_event FOREIGN KEY (event_id) REFERENCES donor_events(id) ON DELETE CASCADE,
  CONSTRAINT fk_rsvp_user  FOREIGN KEY (user_id)  REFERENCES users(id) ON DELETE CASCADE
) ENGINE = InnoDB;
