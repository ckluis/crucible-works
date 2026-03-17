;;;; test/crucible-works/agent-web-test.lisp — Web chat agent tests
;;;; Phase 32D
(in-package :crucible-works.test)

(defsuite :crucible-works-agent-web)

;;; --- Handler existence ---

(deftest test-chat-page-handler-exists
  (is (fboundp 'crucible-works::chat-page)))

;;; --- Scry registration ---

(deftest test-agent-chat-scry-registered
  (is-not-nil (cauldron.scry::find-scry-view :agent-chat)))

;;; --- Router ---

(deftest test-chat-route-exists
  (let ((router crucible-works:*app-router*))
    (when router
      (is-not-nil (cauldron.crucible:match-route router :get "/app/test-co/chat")))))

;;; --- Background agent ---

(deftest test-run-tenant-agent-async-exists
  (is (fboundp 'crucible-works:run-tenant-agent-async)))

;;; --- RBAC integration ---

(deftest test-wrap-tools-rbac-viewer-blocks-delete
  (let* ((delete-tool (cauldron.llm:make-agent-tool
                       :name "delete_contacts"
                       :description "Delete"
                       :handler (lambda (c a) (declare (ignore c a)) "deleted")
                       :destructive-p t))
         (wrapped (crucible-works:wrap-tools-with-rbac (list delete-tool) "viewer"))
         (result (funcall (cauldron.llm:agent-tool-handler (first wrapped)) nil nil)))
    (is (search "Permission denied" result))))
