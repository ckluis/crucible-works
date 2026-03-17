;;;; web/admin.lisp — Custom object management UI
(in-package :crucible-works)

;;; --- Admin: List objects ---

(defun admin-objects-index (conn)
  "GET /app/:slug/admin/objects — List all custom objects with field counts."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (company (cauldron.crucible:conn-get-assign conn :current-company))
         (slug (gethash "slug" company))
         (objects (list-custom-objects db-conn))
         (content
           (cauldron.alembic:html
             (:div :class "page-header"
               (:h2 "Manage Objects")
               (:a :href (format nil "/app/~A/admin/objects/new" slug)
                   :class "btn btn-primary" "New Object"))
             (:table :class "data-table"
               (:thead
                 (:tr
                   (:th "Name")
                   (:th "Label")
                   (:th "Table")
                   (:th "System?")
                   (:th "Actions")))
               (:tbody
                 (if objects
                     (cauldron.alembic:for-each (obj objects)
                       (let ((name (gethash "name" obj))
                             (label (gethash "label" obj))
                             (table-name (gethash "table_name" obj))
                             (system-p (gethash "system_p" obj)))
                         `(:tr
                            (:td ,name)
                            (:td ,label)
                            (:td ,table-name)
                            (:td ,(if system-p "Yes" "No"))
                            (:td
                              (:a :href ,(format nil "/app/~A/admin/objects/~A/fields" slug name)
                                  :class "btn btn-secondary btn-sm" "Fields")
                              ,(unless system-p
                                 `(:form :method "POST"
                                         :action ,(format nil "/app/~A/admin/objects/~A/delete" slug name)
                                         :style "display:inline"
                                    (:button :type "submit" :class "btn btn-danger btn-sm"
                                             :onclick "return confirm('Delete this object and all its data?')"
                                             "Delete")))))))
                     '((:tr (:td :colspan "5" "No objects defined")))))))))
    (cauldron.crucible:conn-put-resp-body conn (app-layout conn "Manage Objects" content))
    conn))

;;; --- Admin: New object form ---

(defun admin-objects-new (conn)
  "GET /app/:slug/admin/objects/new — Form to create a custom object."
  (let* ((company (cauldron.crucible:conn-get-assign conn :current-company))
         (slug (gethash "slug" company))
         (content
           (cauldron.alembic:html
             (:div :class "page-header"
               (:h2 "New Object"))
             (:form :method "POST" :action (format nil "/app/~A/admin/objects" slug) :class "record-form"
               (:div :class "form-group"
                 (:label :for "name" "Name (lowercase, no spaces)")
                 (:input :type "text" :name "name" :id "name" :class "form-control"
                         :pattern "[a-z][a-z0-9_]*" :required "required"
                         :placeholder "e.g. projects"))
               (:div :class "form-group"
                 (:label :for "label" "Label (display name)")
                 (:input :type "text" :name "label" :id "label" :class "form-control"
                         :required "required" :placeholder "e.g. Projects"))
               (:div :class "form-actions"
                 (:button :type "submit" :class "btn btn-primary" "Create Object")
                 (:a :href (format nil "/app/~A/admin/objects" slug)
                     :class "btn btn-secondary" "Cancel"))))))
    (cauldron.crucible:conn-put-resp-body conn (app-layout conn "New Object" content))
    conn))

;;; --- Admin: Create object ---

(defun admin-objects-create (conn)
  "POST /app/:slug/admin/objects — Create a custom object."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (company (cauldron.crucible:conn-get-assign conn :current-company))
         (slug (gethash "slug" company))
         (name (get-body-field conn "name"))
         (label (get-body-field conn "label")))
    (handler-case
        (progn
          (create-custom-object db-conn :name name :label label)
          (let ((conn (cauldron.crucible:put-flash conn :success
                        (format nil "Object '~A' created" name))))
            (redirect conn (format nil "/app/~A/admin/objects/~A/fields" slug name))))
      (error (e)
        (let ((conn (cauldron.crucible:put-flash conn :error (format nil "~A" e))))
          (redirect conn (format nil "/app/~A/admin/objects/new" slug)))))))

;;; --- Admin: Delete object ---

(defun admin-objects-delete (conn)
  "POST /app/:slug/admin/objects/:name/delete — Delete a custom object."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (company (cauldron.crucible:conn-get-assign conn :current-company))
         (slug (gethash "slug" company))
         (name (cdr (assoc "name" (cauldron.crucible:conn-params conn) :test #'string=))))
    (handler-case
        (progn
          (delete-custom-object db-conn name)
          (let ((conn (cauldron.crucible:put-flash conn :success
                        (format nil "Object '~A' deleted" name))))
            (redirect conn (format nil "/app/~A/admin/objects" slug))))
      (error (e)
        (let ((conn (cauldron.crucible:put-flash conn :error (format nil "~A" e))))
          (redirect conn (format nil "/app/~A/admin/objects" slug)))))))

;;; --- Admin: Manage fields ---

(defun admin-fields-index (conn)
  "GET /app/:slug/admin/objects/:name/fields — List and add fields."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (company (cauldron.crucible:conn-get-assign conn :current-company))
         (slug (gethash "slug" company))
         (name (cdr (assoc "name" (cauldron.crucible:conn-params conn) :test #'string=)))
         (obj (find-custom-object db-conn name)))
    (unless obj
      (cauldron.crucible:conn-put-resp-body conn "Object not found")
      (cauldron.crucible:conn-put-status conn 404)
      (return-from admin-fields-index conn))
    (let* ((fields (list-custom-fields db-conn name))
           (schema-rels (ignore-errors (list-schema-relations db-conn name)))
           (relations-html
             (when schema-rels
               (cauldron.alembic:html
                 (:h3 "Relations")
                 (:table :class "data-table"
                   (:thead
                     (:tr (:th "Type") (:th "Target") (:th "FK Column") (:th "Label") (:th "On Delete")))
                   (:tbody
                     (cauldron.alembic:for-each (rel schema-rels)
                       `(:tr
                          (:td ,(gethash "relation_type" rel))
                          (:td ,(gethash "target_object" rel))
                          (:td ,(gethash "foreign_key" rel))
                          (:td ,(or (gethash "label" rel) "—"))
                          (:td ,(or (gethash "on_delete" rel) "nullify")))))))))
           (target-options-html
             (let ((all-objects (list-custom-objects db-conn)))
               (cauldron.alembic:html
                 (cauldron.alembic:for-each (o (remove-if (lambda (o) (string= (gethash "name" o) name))
                                                          all-objects))
                   `(:option :value ,(gethash "name" o) ,(gethash "label" o))))))
           (content
             (cauldron.alembic:html
               (:div :class "page-header"
                 (:h2 (format nil "Fields: ~A" (gethash "label" obj)))
                 (:a :href (format nil "/app/~A/admin/objects" slug)
                     :class "btn btn-secondary" "Back to Objects"))
               ;; Existing fields
               (:table :class "data-table"
                 (:thead
                   (:tr
                     (:th "Name") (:th "Label") (:th "Type") (:th "Required")))
                 (:tbody
                   (if fields
                       (cauldron.alembic:for-each (f fields)
                         `(:tr
                            (:td ,(gethash "name" f))
                            (:td ,(gethash "label" f))
                            (:td ,(gethash "field_type" f))
                            (:td ,(if (gethash "required_p" f) "Yes" "No"))))
                       '((:tr (:td :colspan "4" "No fields yet"))))))
               ;; Add field form
               (:h3 "Add Field")
               (:form :method "POST"
                      :action (format nil "/app/~A/admin/objects/~A/fields" slug name)
                      :class "record-form"
                 (:div :class "form-group"
                   (:label :for "field_name" "Field Name")
                   (:input :type "text" :name "field_name" :id "field_name" :class "form-control"
                           :required "required" :placeholder "e.g. due_date"))
                 (:div :class "form-group"
                   (:label :for "field_label" "Label")
                   (:input :type "text" :name "field_label" :id "field_label" :class "form-control"
                           :required "required" :placeholder "e.g. Due Date"))
                 (:div :class "form-group"
                   (:label :for "field_type" "Type")
                   (:select :name "field_type" :id "field_type" :class "form-control"
                     (:option :value "text" "Text")
                     (:option :value "textarea" "Textarea")
                     (:option :value "email" "Email")
                     (:option :value "phone" "Phone")
                     (:option :value "url" "URL")
                     (:option :value "number" "Number")
                     (:option :value "integer" "Integer")
                     (:option :value "money" "Money")
                     (:option :value "boolean" "Boolean")
                     (:option :value "date" "Date")
                     (:option :value "datetime" "Date/Time")
                     (:option :value "enum" "Enum")
                     (:option :value "json" "JSON")
                     (:option :value "relation" "Relation (belongs to)")))
                 ;; Target object selector (visible when type is "relation")
                 (:div :class "form-group" :id "relation-target-group"
                   (:label :for "relation_target" "Related Object")
                   (:select :name "relation_target" :id "relation_target" :class "form-control"
                     (:option :value "" "— Select target object —")
                     (cauldron.alembic:raw target-options-html)))
                 (:div :class "form-group"
                   (:label
                     (:input :type "checkbox" :name "required" :value "true")
                     " Required"))
                 (:div :class "form-actions"
                   (:button :type "submit" :class "btn btn-primary" "Add Field")))
               ;; Schema relations display
               (when relations-html
                 (cauldron.alembic:raw relations-html)))))
      (cauldron.crucible:conn-put-resp-body conn (app-layout conn "Manage Fields" content))
      conn)))

;;; --- Admin: Add field ---


(defun admin-fields-create (conn)
  "POST /app/:slug/admin/objects/:name/fields — Add a field to an object."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (company (cauldron.crucible:conn-get-assign conn :current-company))
         (slug (gethash "slug" company))
         (object-name (cdr (assoc "name" (cauldron.crucible:conn-params conn) :test #'string=)))
         (field-name (get-body-field conn "field_name"))
         (field-label (get-body-field conn "field_label"))
         (field-type (or (get-body-field conn "field_type") "text"))
         (relation-target (get-body-field conn "relation_target"))
         (required-p (string= (or (get-body-field conn "required") "") "true")))
    (handler-case
        (progn
          (if (string= field-type "relation")
              ;; Relation field: create INTEGER column + FK constraint + _custom_relations rows
              (progn
                (unless (and relation-target (not (string= relation-target "")))
                  (error "Relation field requires a target object"))
                (add-custom-field db-conn
                  :object-name object-name
                  :name field-name
                  :label field-label
                  :field-type "integer"
                  :required-p required-p)
                ;; Add FK constraint
                (let ((table (gethash "table_name" (find-custom-object db-conn object-name)))
                      (ref-table (gethash "table_name" (find-custom-object db-conn relation-target))))
                  (cauldron.db:execute-sql db-conn
                    (format nil "ALTER TABLE ~A ADD CONSTRAINT fk_~A_~A FOREIGN KEY (~A) REFERENCES ~A(id)"
                            table object-name field-name field-name ref-table)))
                ;; Create _custom_relations rows (belongs_to + has_many)
                (add-schema-relation db-conn
                  :source-object object-name :target-object relation-target
                  :relation-type "belongs_to" :foreign-key field-name
                  :label field-label)
                (add-schema-relation db-conn
                  :source-object relation-target :target-object object-name
                  :relation-type "has_many" :foreign-key field-name
                  :label (string-capitalize (substitute #\Space #\_ object-name))))
              ;; Normal field
              (add-custom-field db-conn
                :object-name object-name
                :name field-name
                :label field-label
                :field-type field-type
                :required-p required-p))
          (let ((conn (cauldron.crucible:put-flash conn :success
                        (format nil "Field '~A' added" field-name))))
            (redirect conn (format nil "/app/~A/admin/objects/~A/fields" slug object-name))))
      (error (e)
        (let ((conn (cauldron.crucible:put-flash conn :error (format nil "~A" e))))
          (redirect conn (format nil "/app/~A/admin/objects/~A/fields" slug object-name)))))))

;;; --- Admin: Company Settings ---

(defun admin-settings (conn)
  "GET /app/:slug/admin/settings — Company settings page."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (company (cauldron.crucible:conn-get-assign conn :current-company))
         (slug (gethash "slug" company))
         (company-id (gethash "id" company))
         (active-templates (list-company-templates db-conn company-id))
         (available-templates '())
         (content
           (progn
             ;; Collect all registered templates
             (maphash (lambda (name tdef)
                        (declare (ignore tdef))
                        (push name available-templates))
                      *templates*)
             (cauldron.alembic:html
               (:div :class "page-header"
                 (:h2 "Company Settings"))
               (:div :class "settings-section"
                 (:h3 "Company Info")
                 (:p (:strong "Name: ") (gethash "name" company))
                 (:p (:strong "Slug: ") slug)
                 (:p (:strong "Business Type: ") (gethash "business_type" company)))
               (:div :class "settings-section"
                 (:h3 "Active Templates")
                 (if active-templates
                     `(:ul ,@(mapcar (lambda (t-name)
                                       `(:li (:span :class "badge" ,t-name)))
                                     active-templates))
                     '(:p "No templates active.")))
               (:div :class "settings-section"
                 (:h3 "Add Template")
                 (let ((inactive (remove-if (lambda (name)
                                              (member name active-templates :test #'string=))
                                            available-templates)))
                   (if inactive
                       `(:div ,@(mapcar (lambda (tname)
                                          `(:form :method "POST"
                                                  :action ,(format nil "/app/~A/admin/templates/add" slug)
                                                  :style "display:inline-block;margin-right:0.5rem;margin-bottom:0.5rem"
                                            (:input :type "hidden" :name "template_name" :value ,tname)
                                            (:button :type "submit" :class "btn btn-primary btn-sm"
                                                     ,(format nil "Add ~A" tname))))
                                        inactive))
                       '(:p "All available templates are active."))))))))
    (cauldron.crucible:conn-put-resp-body conn (app-layout conn "Company Settings" content))
    conn))

(defun admin-add-template (conn)
  "POST /app/:slug/admin/templates/add — Add a template to the company."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (company (cauldron.crucible:conn-get-assign conn :current-company))
         (slug (gethash "slug" company))
         (company-id (gethash "id" company))
         (schema-name (gethash "schema_name" company))
         (template-name (get-body-field conn "template_name")))
    (handler-case
        (let ((template (find-template template-name)))
          (unless template
            (error "Template '~A' not found" template-name))
          ;; Add template to company record
          (add-template-to-company db-conn company-id template-name)
          ;; Provision new template tables in company schema
          (cauldron.db:set-search-path db-conn schema-name "public")
          (unwind-protect
              (funcall (template-def-provision-fn template) db-conn)
            (cauldron.db:execute-sql db-conn "SET search_path TO public"))
          (let ((conn (cauldron.crucible:put-flash conn :success
                        (format nil "Template '~A' added" template-name))))
            (redirect conn (format nil "/app/~A/admin/settings" slug))))
      (error (e)
        (let ((conn (cauldron.crucible:put-flash conn :error (format nil "~A" e))))
          (redirect conn (format nil "/app/~A/admin/settings" slug)))))))
