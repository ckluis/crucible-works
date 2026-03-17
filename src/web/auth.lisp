;;;; web/auth.lisp — Authentication handlers (login, signup, logout)
(in-package :crucible-works)

(defun redirect (conn location &key (status 302))
  "Set redirect response on conn."
  (cauldron.crucible:conn-put-status conn status)
  (cauldron.crucible:conn-put-resp-header conn "Location" location)
  (cauldron.crucible:conn-put-resp-body conn "")
  conn)

(defun login-page (conn)
  "GET /login — render login form."
  (let ((body (auth-layout "Log In"
                (cauldron.alembic:html
                  (flash-html conn)
                  (:form :action "/login" :method "POST"
                    (cauldron.alembic:csrf-hidden-field)
                    (cauldron.alembic:text-input "email"
                       :label "Email" :type "email"
                       :placeholder "you@example.com" :required t)
                    (cauldron.alembic:text-input "password"
                       :label "Password" :type "password"
                       :placeholder "Password" :required t)
                    (cauldron.alembic:submit-button :label "Log In" :class "btn btn-primary"))
                  (:p :class "auth-link"
                    (:a :href "/forgot-password" "Forgot your password?"))
                  (:p :class "auth-link"
                    "Don't have an account? "
                    (:a :href "/signup" "Sign up"))))))
    (cauldron.crucible:conn-put-resp-body conn body)
    conn))

(defun login-submit (conn)
  "POST /login — validate credentials and log in."
  (let* ((body (cauldron.crucible:conn-body conn))
         (email (cdr (assoc "email" body :test #'string=)))
         (password (cdr (assoc "password" body :test #'string=))))
    (unless (and email password)
      (cauldron.crucible:put-flash conn :error "Email and password are required.")
      (return-from login-submit (redirect conn "/login")))
    (cauldron.db:with-pool-connection (db-conn *pool*)
      (let ((user (find-user-by-email db-conn email)))
        (if (and user (cauldron.crucible:verify-password
                       password (gethash "password_hash" user)))
            (progn
              (let ((session-data (make-hash-table :test 'equal)))
                (setf (gethash "id" session-data) (gethash "id" user))
                (setf (gethash "email" session-data) (gethash "email" user))
                (setf (gethash "name" session-data) (gethash "name" user))
                (cauldron.crucible:login conn session-data))
              (cauldron.crucible:put-flash conn :success "Welcome back!")
              (redirect conn "/dashboard"))
            (progn
              (cauldron.crucible:put-flash conn :error "Invalid email or password.")
              (redirect conn "/login")))))))

(defun signup-page (conn)
  "GET /signup — render signup form."
  (let ((body (auth-layout "Sign Up"
                (cauldron.alembic:html
                  (flash-html conn)
                  (:form :action "/signup" :method "POST"
                    (cauldron.alembic:csrf-hidden-field)
                    (cauldron.alembic:text-input "name"
                       :label "Name" :placeholder "Your name" :required t)
                    (cauldron.alembic:text-input "email"
                       :label "Email" :type "email"
                       :placeholder "you@example.com" :required t)
                    (cauldron.alembic:text-input "password"
                       :label "Password" :type "password"
                       :placeholder "Password" :required t)
                    (cauldron.alembic:text-input "password_confirm"
                       :label "Confirm Password" :type "password"
                       :placeholder "Confirm password" :required t)
                    (cauldron.alembic:submit-button :label "Sign Up" :class "btn btn-primary"))
                  (:p :class "auth-link"
                    "Already have an account? "
                    (:a :href "/login" "Log in"))))))
    (cauldron.crucible:conn-put-resp-body conn body)
    conn))

(defun signup-submit (conn)
  "POST /signup — create account and log in."
  (let* ((body (cauldron.crucible:conn-body conn))
         (name (cdr (assoc "name" body :test #'string=)))
         (email (cdr (assoc "email" body :test #'string=)))
         (password (cdr (assoc "password" body :test #'string=)))
         (confirm (cdr (assoc "password_confirm" body :test #'string=))))
    (unless (and name email password confirm)
      (cauldron.crucible:put-flash conn :error "All fields are required.")
      (return-from signup-submit (redirect conn "/signup")))
    (unless (string= password confirm)
      (cauldron.crucible:put-flash conn :error "Passwords do not match.")
      (return-from signup-submit (redirect conn "/signup")))
    (when (< (length password) 8)
      (cauldron.crucible:put-flash conn :error "Password must be at least 8 characters.")
      (return-from signup-submit (redirect conn "/signup")))
    (cauldron.db:with-pool-connection (db-conn *pool*)
      (let ((existing (find-user-by-email db-conn email)))
        (when existing
          (cauldron.crucible:put-flash conn :error "An account with that email already exists.")
          (return-from signup-submit (redirect conn "/signup"))))
      (let ((user (create-user db-conn :email email :name name :password password)))
        ;; Send email verification
        (let* ((verify-token (create-email-verification db-conn (gethash "id" user)))
               (verify-url (format nil "~A/verify-email?token=~A"
                                   (config :app-url) verify-token))
               (html (render-email "email-verification"
                       :data (list (cons :verify-url verify-url)
                                   (cons :user-name name)))))
          (enqueue-email (make-email-message
                          :to email
                          :from (config :from-email)
                          :subject "Verify Your Email"
                          :body-html html)))
        ;; Check for invitation token
        (let* ((params (cauldron.crucible:conn-query-params conn))
               (inv-token (cdr (assoc "invitation_token" params :test #'string=))))
          (when inv-token
            (let ((invitation (find-valid-invitation db-conn inv-token)))
              (when invitation
                (ignore-errors
                  (accept-invitation db-conn
                                     (gethash "id" invitation)
                                     (gethash "id" user)))))))
        (let ((session-data (make-hash-table :test 'equal)))
          (setf (gethash "id" session-data) (gethash "id" user))
          (setf (gethash "email" session-data) (gethash "email" user))
          (setf (gethash "name" session-data) (gethash "name" user))
          (cauldron.crucible:login conn session-data))
        (cauldron.crucible:put-flash conn :success
          "Account created! Check your email to verify your address.")
        (redirect conn "/dashboard")))))

(defun logout-handler (conn)
  "GET /logout — log out and redirect to login."
  (cauldron.crucible:logout conn)
  (cauldron.crucible:put-flash conn :info "You have been logged out.")
  (redirect conn "/login"))

;;; --- Password Reset (Phase 36A) ---

(defun forgot-password-page (conn)
  "GET /forgot-password — render email input form."
  (let ((body (auth-layout "Forgot Password"
                (cauldron.alembic:html
                  (flash-html conn)
                  (:form :action "/forgot-password" :method "POST"
                    (cauldron.alembic:csrf-hidden-field)
                    (:p :style "color:#666;margin-bottom:16px"
                      "Enter your email and we'll send you a link to reset your password.")
                    (cauldron.alembic:text-input "email"
                       :label "Email" :type "email"
                       :placeholder "you@example.com" :required t)
                    (cauldron.alembic:submit-button :label "Send Reset Link" :class "btn btn-primary"))
                  (:p :class "auth-link"
                    (:a :href "/login" "Back to login"))))))
    (cauldron.crucible:conn-put-resp-body conn body)
    conn))

(defun forgot-password-submit (conn)
  "POST /forgot-password — look up user, create token, enqueue email.
Always shows success to prevent email enumeration."
  (let* ((body (cauldron.crucible:conn-body conn))
         (email (cdr (assoc "email" body :test #'string=))))
    (unless email
      (cauldron.crucible:put-flash conn :error "Email is required.")
      (return-from forgot-password-submit (redirect conn "/forgot-password")))
    (cauldron.db:with-pool-connection (db-conn *pool*)
      (let ((user (find-user-by-email db-conn email)))
        (when user
          (let* ((token (create-password-reset-token db-conn (gethash "id" user)))
                 (reset-url (format nil "~A/reset-password?token=~A"
                                    (config :app-url) token))
                 (html (render-email "password-reset"
                         :data (list (cons :reset-url reset-url)
                                     (cons :user-name (gethash "name" user))))))
            (enqueue-email (make-email-message
                            :to email
                            :from (config :from-email)
                            :subject "Reset Your Password"
                            :body-html html))))))
    ;; Always show success (no email enumeration)
    (cauldron.crucible:put-flash conn :success
      "If an account exists with that email, we've sent a password reset link.")
    (redirect conn "/forgot-password")))

(defun reset-password-page (conn)
  "GET /reset-password?token=X — validate token, render new-password form."
  (let* ((params (cauldron.crucible:conn-query-params conn))
         (token (cdr (assoc "token" params :test #'string=))))
    (unless token
      (cauldron.crucible:put-flash conn :error "Missing reset token.")
      (return-from reset-password-page (redirect conn "/forgot-password")))
    (cauldron.db:with-pool-connection (db-conn *pool*)
      (let ((reset-record (find-valid-reset-token db-conn token)))
        (unless reset-record
          (cauldron.crucible:put-flash conn :error "Invalid or expired reset link.")
          (return-from reset-password-page (redirect conn "/forgot-password")))))
    (let ((body (auth-layout "Reset Password"
                  (cauldron.alembic:html
                    (flash-html conn)
                    (:form :action "/reset-password" :method "POST"
                      (cauldron.alembic:csrf-hidden-field)
                      (:input :type "hidden" :name "token" :value token)
                      (cauldron.alembic:text-input "password"
                         :label "New Password" :type "password"
                         :placeholder "New password" :required t)
                      (cauldron.alembic:text-input "password_confirm"
                         :label "Confirm Password" :type "password"
                         :placeholder "Confirm password" :required t)
                      (cauldron.alembic:submit-button :label "Reset Password" :class "btn btn-primary"))))))
      (cauldron.crucible:conn-put-resp-body conn body)
      conn)))

(defun reset-password-submit (conn)
  "POST /reset-password — validate token+passwords, update, consume token."
  (let* ((body (cauldron.crucible:conn-body conn))
         (token (cdr (assoc "token" body :test #'string=)))
         (password (cdr (assoc "password" body :test #'string=)))
         (confirm (cdr (assoc "password_confirm" body :test #'string=))))
    (unless token
      (cauldron.crucible:put-flash conn :error "Missing reset token.")
      (return-from reset-password-submit (redirect conn "/forgot-password")))
    (unless (and password confirm)
      (cauldron.crucible:put-flash conn :error "Both password fields are required.")
      (return-from reset-password-submit
        (redirect conn (format nil "/reset-password?token=~A" token))))
    (unless (string= password confirm)
      (cauldron.crucible:put-flash conn :error "Passwords do not match.")
      (return-from reset-password-submit
        (redirect conn (format nil "/reset-password?token=~A" token))))
    (when (< (length password) 8)
      (cauldron.crucible:put-flash conn :error "Password must be at least 8 characters.")
      (return-from reset-password-submit
        (redirect conn (format nil "/reset-password?token=~A" token))))
    (cauldron.db:with-pool-connection (db-conn *pool*)
      (let ((reset-record (find-valid-reset-token db-conn token)))
        (unless reset-record
          (cauldron.crucible:put-flash conn :error "Invalid or expired reset link.")
          (return-from reset-password-submit (redirect conn "/forgot-password")))
        (update-user-password db-conn (gethash "user_id" reset-record) password)
        (consume-reset-token db-conn (gethash "id" reset-record))))
    (cauldron.crucible:put-flash conn :success "Password has been reset. Please log in.")
    (redirect conn "/login")))

;;; --- Email Verification (Phase 36B) ---

(defun verify-email-handler (conn)
  "GET /verify-email?token=X — verify email address."
  (let* ((params (cauldron.crucible:conn-query-params conn))
         (token (cdr (assoc "token" params :test #'string=))))
    (unless token
      (cauldron.crucible:put-flash conn :error "Missing verification token.")
      (return-from verify-email-handler (redirect conn "/dashboard")))
    (cauldron.db:with-pool-connection (db-conn *pool*)
      (let ((verification (find-valid-verification db-conn token)))
        (unless verification
          (cauldron.crucible:put-flash conn :error "Invalid or expired verification link.")
          (return-from verify-email-handler (redirect conn "/dashboard")))
        (verify-email db-conn
                      (gethash "id" verification)
                      (gethash "user_id" verification))))
    (cauldron.crucible:put-flash conn :success "Email verified successfully!")
    (redirect conn "/dashboard")))

(defun resend-verification (conn)
  "POST /resend-verification — resend email verification for current user."
  (let* ((user (cauldron.crucible:conn-get-assign conn :current-user))
         (user-id (gethash "id" user))
         (email (gethash "email" user))
         (name (gethash "name" user)))
    (cauldron.db:with-pool-connection (db-conn *pool*)
      (let* ((token (create-email-verification db-conn user-id))
             (verify-url (format nil "~A/verify-email?token=~A"
                                 (config :app-url) token))
             (html (render-email "email-verification"
                     :data (list (cons :verify-url verify-url)
                                 (cons :user-name name)))))
        (enqueue-email (make-email-message
                        :to email
                        :from (config :from-email)
                        :subject "Verify Your Email"
                        :body-html html)))))
  (cauldron.crucible:put-flash conn :success "Verification email sent! Check your inbox.")
  (redirect conn "/dashboard"))

;;; --- Accept Invitation (Phase 36D) ---

(defun accept-invite-page (conn)
  "GET /accept-invite?token=X — show invitation details."
  (let* ((params (cauldron.crucible:conn-query-params conn))
         (token (cdr (assoc "token" params :test #'string=))))
    (unless token
      (cauldron.crucible:put-flash conn :error "Missing invitation token.")
      (return-from accept-invite-page (redirect conn "/login")))
    (cauldron.db:with-pool-connection (db-conn *pool*)
      (let ((invitation (find-valid-invitation db-conn token)))
        (unless invitation
          (cauldron.crucible:put-flash conn :error "Invalid or expired invitation.")
          (return-from accept-invite-page (redirect conn "/login")))
        (let* ((user (cauldron.crucible:conn-get-assign conn :current-user))
               (company-name (gethash "company_name" invitation))
               (role (gethash "role" invitation)))
          (if user
              ;; Logged in — show accept button
              (let ((body (auth-layout "Accept Invitation"
                            (cauldron.alembic:html
                              (flash-html conn)
                              (:div :style "text-align:center"
                                (:p :style "color:#555;margin-bottom:16px"
                                  (format nil "You've been invited to join ~A as a ~A."
                                          (or company-name "a team") role))
                                (:form :action "/accept-invite" :method "POST"
                                  (cauldron.alembic:csrf-hidden-field)
                                  (:input :type "hidden" :name "token" :value token)
                                  (cauldron.alembic:submit-button :label "Accept Invitation"
                                    :class "btn btn-primary")))))))
                (cauldron.crucible:conn-put-resp-body conn body)
                conn)
              ;; Not logged in — show login/signup links
              (let ((body (auth-layout "Accept Invitation"
                            (cauldron.alembic:html
                              (flash-html conn)
                              (:div :style "text-align:center"
                                (:p :style "color:#555;margin-bottom:16px"
                                  (format nil "You've been invited to join ~A as a ~A."
                                          (or company-name "a team") role))
                                (:p :style "color:#555;margin-bottom:16px"
                                  "Please log in or create an account to accept.")
                                (:p :class "auth-link"
                                  (:a :href (format nil "/login?invitation_token=~A" token) "Log in")
                                  " or "
                                  (:a :href (format nil "/signup?invitation_token=~A" token) "Sign up")))))))
                (cauldron.crucible:conn-put-resp-body conn body)
                conn)))))))

(defun accept-invite-submit (conn)
  "POST /accept-invite — must be logged in. Accept invitation and redirect."
  (let* ((body (cauldron.crucible:conn-body conn))
         (token (cdr (assoc "token" body :test #'string=)))
         (user (cauldron.crucible:conn-get-assign conn :current-user)))
    (unless user
      (cauldron.crucible:put-flash conn :error "You must be logged in to accept an invitation.")
      (return-from accept-invite-submit (redirect conn "/login")))
    (unless token
      (cauldron.crucible:put-flash conn :error "Missing invitation token.")
      (return-from accept-invite-submit (redirect conn "/dashboard")))
    (cauldron.db:with-pool-connection (db-conn *pool*)
      (let ((invitation (find-valid-invitation db-conn token)))
        (unless invitation
          (cauldron.crucible:put-flash conn :error "Invalid or expired invitation.")
          (return-from accept-invite-submit (redirect conn "/dashboard")))
        (handler-case
            (progn
              (accept-invitation db-conn
                                 (gethash "id" invitation)
                                 (gethash "id" user))
              (cauldron.crucible:put-flash conn :success "Invitation accepted!")
              (redirect conn "/dashboard"))
          (error (e)
            (cauldron.crucible:put-flash conn :error (format nil "~A" e))
            (redirect conn "/dashboard")))))))
