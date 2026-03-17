;;;; web/domain-admin.lisp — Admin UI for domain management
;;;; Phase 33A: CRUD interface for custom domain mappings.
(in-package :crucible-works)

(defun domain-admin-index (conn)
  "GET /app/:slug/admin/domains — List domains and add form."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (company (cauldron.crucible:conn-get-assign conn :current-company))
         (slug (gethash "slug" company))
         (company-id (gethash "id" company))
         (domains (list-domains db-conn company-id))
         (csrf (cauldron.alembic:csrf-hidden-field)))
    (cauldron.crucible:conn-put-resp-body conn
      (app-layout conn "Domains"
        (cauldron.alembic:html
          (:div :class "page-header"
            (:h2 "Custom Domains")
            (:p :class "text-muted" "Map custom domains to this site."))
          ;; Domain list
          (if domains
              `(:table :class "data-table"
                 (:thead (:tr (:th "Domain") (:th "Primary") (:th "Created") (:th "Actions")))
                 (:tbody
                   ,@(mapcar (lambda (d)
                               (let ((did (gethash "id" d))
                                     (domain (gethash "domain" d))
                                     (primary (gethash "is_primary" d))
                                     (created (gethash "created_at" d)))
                                 `(:tr
                                    (:td ,domain)
                                    (:td ,(if primary "Yes" "—"))
                                    (:td ,(princ-to-string created))
                                    (:td
                                      (:form :method "POST"
                                             :action ,(format nil "/app/~A/admin/domains/~A/set-primary" slug did)
                                             :style "display:inline"
                                        (cauldron.alembic:raw ,csrf)
                                        (:button :type "submit" :class "btn btn-small" "Set Primary"))
                                      " "
                                      (:form :method "POST"
                                             :action ,(format nil "/app/~A/admin/domains/~A/delete" slug did)
                                             :style "display:inline"
                                        (cauldron.alembic:raw ,csrf)
                                        (:button :type "submit" :class "btn btn-small btn-danger" "Delete"))))))
                             domains)))
              '(:p :class "text-muted" "No domains configured yet."))
          ;; Add form
          (:h3 "Add Domain")
          (:form :method "POST" :action (format nil "/app/~A/admin/domains" slug) :class "form-inline"
            (cauldron.alembic:csrf-hidden-field)
            (:div :class "form-group"
              (:label "Domain")
              (:input :type "text" :name "domain" :class "form-control"
                      :placeholder "example.com" :required "required"))
            (:button :type "submit" :class "btn btn-primary" "Add Domain")))))
    conn))

(defun domain-admin-create (conn)
  "POST /app/:slug/admin/domains — Create a domain mapping."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (company (cauldron.crucible:conn-get-assign conn :current-company))
         (slug (gethash "slug" company))
         (company-id (gethash "id" company))
         (domain (get-body-field conn "domain")))
    (if (and domain (> (length (string-trim " " domain)) 0))
        (handler-case
            (progn
              (create-domain db-conn :company-id company-id :domain (string-trim " " domain))
              (let ((conn (cauldron.crucible:put-flash conn :success
                            (format nil "Domain ~A added" domain))))
                (redirect conn (format nil "/app/~A/admin/domains" slug))))
          (error (e)
            (let ((conn (cauldron.crucible:put-flash conn :error
                          (format nil "Failed to add domain: ~A" e))))
              (redirect conn (format nil "/app/~A/admin/domains" slug)))))
        (let ((conn (cauldron.crucible:put-flash conn :error "Domain is required")))
          (redirect conn (format nil "/app/~A/admin/domains" slug))))))

(defun domain-admin-delete (conn)
  "POST /app/:slug/admin/domains/:id/delete — Delete a domain mapping."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (company (cauldron.crucible:conn-get-assign conn :current-company))
         (slug (gethash "slug" company))
         (id (cdr (assoc "id" (cauldron.crucible:conn-params conn) :test #'string=))))
    (delete-domain db-conn id)
    (let ((conn (cauldron.crucible:put-flash conn :success "Domain removed")))
      (redirect conn (format nil "/app/~A/admin/domains" slug)))))

(defun domain-admin-set-primary (conn)
  "POST /app/:slug/admin/domains/:id/set-primary — Set a domain as primary."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (company (cauldron.crucible:conn-get-assign conn :current-company))
         (slug (gethash "slug" company))
         (company-id (gethash "id" company))
         (id (cdr (assoc "id" (cauldron.crucible:conn-params conn) :test #'string=))))
    (set-primary-domain db-conn company-id id)
    (let ((conn (cauldron.crucible:put-flash conn :success "Primary domain updated")))
      (redirect conn (format nil "/app/~A/admin/domains" slug)))))
