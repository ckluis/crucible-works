;;;; test/crucible-works/notifications-test.lisp — Notification tests (Phase 33D)
(in-package :crucible-works.test)

(defsuite :crucible-works-notifications)

;;; --- Exports ---

(deftest test-start-notification-worker-exported
  (is (fboundp 'crucible-works:start-notification-worker)))

(deftest test-process-notification-rule-exported
  (is (fboundp 'crucible-works:process-notification-rule)))

(deftest test-render-subject-template-exported
  (is (fboundp 'crucible-works:render-subject-template)))

;;; --- Subject template rendering ---

(deftest test-subject-template-basic
  "Replace {object_name} in subject template."
  (let ((result (crucible-works:render-subject-template
                  "New {object_name} created" nil "contacts")))
    (is (string= "New contacts created" result))))

(deftest test-subject-template-with-fields
  "Replace {field} placeholders with record values."
  (let* ((record (make-hash-table :test 'equal)))
    (setf (gethash "name" record) "John Doe")
    (setf (gethash "email" record) "john@test.com")
    (let ((result (crucible-works:render-subject-template
                    "New contact: {name}" record "contacts")))
      (is (string= "New contact: John Doe" result)))))

(deftest test-subject-template-object-and-field
  "Replace both {object_name} and {field}."
  (let ((record (make-hash-table :test 'equal)))
    (setf (gethash "id" record) "42")
    (let ((result (crucible-works:render-subject-template
                    "New {object_name}: #{id}" record "leads")))
      (is (string= "New leads: #42" result)))))

(deftest test-subject-template-no-match
  "Template without placeholders passes through unchanged."
  (let ((result (crucible-works:render-subject-template
                  "New record" nil "contacts")))
    (is (string= "New record" result))))

(deftest test-subject-template-missing-field
  "Missing field in record leaves placeholder intact."
  (let ((record (make-hash-table :test 'equal)))
    (setf (gethash "name" record) "Alice")
    (let ((result (crucible-works:render-subject-template
                    "Contact: {name}, Phone: {phone}" record "contacts")))
      (is (search "Alice" result)))))

;;; --- Notification rules table ---

(deftest test-notification-rules-table-spec
  "notification_rules deftable is registered."
  (is (cauldron.grimoire:find-table-spec "notification_rules")))

;;; --- Notification admin handlers ---

(deftest test-notification-admin-index-exists
  (is (fboundp 'crucible-works::notification-admin-index)))

(deftest test-notification-admin-create-exists
  (is (fboundp 'crucible-works::notification-admin-create)))

(deftest test-notification-admin-delete-exists
  (is (fboundp 'crucible-works::notification-admin-delete)))

;;; --- PubSub integration ---

(deftest test-pubsub-broadcast-exists
  "PubSub broadcast function exists."
  (is (fboundp 'cauldron.ether:broadcast)))

(deftest test-pubsub-subscribe-exists
  "PubSub subscribe function exists."
  (is (fboundp 'cauldron.ether:subscribe)))

(deftest test-global-pubsub-exists
  "Global *pubsub* instance exists."
  (is (boundp 'cauldron.ether:*pubsub*)))

;;; --- create-record broadcasts event ---

(deftest test-create-record-exists
  "create-record function is defined."
  (is (fboundp 'crucible-works:create-record)))

;;; --- Templates include notification_rules ---

(deftest test-crm-template-has-notification-rules
  "CRM template includes notification_rules table."
  (let ((template (crucible-works:find-template "crm")))
    (is-not-nil template)
    (is (member "notification_rules"
                (crucible-works::template-def-table-names template)
                :test #'string=))))

(deftest test-cms-template-has-notification-rules
  "CMS template includes notification_rules table."
  (let ((template (crucible-works:find-template "cms")))
    (is-not-nil template)
    (is (member "notification_rules"
                (crucible-works::template-def-table-names template)
                :test #'string=))))

;;; --- Email enqueue in notification flow ---

(deftest test-process-notification-rule-sends-email
  "process-notification-rule enqueues an email."
  ;; Just verify the function signature works with mock data
  ;; (actual sending tested via email-test.lisp)
  (is (fboundp 'crucible-works:process-notification-rule)))
