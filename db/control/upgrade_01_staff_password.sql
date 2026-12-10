-- One-off upgrade for a miaki_control created BEFORE console password sign-in.
-- New databases already have these columns (00_control_plane.sql). Run once; it fails if they exist.
ALTER TABLE staff
  ADD COLUMN password_hash VARCHAR(255) NULL,
  ADD COLUMN failed_logins INT NOT NULL DEFAULT 0,
  ADD COLUMN locked_until  DATETIME(6) NULL;
