;;;; test/crucible-works/validation-test.lisp — Input validation tests
(in-package :crucible-works.test)

(defsuite :crucible-works-validation)

;;; --- Date format validation ---

(deftest test-valid-date-format
  (is (crucible-works::valid-date-format-p "2026-03-15"))
  (is (crucible-works::valid-date-format-p "2000-01-01")))

(deftest test-invalid-date-format
  (is-false (crucible-works::valid-date-format-p "2026/03/15"))
  (is-false (crucible-works::valid-date-format-p "03-15-2026"))
  (is-false (crucible-works::valid-date-format-p "2026-3-15"))
  (is-false (crucible-works::valid-date-format-p "not-a-date")))

;;; --- Field type validation ---

(deftest test-validate-email-valid
  (is-nil (crucible-works::validate-field-type "email" "email" "user@example.com")))

(deftest test-validate-email-invalid
  (is-not-nil (crucible-works::validate-field-type "email" "email" "not-an-email")))

(deftest test-validate-url-valid
  (is-nil (crucible-works::validate-field-type "url" "url" "https://example.com")))

(deftest test-validate-url-invalid
  (is-not-nil (crucible-works::validate-field-type "url" "url" "not-a-url")))

(deftest test-validate-integer-valid
  (is-nil (crucible-works::validate-field-type "count" "integer" "42")))

(deftest test-validate-integer-invalid
  (is-not-nil (crucible-works::validate-field-type "count" "integer" "3.14")))

(deftest test-validate-number-valid
  (is-nil (crucible-works::validate-field-type "price" "number" "99.99")))

(deftest test-validate-number-invalid
  (is-not-nil (crucible-works::validate-field-type "price" "number" "abc")))

(deftest test-validate-boolean-valid
  (is-nil (crucible-works::validate-field-type "active" "boolean" "true"))
  (is-nil (crucible-works::validate-field-type "active" "boolean" "false"))
  (is-nil (crucible-works::validate-field-type "active" "boolean" "1"))
  (is-nil (crucible-works::validate-field-type "active" "boolean" "0")))

(deftest test-validate-boolean-invalid
  (is-not-nil (crucible-works::validate-field-type "active" "boolean" "maybe")))

(deftest test-validate-text-any-value
  (is-nil (crucible-works::validate-field-type "name" "text" "anything goes")))

;;; --- Validation result ---

(deftest test-validation-result-valid
  (let ((r (crucible-works::make-validation-result :valid-p t :errors nil)))
    (is (crucible-works:validation-result-valid-p r))
    (is-nil (crucible-works:validation-result-errors r))))

(deftest test-validation-result-with-errors
  (let ((r (crucible-works::make-validation-result
            :valid-p nil
            :errors (list (crucible-works::validation-error "email" "Required")))))
    (is-false (crucible-works:validation-result-valid-p r))
    (is-equal 1 (length (crucible-works:validation-result-errors r)))))

(deftest test-field-error-found
  (let ((r (crucible-works::make-validation-result
            :valid-p nil
            :errors (list (crucible-works::validation-error "email" "Required")
                          (crucible-works::validation-error "name" "Too short")))))
    (is-equal "Required" (crucible-works:field-error r "email"))
    (is-equal "Too short" (crucible-works:field-error r "name"))))

(deftest test-field-error-not-found
  (let ((r (crucible-works::make-validation-result
            :valid-p t :errors nil)))
    (is-nil (crucible-works:field-error r "anything"))))
