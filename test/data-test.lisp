;;;; test/crucible-works/data-test.lisp — Tests for record CRUD and filters
(in-package :crucible-works.test)

(defsuite :crucible-works-data)

;; Filter parsing tests
(deftest test-parse-where-equals
  (let ((result (crucible-works::parse-where-clause "email=john@x.com")))
    (is (search "email" result))
    (is (search "john@x.com" result))))

(deftest test-parse-where-greater-than
  (let ((result (crucible-works::parse-where-clause "value>1000")))
    (is (search "value" result))
    (is (search ">" result))
    (is (search "1000" result))))

(deftest test-parse-where-like
  (let ((result (crucible-works::parse-where-clause "name~john")))
    (is (search "ILIKE" result))
    (is (search "john" result))))

(deftest test-parse-sort-desc
  (is-equal "created_at DESC" (crucible-works::parse-sort-clause "created_at:desc")))

(deftest test-parse-sort-default-asc
  (is-equal "name ASC" (crucible-works::parse-sort-clause "name")))

(deftest test-parse-record-ref
  (multiple-value-bind (obj id) (crucible-works::parse-record-ref "contacts:1")
    (is-equal "contacts" obj)
    (is-equal 1 id)))

(deftest test-parse-record-ref-invalid
  (signals-condition error
    (crucible-works::parse-record-ref "invalid")))

(deftest test-escape-sql-string
  (is-equal "it''s" (crucible-works::escape-sql-string "it's")))

(deftest test-numeric-string-p
  (is (crucible-works::numeric-string-p "123"))
  (is (crucible-works::numeric-string-p "12.5"))
  (is-nil (crucible-works::numeric-string-p "abc"))
  (is-nil (crucible-works::numeric-string-p "")))

;; Command registration
(deftest test-record-commands-registered
  (is-not-nil (cauldron.cli:find-command "record create"))
  (is-not-nil (cauldron.cli:find-command "record list"))
  (is-not-nil (cauldron.cli:find-command "record get"))
  (is-not-nil (cauldron.cli:find-command "record update"))
  (is-not-nil (cauldron.cli:find-command "record delete")))

(deftest test-link-commands-registered
  (is-not-nil (cauldron.cli:find-command "link"))
  (is-not-nil (cauldron.cli:find-command "unlink"))
  (is-not-nil (cauldron.cli:find-command "links")))
