;;;; test/crucible-works/rbac-test.lisp — Role-based access control tests
(in-package :crucible-works.test)

(defsuite :crucible-works-rbac)

;;; --- Role hierarchy ---

(deftest test-role-level-owner
  (is-equal 0 (crucible-works:role-level "owner")))

(deftest test-role-level-admin
  (is-equal 1 (crucible-works:role-level "admin")))

(deftest test-role-level-member
  (is-equal 2 (crucible-works:role-level "member")))

(deftest test-role-level-viewer
  (is-equal 3 (crucible-works:role-level "viewer")))

(deftest test-role-level-unknown
  ;; Unknown roles get lowest privilege (beyond viewer)
  (is-equal 4 (crucible-works:role-level "unknown")))

;;; --- Role comparison ---

(deftest test-owner-at-least-owner
  (is (crucible-works:role-at-least-p "owner" "owner")))

(deftest test-owner-at-least-admin
  (is (crucible-works:role-at-least-p "owner" "admin")))

(deftest test-owner-at-least-member
  (is (crucible-works:role-at-least-p "owner" "member")))

(deftest test-owner-at-least-viewer
  (is (crucible-works:role-at-least-p "owner" "viewer")))

(deftest test-admin-at-least-admin
  (is (crucible-works:role-at-least-p "admin" "admin")))

(deftest test-admin-at-least-member
  (is (crucible-works:role-at-least-p "admin" "member")))

(deftest test-admin-not-at-least-owner
  (is-false (crucible-works:role-at-least-p "admin" "owner")))

(deftest test-member-at-least-member
  (is (crucible-works:role-at-least-p "member" "member")))

(deftest test-member-not-at-least-admin
  (is-false (crucible-works:role-at-least-p "member" "admin")))

(deftest test-viewer-at-least-viewer
  (is (crucible-works:role-at-least-p "viewer" "viewer")))

(deftest test-viewer-not-at-least-member
  (is-false (crucible-works:role-at-least-p "viewer" "member")))

(deftest test-case-insensitive-roles
  (is (crucible-works:role-at-least-p "Owner" "member"))
  (is (crucible-works:role-at-least-p "ADMIN" "viewer")))
