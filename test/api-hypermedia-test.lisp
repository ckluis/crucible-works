;;;; test/crucible-works/api-hypermedia-test.lisp — Hypermedia API tests (Phase 29)
(in-package :crucible-works.test)

(defsuite :crucible-works-api-hypermedia)

;;; ==================================================================
;;; Handler existence tests
;;; ==================================================================

(deftest test-api-root-handler-exists
  (is (fboundp 'crucible-works::api-root)))

(deftest test-api-help-index-handler-exists
  (is (fboundp 'crucible-works::api-help-index)))

(deftest test-api-help-object-handler-exists
  (is (fboundp 'crucible-works::api-help-object)))

(deftest test-api-actions-handler-exists
  (is (fboundp 'crucible-works::api-actions)))

(deftest test-api-get-record-handler-exists
  (is (fboundp 'crucible-works::api-get-record)))

(deftest test-api-update-record-handler-exists
  (is (fboundp 'crucible-works::api-update-record)))

(deftest test-api-delete-record-handler-exists
  (is (fboundp 'crucible-works::api-delete-record)))

(deftest test-api-link-record-handler-exists
  (is (fboundp 'crucible-works::api-link-record)))

(deftest test-api-unlink-record-handler-exists
  (is (fboundp 'crucible-works::api-unlink-record)))

;;; ==================================================================
;;; Route matching tests
;;; ==================================================================

(deftest test-route-api-root
  (let ((router (crucible-works::build-router)))
    (is-not-nil (cauldron.crucible:match-route router :get "/api/acme"))))

(deftest test-route-api-help-index
  (let ((router (crucible-works::build-router)))
    (is-not-nil (cauldron.crucible:match-route router :get "/api/acme/help"))))

(deftest test-route-api-help-object
  (let ((router (crucible-works::build-router)))
    (multiple-value-bind (handler params)
        (cauldron.crucible:match-route router :get "/api/acme/help/contacts")
      (is-not-nil handler)
      (is-equal "contacts" (cdr (assoc "object_name" params :test #'string=))))))

(deftest test-route-api-actions
  (let ((router (crucible-works::build-router)))
    (multiple-value-bind (handler params)
        (cauldron.crucible:match-route router :get "/api/acme/actions/contacts/7")
      (is-not-nil handler)
      (is-equal "contacts" (cdr (assoc "object_name" params :test #'string=)))
      (is-equal "7" (cdr (assoc "id" params :test #'string=))))))

(deftest test-route-api-get-record
  (let ((router (crucible-works::build-router)))
    (multiple-value-bind (handler params)
        (cauldron.crucible:match-route router :get "/api/acme/records/contacts/42")
      (is-not-nil handler)
      (is-equal "contacts" (cdr (assoc "object_name" params :test #'string=)))
      (is-equal "42" (cdr (assoc "id" params :test #'string=))))))

(deftest test-route-api-update-record
  (let ((router (crucible-works::build-router)))
    (is-not-nil (cauldron.crucible:match-route router :put "/api/acme/records/contacts/42"))))

(deftest test-route-api-delete-record
  (let ((router (crucible-works::build-router)))
    (is-not-nil (cauldron.crucible:match-route router :delete "/api/acme/records/contacts/42"))))

(deftest test-route-api-link-record
  (let ((router (crucible-works::build-router)))
    (is-not-nil (cauldron.crucible:match-route router :post "/api/acme/records/contacts/7/link"))))

(deftest test-route-api-unlink-record
  (let ((router (crucible-works::build-router)))
    (is-not-nil (cauldron.crucible:match-route router :delete "/api/acme/records/contacts/7/link"))))

(deftest test-route-api-routes-have-api-pipeline
  (let ((router (crucible-works::build-router)))
    (multiple-value-bind (handler params pipeline)
        (cauldron.crucible:match-route router :get "/api/acme")
      (declare (ignore handler params))
      (is-equal :api pipeline))))

(deftest test-route-api-help-has-api-pipeline
  (let ((router (crucible-works::build-router)))
    (multiple-value-bind (handler params pipeline)
        (cauldron.crucible:match-route router :get "/api/acme/help")
      (declare (ignore handler params))
      (is-equal :api pipeline))))

;;; ==================================================================
;;; Example value generation tests
;;; ==================================================================

(deftest test-generate-example-email
  (is-equal "name@example.com"
            (cauldron.crucible:generate-example-value "email" "email")))

(deftest test-generate-example-phone
  (is-equal "555-0100"
            (cauldron.crucible:generate-example-value "phone" "phone")))

(deftest test-generate-example-url
  (is-equal "https://example.com"
            (cauldron.crucible:generate-example-value "url" "website")))

(deftest test-generate-example-date
  (is-equal "2026-03-15"
            (cauldron.crucible:generate-example-value "date" "birthday")))

(deftest test-generate-example-number
  (is-equal "99.99"
            (cauldron.crucible:generate-example-value "number" "price")))

(deftest test-generate-example-money
  (is-equal "1500.00"
            (cauldron.crucible:generate-example-value "money" "amount")))

(deftest test-generate-example-integer
  (is-equal "42"
            (cauldron.crucible:generate-example-value "integer" "count")))

(deftest test-generate-example-boolean
  (is-equal "true"
            (cauldron.crucible:generate-example-value "boolean" "active")))

(deftest test-generate-example-text
  (let ((result (cauldron.crucible:generate-example-value "text" "name")))
    (is (stringp result))
    (is (search "name" result))))

(deftest test-generate-example-textarea
  (let ((result (cauldron.crucible:generate-example-value "textarea" "notes")))
    (is (stringp result))
    (is (search "notes" result))))

;;; ==================================================================
;;; Validation description tests
;;; ==================================================================

(deftest test-describe-validation-email
  (let ((desc (cauldron.crucible:describe-validation "email" nil)))
    (is (search "@" desc))))

(deftest test-describe-validation-url
  (let ((desc (cauldron.crucible:describe-validation "url" nil)))
    (is (search "http" desc))))

(deftest test-describe-validation-date
  (let ((desc (cauldron.crucible:describe-validation "date" nil)))
    (is (search "YYYY-MM-DD" desc))))

(deftest test-describe-validation-integer
  (let ((desc (cauldron.crucible:describe-validation "integer" nil)))
    (is (search "whole number" desc))))

(deftest test-describe-validation-number
  (let ((desc (cauldron.crucible:describe-validation "number" nil)))
    (is (search "number" desc))))

(deftest test-describe-validation-boolean
  (let ((desc (cauldron.crucible:describe-validation "boolean" nil)))
    (is (search "true" desc))))

(deftest test-describe-validation-required
  (let ((desc (cauldron.crucible:describe-validation "text" t)))
    (is (search "Required" desc))))

(deftest test-describe-validation-optional
  (let ((desc (cauldron.crucible:describe-validation "text" nil)))
    (is-nil (search "Required" desc))))

;;; ==================================================================
;;; Role filtering tests
;;; ==================================================================

(deftest test-role-allows-viewer-list
  (is (cauldron.crucible:role-allows-p "viewer" :list)))

(deftest test-role-allows-viewer-get
  (is (cauldron.crucible:role-allows-p "viewer" :get)))

(deftest test-role-denies-viewer-create
  (is-false (cauldron.crucible:role-allows-p "viewer" :create)))

(deftest test-role-denies-viewer-update
  (is-false (cauldron.crucible:role-allows-p "viewer" :update)))

(deftest test-role-denies-viewer-delete
  (is-false (cauldron.crucible:role-allows-p "viewer" :delete)))

(deftest test-role-denies-viewer-link
  (is-false (cauldron.crucible:role-allows-p "viewer" :link)))

(deftest test-role-denies-viewer-unlink
  (is-false (cauldron.crucible:role-allows-p "viewer" :unlink)))

(deftest test-role-allows-member-create
  (is (cauldron.crucible:role-allows-p "member" :create)))

(deftest test-role-allows-member-update
  (is (cauldron.crucible:role-allows-p "member" :update)))

(deftest test-role-allows-member-delete
  (is (cauldron.crucible:role-allows-p "member" :delete)))

(deftest test-role-allows-member-link
  (is (cauldron.crucible:role-allows-p "member" :link)))

(deftest test-role-allows-admin-create
  (is (cauldron.crucible:role-allows-p "admin" :create)))

(deftest test-role-allows-owner-delete
  (is (cauldron.crucible:role-allows-p "owner" :delete)))

(deftest test-role-allows-nil-list
  "Nil role (unauthenticated edge case) can still list/get."
  (is (cauldron.crucible:role-allows-p nil :list)))

(deftest test-role-denies-nil-create
  (is-false (cauldron.crucible:role-allows-p nil :create)))

;;; ==================================================================
;;; Build help actions tests (viewer vs member)
;;; ==================================================================

(deftest test-help-actions-viewer-omits-create
  "Viewer help actions should NOT include create/update/delete/link/unlink."
  (let ((actions (cauldron.crucible:build-help-actions "viewer" "/api/acme" "contacts" nil)))
    ;; Should have list and get
    (is (find "list" actions :key (lambda (a) (cdr (assoc "action" a :test #'string=))) :test #'string=))
    (is (find "get" actions :key (lambda (a) (cdr (assoc "action" a :test #'string=))) :test #'string=))
    ;; Should NOT have create, update, delete, link, unlink
    (is-nil (find "create" actions :key (lambda (a) (cdr (assoc "action" a :test #'string=))) :test #'string=))
    (is-nil (find "update" actions :key (lambda (a) (cdr (assoc "action" a :test #'string=))) :test #'string=))
    (is-nil (find "delete" actions :key (lambda (a) (cdr (assoc "action" a :test #'string=))) :test #'string=))
    (is-nil (find "link" actions :key (lambda (a) (cdr (assoc "action" a :test #'string=))) :test #'string=))
    (is-nil (find "unlink" actions :key (lambda (a) (cdr (assoc "action" a :test #'string=))) :test #'string=))))

(deftest test-help-actions-member-includes-crud
  "Member help actions should include create/update/delete/link/unlink."
  (let ((actions (cauldron.crucible:build-help-actions "member" "/api/acme" "contacts" nil)))
    (is (find "list" actions :key (lambda (a) (cdr (assoc "action" a :test #'string=))) :test #'string=))
    (is (find "get" actions :key (lambda (a) (cdr (assoc "action" a :test #'string=))) :test #'string=))
    (is (find "create" actions :key (lambda (a) (cdr (assoc "action" a :test #'string=))) :test #'string=))
    (is (find "update" actions :key (lambda (a) (cdr (assoc "action" a :test #'string=))) :test #'string=))
    (is (find "delete" actions :key (lambda (a) (cdr (assoc "action" a :test #'string=))) :test #'string=))
    (is (find "link" actions :key (lambda (a) (cdr (assoc "action" a :test #'string=))) :test #'string=))
    (is (find "unlink" actions :key (lambda (a) (cdr (assoc "action" a :test #'string=))) :test #'string=))))

(deftest test-help-actions-admin-includes-crud
  "Admin help actions should include all CRUD operations."
  (let ((actions (cauldron.crucible:build-help-actions "admin" "/api/acme" "contacts" nil)))
    (is (>= (length actions) 7))))

(deftest test-help-actions-viewer-count
  "Viewer should only have 2 actions: list and get."
  (let ((actions (cauldron.crucible:build-help-actions "viewer" "/api/acme" "contacts" nil)))
    (is-equal 2 (length actions))))

(deftest test-help-actions-member-count
  "Member should have 7 actions: list, get, create, update, delete, link, unlink."
  (let ((actions (cauldron.crucible:build-help-actions "member" "/api/acme" "contacts" nil)))
    (is-equal 7 (length actions))))

;;; ==================================================================
;;; Build example payload tests
;;; ==================================================================

(deftest test-build-example-payload-empty
  (let ((payload (cauldron.crucible:build-example-payload nil)))
    (is-nil payload)))

(deftest test-build-example-payload-with-fields
  "build-example-payload generates realistic examples from field metadata."
  (let* ((field1 (let ((ht (make-hash-table :test 'equal)))
                   (setf (gethash "name" ht) "email"
                         (gethash "field_type" ht) "email")
                   ht))
         (field2 (let ((ht (make-hash-table :test 'equal)))
                   (setf (gethash "name" ht) "phone"
                         (gethash "field_type" ht) "phone")
                   ht))
         (payload (cauldron.crucible:build-example-payload (list field1 field2))))
    (is-equal 2 (length payload))
    (is-equal "name@example.com" (cdr (assoc "email" payload :test #'string=)))
    (is-equal "555-0100" (cdr (assoc "phone" payload :test #'string=)))))

;;; ==================================================================
;;; Help action hrefs tests
;;; ==================================================================

(deftest test-help-actions-list-has-correct-href
  (let* ((actions (cauldron.crucible:build-help-actions "member" "/api/acme" "contacts" nil))
         (list-action (find "list" actions :key (lambda (a) (cdr (assoc "action" a :test #'string=))) :test #'string=)))
    (is-equal "GET" (cdr (assoc "method" list-action :test #'string=)))
    (is-equal "/api/acme/records/contacts" (cdr (assoc "href" list-action :test #'string=)))))

(deftest test-help-actions-get-has-template
  (let* ((actions (cauldron.crucible:build-help-actions "member" "/api/acme" "contacts" nil))
         (get-action (find "get" actions :key (lambda (a) (cdr (assoc "action" a :test #'string=))) :test #'string=)))
    (is-equal "GET" (cdr (assoc "method" get-action :test #'string=)))
    (is (search "{id}" (cdr (assoc "href_template" get-action :test #'string=))))))

(deftest test-help-actions-create-has-post-method
  (let* ((actions (cauldron.crucible:build-help-actions "member" "/api/acme" "contacts" nil))
         (create-action (find "create" actions :key (lambda (a) (cdr (assoc "action" a :test #'string=))) :test #'string=)))
    (is-equal "POST" (cdr (assoc "method" create-action :test #'string=)))))

(deftest test-help-actions-update-has-put-method
  (let* ((actions (cauldron.crucible:build-help-actions "member" "/api/acme" "contacts" nil))
         (update-action (find "update" actions :key (lambda (a) (cdr (assoc "action" a :test #'string=))) :test #'string=)))
    (is-equal "PUT" (cdr (assoc "method" update-action :test #'string=)))))

(deftest test-help-actions-delete-has-delete-method
  (let* ((actions (cauldron.crucible:build-help-actions "member" "/api/acme" "contacts" nil))
         (delete-action (find "delete" actions :key (lambda (a) (cdr (assoc "action" a :test #'string=))) :test #'string=)))
    (is-equal "DELETE" (cdr (assoc "method" delete-action :test #'string=)))))

;;; ==================================================================
;;; API base path helper test
;;; ==================================================================

(deftest test-api-base-path-helper-exists
  (is (fboundp 'cauldron.crucible:api-base-path)))

(deftest test-wrap-api-response-helper-exists
  (is (fboundp 'cauldron.crucible:wrap-api-response)))

;;; ==================================================================
;;; Discover relations (pure — no DB)
;;; ==================================================================

(deftest test-discover-relations-function-exists
  (is (fboundp 'crucible-works:discover-relations)))

;;; ==================================================================
;;; JSON error with hints
;;; ==================================================================

(deftest test-json-error-function-exists
  (is (fboundp 'cauldron.crucible:json-error)))

(deftest test-json-response-function-exists
  (is (fboundp 'cauldron.crucible:json-response)))
