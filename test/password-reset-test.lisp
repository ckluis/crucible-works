;;;; test/crucible-works/password-reset-test.lisp — Password reset tests (Phase 36A)
(in-package :crucible-works.test)

(defsuite :crucible-works-password-reset)

;;; --- Token functions exist ---

(deftest test-create-password-reset-token-exported
  "create-password-reset-token is exported."
  (is (fboundp 'crucible-works:create-password-reset-token)))

(deftest test-find-valid-reset-token-exported
  "find-valid-reset-token is exported."
  (is (fboundp 'crucible-works:find-valid-reset-token)))

(deftest test-consume-reset-token-exported
  "consume-reset-token is exported."
  (is (fboundp 'crucible-works:consume-reset-token)))

(deftest test-update-user-password-exported
  "update-user-password is exported."
  (is (fboundp 'crucible-works:update-user-password)))

;;; --- Config includes password reset settings ---

(deftest test-config-password-reset-expiry
  "Config includes :password-reset-expiry-hours."
  (crucible-works:load-config)
  (is-not-nil (crucible-works::config :password-reset-expiry-hours)))

(deftest test-config-app-url
  "Config includes :app-url."
  (crucible-works:load-config)
  (is-not-nil (crucible-works::config :app-url)))

(deftest test-config-app-url-default
  "Default app-url is localhost:4000."
  (crucible-works:load-config)
  (is (string= "http://localhost:4000" (crucible-works::config :app-url))))

;;; --- Email template ---

(deftest test-email-template-password-reset
  "Password reset template renders HTML with reset link."
  (let ((html (crucible-works:render-email "password-reset"
                :data (list (cons :reset-url "https://example.com/reset?token=abc123")
                            (cons :user-name "Alice")))))
    (is (search "<!DOCTYPE html>" html))
    (is (search "Reset Your Password" html))
    (is (search "Alice" html))
    (is (search "token=abc123" html))))

;;; --- Password reset page functions exist ---

(deftest test-forgot-password-page-defined
  "forgot-password-page function is defined."
  (is (fboundp 'crucible-works::forgot-password-page)))

(deftest test-reset-password-page-defined
  "reset-password-page function is defined."
  (is (fboundp 'crucible-works::reset-password-page)))

(deftest test-forgot-password-submit-defined
  "forgot-password-submit function is defined."
  (is (fboundp 'crucible-works::forgot-password-submit)))

(deftest test-reset-password-submit-defined
  "reset-password-submit function is defined."
  (is (fboundp 'crucible-works::reset-password-submit)))

;;; --- deftable registered ---

(deftest test-password-reset-tokens-table-spec
  "password_reset_tokens deftable is registered."
  (is (cauldron.grimoire:find-table-spec "password_reset_tokens")))
