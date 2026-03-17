;;;; test/crucible-works/web-router-test.lisp — Tests for web router
(in-package :crucible-works.test)

(defsuite :crucible-works-web-router)

;;; Helper to build a fresh router for testing

(defun build-test-web-router ()
  "Build the app router for testing."
  (crucible-works::build-router))

;;; --- Route matching ---

(deftest test-router-matches-login-get
  (let ((router (build-test-web-router)))
    (is-not-nil (cauldron.crucible:match-route router :get "/login"))))

(deftest test-router-matches-login-post
  (let ((router (build-test-web-router)))
    (is-not-nil (cauldron.crucible:match-route router :post "/login"))))

(deftest test-router-matches-signup-get
  (let ((router (build-test-web-router)))
    (is-not-nil (cauldron.crucible:match-route router :get "/signup"))))

(deftest test-router-matches-signup-post
  (let ((router (build-test-web-router)))
    (is-not-nil (cauldron.crucible:match-route router :post "/signup"))))

(deftest test-router-matches-logout
  (let ((router (build-test-web-router)))
    (is-not-nil (cauldron.crucible:match-route router :get "/logout"))))

(deftest test-router-matches-dashboard
  (let ((router (build-test-web-router)))
    (is-not-nil (cauldron.crucible:match-route router :get "/dashboard"))))

(deftest test-router-matches-root
  (let ((router (build-test-web-router)))
    (is-not-nil (cauldron.crucible:match-route router :get "/"))))

;;; --- CRM route matching ---

(deftest test-router-matches-contacts-index
  (let ((router (build-test-web-router)))
    (multiple-value-bind (handler params)
        (cauldron.crucible:match-route router :get "/app/acme/contacts")
      (is-not-nil handler)
      (is-equal "acme" (cdr (assoc "slug" params :test #'string=))))))

(deftest test-router-matches-contacts-new
  (let ((router (build-test-web-router)))
    (is-not-nil (cauldron.crucible:match-route router :get "/app/acme/contacts/new"))))

(deftest test-router-matches-contacts-show
  (let ((router (build-test-web-router)))
    (multiple-value-bind (handler params)
        (cauldron.crucible:match-route router :get "/app/acme/contacts/42")
      (is-not-nil handler)
      (is-equal "acme" (cdr (assoc "slug" params :test #'string=)))
      (is-equal "42" (cdr (assoc "id" params :test #'string=))))))

(deftest test-router-matches-contacts-create
  (let ((router (build-test-web-router)))
    (is-not-nil (cauldron.crucible:match-route router :post "/app/acme/contacts"))))

(deftest test-router-matches-contacts-edit
  (let ((router (build-test-web-router)))
    (is-not-nil (cauldron.crucible:match-route router :get "/app/acme/contacts/7/edit"))))

(deftest test-router-matches-contacts-update
  (let ((router (build-test-web-router)))
    (is-not-nil (cauldron.crucible:match-route router :post "/app/acme/contacts/7"))))

(deftest test-router-matches-contacts-delete
  (let ((router (build-test-web-router)))
    (is-not-nil (cauldron.crucible:match-route router :post "/app/acme/contacts/7/delete"))))

(deftest test-router-matches-deals-index
  (let ((router (build-test-web-router)))
    (is-not-nil (cauldron.crucible:match-route router :get "/app/acme/deals"))))

(deftest test-router-matches-deals-new
  (let ((router (build-test-web-router)))
    (is-not-nil (cauldron.crucible:match-route router :get "/app/acme/deals/new"))))

(deftest test-router-matches-deals-create
  (let ((router (build-test-web-router)))
    (is-not-nil (cauldron.crucible:match-route router :post "/app/acme/deals"))))

(deftest test-router-matches-deals-show
  (let ((router (build-test-web-router)))
    (is-not-nil (cauldron.crucible:match-route router :get "/app/acme/deals/5"))))

(deftest test-router-matches-activities-index
  (let ((router (build-test-web-router)))
    (is-not-nil (cauldron.crucible:match-route router :get "/app/acme/activities"))))

;;; --- Pipeline assignment ---

(deftest test-router-login-has-browser-pipeline
  (let ((router (build-test-web-router)))
    (multiple-value-bind (handler params pipeline)
        (cauldron.crucible:match-route router :get "/login")
      (declare (ignore handler params))
      (is-equal :browser pipeline))))

(deftest test-router-dashboard-has-auth-pipeline
  (let ((router (build-test-web-router)))
    (multiple-value-bind (handler params pipeline)
        (cauldron.crucible:match-route router :get "/dashboard")
      (declare (ignore handler params))
      (is-equal :auth pipeline))))

(deftest test-router-contacts-has-company-pipeline
  (let ((router (build-test-web-router)))
    (multiple-value-bind (handler params pipeline)
        (cauldron.crucible:match-route router :get "/app/acme/contacts")
      (declare (ignore handler params))
      (is-equal :company pipeline))))

(deftest test-router-no-match-returns-nil
  (let ((router (build-test-web-router)))
    (is-nil (cauldron.crucible:match-route router :get "/nonexistent"))))
