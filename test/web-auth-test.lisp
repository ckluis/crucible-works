;;;; test/crucible-works/web-auth-test.lisp — Tests for auth handlers
(in-package :crucible-works.test)

(defsuite :crucible-works-web-auth)

;;; Helper to create a conn with session support

(defun make-auth-test-conn (&key (method :get) (path "/") params body)
  "Create a conn with session initialized for auth testing."
  (let ((cauldron.crucible:*session-secret* "test-secret-key-for-web")
        (cauldron.crucible:*session-store* (make-hash-table :test 'equal)))
    (let* ((conn (cauldron.crucible:make-conn :method method :path path
                                              :params (or params '())))
           (conn (if body
                     (progn (setf (cauldron.crucible:conn-body conn) body) conn)
                     conn))
           (conn (cauldron.crucible:plug-parse-cookies conn))
           (conn (cauldron.crucible:plug-session conn)))
      conn)))

;;; --- login-page ---

(deftest test-login-page-renders-form
  "login-page renders HTML with login form."
  (let ((cauldron.crucible:*session-secret* "test-secret-key-for-web")
        (cauldron.crucible:*session-store* (make-hash-table :test 'equal)))
    (let* ((conn (cauldron.crucible:make-conn :method :get :path "/login"))
           (conn (cauldron.crucible:plug-parse-cookies conn))
           (conn (cauldron.crucible:plug-session conn))
           (conn (cauldron.crucible:plug-csrf conn))
           (result (crucible-works::login-page conn))
           (body (cauldron.crucible:conn-resp-body result)))
      (is-not-nil body)
      (is (stringp body))
      (is (search "Log In" body))
      (is (search "email" body))
      (is (search "password" body))
      (is (search "/login" body))
      (is (search "/signup" body)))))

;;; --- signup-page ---

(deftest test-signup-page-renders-form
  "signup-page renders HTML with signup form."
  (let ((cauldron.crucible:*session-secret* "test-secret-key-for-web")
        (cauldron.crucible:*session-store* (make-hash-table :test 'equal)))
    (let* ((conn (cauldron.crucible:make-conn :method :get :path "/signup"))
           (conn (cauldron.crucible:plug-parse-cookies conn))
           (conn (cauldron.crucible:plug-session conn))
           (conn (cauldron.crucible:plug-csrf conn))
           (result (crucible-works::signup-page conn))
           (body (cauldron.crucible:conn-resp-body result)))
      (is-not-nil body)
      (is (stringp body))
      (is (search "Sign Up" body))
      (is (search "name" body))
      (is (search "email" body))
      (is (search "password" body))
      (is (search "password_confirm" body))
      (is (search "/signup" body))
      (is (search "/login" body)))))

;;; --- logout-handler ---

(deftest test-logout-handler-redirects
  "logout-handler redirects to /login."
  (let ((cauldron.crucible:*session-secret* "test-secret-key-for-web")
        (cauldron.crucible:*session-store* (make-hash-table :test 'equal)))
    (let* ((conn (cauldron.crucible:make-conn :method :get :path "/logout"))
           (conn (cauldron.crucible:plug-parse-cookies conn))
           (conn (cauldron.crucible:plug-session conn))
           ;; Login a user first
           (user-data (make-hash-table :test 'equal)))
      (setf (gethash "id" user-data) 1)
      (cauldron.crucible:login conn user-data)
      ;; Now logout
      (let ((result (crucible-works::logout-handler conn)))
        (is-equal 302 (cauldron.crucible:conn-status result))
        (is-equal "/login"
                  (cdr (assoc "Location" (cauldron.crucible:conn-resp-headers result)
                              :test #'string=)))
        ;; User should be cleared from session
        (is-nil (cauldron.crucible:current-user conn))))))

;;; --- redirect helper ---

(deftest test-redirect-default-302
  (let* ((conn (cauldron.crucible:make-conn))
         (result (crucible-works::redirect conn "/foo")))
    (is-equal 302 (cauldron.crucible:conn-status result))
    (is-equal "/foo"
              (cdr (assoc "Location" (cauldron.crucible:conn-resp-headers result)
                          :test #'string=)))))

;;; --- login-submit validation ---

(deftest test-login-submit-redirects-without-credentials
  "login-submit redirects to /login when email/password missing."
  (let ((cauldron.crucible:*session-secret* "test-secret-key-for-web")
        (cauldron.crucible:*session-store* (make-hash-table :test 'equal)))
    (let* ((conn (cauldron.crucible:make-conn :method :post :path "/login"
                                              :body '()))
           (conn (cauldron.crucible:plug-parse-cookies conn))
           (conn (cauldron.crucible:plug-session conn))
           (result (crucible-works::login-submit conn)))
      (is-equal 302 (cauldron.crucible:conn-status result))
      (is-equal "/login"
                (cdr (assoc "Location" (cauldron.crucible:conn-resp-headers result)
                            :test #'string=))))))

;;; --- signup-submit validation ---

(deftest test-signup-submit-rejects-short-password
  "signup-submit rejects passwords shorter than 8 characters."
  (let ((cauldron.crucible:*session-secret* "test-secret-key-for-web")
        (cauldron.crucible:*session-store* (make-hash-table :test 'equal)))
    (let* ((conn (cauldron.crucible:make-conn :method :post :path "/signup"
                                              :body '(("name" . "Test")
                                                      ("email" . "test@test.com")
                                                      ("password" . "short")
                                                      ("password_confirm" . "short"))))
           (conn (cauldron.crucible:plug-parse-cookies conn))
           (conn (cauldron.crucible:plug-session conn))
           (result (crucible-works::signup-submit conn)))
      (is-equal 302 (cauldron.crucible:conn-status result))
      (is-equal "/signup"
                (cdr (assoc "Location" (cauldron.crucible:conn-resp-headers result)
                            :test #'string=))))))

(deftest test-signup-submit-rejects-mismatched-passwords
  "signup-submit rejects when passwords don't match."
  (let ((cauldron.crucible:*session-secret* "test-secret-key-for-web")
        (cauldron.crucible:*session-store* (make-hash-table :test 'equal)))
    (let* ((conn (cauldron.crucible:make-conn :method :post :path "/signup"
                                              :body '(("name" . "Test")
                                                      ("email" . "test@test.com")
                                                      ("password" . "longpassword")
                                                      ("password_confirm" . "different"))))
           (conn (cauldron.crucible:plug-parse-cookies conn))
           (conn (cauldron.crucible:plug-session conn))
           (result (crucible-works::signup-submit conn)))
      (is-equal 302 (cauldron.crucible:conn-status result))
      (is-equal "/signup"
                (cdr (assoc "Location" (cauldron.crucible:conn-resp-headers result)
                            :test #'string=))))))
