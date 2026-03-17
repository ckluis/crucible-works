;;;; platform/tokens.lisp — Password reset + email verification token management
(in-package :crucible-works)

;;; --- Password reset tokens ---

(defun create-password-reset-token (conn user-id)
  "Create a password reset token for USER-ID. Invalidates existing tokens.
Returns the token string."
  ;; Invalidate any existing unused tokens
  (cauldron.db:execute-sql conn
    "UPDATE password_reset_tokens SET used_at = NOW()
     WHERE user_id = $1 AND used_at IS NULL"
    user-id)
  (let* ((token (cauldron.crypto:generate-token))
         (expiry-hours (or (config :password-reset-expiry-hours) 1)))
    (cauldron.db:execute-sql conn
      "INSERT INTO password_reset_tokens (user_id, token, expires_at)
       VALUES ($1, $2, NOW() + ($3 || ' hours')::INTERVAL)"
      user-id token expiry-hours)
    token))

(defun find-valid-reset-token (conn token)
  "Find a valid (unused, unexpired) password reset token. Returns hash-table or NIL."
  (first
   (cauldron.db:query conn
     "SELECT * FROM password_reset_tokens
      WHERE token = $1 AND used_at IS NULL AND expires_at > NOW()"
     token)))

(defun consume-reset-token (conn token-id)
  "Mark a reset token as used."
  (cauldron.db:execute-sql conn
    "UPDATE password_reset_tokens SET used_at = NOW() WHERE id = $1"
    token-id))

;;; --- Email verification tokens ---

(defun create-email-verification (conn user-id)
  "Create an email verification token for USER-ID. Returns the token string."
  (let* ((token (cauldron.crypto:generate-token))
         (expiry-hours (or (config :email-verification-expiry-hours) 24)))
    (cauldron.db:execute-sql conn
      "INSERT INTO email_verifications (user_id, token, expires_at)
       VALUES ($1, $2, NOW() + ($3 || ' hours')::INTERVAL)"
      user-id token expiry-hours)
    token))

(defun find-valid-verification (conn token)
  "Find a valid (unverified, unexpired) email verification. Returns hash-table or NIL."
  (first
   (cauldron.db:query conn
     "SELECT * FROM email_verifications
      WHERE token = $1 AND verified_at IS NULL AND expires_at > NOW()"
     token)))

(defun verify-email (conn verification-id user-id)
  "Mark email as verified: update verification record and user."
  (cauldron.db:execute-sql conn
    "UPDATE email_verifications SET verified_at = NOW() WHERE id = $1"
    verification-id)
  (cauldron.db:execute-sql conn
    "UPDATE users SET email_verified_at = NOW() WHERE id = $1"
    user-id))

(defun user-email-verified-p (user)
  "Return T if user's email is verified (email_verified_at is non-nil)."
  (and user (gethash "email_verified_at" user) t))
