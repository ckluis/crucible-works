;;;; src/config.lisp — Application configuration from environment variables
(in-package :crucible-works)

(defvar *config* nil "Application configuration alist.")

(defun parse-port (string)
  "Parse an integer from STRING, returning 0 on failure."
  (handler-case
      (multiple-value-bind (val pos)
          (cl:parse-integer string :junk-allowed t)
        (declare (ignore pos))
        (if val val 0))
    (error () 0)))

(defun load-config ()
  "Load configuration from environment variables."
  (setf *config*
        (list (cons :db-host     (or (sb-ext:posix-getenv "CAULDRON_DB_HOST") "127.0.0.1"))
              (cons :db-port     (parse-port (or (sb-ext:posix-getenv "CAULDRON_DB_PORT") "5432")))
              (cons :db-name     (or (sb-ext:posix-getenv "CAULDRON_DB_NAME") "crucible_works"))
              (cons :db-user     (or (sb-ext:posix-getenv "CAULDRON_DB_USER") "postgres"))
              (cons :db-password (or (sb-ext:posix-getenv "CAULDRON_DB_PASSWORD") ""))
              (cons :port        (parse-port (or (sb-ext:posix-getenv "PORT") "4000")))
              (cons :secret-key  (or (sb-ext:posix-getenv "SECRET_KEY") "dev-secret-change-me"))
              ;; Phase 33C: Email configuration
              (cons :email-provider (or (sb-ext:posix-getenv "CAULDRON_EMAIL_PROVIDER") "log"))
              (cons :email-api-key  (or (sb-ext:posix-getenv "CAULDRON_EMAIL_API_KEY") ""))
              (cons :from-email     (or (sb-ext:posix-getenv "CAULDRON_FROM_EMAIL") "noreply@crucibleworks.dev"))
              ;; Phase 36: User lifecycle
              (cons :app-url        (or (sb-ext:posix-getenv "CAULDRON_APP_URL") "http://localhost:4000"))
              (cons :password-reset-expiry-hours
                    (parse-port (or (sb-ext:posix-getenv "CAULDRON_PASSWORD_RESET_EXPIRY_HOURS") "1")))
              (cons :email-verification-expiry-hours
                    (parse-port (or (sb-ext:posix-getenv "CAULDRON_EMAIL_VERIFICATION_EXPIRY_HOURS") "24")))
              (cons :invitation-expiry-days
                    (parse-port (or (sb-ext:posix-getenv "CAULDRON_INVITATION_EXPIRY_DAYS") "7"))))))

(defun config (key)
  "Get a config value by key."
  (unless *config* (load-config))
  (cdr (assoc key *config*)))
