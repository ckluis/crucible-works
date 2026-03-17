;;;; web/generic.lisp — Generic CRUD handlers driven by _custom_fields metadata
(in-package :crucible-works)

;;; --- Field type to HTML input type mapping ---

(defun field-type-to-input (field-type)
  "Map a field type to an HTML input type."
  (cond
    ((string-equal field-type "email") "email")
    ((string-equal field-type "url") "url")
    ((string-equal field-type "phone") "tel")
    ((string-equal field-type "number") "number")
    ((string-equal field-type "money") "number")
    ((string-equal field-type "integer") "number")
    ((string-equal field-type "boolean") "checkbox")
    ((string-equal field-type "date") "date")
    ((string-equal field-type "datetime") "datetime-local")
    ((string-equal field-type "textarea") "textarea")
    (t "text")))

;;; --- Generic index (list records) ---

(defun generic-index (conn)
  "GET /app/:slug/objects/:object-name — List records for any object type."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (company (cauldron.crucible:conn-get-assign conn :current-company))
         (slug (gethash "slug" company))
         (object-name (cdr (assoc "object_name" (cauldron.crucible:conn-params conn) :test #'string=)))
         (obj (find-custom-object db-conn object-name)))
    (unless obj
      (cauldron.crucible:conn-put-resp-body conn "Object not found")
      (cauldron.crucible:conn-put-status conn 404)
      (return-from generic-index conn))
    (let* ((fields (list-custom-fields db-conn object-name))
           (params (cauldron.crucible:conn-query-params conn))
           (parent-name (cdr (assoc "parent" params :test #'string=)))
           (parent-id (cdr (assoc "parent_id" params :test #'string=)))
           ;; Resolve FK column for parent filtering
           (parent-where (when (and parent-name parent-id)
                           (let ((rels (ignore-errors (find-belongs-to-relations db-conn object-name))))
                             (let ((rel (find parent-name (or rels nil)
                                              :key (lambda (r) (gethash "target_object" r))
                                              :test #'string=)))
                               (when rel
                                 (list (format nil "~A = ~A" (gethash "foreign_key" rel) parent-id)))))))
           (page (parse-integer-param conn "page" 1))
           (per-page 25)
           (offset (* (1- page) per-page))
           (records (list-records db-conn object-name
                      :limit per-page :offset offset :sort "created_at:desc"
                      :where parent-where))
           (label (gethash "label" obj))
           (content
             (cauldron.alembic:html
               ;; Parent breadcrumb
               (when parent-name
                 `(:p :class "breadcrumb"
                    "Viewing " ,(string-capitalize object-name)
                    " for "
                    (:a :href ,(format nil "/app/~A/objects/~A/~A" slug parent-name parent-id)
                        ,(format nil "~A #~A" (string-capitalize parent-name) parent-id))))
               (:div :class "page-header"
                 (:h2 label)
                 (:a :href (format nil "/app/~A/objects/~A/new" slug object-name)
                     :class "btn btn-primary"
                     (format nil "New ~A" (string-capitalize object-name))))
               (:table :class "data-table"
                 (:thead
                   (:tr
                     (:th "ID")
                     (cauldron.alembic:for-each (f fields)
                       `(:th ,(gethash "label" f)))
                     (:th "Created")))
                 (:tbody
                   (if records
                       (cauldron.alembic:for-each (rec records)
                         `(:tr
                            (:td (:a :href ,(format nil "/app/~A/objects/~A/~A"
                                              slug object-name (gethash "id" rec))
                                     ,(format nil "~A" (gethash "id" rec))))
                            ,(mapcar (lambda (f)
                                       (let ((val (gethash (gethash "name" f) rec)))
                                         `(:td ,(if val (format nil "~A" val) "—"))))
                                     fields)
                            (:td ,(let ((ts (gethash "created_at" rec)))
                                    (if ts (format nil "~A" ts) "—")))))
                       '((:tr (:td :colspan "100" "No records found"))))))
               ;; Pagination
               (:div :class "pagination"
                 (when (> page 1)
                   `(:a :href ,(format nil "/app/~A/objects/~A?page=~D" slug object-name (1- page))
                        :class "btn btn-secondary" "Previous"))
                 (when (>= (length records) per-page)
                   `(:a :href ,(format nil "/app/~A/objects/~A?page=~D" slug object-name (1+ page))
                        :class "btn btn-secondary" "Next"))))))
      (cauldron.crucible:conn-put-resp-body conn (app-layout conn label content))
      conn)))

;;; --- Generic new (form) ---

(defun generic-new (conn)
  "GET /app/:slug/objects/:object-name/new — Show create form."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (company (cauldron.crucible:conn-get-assign conn :current-company))
         (slug (gethash "slug" company))
         (object-name (cdr (assoc "object_name" (cauldron.crucible:conn-params conn) :test #'string=)))
         (obj (find-custom-object db-conn object-name)))
    (unless obj
      (cauldron.crucible:conn-put-resp-body conn "Object not found")
      (cauldron.crucible:conn-put-status conn 404)
      (return-from generic-new conn))
    (let* ((fields (list-custom-fields db-conn object-name))
           (relations (ignore-errors (find-belongs-to-relations db-conn object-name)))
           (content
             (cauldron.alembic:html
               (:div :class "page-header"
                 (:h2 (format nil "New ~A" (string-capitalize object-name))))
               (generic-form-html slug object-name fields
                 :db-conn db-conn :relations relations))))
      (cauldron.crucible:conn-put-resp-body conn (app-layout conn "New Record" content))
      conn)))

;;; --- Generic create (submit) ---

(defun generic-create (conn)
  "POST /app/:slug/objects/:object-name — Create a record."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (company (cauldron.crucible:conn-get-assign conn :current-company))
         (slug (gethash "slug" company))
         (object-name (cdr (assoc "object_name" (cauldron.crucible:conn-params conn) :test #'string=)))
         (body (cauldron.crucible:conn-body conn))
         (data (remove-if (lambda (pair) (string= (car pair) "_csrf_token")) body)))
    ;; Validate
    (let ((result (validate-record db-conn object-name data)))
      (unless (validation-result-valid-p result)
        (let* ((fields (list-custom-fields db-conn object-name))
               (relations (ignore-errors (find-belongs-to-relations db-conn object-name)))
               (content (cauldron.alembic:html
                          (:div :class "page-header"
                            (:h2 (format nil "New ~A" (string-capitalize object-name))))
                          (cauldron.alembic:raw (validation-errors-html result))
                          (generic-form-html slug object-name fields :data data
                            :db-conn db-conn :relations relations))))
          (cauldron.crucible:conn-put-resp-body conn (app-layout conn "New Record" content))
          (return-from generic-create conn))))
    ;; Create record
    (let* ((user (cauldron.crucible:conn-get-assign conn :current-user))
           (record (create-record db-conn object-name data)))
      ;; Audit log
      (when record
        (log-action db-conn (gethash "id" user) "create" object-name
                    (gethash "id" record) data))
      (let ((conn (cauldron.crucible:put-flash conn :success
                    (format nil "~A created successfully" (string-capitalize object-name)))))
        (redirect conn (format nil "/app/~A/objects/~A" slug object-name))))))

;;; --- Generic show (detail) ---

(defun generic-show (conn)
  "GET /app/:slug/objects/:object-name/:id — Show a single record."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (company (cauldron.crucible:conn-get-assign conn :current-company))
         (slug (gethash "slug" company))
         (object-name (cdr (assoc "object_name" (cauldron.crucible:conn-params conn) :test #'string=)))
         (id (cdr (assoc "id" (cauldron.crucible:conn-params conn) :test #'string=)))
         (record (get-record db-conn object-name id)))
    (unless record
      (cauldron.crucible:conn-put-resp-body conn "Record not found")
      (cauldron.crucible:conn-put-status conn 404)
      (return-from generic-show conn))
    (let* ((fields (list-custom-fields db-conn object-name))
           (belongs-to-rels (ignore-errors (find-belongs-to-relations db-conn object-name)))
           (has-many-rels (ignore-errors (find-has-many-relations db-conn object-name)))
           (links (all-links db-conn object-name (parse-integer id :junk-allowed t)))
           (content
             (cauldron.alembic:html
               (:div :class "page-header"
                 (:h2 (format nil "~A #~A" (string-capitalize object-name) id))
                 (:div
                   (:a :href (format nil "/app/~A/objects/~A/~A/edit" slug object-name id)
                       :class "btn btn-secondary" "Edit")
                   (:form :method "POST"
                          :action (format nil "/app/~A/objects/~A/~A/delete" slug object-name id)
                          :style "display:inline"
                     (cauldron.alembic:raw (cauldron.alembic:csrf-hidden-field))
                     (:button :type "submit" :class "btn btn-danger"
                              :onclick "return confirm('Delete this record?')"
                              "Delete"))))
               (:dl :class "record-detail"
                 (cauldron.alembic:for-each (f fields)
                   (let* ((name (gethash "name" f))
                          (val (gethash name record))
                          ;; Check if this is a FK field
                          (fk-rel (find name (or belongs-to-rels nil)
                                        :key (lambda (r) (gethash "foreign_key" r))
                                        :test #'string=)))
                     (if (and fk-rel val)
                         ;; Resolve FK to display name with link
                         (let* ((target-obj (gethash "target_object" fk-rel))
                                (display (ignore-errors
                                           (let ((target-rec (get-record db-conn target-obj val)))
                                             (when target-rec
                                               (let ((target-fields (list-custom-fields db-conn target-obj)))
                                                 (if target-fields
                                                     (or (gethash (gethash "name" (first target-fields)) target-rec)
                                                         val)
                                                     val)))))))
                           (list `(:dt ,(or (gethash "label" fk-rel) (gethash "label" f)))
                                 `(:dd (:a :href ,(format nil "/app/~A/objects/~A/~A" slug target-obj val)
                                           ,(format nil "~A" (or display val))))))
                         (list `(:dt ,(gethash "label" f))
                               `(:dd ,(if val (format nil "~A" val) "—")))))))
               ;; Has_many relation panels (Phase 31)
               (when has-many-rels
                 (cauldron.alembic:html
                   (cauldron.alembic:for-each (rel has-many-rels)
                     (let* ((target-obj (gethash "target_object" rel))
                            (fk-col (gethash "foreign_key" rel))
                            (rel-label (or (gethash "label" rel)
                                           (string-capitalize (substitute #\Space #\_ target-obj))))
                            (children (ignore-errors
                                        (list-records db-conn target-obj
                                          :where (list (format nil "~A = ~A" fk-col id))
                                          :limit 10)))
                            (child-count (length (or children nil))))
                       `(:div :class "related-panel"
                          (:h3 ,(format nil "~A (~D)" rel-label child-count))
                          ,(if children
                               `(:ul
                                  ,@(mapcar (lambda (child)
                                              (let ((child-id (gethash "id" child)))
                                                `(:li (:a :href ,(format nil "/app/~A/objects/~A/~A"
                                                                   slug target-obj child-id)
                                                          ,(format nil "~A #~A" target-obj child-id)))))
                                            children))
                               `(:p :class "text-muted" "None yet"))
                          ,(when (> child-count 0)
                             `(:a :href ,(format nil "/app/~A/objects/~A?parent=~A&parent_id=~A"
                                           slug target-obj object-name id)
                                  :class "btn btn-secondary btn-sm" "View all →")))))))
               ;; Linked records (instance-level _relations)
               (when links
                 (cauldron.alembic:html
                   (:h3 "Related Records")
                   (:ul
                     (cauldron.alembic:for-each (link links)
                       (let ((target-obj (or (gethash "target_object" link)
                                             (gethash "source_object" link)))
                             (target-id (or (gethash "target_id" link)
                                            (gethash "source_id" link))))
                         `(:li (:a :href ,(format nil "/app/~A/objects/~A/~A"
                                           slug target-obj target-id)
                                   ,(format nil "~A #~A" target-obj target-id)))))))))))
      (cauldron.crucible:conn-put-resp-body conn
        (app-layout conn (format nil "~A #~A" (string-capitalize object-name) id) content))
      conn)))

;;; --- Generic edit (form) ---

(defun generic-edit (conn)
  "GET /app/:slug/objects/:object-name/:id/edit — Edit form."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (company (cauldron.crucible:conn-get-assign conn :current-company))
         (slug (gethash "slug" company))
         (object-name (cdr (assoc "object_name" (cauldron.crucible:conn-params conn) :test #'string=)))
         (id (cdr (assoc "id" (cauldron.crucible:conn-params conn) :test #'string=)))
         (record (get-record db-conn object-name id)))
    (unless record
      (cauldron.crucible:conn-put-resp-body conn "Record not found")
      (cauldron.crucible:conn-put-status conn 404)
      (return-from generic-edit conn))
    (let* ((fields (list-custom-fields db-conn object-name))
           (relations (ignore-errors (find-belongs-to-relations db-conn object-name)))
           ;; Convert record hash-table to alist for form pre-fill
           (data (let ((result nil))
                   (maphash (lambda (k v) (push (cons k (if v (format nil "~A" v) "")) result))
                            record)
                   result))
           (content
             (cauldron.alembic:html
               (:div :class "page-header"
                 (:h2 (format nil "Edit ~A #~A" (string-capitalize object-name) id)))
               (generic-form-html slug object-name fields
                 :data data
                 :action (format nil "/app/~A/objects/~A/~A" slug object-name id)
                 :db-conn db-conn :relations relations))))
      (cauldron.crucible:conn-put-resp-body conn (app-layout conn "Edit Record" content))
      conn)))

;;; --- Generic update (submit) ---

(defun generic-update (conn)
  "POST /app/:slug/objects/:object-name/:id — Update a record."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (company (cauldron.crucible:conn-get-assign conn :current-company))
         (slug (gethash "slug" company))
         (object-name (cdr (assoc "object_name" (cauldron.crucible:conn-params conn) :test #'string=)))
         (id (cdr (assoc "id" (cauldron.crucible:conn-params conn) :test #'string=)))
         (body (cauldron.crucible:conn-body conn))
         (data (remove-if (lambda (pair) (string= (car pair) "_csrf_token")) body)))
    ;; Validate
    (let ((result (validate-record db-conn object-name data)))
      (unless (validation-result-valid-p result)
        (let* ((fields (list-custom-fields db-conn object-name))
               (relations (ignore-errors (find-belongs-to-relations db-conn object-name)))
               (content (cauldron.alembic:html
                          (:div :class "page-header"
                            (:h2 (format nil "Edit ~A #~A" (string-capitalize object-name) id)))
                          (cauldron.alembic:raw (validation-errors-html result))
                          (generic-form-html slug object-name fields
                            :data data
                            :action (format nil "/app/~A/objects/~A/~A" slug object-name id)
                            :db-conn db-conn :relations relations))))
          (cauldron.crucible:conn-put-resp-body conn (app-layout conn "Edit Record" content))
          (return-from generic-update conn))))
    ;; Update
    (let ((user (cauldron.crucible:conn-get-assign conn :current-user)))
      (update-record db-conn object-name id data)
      (log-action db-conn (gethash "id" user) "update" object-name
                  (parse-integer id :junk-allowed t) data))
    (let ((conn (cauldron.crucible:put-flash conn :success "Record updated")))
      (redirect conn (format nil "/app/~A/objects/~A/~A" slug object-name id)))))

;;; --- Generic delete ---

(defun generic-delete (conn)
  "POST /app/:slug/objects/:object-name/:id/delete — Delete a record."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (company (cauldron.crucible:conn-get-assign conn :current-company))
         (slug (gethash "slug" company))
         (object-name (cdr (assoc "object_name" (cauldron.crucible:conn-params conn) :test #'string=)))
         (id (cdr (assoc "id" (cauldron.crucible:conn-params conn) :test #'string=)))
         (user (cauldron.crucible:conn-get-assign conn :current-user)))
    (delete-record db-conn object-name id)
    (log-action db-conn (gethash "id" user) "delete" object-name
                (parse-integer id :junk-allowed t) nil)
    (let ((conn (cauldron.crucible:put-flash conn :success "Record deleted")))
      (redirect conn (format nil "/app/~A/objects/~A" slug object-name)))))

;;; --- Objects index (list all object types) ---

(defun objects-index (conn)
  "GET /app/:slug/objects — List all custom objects."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (company (cauldron.crucible:conn-get-assign conn :current-company))
         (slug (gethash "slug" company))
         (objects (list-custom-objects db-conn))
         (content
           (cauldron.alembic:html
             (:div :class "page-header"
               (:h2 "Objects"))
             (:div :class "module-grid"
               (if objects
                   (cauldron.alembic:for-each (obj objects)
                     (let ((name (gethash "name" obj))
                           (label (gethash "label" obj))
                           (system-p (gethash "system_p" obj)))
                       `(:div :class "module-card"
                          (:h3 (:a :href ,(format nil "/app/~A/objects/~A" slug name) ,label))
                          (:p ,(format nil "Table: ~A~A" name (if system-p " (system)" ""))))))
                   '((:p "No objects defined yet")))))))
    (cauldron.crucible:conn-put-resp-body conn (app-layout conn "Objects" content))
    conn))

;;; --- Form generation ---

(defun generic-form-html (slug object-name fields &key data action db-conn relations)
  "Generate an HTML form from field metadata.
DATA is an alist of pre-filled values. ACTION is the form submit URL.
DB-CONN and RELATIONS enable FK dropdown rendering."
  (let ((form-action (or action (format nil "/app/~A/objects/~A" slug object-name))))
    (cauldron.alembic:html
      (:form :method "POST" :action form-action :class "record-form"
        (:input :type "hidden" :name "_csrf_token" :value "")  ; filled by plug
        (cauldron.alembic:for-each (f fields)
          (let* ((name (gethash "name" f))
                 (label (gethash "label" f))
                 (field-type (gethash "field_type" f))
                 (required (gethash "required_p" f))
                 (input-type (field-type-to-input field-type))
                 (value (or (cdr (assoc name data :test #'string=)) ""))
                 ;; Check if this field is a FK (belongs_to relation)
                 (fk-rel (find name (or relations nil)
                               :key (lambda (r) (gethash "foreign_key" r))
                               :test #'string=)))
            (if fk-rel
                ;; Render as <select> dropdown for FK fields
                (let ((options (when db-conn
                                 (get-fk-options db-conn (gethash "target_object" fk-rel)))))
                  `(:div :class "form-group"
                     (:label :for ,name ,(or (gethash "label" fk-rel) label)
                       ,(if required " *" ""))
                     (:select :name ,name :id ,name :class "form-control"
                              ,@(when required '(:required "required"))
                       (:option :value "" "— Select —")
                       ,@(mapcar (lambda (opt)
                                   (let ((opt-id (format nil "~A" (car opt)))
                                         (opt-name (cdr opt)))
                                     `(:option :value ,opt-id
                                               ,@(when (string= value opt-id)
                                                   '(:selected "selected"))
                                               ,opt-name)))
                                 (or options nil)))))
                (if (string= input-type "textarea")
                    `(:div :class "form-group"
                       (:label :for ,name ,label
                         ,(if required " *" ""))
                       (:textarea :name ,name :id ,name
                                  :rows "4" :class "form-control"
                                  ,value))
                    (if (string= input-type "checkbox")
                        `(:div :class "form-group"
                           (:label
                             (:input :type "checkbox" :name ,name :value "true"
                                     ,@(when (member value '("true" "t" "1") :test #'string-equal)
                                         '(:checked "checked")))
                             " " ,label))
                        `(:div :class "form-group"
                           (:label :for ,name ,label
                             ,(if required " *" ""))
                           (:input :type ,input-type :name ,name :id ,name
                                   :value ,value :class "form-control"
                                   ,@(when required '(:required "required")))))))))
        (:div :class "form-actions"
          (:button :type "submit" :class "btn btn-primary" "Save")
          (:a :href (format nil "/app/~A/objects/~A" slug object-name)
              :class "btn btn-secondary" "Cancel"))))))

