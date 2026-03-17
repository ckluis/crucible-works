;;;; test/crucible-works/cli-commands-test.lisp — Tests for CLI command registration
(in-package :crucible-works.test)

(defsuite :crucible-works-cli)

(deftest test-user-create-registered
  (is-not-nil (cauldron.cli:find-command "user create")))

(deftest test-user-list-registered
  (is-not-nil (cauldron.cli:find-command "user list")))

(deftest test-company-create-registered
  (is-not-nil (cauldron.cli:find-command "company create")))

(deftest test-company-list-registered
  (is-not-nil (cauldron.cli:find-command "company list")))

(deftest test-user-create-requires-email
  ;; Missing --email should trigger required option validation
  (let ((*error-output* (make-string-output-stream))
        (*standard-output* (make-string-output-stream)))
    (let ((exit-code (cauldron.cli:dispatch-command '("user" "create" "--name" "Test" "--password" "secret"))))
      (is-equal 1 exit-code))))

(deftest test-company-create-requires-name
  (let ((*error-output* (make-string-output-stream))
        (*standard-output* (make-string-output-stream)))
    (let ((exit-code (cauldron.cli:dispatch-command '("company" "create" "--type" "crm"))))
      (is-equal 1 exit-code))))
