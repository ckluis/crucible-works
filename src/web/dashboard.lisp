;;;; web/dashboard.lisp — Dashboard showing user's companies
(in-package :crucible-works)

(defun companies-for-user (db-conn user-id)
  "Get all companies the user is a member of."
  (cauldron.db:query db-conn
    "SELECT c.* FROM companies c
     JOIN company_members cm ON cm.company_id = c.id
     WHERE cm.user_id = $1
     ORDER BY c.name"
    user-id))

(defun decode-company-templates (company)
  "Decode the templates JSONB field from a company hash-table. Returns list of strings."
  (let ((raw (gethash "templates" company)))
    (cond
      ((and raw (stringp raw))
       (let ((decoded (cauldron.json:decode raw)))
         (if (listp decoded) decoded nil)))
      ((listp raw) raw)
      (t nil))))

(defun dashboard-page (conn)
  "GET /dashboard — list companies for the current user."
  (let* ((user (cauldron.crucible:conn-get-assign conn :current-user))
         (user-id (gethash "id" user))
         (companies (cauldron.db:with-pool-connection (db-conn *pool*)
                      (companies-for-user db-conn user-id)))
         (available-templates '())
         ;; Check email verification status
         (full-user (cauldron.db:with-pool-connection (db-conn *pool*)
                      (find-user-by-id db-conn user-id)))
         (verified-p (user-email-verified-p full-user))
         (content
           (progn
             (maphash (lambda (name tdef)
                        (declare (ignore tdef))
                        (push name available-templates))
                      *templates*)
             (cauldron.alembic:html
               ;; Email verification banner
               (unless verified-p
                 `(:div :class "flash flash-info"
                    "Please verify your email address. "
                    (:form :style "display:inline" :method "POST" :action "/resend-verification"
                      (cauldron.alembic:csrf-hidden-field)
                      (:button :type "submit" :class "btn btn-sm"
                        :style "padding:2px 8px;font-size:0.85rem"
                        "Resend verification email"))))
               (:div :class "page-header"
                 (:h2 "Dashboard")
                 (:button :class "btn btn-primary"
                          :onclick "document.getElementById('new-company-form').style.display='block'"
                          "New Company"))
               ;; Inline company creation form
               (:div :id "new-company-form" :style "display:none"
                 (:form :method "POST" :action "/dashboard/companies" :class "record-form"
                   (:div :class "form-group"
                     (:label :for "company_name" "Company Name")
                     (:input :type "text" :name "company_name" :id "company_name"
                             :class "form-control" :required "required"))
                   (:div :class "form-group"
                     (:label "Templates")
                     (mapcar (lambda (tname)
                               `(:label :style "display:block"
                                  (:input :type "checkbox"
                                          :name ,(format nil "template_~A" tname)
                                          :value "1")
                                  ,(format nil " ~A" (string-capitalize tname))))
                             available-templates))
                   (:div :class "form-actions"
                     (:button :type "submit" :class "btn btn-primary" "Create Company")
                     (:button :type "button" :class "btn btn-secondary"
                              :onclick "document.getElementById('new-company-form').style.display='none'"
                              "Cancel"))))
               (:div :class "company-grid"
                 (if companies
                     (mapcar (lambda (company)
                               (let ((templates (decode-company-templates company)))
                                 `(:a :href ,(format nil "/app/~A/contacts"
                                                     (gethash "slug" company))
                                      :class "company-card"
                                   (:h3 ,(gethash "name" company))
                                   (:div :class "company-templates"
                                     ,@(mapcar (lambda (tname)
                                                 `(:span :class "badge" ,tname))
                                               (or templates
                                                   (list (gethash "business_type" company))))))))
                             companies)
                     (list
                       `(:div :class "empty-state"
                          (:p "No companies yet. Click \"New Company\" to get started.")))))))))
    (cauldron.crucible:conn-put-resp-body conn (app-layout conn "Dashboard" content))
    conn))

(defun dashboard-create-company (conn)
  "POST /dashboard/companies — Create company from web UI."
  (let* ((user (cauldron.crucible:conn-get-assign conn :current-user))
         (user-id (gethash "id" user))
         (company-name (get-body-field conn "company_name"))
         (selected-templates '()))
    ;; Collect selected template checkboxes
    (maphash (lambda (name tdef)
               (declare (ignore tdef))
               (when (get-body-field conn (format nil "template_~A" name))
                 (push name selected-templates)))
             *templates*)
    ;; Default to crm if none selected
    (unless selected-templates
      (setf selected-templates (list "crm")))
    (cauldron.db:with-pool-connection (db-conn *pool*)
      (handler-case
          (let* ((company (create-company db-conn
                            :name company-name
                            :templates selected-templates))
                 (schema-name (gethash "schema_name" company))
                 (company-id (gethash "id" company))
                 (slug (gethash "slug" company)))
            ;; Create schema and provision
            (cauldron.db:create-schema db-conn schema-name)
            (provision-company-schema db-conn company)
            ;; Add creator as owner
            (add-member db-conn :user-id user-id :company-id company-id :role "owner")
            (let ((conn (cauldron.crucible:put-flash conn :success
                          (format nil "Company '~A' created" company-name))))
              (redirect conn (format nil "/app/~A/contacts" slug))))
        (error (e)
          (let ((conn (cauldron.crucible:put-flash conn :error (format nil "~A" e))))
            (redirect conn "/dashboard")))))))
