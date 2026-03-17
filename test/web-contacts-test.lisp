;;;; test/crucible-works/web-contacts-test.lisp — Tests for contact view rendering
(in-package :crucible-works.test)

(defsuite :crucible-works-web-contacts)

;;; --- contact-form-html ---

(deftest test-contact-form-html-new
  "contact-form-html renders a new contact form."
  (let ((html (crucible-works::contact-form-html "acme")))
    (is-not-nil html)
    (is (stringp html))
    (is (search "first_name" html))
    (is (search "last_name" html))
    (is (search "email" html))
    (is (search "phone" html))
    (is (search "company_name" html))
    (is (search "/app/acme/contacts" html))))

(deftest test-contact-form-html-edit
  "contact-form-html renders a pre-filled edit form."
  (let ((record (make-hash-table :test 'equal)))
    (setf (gethash "first_name" record) "Alice")
    (setf (gethash "last_name" record) "Smith")
    (setf (gethash "email" record) "alice@example.com")
    (let ((html (crucible-works::contact-form-html "acme"
                  :record record
                  :action "/app/acme/contacts/42")))
      (is (search "Alice" html))
      (is (search "Smith" html))
      (is (search "alice@example.com" html))
      (is (search "/app/acme/contacts/42" html)))))

;;; --- record-field ---

(deftest test-record-field-returns-value
  (let ((record (make-hash-table :test 'equal)))
    (setf (gethash "name" record) "Alice")
    (is-equal "Alice" (crucible-works::record-field record "name"))))

(deftest test-record-field-returns-default
  (let ((record (make-hash-table :test 'equal)))
    (is-equal "default" (crucible-works::record-field record "missing" "default"))))

(deftest test-record-field-nil-record
  (is-equal "fallback" (crucible-works::record-field nil "name" "fallback")))

;;; --- get-body-field ---

(deftest test-get-body-field-returns-value
  (let ((conn (cauldron.crucible:make-conn :body '(("name" . "Alice") ("email" . "a@b.com")))))
    (is-equal "Alice" (crucible-works::get-body-field conn "name"))
    (is-equal "a@b.com" (crucible-works::get-body-field conn "email"))))

(deftest test-get-body-field-nil-for-missing
  (let ((conn (cauldron.crucible:make-conn :body '(("name" . "Alice")))))
    (is-nil (crucible-works::get-body-field conn "missing"))))

(deftest test-get-body-field-nil-body
  (let ((conn (cauldron.crucible:make-conn)))
    (is-nil (crucible-works::get-body-field conn "anything"))))
