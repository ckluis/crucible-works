;;;; web/team-admin.lisp — Team member management + invitations (Phase 36D)
(in-package :crucible-works)

(defun team-admin-index (conn)
  "GET /app/:slug/admin/team — list members and pending invitations."
  (let* ((company (cauldron.crucible:conn-get-assign conn :current-company))
         (company-id (gethash "id" company))
         (slug (gethash "slug" company))
         (membership (cauldron.crucible:conn-get-assign conn :current-membership))
         (user-role (gethash "role" membership)))
    ;; Require at least admin role
    (unless (role-at-least-p user-role "admin")
      (cauldron.crucible:put-flash conn :error "You must be an admin to manage team members.")
      (return-from team-admin-index
        (redirect conn (format nil "/app/~A/contacts" slug))))
    (cauldron.db:with-pool-connection (db-conn *pool*)
      (let* ((members (list-members db-conn company-id))
             (invitations (list-pending-invitations db-conn company-id))
             (invite-action (format nil "/app/~A/admin/team/invite" slug))
             (content
               (cauldron.alembic:html
                 (:div :class "page-header"
                   (:h2 "Team Members"))

                 ;; Invite form
                 (:div :class "card" :style "margin-bottom:24px"
                   (:h3 :style "margin-bottom:16px" "Invite Team Member")
                   (:form :action invite-action :method "POST" :class "record-form"
                     (cauldron.alembic:csrf-hidden-field)
                     (:div :style "display:flex;gap:12px;align-items:flex-end"
                       (:div :style "flex:1"
                         (cauldron.alembic:text-input "email"
                            :label "Email" :type "email"
                            :placeholder "colleague@example.com" :required t))
                       (:div
                         (:label :class "form-label" "Role")
                         (:select :name "role" :class "form-control"
                           (:option :value "member" "Member")
                           (:option :value "admin" "Admin")
                           (:option :value "viewer" "Viewer")))
                       (cauldron.alembic:submit-button :label "Send Invite"
                         :class "btn btn-primary"))))

                 ;; Pending invitations
                 (when invitations
                   (concatenate 'string
                     (cauldron.alembic:html
                       (:div :class "card" :style "margin-bottom:24px"
                         (:h3 :style "margin-bottom:16px" "Pending Invitations")
                         (:table :class "data-table" :style "width:100%"
                           (:thead
                             (:tr (:th "Email") (:th "Role") (:th "Invited By") (:th "Actions")))
                           (:tbody
                             (mapcar (lambda (inv)
                                       (let ((revoke-action
                                               (format nil "/app/~A/admin/team/invite/~A/revoke"
                                                       slug (gethash "id" inv))))
                                         `(:tr
                                            (:td ,(gethash "email" inv))
                                            (:td ,(gethash "role" inv))
                                            (:td ,(or (gethash "inviter_name" inv) "—"))
                                            (:td
                                              (:form :action ,revoke-action
                                                     :method "POST" :style "display:inline"
                                                (cauldron.alembic:csrf-hidden-field)
                                                (:button :type "submit"
                                                         :class "btn btn-sm btn-danger"
                                                  "Revoke"))))))
                                     invitations)))))))

                 ;; Current members
                 (:div :class "card"
                   (:h3 :style "margin-bottom:16px" "Current Members")
                   (:table :class "data-table" :style "width:100%"
                     (:thead
                       (:tr (:th "Name") (:th "Email") (:th "Role") (:th "Actions")))
                     (:tbody
                       (mapcar (lambda (m)
                                 (let* ((mid (gethash "user_id" m))
                                        (mrole (gethash "role" m))
                                        (role-action (format nil "/app/~A/admin/team/~A/role" slug mid))
                                        (remove-action (format nil "/app/~A/admin/team/~A/remove" slug mid))
                                        (actions-html
                                          (if (string-equal mrole "owner")
                                              ""
                                              (concatenate 'string
                                                (cauldron.alembic:html
                                                  (:form :action role-action
                                                         :method "POST"
                                                         :style "display:inline;margin-right:8px"
                                                    (cauldron.alembic:csrf-hidden-field)
                                                    (:select :name "role"
                                                             :class "form-control form-control-sm"
                                                             :style "display:inline;width:auto"
                                                             :onchange "this.form.submit()"
                                                      (:option :value "admin" "Admin")
                                                      (:option :value "member" "Member")
                                                      (:option :value "viewer" "Viewer"))))
                                                (cauldron.alembic:html
                                                  (:form :action remove-action
                                                         :method "POST" :style "display:inline"
                                                    (cauldron.alembic:csrf-hidden-field)
                                                    (:button :type "submit"
                                                             :class "btn btn-sm btn-danger"
                                                      "Remove")))))))
                                   `(:tr
                                      (:td ,(gethash "name" m))
                                      (:td ,(gethash "email" m))
                                      (:td ,mrole)
                                      (:td (cauldron.alembic:raw ,actions-html)))))
                               members)))))))
        (cauldron.crucible:conn-put-resp-body conn (app-layout conn "Team" content))
        conn))))

(defun team-admin-invite (conn)
  "POST /app/:slug/admin/team/invite — send team invitation."
  (let* ((company (cauldron.crucible:conn-get-assign conn :current-company))
         (company-id (gethash "id" company))
         (slug (gethash "slug" company))
         (membership (cauldron.crucible:conn-get-assign conn :current-membership))
         (user-role (gethash "role" membership))
         (user (cauldron.crucible:conn-get-assign conn :current-user))
         (body (cauldron.crucible:conn-body conn))
         (email (cdr (assoc "email" body :test #'string=)))
         (role (or (cdr (assoc "role" body :test #'string=)) "member")))
    (unless (role-at-least-p user-role "admin")
      (cauldron.crucible:put-flash conn :error "Only admins can invite team members.")
      (return-from team-admin-invite
        (redirect conn (format nil "/app/~A/admin/team" slug))))
    (unless (and email (> (length email) 0))
      (cauldron.crucible:put-flash conn :error "Email is required.")
      (return-from team-admin-invite
        (redirect conn (format nil "/app/~A/admin/team" slug))))
    (cauldron.db:with-pool-connection (db-conn *pool*)
      (handler-case
          (let* ((invitation (create-invitation db-conn
                               :company-id company-id
                               :inviter-id (gethash "id" user)
                               :email email
                               :role role))
                 (invite-url (format nil "~A/accept-invite?token=~A"
                                     (config :app-url)
                                     (gethash "token" invitation)))
                 (html (render-email "invitation"
                         :data (list (cons :invite-url invite-url)
                                     (cons :inviter-name (gethash "name" user))
                                     (cons :company-name (gethash "name" company))
                                     (cons :role role)))))
            (enqueue-email (make-email-message
                            :to email
                            :from (config :from-email)
                            :subject (format nil "You're invited to ~A"
                                             (gethash "name" company))
                            :body-html html))
            (cauldron.crucible:put-flash conn :success
              (format nil "Invitation sent to ~A." email)))
        (error (e)
          (cauldron.crucible:put-flash conn :error (format nil "~A" e)))))
    (redirect conn (format nil "/app/~A/admin/team" slug))))

(defun team-admin-revoke-invite (conn)
  "POST /app/:slug/admin/team/invite/:id/revoke — revoke a pending invitation."
  (let* ((company (cauldron.crucible:conn-get-assign conn :current-company))
         (slug (gethash "slug" company))
         (membership (cauldron.crucible:conn-get-assign conn :current-membership))
         (user-role (gethash "role" membership))
         (inv-id (cdr (assoc "id" (cauldron.crucible:conn-params conn) :test #'string=))))
    (unless (role-at-least-p user-role "admin")
      (cauldron.crucible:put-flash conn :error "Only admins can revoke invitations.")
      (return-from team-admin-revoke-invite
        (redirect conn (format nil "/app/~A/admin/team" slug))))
    (cauldron.db:with-pool-connection (db-conn *pool*)
      (revoke-invitation db-conn inv-id))
    (cauldron.crucible:put-flash conn :success "Invitation revoked.")
    (redirect conn (format nil "/app/~A/admin/team" slug))))

(defun team-admin-update-role (conn)
  "POST /app/:slug/admin/team/:user_id/role — update a member's role."
  (let* ((company (cauldron.crucible:conn-get-assign conn :current-company))
         (company-id (gethash "id" company))
         (slug (gethash "slug" company))
         (membership (cauldron.crucible:conn-get-assign conn :current-membership))
         (user-role (gethash "role" membership))
         (target-user-id (cdr (assoc "user_id" (cauldron.crucible:conn-params conn) :test #'string=)))
         (body (cauldron.crucible:conn-body conn))
         (new-role (cdr (assoc "role" body :test #'string=))))
    (unless (role-at-least-p user-role "admin")
      (cauldron.crucible:put-flash conn :error "Only admins can change roles.")
      (return-from team-admin-update-role
        (redirect conn (format nil "/app/~A/admin/team" slug))))
    (cauldron.db:with-pool-connection (db-conn *pool*)
      (handler-case
          (progn
            (update-member-role db-conn
              :user-id target-user-id
              :company-id company-id
              :role new-role)
            (cauldron.crucible:put-flash conn :success "Role updated."))
        (error (e)
          (cauldron.crucible:put-flash conn :error (format nil "~A" e)))))
    (redirect conn (format nil "/app/~A/admin/team" slug))))

(defun team-admin-remove-member (conn)
  "POST /app/:slug/admin/team/:user_id/remove — remove a member."
  (let* ((company (cauldron.crucible:conn-get-assign conn :current-company))
         (company-id (gethash "id" company))
         (slug (gethash "slug" company))
         (membership (cauldron.crucible:conn-get-assign conn :current-membership))
         (user-role (gethash "role" membership))
         (target-user-id (cdr (assoc "user_id" (cauldron.crucible:conn-params conn) :test #'string=))))
    (unless (role-at-least-p user-role "admin")
      (cauldron.crucible:put-flash conn :error "Only admins can remove members.")
      (return-from team-admin-remove-member
        (redirect conn (format nil "/app/~A/admin/team" slug))))
    (cauldron.db:with-pool-connection (db-conn *pool*)
      (remove-member db-conn :user-id target-user-id :company-id company-id))
    (cauldron.crucible:put-flash conn :success "Member removed.")
    (redirect conn (format nil "/app/~A/admin/team" slug))))
