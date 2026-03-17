;;;; test/crucible-works/web-deals-test.lisp — Tests for deal view rendering
(in-package :crucible-works.test)

(defsuite :crucible-works-web-deals)

;;; --- activity-type-icon ---

(deftest test-activity-type-icon-call
  (is-equal "[Call]" (crucible-works::activity-type-icon "call")))

(deftest test-activity-type-icon-email
  (is-equal "[Email]" (crucible-works::activity-type-icon "email")))

(deftest test-activity-type-icon-meeting
  (is-equal "[Meeting]" (crucible-works::activity-type-icon "meeting")))

(deftest test-activity-type-icon-unknown
  (is-equal "[Activity]" (crucible-works::activity-type-icon "unknown")))

;;; --- CSS ---

(deftest test-app-css-returns-string
  "app-css returns a non-empty CSS string."
  (let ((css (crucible-works::app-css)))
    (is-not-nil css)
    (is (stringp css))
    (is (> (length css) 100))
    ;; Check key selectors exist
    (is (search ".topbar" css))
    (is (search ".sidebar" css))
    (is (search ".data-table" css))
    (is (search ".btn-primary" css))
    (is (search ".flash" css))
    (is (search ".auth-card" css))))

;;; --- Layout rendering ---

(deftest test-auth-layout-renders-html
  "auth-layout wraps content in a full HTML document."
  (let ((html (crucible-works::auth-layout "Test Page" "<p>Hello</p>")))
    (is-not-nil html)
    (is (stringp html))
    (is (search "<!DOCTYPE html>" html))
    (is (search "Test Page" html))
    (is (search "<p>Hello</p>" html))
    (is (search "<style>" html))))

(deftest test-app-layout-renders-html
  "app-layout wraps content with topbar and main area."
  (let ((conn (cauldron.crucible:make-conn :path "/dashboard")))
    ;; Set current user
    (let ((user (make-hash-table :test 'equal)))
      (setf (gethash "name" user) "Alice")
      (cauldron.crucible:conn-put-assign conn :current-user user))
    (let ((html (crucible-works::app-layout conn "Dashboard" "<p>Content</p>")))
      (is-not-nil html)
      (is (stringp html))
      (is (search "<!DOCTYPE html>" html))
      (is (search "Dashboard" html))
      (is (search "Alice" html))
      (is (search "Logout" html))
      (is (search "<p>Content</p>" html)))))

(deftest test-app-layout-with-company-shows-sidebar
  "app-layout shows sidebar when company context present."
  (let ((conn (cauldron.crucible:make-conn :path "/app/acme/contacts")))
    (let ((user (make-hash-table :test 'equal))
          (company (make-hash-table :test 'equal)))
      (setf (gethash "name" user) "Alice")
      (setf (gethash "name" company) "Acme Corp")
      (setf (gethash "slug" company) "acme")
      (cauldron.crucible:conn-put-assign conn :current-user user)
      (cauldron.crucible:conn-put-assign conn :current-company company))
    (let ((html (crucible-works::app-layout conn "Contacts" "<p>Table</p>")))
      (is (search "sidebar" html))
      (is (search "Contacts" html))
      (is (search "Deals" html))
      (is (search "Activities" html))
      (is (search "Acme Corp" html))
      (is (search "/app/acme/contacts" html)))))

;;; --- companies-for-user helper signature ---

(deftest test-root-redirect
  "root-redirect redirects to /login."
  (let* ((conn (cauldron.crucible:make-conn :path "/"))
         (result (crucible-works::root-redirect conn)))
    (is-equal 302 (cauldron.crucible:conn-status result))
    (is-equal "/login"
              (cdr (assoc "Location" (cauldron.crucible:conn-resp-headers result)
                          :test #'string=)))))
