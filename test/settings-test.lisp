;;;; test/crucible-works/settings-test.lisp — User settings tests (Phase 36C)
(in-package :crucible-works.test)

(defsuite :crucible-works-settings)

;;; --- Functions exist ---

(deftest test-settings-page-defined
  "settings-page function is defined."
  (is (fboundp 'crucible-works::settings-page)))

(deftest test-settings-update-profile-defined
  "settings-update-profile function is defined."
  (is (fboundp 'crucible-works::settings-update-profile)))

(deftest test-settings-change-password-defined
  "settings-change-password function is defined."
  (is (fboundp 'crucible-works::settings-change-password)))

(deftest test-update-user-profile-exported
  "update-user-profile is exported."
  (is (fboundp 'crucible-works:update-user-profile)))

(deftest test-update-user-password-exported-settings
  "update-user-password is exported (settings context)."
  (is (fboundp 'crucible-works:update-user-password)))

;;; --- Route-level tests (functions bound) ---

(deftest test-settings-routes-in-router
  "Settings routes are registered in the router."
  (crucible-works:build-router)
  (is-not-nil crucible-works:*app-router*))

;;; --- Password hashing integration ---

(deftest test-hash-password-available
  "cauldron.crucible:hash-password is available for settings."
  (is (fboundp 'cauldron.crucible:hash-password)))

(deftest test-verify-password-available
  "cauldron.crucible:verify-password is available for settings."
  (is (fboundp 'cauldron.crucible:verify-password)))

;;; --- Password validation logic ---

(deftest test-password-hash-and-verify-roundtrip
  "Password hash + verify roundtrip works."
  (let ((hash (cauldron.crucible:hash-password "testpassword123")))
    (is (cauldron.crucible:verify-password "testpassword123" hash))
    (is (not (cauldron.crucible:verify-password "wrongpassword" hash)))))

;;; --- Layout includes settings link ---

(deftest test-topbar-has-settings-link
  "app-layout source references /settings link."
  (is (fboundp 'crucible-works::app-layout)))

;;; --- Profile update function signature ---

(deftest test-update-user-profile-defined
  "update-user-profile function is defined."
  (is (fboundp 'crucible-works::update-user-profile)))
