;;;; test/crucible-works/invitations-test.lisp — Team invitation tests (Phase 36D)
(in-package :crucible-works.test)

(defsuite :crucible-works-invitations)

;;; --- Functions exported ---

(deftest test-create-invitation-exported
  "create-invitation is exported."
  (is (fboundp 'crucible-works:create-invitation)))

(deftest test-find-valid-invitation-exported
  "find-valid-invitation is exported."
  (is (fboundp 'crucible-works:find-valid-invitation)))

(deftest test-accept-invitation-exported
  "accept-invitation is exported."
  (is (fboundp 'crucible-works:accept-invitation)))

(deftest test-list-pending-invitations-exported
  "list-pending-invitations is exported."
  (is (fboundp 'crucible-works:list-pending-invitations)))

(deftest test-revoke-invitation-exported
  "revoke-invitation is exported."
  (is (fboundp 'crucible-works:revoke-invitation)))

(deftest test-pending-invitations-for-email-exported
  "pending-invitations-for-email is exported."
  (is (fboundp 'crucible-works:pending-invitations-for-email)))

;;; --- deftable registered ---

(deftest test-invitations-table-spec
  "invitations deftable is registered."
  (is (cauldron.grimoire:find-table-spec "invitations")))

;;; --- Email template ---

(deftest test-email-template-invitation
  "Invitation template renders HTML with invite link."
  (let ((html (crucible-works:render-email "invitation"
                :data (list (cons :invite-url "https://example.com/accept?token=inv123")
                            (cons :inviter-name "Alice")
                            (cons :company-name "Acme Corp")
                            (cons :role "admin")))))
    (is (search "<!DOCTYPE html>" html))
    (is (search "Acme Corp" html))
    (is (search "Alice" html))
    (is (search "admin" html))
    (is (search "token=inv123" html))))

;;; --- Config ---

(deftest test-config-invitation-expiry-days
  "Config includes :invitation-expiry-days."
  (crucible-works:load-config)
  (is-not-nil (crucible-works::config :invitation-expiry-days)))

;;; --- Team admin handlers exist ---

(deftest test-team-admin-index-defined
  "team-admin-index function is defined."
  (is (fboundp 'crucible-works::team-admin-index)))

(deftest test-team-admin-invite-defined
  "team-admin-invite function is defined."
  (is (fboundp 'crucible-works::team-admin-invite)))

(deftest test-team-admin-revoke-invite-defined
  "team-admin-revoke-invite function is defined."
  (is (fboundp 'crucible-works::team-admin-revoke-invite)))

(deftest test-team-admin-update-role-defined
  "team-admin-update-role function is defined."
  (is (fboundp 'crucible-works::team-admin-update-role)))

(deftest test-team-admin-remove-member-defined
  "team-admin-remove-member function is defined."
  (is (fboundp 'crucible-works::team-admin-remove-member)))

;;; --- Accept invite handlers exist ---

(deftest test-accept-invite-page-defined
  "accept-invite-page function is defined."
  (is (fboundp 'crucible-works::accept-invite-page)))

(deftest test-accept-invite-submit-defined
  "accept-invite-submit function is defined."
  (is (fboundp 'crucible-works::accept-invite-submit)))
