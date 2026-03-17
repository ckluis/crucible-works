(in-package :crucible-works.test)

(defsuite :crucible-works-custom-objects)

(deftest test-field-type-to-pg-text
  (is-equal "TEXT" (crucible-works::field-type-to-pg "text")))

(deftest test-field-type-to-pg-number
  (is-equal "NUMERIC" (crucible-works::field-type-to-pg "number")))

(deftest test-field-type-to-pg-boolean
  (is-equal "BOOLEAN" (crucible-works::field-type-to-pg "boolean")))

(deftest test-field-type-to-pg-unknown-defaults-to-text
  (is-equal "TEXT" (crucible-works::field-type-to-pg "unknown")))

(deftest test-generate-create-table-ddl
  (let ((ddl (crucible-works::generate-create-table-ddl "tickets"
               '((:name "subject" :field-type "text" :required-p t)
                 (:name "priority" :field-type "enum")))))
    (is (search "CREATE TABLE tickets" ddl))
    (is (search "subject TEXT NOT NULL" ddl))
    (is (search "priority TEXT" ddl))
    (is (search "id SERIAL PRIMARY KEY" ddl))))

(deftest test-generate-add-column-ddl
  (let ((ddl (crucible-works::generate-add-column-ddl "tickets" "status" "enum" :default-value "open")))
    (is (search "ALTER TABLE tickets" ddl))
    (is (search "status TEXT" ddl))
    (is (search "DEFAULT 'open'" ddl))))

(deftest test-object-commands-registered
  (is-not-nil (cauldron.cli:find-command "object create"))
  (is-not-nil (cauldron.cli:find-command "object list"))
  (is-not-nil (cauldron.cli:find-command "field add"))
  (is-not-nil (cauldron.cli:find-command "field list")))
