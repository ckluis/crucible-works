;;;; web/settings.lisp — User profile and password settings (Phase 36C)
(in-package :crucible-works)

(defun settings-page (conn)
  "GET /settings — render profile form and password change form."
  (let* ((user (cauldron.crucible:conn-get-assign conn :current-user))
         (user-name (gethash "name" user))
         (user-email (gethash "email" user))
         (content
           (cauldron.alembic:html
             (:div :class "page-header"
               (:h2 "Settings"))

             ;; Profile section
             (:div :class "card" :style "margin-bottom:24px"
               (:h3 :style "margin-bottom:16px" "Profile")
               (:form :action "/settings/profile" :method "POST" :class "record-form"
                 (cauldron.alembic:csrf-hidden-field)
                 (cauldron.alembic:text-input "name"
                    :label "Name" :value user-name :required t)
                 (cauldron.alembic:text-input "email"
                    :label "Email" :type "email" :value user-email :required t)
                 (:div :class "form-actions"
                   (cauldron.alembic:submit-button :label "Update Profile"
                     :class "btn btn-primary"))))

             ;; Password section
             (:div :class "card"
               (:h3 :style "margin-bottom:16px" "Change Password")
               (:form :action "/settings/password" :method "POST" :class "record-form"
                 (cauldron.alembic:csrf-hidden-field)
                 (cauldron.alembic:text-input "current_password"
                    :label "Current Password" :type "password"
                    :placeholder "Current password" :required t)
                 (cauldron.alembic:text-input "new_password"
                    :label "New Password" :type "password"
                    :placeholder "New password" :required t)
                 (cauldron.alembic:text-input "new_password_confirm"
                    :label "Confirm New Password" :type "password"
                    :placeholder "Confirm new password" :required t)
                 (:div :class "form-actions"
                   (cauldron.alembic:submit-button :label "Change Password"
                     :class "btn btn-primary")))))))
    (cauldron.crucible:conn-put-resp-body conn (app-layout conn "Settings" content))
    conn))

(defun settings-update-profile (conn)
  "POST /settings/profile — update name and email."
  (let* ((user (cauldron.crucible:conn-get-assign conn :current-user))
         (user-id (gethash "id" user))
         (body (cauldron.crucible:conn-body conn))
         (new-name (cdr (assoc "name" body :test #'string=)))
         (new-email (cdr (assoc "email" body :test #'string=))))
    (unless (and new-name (> (length new-name) 0))
      (cauldron.crucible:put-flash conn :error "Name is required.")
      (return-from settings-update-profile (redirect conn "/settings")))
    (unless (and new-email (> (length new-email) 0))
      (cauldron.crucible:put-flash conn :error "Email is required.")
      (return-from settings-update-profile (redirect conn "/settings")))
    (cauldron.db:with-pool-connection (db-conn *pool*)
      ;; Check for duplicate email (if changed)
      (unless (string= new-email (gethash "email" user))
        (let ((existing (find-user-by-email db-conn new-email)))
          (when existing
            (cauldron.crucible:put-flash conn :error "That email is already in use.")
            (return-from settings-update-profile (redirect conn "/settings")))))
      (let ((updated (update-user-profile db-conn user-id
                       :name new-name :email new-email)))
        ;; If email changed, reset verification
        (unless (string= new-email (gethash "email" user))
          (cauldron.db:execute-sql db-conn
            "UPDATE users SET email_verified_at = NULL WHERE id = $1" user-id)
          ;; Send new verification email
          (let* ((token (create-email-verification db-conn user-id))
                 (verify-url (format nil "~A/verify-email?token=~A"
                                     (config :app-url) token))
                 (html (render-email "email-verification"
                         :data (list (cons :verify-url verify-url)
                                     (cons :user-name new-name)))))
            (enqueue-email (make-email-message
                            :to new-email
                            :from (config :from-email)
                            :subject "Verify Your Email"
                            :body-html html))))
        ;; Update session data
        (let ((session-data (make-hash-table :test 'equal)))
          (setf (gethash "id" session-data) (gethash "id" updated))
          (setf (gethash "email" session-data) (gethash "email" updated))
          (setf (gethash "name" session-data) (gethash "name" updated))
          (cauldron.crucible:login conn session-data))))
    (cauldron.crucible:put-flash conn :success "Profile updated.")
    (redirect conn "/settings")))

(defun settings-change-password (conn)
  "POST /settings/password — change password with current password verification."
  (let* ((user (cauldron.crucible:conn-get-assign conn :current-user))
         (user-id (gethash "id" user))
         (body (cauldron.crucible:conn-body conn))
         (current (cdr (assoc "current_password" body :test #'string=)))
         (new-pwd (cdr (assoc "new_password" body :test #'string=)))
         (confirm (cdr (assoc "new_password_confirm" body :test #'string=))))
    (unless (and current new-pwd confirm)
      (cauldron.crucible:put-flash conn :error "All password fields are required.")
      (return-from settings-change-password (redirect conn "/settings")))
    (unless (string= new-pwd confirm)
      (cauldron.crucible:put-flash conn :error "New passwords do not match.")
      (return-from settings-change-password (redirect conn "/settings")))
    (when (< (length new-pwd) 8)
      (cauldron.crucible:put-flash conn :error "New password must be at least 8 characters.")
      (return-from settings-change-password (redirect conn "/settings")))
    (cauldron.db:with-pool-connection (db-conn *pool*)
      (let ((full-user (find-user-by-id db-conn user-id)))
        (unless (cauldron.crucible:verify-password
                 current (gethash "password_hash" full-user))
          (cauldron.crucible:put-flash conn :error "Current password is incorrect.")
          (return-from settings-change-password (redirect conn "/settings")))
        (update-user-password db-conn user-id new-pwd)))
    (cauldron.crucible:put-flash conn :success "Password changed successfully.")
    (redirect conn "/settings")))
