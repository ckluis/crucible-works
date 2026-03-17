;;;; migrations/002-user-lifecycle.lisp — User lifecycle tables (Phase 36)
(in-package :crucible-works)

(cauldron.grimoire:defmigration create-user-lifecycle-tables
  (:version "20260316000001")
  (:up
    ;; Password reset tokens
    "CREATE TABLE IF NOT EXISTS password_reset_tokens (
       id SERIAL PRIMARY KEY,
       user_id INTEGER REFERENCES users(id) ON DELETE CASCADE,
       token TEXT UNIQUE NOT NULL,
       expires_at TIMESTAMPTZ NOT NULL,
       used_at TIMESTAMPTZ,
       created_at TIMESTAMPTZ DEFAULT NOW()
     )"
    "CREATE INDEX IF NOT EXISTS idx_prt_token ON password_reset_tokens (token)"
    "CREATE INDEX IF NOT EXISTS idx_prt_user ON password_reset_tokens (user_id)"

    ;; Email verifications
    "ALTER TABLE users ADD COLUMN IF NOT EXISTS email_verified_at TIMESTAMPTZ"
    "CREATE TABLE IF NOT EXISTS email_verifications (
       id SERIAL PRIMARY KEY,
       user_id INTEGER REFERENCES users(id) ON DELETE CASCADE,
       token TEXT UNIQUE NOT NULL,
       expires_at TIMESTAMPTZ NOT NULL,
       verified_at TIMESTAMPTZ,
       created_at TIMESTAMPTZ DEFAULT NOW()
     )"
    "CREATE INDEX IF NOT EXISTS idx_ev_token ON email_verifications (token)"

    ;; Invitations
    "CREATE TABLE IF NOT EXISTS invitations (
       id SERIAL PRIMARY KEY,
       company_id INTEGER REFERENCES companies(id) ON DELETE CASCADE,
       inviter_id INTEGER REFERENCES users(id),
       email TEXT NOT NULL,
       role TEXT NOT NULL DEFAULT 'member',
       token TEXT UNIQUE NOT NULL,
       expires_at TIMESTAMPTZ NOT NULL,
       accepted_at TIMESTAMPTZ,
       created_at TIMESTAMPTZ DEFAULT NOW()
     )"
    "CREATE INDEX IF NOT EXISTS idx_inv_token ON invitations (token)"
    "CREATE INDEX IF NOT EXISTS idx_inv_email ON invitations (email)")
  (:down
    "DROP TABLE IF EXISTS invitations"
    "DROP TABLE IF EXISTS email_verifications"
    "ALTER TABLE users DROP COLUMN IF EXISTS email_verified_at"
    "DROP TABLE IF EXISTS password_reset_tokens"))
