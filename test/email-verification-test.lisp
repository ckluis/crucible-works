;;;; test/crucible-works/email-verification-test.lisp — Email verification tests (Phase 36B)
(in-package :crucible-works.test)

(defsuite :crucible-works-email-verification)

;;; --- Token functions exist ---

(deftest test-create-email-verification-exported
  "create-email-verification is exported."
  (is (fboundp 'crucible-works:create-email-verification)))

(deftest test-find-valid-verification-exported
  "find-valid-verification is exported."
  (is (fboundp 'crucible-works:find-valid-verification)))

(deftest test-verify-email-exported
  "verify-email is exported."
  (is (fboundp 'crucible-works:verify-email)))

(deftest test-user-email-verified-p-exported
  "user-email-verified-p is exported."
  (is (fboundp 'crucible-works:user-email-verified-p)))

;;; --- user-email-verified-p logic ---

(deftest test-user-email-verified-p-nil-for-unverified
  "user-email-verified-p returns NIL for unverified user."
  (let ((user (make-hash-table :test 'equal)))
    (setf (gethash "email_verified_at" user) nil)
    (is (not (crucible-works:user-email-verified-p user)))))

(deftest test-user-email-verified-p-true-for-verified
  "user-email-verified-p returns T for verified user."
  (let ((user (make-hash-table :test 'equal)))
    (setf (gethash "email_verified_at" user) "2026-03-16T12:00:00Z")
    (is (crucible-works:user-email-verified-p user))))

(deftest test-user-email-verified-p-nil-user
  "user-email-verified-p returns NIL for nil user."
  (is (not (crucible-works:user-email-verified-p nil))))

;;; --- Email template ---

(deftest test-email-template-email-verification
  "Email verification template renders HTML with verify link."
  (let ((html (crucible-works:render-email "email-verification"
                :data (list (cons :verify-url "https://example.com/verify?token=xyz789")
                            (cons :user-name "Bob")))))
    (is (search "<!DOCTYPE html>" html))
    (is (search "Verify Your Email" html))
    (is (search "Bob" html))
    (is (search "token=xyz789" html))))

;;; --- Config ---

(deftest test-config-email-verification-expiry
  "Config includes :email-verification-expiry-hours."
  (crucible-works:load-config)
  (is-not-nil (crucible-works::config :email-verification-expiry-hours)))

;;; --- deftable registered ---

(deftest test-email-verifications-table-spec
  "email_verifications deftable is registered."
  (is (cauldron.grimoire:find-table-spec "email_verifications")))

;;; --- Users table includes email_verified_at ---

(deftest test-users-table-has-email-verified-at
  "users deftable includes email_verified_at column."
  (let ((spec (cauldron.grimoire:find-table-spec "users")))
    (is-not-nil spec)
    (let ((cols (cauldron.grimoire::table-spec-columns spec)))
      (is (find "email_verified_at" cols
                :key (lambda (c)
                       (cauldron.grimoire::table-name-string
                        (cauldron.grimoire::column-spec-name c)))
                :test #'string=)))))

;;; --- Handler functions exist ---

(deftest test-verify-email-handler-defined
  "verify-email-handler function is defined."
  (is (fboundp 'crucible-works::verify-email-handler)))

(deftest test-resend-verification-defined
  "resend-verification function is defined."
  (is (fboundp 'crucible-works::resend-verification)))
