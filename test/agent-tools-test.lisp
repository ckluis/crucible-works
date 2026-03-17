;;;; test/crucible-works/agent-tools-test.lisp — Tool generation + RBAC tests
;;;; Phase 34C: Structs/format/execute tests moved to test/llm/
(in-package :crucible-works.test)

(defsuite :crucible-works-agent-tools)

;;; --- Generic tools ---

(deftest test-generate-generic-tools-count
  (let ((tools (crucible-works:generate-generic-tools)))
    (is-equal 6 (length tools))))

(deftest test-generate-generic-tools-names
  (let* ((tools (crucible-works:generate-generic-tools))
         (names (mapcar #'cauldron.llm:agent-tool-name tools)))
    (is (member "search_kb" names :test #'string=))
    (is (member "get_schema" names :test #'string=))
    (is (member "list_objects" names :test #'string=))
    (is (member "link_records" names :test #'string=))
    (is (member "unlink_records" names :test #'string=))
    (is (member "count_records" names :test #'string=))))

;;; --- RBAC wrapping ---

(deftest test-wrap-tools-rbac-viewer-blocks-destructive
  (let* ((delete-tool (cauldron.llm:make-agent-tool
                       :name "delete_contacts"
                       :description "Delete contact"
                       :handler (lambda (c a) (declare (ignore c a)) "deleted")
                       :destructive-p t))
         (list-tool (cauldron.llm:make-agent-tool
                     :name "list_contacts"
                     :description "List contacts"
                     :handler (lambda (c a) (declare (ignore c a)) "listed")))
         (wrapped (crucible-works:wrap-tools-with-rbac (list delete-tool list-tool) "viewer"))
         (wrapped-delete (first wrapped))
         (wrapped-list (second wrapped)))
    ;; Delete should be blocked for viewer
    (let ((result (funcall (cauldron.llm:agent-tool-handler wrapped-delete) nil nil)))
      (is (search "Permission denied" result)))
    ;; List should pass through
    (let ((result (funcall (cauldron.llm:agent-tool-handler wrapped-list) nil nil)))
      (is-equal "listed" result))))

(deftest test-wrap-tools-rbac-member-allows-all
  (let* ((create-tool (cauldron.llm:make-agent-tool
                       :name "create_contacts"
                       :description "Create contact"
                       :handler (lambda (c a) (declare (ignore c a)) "created")))
         (wrapped (crucible-works:wrap-tools-with-rbac (list create-tool) "member"))
         (wrapped-create (first wrapped)))
    (let ((result (funcall (cauldron.llm:agent-tool-handler wrapped-create) nil nil)))
      (is-equal "created" result))))
