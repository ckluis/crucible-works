;;;; cli/object-commands.lisp - CLI commands for custom object/field management
(in-package :crucible-works)

(defun resolve-company-schema (conn slug)
  "Find company by slug and return schema_name, or NIL."
  (let ((company (find-company-by-slug conn slug)))
    (when company
      (gethash "schema_name" company))))

(defmacro with-company-context ((conn-var schema-var slug pool) &body body)
  "Execute BODY with conn checked out and search_path set to company schema.
Returns emit-error result if company not found."
  (let ((pool-var (gensym "POOL")))
    `(let ((,pool-var ,pool))
       (cauldron.db:with-pool-connection (,conn-var ,pool-var)
         (let ((,schema-var (resolve-company-schema ,conn-var ,slug)))
           (if (null ,schema-var)
               (cauldron.cli:emit-error (format nil "Company ~S not found" ,slug)
                                         :use-hint "cauldron company list")
               (progn
                 (cauldron.db:set-search-path ,conn-var ,schema-var "public")
                 (unwind-protect (locally ,@body)
                   (cauldron.db:execute-sql ,conn-var "SET search_path TO public")))))))))

;; cauldron object create --company SLUG --name NAME --label LABEL
(cauldron.cli:defcommand "object create"
  (:description "Create a custom object"
   :options (("--company" :required t :description "Company slug")
             ("--name" :required t :description "Object name")
             ("--label" :required t :description "Display label")))
  (let ((slug (cauldron.cli:get-arg args "--company"))
        (name (cauldron.cli:get-arg args "--name"))
        (label (cauldron.cli:get-arg args "--label")))
    (with-company-context (conn schema slug cauldron.cli:*cli-pool*)
      (declare (ignore schema))
      (handler-case
          (let ((obj (create-custom-object conn :name name :label label)))
            (cauldron.cli:emit :data obj :message "Object created")
            0)
        (error (e)
          (cauldron.cli:emit-error (format nil "~A" e))
          1)))))

;; cauldron object list --company SLUG
(cauldron.cli:defcommand "object list"
  (:description "List objects in a company"
   :options (("--company" :required t :description "Company slug")))
  (let ((slug (cauldron.cli:get-arg args "--company")))
    (with-company-context (conn schema slug cauldron.cli:*cli-pool*)
      (declare (ignore schema))
      (let ((objects (list-custom-objects conn)))
        (cauldron.cli:emit :data objects)
        0))))

;; cauldron field add --company SLUG --object NAME --name FIELD --label LABEL --type TYPE [--options OPTS]
(cauldron.cli:defcommand "field add"
  (:description "Add a field to an object"
   :options (("--company" :required t :description "Company slug")
             ("--object" :required t :description "Object name")
             ("--name" :required t :description "Field name")
             ("--label" :description "Display label (default: derived from name)")
             ("--type" :default "text" :description "Field type (text, number, boolean, date, enum, email, phone)")
             ("--options" :description "Comma-separated options for enum fields")
             ("--required" :description "Mark field as required")))
  (let ((slug (cauldron.cli:get-arg args "--company"))
        (object-name (cauldron.cli:get-arg args "--object"))
        (field-name (cauldron.cli:get-arg args "--name"))
        (label (cauldron.cli:get-arg args "--label"))
        (field-type (cauldron.cli:get-arg args "--type" "text"))
        (options (cauldron.cli:get-arg args "--options"))
        (required-p (cauldron.cli:get-flag args "--required")))
    (unless label (setf label (string-capitalize (substitute #\Space #\_ field-name))))
    (with-company-context (conn schema slug cauldron.cli:*cli-pool*)
      (declare (ignore schema))
      (handler-case
          (let ((field (add-custom-field conn
                        :object-name object-name
                        :name field-name
                        :label label
                        :field-type field-type
                        :required-p required-p
                        :options options)))
            (cauldron.cli:emit :data field :message "Field added")
            0)
        (error (e)
          (cauldron.cli:emit-error (format nil "~A" e)
                                   :use-hint (format nil "cauldron object list --company ~A" slug))
          1)))))

;; cauldron field list --company SLUG --object NAME
(cauldron.cli:defcommand "field list"
  (:description "List fields on an object"
   :options (("--company" :required t :description "Company slug")
             ("--object" :required t :description "Object name")))
  (let ((slug (cauldron.cli:get-arg args "--company"))
        (object-name (cauldron.cli:get-arg args "--object")))
    (with-company-context (conn schema slug cauldron.cli:*cli-pool*)
      (declare (ignore schema))
      (handler-case
          (let ((fields (list-custom-fields conn object-name)))
            (cauldron.cli:emit :data fields)
            0)
        (error (e)
          (cauldron.cli:emit-error (format nil "~A" e))
          1)))))
