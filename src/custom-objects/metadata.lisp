;;;; custom-objects/metadata.lisp — CRUD for custom object/field metadata
(in-package :crucible-works)

;;; --- Custom Objects ---

(defun create-custom-object (conn &key name label)
  "Create a custom object. Auto-generates table_name from name."
  (unless (and name label)
    (error "create-custom-object requires :name and :label"))
  (let ((table-name (substitute #\_ #\- (string-downcase name))))
    ;; Insert metadata
    (let ((obj (first (cauldron.db:query conn
                "INSERT INTO _custom_objects (name, label, table_name, system_p)
                 VALUES ($1, $2, $3, false) RETURNING *"
                name label table-name))))
      ;; Create the actual table with just id and timestamps
      (cauldron.db:execute-sql conn
        (format nil "CREATE TABLE ~A (
                       id SERIAL PRIMARY KEY,
                       created_at TIMESTAMPTZ DEFAULT NOW(),
                       updated_at TIMESTAMPTZ DEFAULT NOW()
                     )" table-name))
      obj)))

(defun list-custom-objects (conn)
  "List all objects (system and custom) from metadata."
  (cauldron.db:query conn
    "SELECT * FROM _custom_objects ORDER BY system_p DESC, name"))

(defun find-custom-object (conn name)
  "Find an object by name. Returns hash-table or NIL."
  (first (cauldron.db:query conn
    "SELECT * FROM _custom_objects WHERE name = $1"
    name)))

(defun delete-custom-object (conn name)
  "Delete a custom object and its table. Refuses to delete system objects."
  (let ((obj (find-custom-object conn name)))
    (unless obj (error "Object ~S not found" name))
    (when (gethash "system_p" obj)
      (error "Cannot delete system object ~S" name))
    (let ((table-name (gethash "table_name" obj)))
      (cauldron.db:execute-sql conn (format nil "DROP TABLE IF EXISTS ~A CASCADE" table-name))
      (cauldron.db:execute-sql conn "DELETE FROM _custom_objects WHERE name = $1" name))))

;;; --- Custom Fields ---

(defun add-custom-field (conn &key object-name name label (field-type "text") required-p default-value options)
  "Add a field to a custom object. Creates the column in the table."
  (unless (and object-name name label)
    (error "add-custom-field requires :object-name, :name, and :label"))
  (let ((obj (find-custom-object conn object-name)))
    (unless obj (error "Object ~S not found" object-name))
    (let* ((object-id (gethash "id" obj))
           (table-name (gethash "table_name" obj))
           (pg-type (field-type-to-pg field-type))
           (col-name (substitute #\_ #\- (string-downcase name))))
      ;; Add column to table
      (cauldron.db:execute-sql conn
        (format nil "ALTER TABLE ~A ADD COLUMN ~A ~A~A"
                table-name col-name pg-type
                (if default-value
                    (format nil " DEFAULT '~A'" default-value)
                    "")))
      ;; Insert field metadata
      (first (cauldron.db:query conn
        "INSERT INTO _custom_fields (object_id, name, label, field_type, required_p, default_value, options)
         VALUES ($1, $2, $3, $4, $5, $6, $7) RETURNING *"
        object-id col-name label field-type (if required-p "t" nil) default-value options)))))

(defun list-custom-fields (conn object-name)
  "List all fields for an object."
  (let ((obj (find-custom-object conn object-name)))
    (unless obj (error "Object ~S not found" object-name))
    (cauldron.db:query conn
      "SELECT * FROM _custom_fields WHERE object_id = $1 ORDER BY position, id"
      (gethash "id" obj))))

(defun field-type-to-pg (field-type)
  "Map a field type string to a PostgreSQL type."
  (cond
    ((string-equal field-type "text") "TEXT")
    ((string-equal field-type "email") "TEXT")
    ((string-equal field-type "phone") "TEXT")
    ((string-equal field-type "number") "NUMERIC")
    ((string-equal field-type "integer") "INTEGER")
    ((string-equal field-type "boolean") "BOOLEAN")
    ((string-equal field-type "date") "DATE")
    ((string-equal field-type "datetime") "TIMESTAMPTZ")
    ((string-equal field-type "enum") "TEXT")
    ((string-equal field-type "url") "TEXT")
    ((string-equal field-type "textarea") "TEXT")
    (t "TEXT")))
