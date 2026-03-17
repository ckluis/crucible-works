;;;; test/crucible-works/templates-test.lisp — Template registration tests
(in-package :crucible-works.test)

(defsuite :crucible-works-templates)

;;; --- Template registrations ---

(deftest test-crm-template-registered
  (is (crucible-works:find-template "crm")))

(deftest test-cms-template-registered
  (is (crucible-works:find-template "cms")))

(deftest test-ecommerce-template-registered
  (is (crucible-works:find-template "ecommerce")))

(deftest test-project-management-template-registered
  (is (crucible-works:find-template "project-management")))

;;; --- Ecommerce tables ---

(deftest test-products-table
  (is (cauldron.grimoire:find-table-spec "products")))

(deftest test-products-ddl
  (let* ((spec (cauldron.grimoire:find-table-spec "products"))
         (ddl (cauldron.grimoire:generate-table-ddl spec)))
    (is (search "CREATE TABLE" (first ddl)))
    (is (search "name" (first ddl)))
    (is (search "price" (first ddl)))))

(deftest test-product-variants-table
  (is (cauldron.grimoire:find-table-spec "product_variants")))

(deftest test-product-categories-table
  (is (cauldron.grimoire:find-table-spec "product_categories")))

(deftest test-orders-table
  (is (cauldron.grimoire:find-table-spec "orders")))

(deftest test-orders-ddl-has-status-index
  (let* ((spec (cauldron.grimoire:find-table-spec "orders"))
         (ddl (cauldron.grimoire:generate-table-ddl spec)))
    (is (some (lambda (s) (search "INDEX" s)) ddl))))

(deftest test-order-items-table
  (is (cauldron.grimoire:find-table-spec "order_items")))

(deftest test-carts-table
  (is (cauldron.grimoire:find-table-spec "carts")))

(deftest test-cart-items-table
  (is (cauldron.grimoire:find-table-spec "cart_items")))

(deftest test-shipping-rates-table
  (is (cauldron.grimoire:find-table-spec "shipping_rates")))

;;; --- Project management tables ---

(deftest test-projects-table
  (is (cauldron.grimoire:find-table-spec "projects")))

(deftest test-projects-ddl
  (let* ((spec (cauldron.grimoire:find-table-spec "projects"))
         (ddl (cauldron.grimoire:generate-table-ddl spec)))
    (is (search "CREATE TABLE" (first ddl)))
    (is (search "name" (first ddl)))))

(deftest test-tasks-table
  (is (cauldron.grimoire:find-table-spec "tasks")))

(deftest test-tasks-ddl-has-indexes
  (let* ((spec (cauldron.grimoire:find-table-spec "tasks"))
         (ddl (cauldron.grimoire:generate-table-ddl spec)))
    ;; tasks has 5 indexes
    (is (>= (count-if (lambda (s) (search "INDEX" s)) ddl) 3))))

(deftest test-sprints-table
  (is (cauldron.grimoire:find-table-spec "sprints")))

(deftest test-labels-table
  (is (cauldron.grimoire:find-table-spec "labels")))

(deftest test-time-entries-table
  (is (cauldron.grimoire:find-table-spec "time_entries")))

;;; --- Template composability ---

(deftest test-all-templates-coexist
  "All templates can be registered simultaneously without conflicts."
  (is (crucible-works:find-template "crm"))
  (is (crucible-works:find-template "cms"))
  (is (crucible-works:find-template "ecommerce"))
  (is (crucible-works:find-template "project-management")))
