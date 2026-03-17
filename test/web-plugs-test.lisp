;;;; test/crucible-works/web-plugs-test.lisp — Tests for web plugs
(in-package :crucible-works.test)

(defsuite :crucible-works-web-plugs)

;;; --- plug-html-content-type ---

(deftest test-plug-html-content-type-sets-header
  "plug-html-content-type sets Content-Type to text/html."
  (let ((conn (cauldron.crucible:make-conn)))
    (setf conn (cauldron.crucible:plug-html-content-type conn))
    (let ((ct (cdr (assoc "Content-Type" (cauldron.crucible:conn-resp-headers conn)
                          :test #'string=))))
      (is-not-nil ct)
      (is (search "text/html" ct)))))

;;; --- plug-company-context ---

(deftest test-plug-company-context-halts-without-slug
  "plug-company-context halts 404 when no slug param."
  (let ((conn (cauldron.crucible:make-conn)))
    ;; No params set
    (cauldron.crucible:conn-put-assign conn :db-conn :fake-conn)
    (cauldron.crucible:conn-put-assign conn :current-user
      (let ((h (make-hash-table :test 'equal)))
        (setf (gethash "id" h) 1)
        h))
    (let ((result (crucible-works::plug-company-context conn)))
      (is-true (cauldron.crucible:conn-halted-p result))
      (is-equal 404 (cauldron.crucible:conn-status result)))))

(deftest test-plug-company-context-halts-without-user
  "plug-company-context halts 401 when no current-user."
  (let ((conn (cauldron.crucible:make-conn :params '(("slug" . "acme")))))
    (cauldron.crucible:conn-put-assign conn :db-conn :fake-conn)
    ;; No :current-user assign
    (let ((result (crucible-works::plug-company-context conn)))
      (is-true (cauldron.crucible:conn-halted-p result))
      (is-equal 401 (cauldron.crucible:conn-status result)))))

;;; --- cleanup-db-conn ---

(deftest test-cleanup-db-conn-handles-nil
  "cleanup-db-conn handles nil db-conn gracefully."
  (let ((conn (cauldron.crucible:make-conn)))
    ;; No :db-conn set — should not error
    (let ((result (crucible-works::cleanup-db-conn conn)))
      (is-not-nil result))))

;;; --- redirect ---

(deftest test-redirect-sets-location
  (let* ((conn (cauldron.crucible:make-conn))
         (result (crucible-works::redirect conn "/dashboard")))
    (is-equal 302 (cauldron.crucible:conn-status result))
    (is-equal "/dashboard"
              (cdr (assoc "Location" (cauldron.crucible:conn-resp-headers result)
                          :test #'string=)))))

(deftest test-redirect-custom-status
  (let* ((conn (cauldron.crucible:make-conn))
         (result (crucible-works::redirect conn "/login" :status 301)))
    (is-equal 301 (cauldron.crucible:conn-status result))))
