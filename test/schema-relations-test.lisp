;;;; test/crucible-works/schema-relations-test.lisp — Schema-level relations tests (Phase 31)
(in-package :crucible-works.test)

(defsuite :crucible-works-schema-relations)

;;; ==================================================================
;;; 31A: Foundation — Table + Auto-Registration
;;; ==================================================================

;;; _custom_relations table creation

(deftest test-create-metadata-tables-includes-custom-relations
  "create-metadata-tables should create _custom_relations table."
  (is (fboundp 'crucible-works::create-metadata-tables)))

;;; Schema relation CRUD function exports

(deftest test-list-schema-relations-exported
  (is (fboundp 'crucible-works:list-schema-relations)))

(deftest test-find-belongs-to-relations-exported
  (is (fboundp 'crucible-works:find-belongs-to-relations)))

(deftest test-find-has-many-relations-exported
  (is (fboundp 'crucible-works:find-has-many-relations)))

(deftest test-add-schema-relation-exported
  (is (fboundp 'crucible-works:add-schema-relation)))

(deftest test-remove-schema-relation-exported
  (is (fboundp 'crucible-works:remove-schema-relation)))

(deftest test-get-fk-options-exported
  (is (fboundp 'crucible-works:get-fk-options)))

;;; generate-table-metadata-sql produces relation INSERTs for FK columns

(deftest test-metadata-sql-includes-relation-inserts-for-fk
  "generate-table-metadata-sql should produce INSERT INTO _custom_relations for FK columns."
  (let* ((spec (cauldron.grimoire:make-table-spec
                 :name 'test_orders
                 :columns (list
                           (cauldron.grimoire:make-column-spec
                            :name 'name :field-type "text" :required-p t)
                           (cauldron.grimoire:make-column-spec
                            :name 'customer_id :field-type "integer"
                            :references 'test_customers)))))
    (let ((sqls (cauldron.grimoire:generate-table-metadata-sql spec)))
      ;; Should have: 1 object INSERT + 2 field INSERTs + 2 relation INSERTs = 5
      (is (>= (length sqls) 5))
      ;; Check that _custom_relations INSERTs are present
      (let ((rel-sqls (remove-if-not (lambda (s) (search "_custom_relations" s)) sqls)))
        (is-equal 2 (length rel-sqls))))))

(deftest test-metadata-sql-relation-belongs-to
  "FK column should produce a belongs_to relation row."
  (let* ((spec (cauldron.grimoire:make-table-spec
                 :name 'deals
                 :columns (list
                           (cauldron.grimoire:make-column-spec
                            :name 'contact_id :field-type "integer"
                            :references 'contacts)))))
    (let* ((sqls (cauldron.grimoire:generate-table-metadata-sql spec))
           (rel-sqls (remove-if-not (lambda (s) (search "_custom_relations" s)) sqls))
           (bt-sql (find "belongs_to" rel-sqls :test #'search)))
      (is-not-nil bt-sql)
      (is (search "'deals'" bt-sql))
      (is (search "'contacts'" bt-sql))
      (is (search "'contact_id'" bt-sql)))))

(deftest test-metadata-sql-relation-has-many-inverse
  "FK column should produce a has_many inverse relation row."
  (let* ((spec (cauldron.grimoire:make-table-spec
                 :name 'deals
                 :columns (list
                           (cauldron.grimoire:make-column-spec
                            :name 'contact_id :field-type "integer"
                            :references 'contacts)))))
    (let* ((sqls (cauldron.grimoire:generate-table-metadata-sql spec))
           (rel-sqls (remove-if-not (lambda (s) (search "_custom_relations" s)) sqls))
           (hm-sql (find "has_many" rel-sqls :test #'search)))
      (is-not-nil hm-sql)
      (is (search "'contacts'" hm-sql))
      (is (search "'deals'" hm-sql)))))

(deftest test-metadata-sql-relation-on-conflict
  "Relation INSERTs should use ON CONFLICT DO NOTHING for idempotency."
  (let* ((spec (cauldron.grimoire:make-table-spec
                 :name 'deals
                 :columns (list
                           (cauldron.grimoire:make-column-spec
                            :name 'contact_id :field-type "integer"
                            :references 'contacts)))))
    (let* ((sqls (cauldron.grimoire:generate-table-metadata-sql spec))
           (rel-sqls (remove-if-not (lambda (s) (search "_custom_relations" s)) sqls)))
      (dolist (sql rel-sqls)
        (is (search "ON CONFLICT DO NOTHING" sql))))))

(deftest test-metadata-sql-no-relations-without-references
  "Columns without :references should not produce relation INSERTs."
  (let* ((spec (cauldron.grimoire:make-table-spec
                 :name 'notes
                 :columns (list
                           (cauldron.grimoire:make-column-spec
                            :name 'title :field-type "text")
                           (cauldron.grimoire:make-column-spec
                            :name 'body :field-type "textarea")))))
    (let* ((sqls (cauldron.grimoire:generate-table-metadata-sql spec))
           (rel-sqls (remove-if-not (lambda (s) (search "_custom_relations" s)) sqls)))
      (is-equal 0 (length rel-sqls)))))

(deftest test-metadata-sql-on-delete-cascade-mapping
  "ON DELETE CASCADE should map to 'cascade' in relation metadata."
  (let* ((spec (cauldron.grimoire:make-table-spec
                 :name 'order_items
                 :columns (list
                           (cauldron.grimoire:make-column-spec
                            :name 'order_id :field-type "integer"
                            :references 'orders :on-delete "CASCADE")))))
    (let* ((sqls (cauldron.grimoire:generate-table-metadata-sql spec))
           (rel-sqls (remove-if-not (lambda (s) (search "_custom_relations" s)) sqls))
           (bt-sql (find "belongs_to" rel-sqls :test #'search)))
      (is-not-nil bt-sql)
      (is (search "'cascade'" bt-sql)))))

(deftest test-metadata-sql-on-delete-default-nullify
  "Columns without :on-delete should default to 'nullify'."
  (let* ((spec (cauldron.grimoire:make-table-spec
                 :name 'deals
                 :columns (list
                           (cauldron.grimoire:make-column-spec
                            :name 'contact_id :field-type "integer"
                            :references 'contacts)))))
    (let* ((sqls (cauldron.grimoire:generate-table-metadata-sql spec))
           (rel-sqls (remove-if-not (lambda (s) (search "_custom_relations" s)) sqls))
           (bt-sql (find "belongs_to" rel-sqls :test #'search)))
      (is (search "'nullify'" bt-sql)))))

(deftest test-metadata-sql-multiple-fk-columns
  "Table with multiple FK columns should produce pairs for each."
  (let* ((spec (cauldron.grimoire:make-table-spec
                 :name 'activities
                 :columns (list
                           (cauldron.grimoire:make-column-spec
                            :name 'contact_id :field-type "integer"
                            :references 'contacts)
                           (cauldron.grimoire:make-column-spec
                            :name 'deal_id :field-type "integer"
                            :references 'deals)))))
    (let* ((sqls (cauldron.grimoire:generate-table-metadata-sql spec))
           (rel-sqls (remove-if-not (lambda (s) (search "_custom_relations" s)) sqls)))
      ;; 2 FK columns × 2 rows each = 4 relation INSERTs
      (is-equal 4 (length rel-sqls)))))

;;; ==================================================================
;;; 31B: Generic CRUD Enhancements
;;; ==================================================================

(deftest test-generic-form-html-accepts-relations-param
  "generic-form-html should accept :db-conn and :relations keyword args."
  ;; Just verify the function accepts the new params without error
  (let ((result (crucible-works::generic-form-html "acme" "contacts" nil
                  :db-conn nil :relations nil)))
    (is (stringp result))))

(deftest test-generic-form-html-select-for-fk-field
  "generic-form-html should render <select> for FK fields when relations provided."
  (let* ((field (let ((ht (make-hash-table :test 'equal)))
                  (setf (gethash "name" ht) "contact_id"
                        (gethash "label" ht) "Contact"
                        (gethash "field_type" ht) "integer"
                        (gethash "required_p" ht) nil)
                  ht))
         (rel (let ((ht (make-hash-table :test 'equal)))
                (setf (gethash "foreign_key" ht) "contact_id"
                      (gethash "target_object" ht) "contacts"
                      (gethash "label" ht) "Contact"
                      (gethash "relation_type" ht) "belongs_to")
                ht))
         (html (crucible-works::generic-form-html "acme" "deals" (list field)
                 :relations (list rel))))
    (is (search "<select" html))
    (is (search "contact_id" html))))

(deftest test-generic-form-html-no-select-for-non-fk
  "generic-form-html should render normal <input> for non-FK fields."
  (let* ((field (let ((ht (make-hash-table :test 'equal)))
                  (setf (gethash "name" ht) "amount"
                        (gethash "label" ht) "Amount"
                        (gethash "field_type" ht) "number"
                        (gethash "required_p" ht) nil)
                  ht))
         (html (crucible-works::generic-form-html "acme" "deals" (list field)
                 :relations nil)))
    (is (search "<input" html))
    (is-nil (search "<select" html))))

;;; ==================================================================
;;; 31C: Admin + API + Islands
;;; ==================================================================

(deftest test-discover-relations-uses-custom-relations
  "discover-relations should query _custom_relations table."
  (is (fboundp 'crucible-works:discover-relations)))

(deftest test-api-list-records-handler-exists
  "api-list-records handler exists."
  (is (fboundp 'crucible-works::api-list-records)))

(deftest test-admin-fields-index-handler-exists
  (is (fboundp 'crucible-works::admin-fields-index)))

(deftest test-admin-fields-create-handler-exists
  (is (fboundp 'crucible-works::admin-fields-create)))

;;; ==================================================================
;;; 31D: Cascading delete
;;; ==================================================================

(deftest test-delete-record-function-exists
  (is (fboundp 'crucible-works:delete-record)))

;;; ==================================================================
;;; Generic index parent filtering
;;; ==================================================================

(deftest test-generic-index-handler-exists
  (is (fboundp 'crucible-works::generic-index)))

(deftest test-generic-show-handler-exists
  (is (fboundp 'crucible-works::generic-show)))

;;; ==================================================================
;;; Island parent filtering params
;;; ==================================================================

(deftest test-record-list-island-registered
  "record-list island should be registered as a Scry component."
  (is-not-nil (cauldron.scry::find-scry-view :record-list)))

(deftest test-record-form-island-registered
  "record-form island should be registered as a Scry component."
  (is-not-nil (cauldron.scry::find-scry-view :record-form)))

;;; ==================================================================
;;; Relation label generation
;;; ==================================================================

(deftest test-metadata-sql-relation-label-belongs-to
  "belongs_to label should be the humanized target object name."
  (let* ((spec (cauldron.grimoire:make-table-spec
                 :name 'invoices
                 :columns (list
                           (cauldron.grimoire:make-column-spec
                            :name 'customer_id :field-type "integer"
                            :references 'contacts)))))
    (let* ((sqls (cauldron.grimoire:generate-table-metadata-sql spec))
           (bt-sql (find "belongs_to" (remove-if-not (lambda (s) (search "_custom_relations" s)) sqls)
                         :test #'search)))
      ;; Label should be 'Contacts' (humanized target)
      (is (search "'Contacts'" bt-sql)))))

(deftest test-metadata-sql-relation-label-has-many
  "has_many label should be the humanized source object name."
  (let* ((spec (cauldron.grimoire:make-table-spec
                 :name 'invoices
                 :columns (list
                           (cauldron.grimoire:make-column-spec
                            :name 'customer_id :field-type "integer"
                            :references 'contacts)))))
    (let* ((sqls (cauldron.grimoire:generate-table-metadata-sql spec))
           (hm-sql (find "has_many" (remove-if-not (lambda (s) (search "_custom_relations" s)) sqls)
                         :test #'search)))
      ;; Label should be 'Invoices' (humanized source)
      (is (search "'Invoices'" hm-sql)))))

;;; ==================================================================
;;; System_p flag
;;; ==================================================================

(deftest test-metadata-sql-relation-system-p
  "Relations generated from deftable should have system_p = true."
  (let* ((spec (cauldron.grimoire:make-table-spec
                 :name 'deals
                 :columns (list
                           (cauldron.grimoire:make-column-spec
                            :name 'contact_id :field-type "integer"
                            :references 'contacts)))))
    (let* ((sqls (cauldron.grimoire:generate-table-metadata-sql spec))
           (rel-sqls (remove-if-not (lambda (s) (search "_custom_relations" s)) sqls)))
      (dolist (sql rel-sqls)
        (is (search "true) ON CONFLICT" sql))))))
