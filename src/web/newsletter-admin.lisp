;;;; web/newsletter-admin.lisp — Admin UI for newsletters and subscribers
;;;; Phase 33E: Compose, send, and manage newsletters.
(in-package :crucible-works)

(defun newsletter-admin-index (conn)
  "GET /app/:slug/admin/newsletters — List newsletters."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (company (cauldron.crucible:conn-get-assign conn :current-company))
         (slug (gethash "slug" company))
         (newsletters (ignore-errors
                        (cauldron.db:query db-conn
                          "SELECT * FROM newsletters ORDER BY created_at DESC")))
         (sub-count (ignore-errors
                      (gethash "cnt"
                        (first (cauldron.db:query db-conn
                                 "SELECT COUNT(*) AS cnt FROM subscribers WHERE status = 'active'")))))
         (csrf (cauldron.alembic:csrf-hidden-field)))
    (cauldron.crucible:conn-put-resp-body conn
      (app-layout conn "Newsletters"
        (cauldron.alembic:html
          (:div :class "page-header"
            (:h2 "Newsletters")
            (:p :class "text-muted" (format nil "~A active subscribers" (or sub-count 0)))
            (:a :href (format nil "/app/~A/admin/newsletters/new" slug) :class "btn btn-primary" "New Newsletter")
            " "
            (:a :href (format nil "/app/~A/admin/subscribers" slug) :class "btn" "View Subscribers"))
          (if newsletters
              `(:table :class "data-table"
                 (:thead (:tr (:th "Subject") (:th "Status") (:th "Recipients") (:th "Sent At") (:th "Actions")))
                 (:tbody
                   ,@(mapcar (lambda (n)
                               (let ((nid (gethash "id" n))
                                     (status (gethash "status" n)))
                                 `(:tr
                                    (:td ,(gethash "subject" n))
                                    (:td (:span :class ,(format nil "badge badge-~A"
                                                          (if (string= status "sent") "success" "default"))
                                           ,status))
                                    (:td ,(princ-to-string (or (gethash "recipient_count" n) 0)))
                                    (:td ,(princ-to-string (or (gethash "sent_at" n) "—")))
                                    (:td
                                      ,(when (string= status "draft")
                                         `(:form :method "POST"
                                                 :action ,(format nil "/app/~A/admin/newsletters/~A/send" slug nid)
                                                 :style "display:inline"
                                           (cauldron.alembic:raw ,csrf)
                                           (:button :type "submit" :class "btn btn-small btn-primary" "Send")))))))
                             newsletters)))
              '(:p :class "text-muted" "No newsletters yet.")))))
    conn))

(defun newsletter-admin-new (conn)
  "GET /app/:slug/admin/newsletters/new — Compose a newsletter."
  (let* ((company (cauldron.crucible:conn-get-assign conn :current-company))
         (slug (gethash "slug" company)))
    (cauldron.crucible:conn-put-resp-body conn
      (app-layout conn "New Newsletter"
        (cauldron.alembic:html
          (:h2 "Compose Newsletter")
          (:form :method "POST" :action (format nil "/app/~A/admin/newsletters" slug)
            (cauldron.alembic:csrf-hidden-field)
            (:div :class "form-group"
              (:label "Subject")
              (:input :type "text" :name "subject" :class "form-control"
                      :required "required" :placeholder "Newsletter subject"))
            (:div :class "form-group"
              (:label "Body (Markdown)")
              (:textarea :name "body" :class "form-control" :rows "15"
                         :placeholder "Write your newsletter content in Markdown..."))
            (:div :class "form-actions"
              (:button :type "submit" :class "btn btn-primary" "Save Draft"))))))
    conn))

(defun newsletter-admin-create (conn)
  "POST /app/:slug/admin/newsletters — Create a newsletter draft."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (company (cauldron.crucible:conn-get-assign conn :current-company))
         (slug (gethash "slug" company))
         (subject (get-body-field conn "subject"))
         (body (get-body-field conn "body")))
    (if (and subject (> (length subject) 0))
        (progn
          (cauldron.db:execute-sql db-conn
            "INSERT INTO newsletters (subject, body) VALUES ($1, $2)"
            subject (or body ""))
          (let ((conn (cauldron.crucible:put-flash conn :success "Newsletter draft saved")))
            (redirect conn (format nil "/app/~A/admin/newsletters" slug))))
        (let ((conn (cauldron.crucible:put-flash conn :error "Subject is required")))
          (redirect conn (format nil "/app/~A/admin/newsletters/new" slug))))))

(defun newsletter-admin-send (conn)
  "POST /app/:slug/admin/newsletters/:id/send — Send a newsletter."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (company (cauldron.crucible:conn-get-assign conn :current-company))
         (slug (gethash "slug" company))
         (schema (gethash "schema_name" company))
         (id (cdr (assoc "id" (cauldron.crucible:conn-params conn) :test #'string=)))
         (unsub-url (format nil "/site/~A/unsubscribe" slug)))
    (let ((site-name (or (ignore-errors
                           (gethash "value"
                             (first (cauldron.db:query db-conn
                                      "SELECT value FROM site_settings WHERE key = 'site_name'"))))
                         (gethash "name" company))))
      (newsletter-send-async *pool* schema id
        :site-name site-name
        :unsubscribe-base-url unsub-url)
      (let ((conn (cauldron.crucible:put-flash conn :success "Newsletter is being sent...")))
        (redirect conn (format nil "/app/~A/admin/newsletters" slug))))))

(defun newsletter-admin-subscribers (conn)
  "GET /app/:slug/admin/subscribers — List all subscribers."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (company (cauldron.crucible:conn-get-assign conn :current-company))
         (subscribers (ignore-errors
                        (cauldron.db:query db-conn
                          "SELECT * FROM subscribers ORDER BY subscribed_at DESC"))))
    (cauldron.crucible:conn-put-resp-body conn
      (app-layout conn "Subscribers"
        (cauldron.alembic:html
          (:h2 "Subscribers")
          (if subscribers
              `(:table :class "data-table"
                 (:thead (:tr (:th "Email") (:th "Name") (:th "Status") (:th "Subscribed")))
                 (:tbody
                   ,@(mapcar (lambda (s)
                               `(:tr
                                  (:td ,(gethash "email" s))
                                  (:td ,(or (gethash "name" s) "—"))
                                  (:td (:span :class ,(format nil "badge badge-~A"
                                                        (if (string-equal (gethash "status" s) "active")
                                                            "success" "default"))
                                         ,(gethash "status" s)))
                                  (:td ,(princ-to-string (or (gethash "subscribed_at" s) "—")))))
                             subscribers)))
              '(:p :class "text-muted" "No subscribers yet.")))))
    conn))
