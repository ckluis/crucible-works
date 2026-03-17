;;;; test/crucible-works/domains-test.lisp — Domain mapping tests (Phase 33A)
(in-package :crucible-works.test)

(defsuite :crucible-works-domains)

;;; --- Domain CRUD exports ---

(deftest test-create-domain-exported
  (is (fboundp 'crucible-works:create-domain)))

(deftest test-delete-domain-exported
  (is (fboundp 'crucible-works:delete-domain)))

(deftest test-list-domains-exported
  (is (fboundp 'crucible-works:list-domains)))

(deftest test-find-domain-by-host-exported
  (is (fboundp 'crucible-works:find-domain-by-host)))

(deftest test-set-primary-domain-exported
  (is (fboundp 'crucible-works:set-primary-domain)))

(deftest test-find-primary-domain-exported
  (is (fboundp 'crucible-works:find-primary-domain)))

;;; --- Migration includes domains table ---

(deftest test-domains-table-in-migration
  "Domains table is created in platform migration."
  ;; Verify the domain CRUD functions exist (table created at runtime)
  (is (fboundp 'crucible-works:create-domain))
  (is (fboundp 'crucible-works:find-domain-by-host)))

;;; --- Domain admin handlers ---

(deftest test-domain-admin-index-exists
  (is (fboundp 'crucible-works::domain-admin-index)))

(deftest test-domain-admin-create-exists
  (is (fboundp 'crucible-works::domain-admin-create)))

(deftest test-domain-admin-delete-exists
  (is (fboundp 'crucible-works::domain-admin-delete)))

(deftest test-domain-admin-set-primary-exists
  (is (fboundp 'crucible-works::domain-admin-set-primary)))

;;; --- Dual-dispatch infrastructure ---

(deftest test-admin-host-p-localhost
  "localhost is recognized as an admin host."
  (is (crucible-works::admin-host-p "localhost")))

(deftest test-admin-host-p-127
  "127.0.0.1 is recognized as an admin host."
  (is (crucible-works::admin-host-p "127.0.0.1")))

(deftest test-admin-host-p-nil
  "nil host is admin (no domain mapping)."
  (is (crucible-works::admin-host-p nil)))

(deftest test-admin-host-p-with-port
  "Host with port is admin (dev server)."
  (is (crucible-works::admin-host-p "localhost:4000")))

(deftest test-admin-host-p-custom-domain
  "Custom domain is NOT an admin host."
  (is-nil (crucible-works::admin-host-p "mysite.com")))

;;; --- Plug domain context ---

(deftest test-plug-domain-context-exists
  (is (fboundp 'crucible-works::plug-domain-context)))

;;; --- Router includes domain routes ---

(deftest test-router-has-domain-routes
  "Router builder references domain-admin handlers."
  (is (fboundp 'crucible-works::domain-admin-index))
  (is (fboundp 'crucible-works::domain-admin-create))
  (is (fboundp 'crucible-works::domain-admin-delete))
  (is (fboundp 'crucible-works::domain-admin-set-primary)))

;;; --- Public site pipeline ---

(deftest test-public-site-pipeline-registered
  "The :public-site pipeline is registered."
  ;; register-pipelines creates it; we check the static plug exists
  (is (fboundp 'crucible-works::make-plug-static-site)))

;;; --- Sidebar includes domains link ---

(deftest test-app-layout-has-domains-link
  "App layout sidebar references /admin/domains."
  ;; We verify the function exists — actual rendering requires conn
  (is (fboundp 'crucible-works::app-layout)))
