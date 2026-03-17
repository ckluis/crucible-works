;;;; web/contacts.lisp — Contact CRUD handlers
(in-package :crucible-works)

(defun get-body-field (conn name)
  "Get a form field value from parsed body."
  (let ((body (cauldron.crucible:conn-body conn)))
    (when (listp body)
      (cdr (assoc name body :test #'string=)))))

(defun record-field (record field &optional default)
  "Get a field from a record hash-table, with optional default."
  (if record
      (or (gethash field record) default)
      default))

(defun contacts-index (conn)
  "GET /app/:slug/contacts — table view of contacts."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (company (cauldron.crucible:conn-get-assign conn :current-company))
         (slug (gethash "slug" company))
         (page-param (cdr (assoc "page" (cauldron.crucible:conn-query-params conn) :test #'string=)))
         (page (if page-param (max 1 (parse-integer page-param :junk-allowed t)) 1))
         (per-page 25)
         (offset (* (1- page) per-page))
         (contacts (list-records db-conn "contacts" :limit per-page :offset offset
                                 :sort "created_at:desc"))
         (content (cauldron.alembic:html
                    (:div :class "page-header"
                      (:h2 "Contacts")
                      (:a :href (format nil "/app/~A/contacts/new" slug)
                          :class "btn btn-primary"
                          "New Contact"))
                    (:table :class "data-table"
                      (:thead
                        (:tr
                          (:th "Name")
                          (:th "Email")
                          (:th "Phone")
                          (:th "Company")
                          (:th "Created")))
                      (:tbody
                        (if contacts
                            (mapcar (lambda (c)
                                      (let ((id (gethash "id" c)))
                                        `(:tr :class "data-row"
                                           (:td (:a :href ,(format nil "/app/~A/contacts/~A" slug id)
                                                     ,(format nil "~A ~A"
                                                              (or (gethash "first_name" c) "")
                                                              (or (gethash "last_name" c) ""))))
                                           (:td ,(or (gethash "email" c) ""))
                                           (:td ,(or (gethash "phone" c) ""))
                                           (:td ,(or (gethash "company_name" c) ""))
                                           (:td ,(or (gethash "created_at" c) "")))))
                                    contacts)
                            (list `(:tr (:td :colspan "5" :class "empty-cell"
                                             "No contacts yet."))))))
                    ;; Pagination
                    (:div :class "pagination"
                      (when (> page 1)
                        `(:a :href ,(format nil "/app/~A/contacts?page=~D" slug (1- page))
                             :class "btn btn-secondary" "Previous"))
                      (when (>= (length contacts) per-page)
                        `(:a :href ,(format nil "/app/~A/contacts?page=~D" slug (1+ page))
                             :class "btn btn-secondary" "Next"))))))
    (cauldron.crucible:conn-put-resp-body conn (app-layout conn "Contacts" content))
    conn))

(defun contact-form-html (slug &key record action)
  "Render a contact form. RECORD is nil for new, hash-table for edit."
  (let ((form-action (or action (format nil "/app/~A/contacts" slug))))
    (cauldron.alembic:html
      (:form :action form-action :method "POST"
        (cauldron.alembic:csrf-hidden-field)
        (cauldron.alembic:text-input "first_name"
          :label "First Name" :value (record-field record "first_name")
          :required t)
        (cauldron.alembic:text-input "last_name"
          :label "Last Name" :value (record-field record "last_name")
          :required t)
        (cauldron.alembic:text-input "email"
          :label "Email" :type "email"
          :value (record-field record "email"))
        (cauldron.alembic:text-input "phone"
          :label "Phone" :type "tel"
          :value (record-field record "phone"))
        (cauldron.alembic:text-input "company_name"
          :label "Company" :value (record-field record "company_name"))
        (cauldron.alembic:text-input "title"
          :label "Title" :value (record-field record "title"))
        (cauldron.alembic:text-input "source"
          :label "Source" :value (record-field record "source"))
        (:div :class "form-actions"
          (cauldron.alembic:submit-button :label "Save" :class "btn btn-primary")
          (:a :href (format nil "/app/~A/contacts" slug) :class "btn btn-secondary" "Cancel"))))))

(defun contacts-new (conn)
  "GET /app/:slug/contacts/new — new contact form."
  (let* ((company (cauldron.crucible:conn-get-assign conn :current-company))
         (slug (gethash "slug" company))
         (content (cauldron.alembic:html
                    (:div :class "page-header"
                      (:h2 "New Contact"))
                    (cauldron.alembic:raw (contact-form-html slug)))))
    (cauldron.crucible:conn-put-resp-body conn (app-layout conn "New Contact" content))
    conn))

(defun contacts-create (conn)
  "POST /app/:slug/contacts — create a contact."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (company (cauldron.crucible:conn-get-assign conn :current-company))
         (slug (gethash "slug" company))
         (data (make-hash-table :test 'equal)))
    (dolist (field '("first_name" "last_name" "email" "phone" "company_name" "title" "source"))
      (let ((val (get-body-field conn field)))
        (when (and val (> (length val) 0))
          (setf (gethash field data) val))))
    (create-record db-conn "contacts" data)
    (cauldron.crucible:put-flash conn :success "Contact created.")
    (redirect conn (format nil "/app/~A/contacts" slug))))

(defun contacts-show (conn)
  "GET /app/:slug/contacts/:id — contact detail."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (company (cauldron.crucible:conn-get-assign conn :current-company))
         (slug (gethash "slug" company))
         (id (cdr (assoc "id" (cauldron.crucible:conn-params conn) :test #'string=)))
         (contact (get-record db-conn "contacts" id)))
    (unless contact
      (return-from contacts-show
        (cauldron.crucible:halt-conn conn :status 404 :body "Contact not found")))
    (let* ((links (all-links db-conn :object-name "contacts" :record-id id))
           (content (cauldron.alembic:html
                      (:div :class "page-header"
                        (:h2 (format nil "~A ~A"
                                     (or (gethash "first_name" contact) "")
                                     (or (gethash "last_name" contact) "")))
                        (:div :class "header-actions"
                          (:a :href (format nil "/app/~A/contacts/~A/edit" slug id)
                              :class "btn btn-secondary" "Edit")
                          (:form :action (format nil "/app/~A/contacts/~A/delete" slug id)
                                 :method "POST" :class "inline-form"
                            (cauldron.alembic:csrf-hidden-field)
                            (cauldron.alembic:submit-button :label "Delete" :class "btn btn-danger"))))
                      (:div :class "detail-grid"
                        (:div :class "detail-section"
                          (:h3 "Details")
                          (:dl :class "detail-list"
                            (:dt "Email") (:dd (or (gethash "email" contact) "—"))
                            (:dt "Phone") (:dd (or (gethash "phone" contact) "—"))
                            (:dt "Company") (:dd (or (gethash "company_name" contact) "—"))
                            (:dt "Title") (:dd (or (gethash "title" contact) "—"))
                            (:dt "Source") (:dd (or (gethash "source" contact) "—"))
                            (:dt "Created") (:dd (or (gethash "created_at" contact) "—"))))
                        (when links
                          `(:div :class "detail-section"
                             (:h3 "Related Records")
                             (:ul :class "link-list"
                               ,@(mapcar (lambda (link)
                                           `(:li ,(format nil "~A #~A (~A)"
                                                          (gethash "target_object" link)
                                                          (gethash "target_id" link)
                                                          (gethash "relation_type" link))))
                                         links))))))))
      (cauldron.crucible:conn-put-resp-body conn (app-layout conn "Contact" content))
      conn)))

(defun contacts-edit (conn)
  "GET /app/:slug/contacts/:id/edit — edit contact form."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (company (cauldron.crucible:conn-get-assign conn :current-company))
         (slug (gethash "slug" company))
         (id (cdr (assoc "id" (cauldron.crucible:conn-params conn) :test #'string=)))
         (contact (get-record db-conn "contacts" id)))
    (unless contact
      (return-from contacts-edit
        (cauldron.crucible:halt-conn conn :status 404 :body "Contact not found")))
    (let ((content (cauldron.alembic:html
                     (:div :class "page-header"
                       (:h2 "Edit Contact"))
                     (cauldron.alembic:raw
                       (contact-form-html slug
                         :record contact
                         :action (format nil "/app/~A/contacts/~A" slug id))))))
      (cauldron.crucible:conn-put-resp-body conn (app-layout conn "Edit Contact" content))
      conn)))

(defun contacts-update (conn)
  "POST /app/:slug/contacts/:id — update a contact."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (company (cauldron.crucible:conn-get-assign conn :current-company))
         (slug (gethash "slug" company))
         (id (cdr (assoc "id" (cauldron.crucible:conn-params conn) :test #'string=)))
         (data (make-hash-table :test 'equal)))
    (dolist (field '("first_name" "last_name" "email" "phone" "company_name" "title" "source"))
      (let ((val (get-body-field conn field)))
        (when val
          (setf (gethash field data) val))))
    (update-record db-conn "contacts" id data)
    (cauldron.crucible:put-flash conn :success "Contact updated.")
    (redirect conn (format nil "/app/~A/contacts/~A" slug id))))

(defun contacts-delete (conn)
  "POST /app/:slug/contacts/:id/delete — delete a contact."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (company (cauldron.crucible:conn-get-assign conn :current-company))
         (slug (gethash "slug" company))
         (id (cdr (assoc "id" (cauldron.crucible:conn-params conn) :test #'string=))))
    (delete-record db-conn "contacts" id)
    (cauldron.crucible:put-flash conn :success "Contact deleted.")
    (redirect conn (format nil "/app/~A/contacts" slug))))
