;;;; web/notification-admin.lisp — Admin UI for notification rules
;;;; Phase 33D: CRUD for notification rules.
(in-package :crucible-works)

(defun notification-admin-index (conn)
  "GET /app/:slug/admin/notifications — List notification rules."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (company (cauldron.crucible:conn-get-assign conn :current-company))
         (slug (gethash "slug" company))
         (rules (ignore-errors
                  (cauldron.db:query db-conn
                    "SELECT * FROM notification_rules ORDER BY created_at")))
         (objects (ignore-errors
                    (cauldron.db:query db-conn
                      "SELECT name FROM _custom_objects ORDER BY name")))
         (csrf (cauldron.alembic:csrf-hidden-field)))
    (cauldron.crucible:conn-put-resp-body conn
      (app-layout conn "Notifications"
        (cauldron.alembic:html
          (:div :class "page-header"
            (:h2 "Notification Rules")
            (:p :class "text-muted" "Get notified when records are created."))
          ;; Rules list
          (if rules
              `(:table :class "data-table"
                 (:thead (:tr (:th "Object") (:th "Event") (:th "Recipient") (:th "Subject") (:th "Actions")))
                 (:tbody
                   ,@(mapcar (lambda (r)
                               (let ((rid (gethash "id" r)))
                                 `(:tr
                                    (:td ,(gethash "object_name" r))
                                    (:td ,(gethash "event_type" r))
                                    (:td ,(gethash "recipient" r))
                                    (:td ,(or (gethash "subject_template" r) "—"))
                                    (:td
                                      (:form :method "POST"
                                             :action ,(format nil "/app/~A/admin/notifications/~A/delete" slug rid)
                                             :style "display:inline"
                                        (cauldron.alembic:raw ,csrf)
                                        (:button :type "submit" :class "btn btn-small btn-danger" "Delete"))))))
                             rules)))
              '(:p :class "text-muted" "No notification rules configured."))
          ;; Add form
          (:h3 "Add Rule")
          (:form :method "POST" :action (format nil "/app/~A/admin/notifications" slug)
            (cauldron.alembic:csrf-hidden-field)
            (:div :class "form-group"
              (:label "Object")
              (let ((opts (mapcar (lambda (o)
                                    (let ((name (gethash "name" o)))
                                      `(:option :value ,name ,name)))
                                  (or objects nil))))
                `(:select :name "object_name" :class "form-control" :required "required"
                   (:option :value "" "Select object...")
                   ,@opts)))
            (:div :class "form-group"
              (:label "Recipient Email")
              (:input :type "email" :name "recipient" :class "form-control"
                      :required "required" :placeholder "you@example.com"))
            (:div :class "form-group"
              (:label "Subject Template")
              (:input :type "text" :name "subject_template" :class "form-control"
                      :placeholder "New {object_name}: {name}"
                      :value "New {object_name}: {id}"))
            (:button :type "submit" :class "btn btn-primary" "Add Rule")))))
    conn))

(defun notification-admin-create (conn)
  "POST /app/:slug/admin/notifications — Create a notification rule."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (company (cauldron.crucible:conn-get-assign conn :current-company))
         (slug (gethash "slug" company))
         (object-name (get-body-field conn "object_name"))
         (recipient (get-body-field conn "recipient"))
         (subject-tpl (get-body-field conn "subject_template")))
    (if (and object-name recipient
             (> (length object-name) 0) (> (length recipient) 0))
        (progn
          (cauldron.db:execute-sql db-conn
            "INSERT INTO notification_rules (object_name, event_type, channel, recipient, subject_template)
             VALUES ($1, 'created', 'email', $2, $3)"
            object-name recipient (or subject-tpl "New {object_name}: {id}"))
          (let ((conn (cauldron.crucible:put-flash conn :success "Notification rule added")))
            (redirect conn (format nil "/app/~A/admin/notifications" slug))))
        (let ((conn (cauldron.crucible:put-flash conn :error "Object and recipient are required")))
          (redirect conn (format nil "/app/~A/admin/notifications" slug))))))

(defun notification-admin-delete (conn)
  "POST /app/:slug/admin/notifications/:id/delete — Delete a notification rule."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (company (cauldron.crucible:conn-get-assign conn :current-company))
         (slug (gethash "slug" company))
         (id (cdr (assoc "id" (cauldron.crucible:conn-params conn) :test #'string=))))
    (cauldron.db:execute-sql db-conn
      "DELETE FROM notification_rules WHERE id = $1" id)
    (let ((conn (cauldron.crucible:put-flash conn :success "Rule deleted")))
      (redirect conn (format nil "/app/~A/admin/notifications" slug)))))
