;;;; custom-objects/relations.lisp — Entity graph via _relations table
(in-package :crucible-works)

(defun link-records (conn &key source-object source-id target-object target-id (relation-type "related"))
  "Create a link between two records."
  (first (cauldron.db:query conn
    "INSERT INTO _relations (source_object, source_id, target_object, target_id, relation_type)
     VALUES ($1, $2, $3, $4, $5) RETURNING *"
    source-object source-id target-object target-id relation-type)))

(defun unlink-records (conn &key source-object source-id target-object target-id)
  "Remove a link between two records."
  (cauldron.db:execute-sql conn
    "DELETE FROM _relations WHERE source_object = $1 AND source_id = $2
     AND target_object = $3 AND target_id = $4"
    source-object source-id target-object target-id))

(defun linked-to (conn &key source-object source-id)
  "Get all records linked FROM this record."
  (cauldron.db:query conn
    "SELECT * FROM _relations WHERE source_object = $1 AND source_id = $2
     ORDER BY created_at"
    source-object source-id))

(defun linked-from (conn &key target-object target-id)
  "Get all records linked TO this record."
  (cauldron.db:query conn
    "SELECT * FROM _relations WHERE target_object = $1 AND target_id = $2
     ORDER BY created_at"
    target-object target-id))

(defun all-links (conn &key object-name record-id)
  "Get all links for a record (both directions)."
  (cauldron.db:query conn
    "SELECT * FROM _relations
     WHERE (source_object = $1 AND source_id = $2)
        OR (target_object = $1 AND target_id = $2)
     ORDER BY created_at"
    object-name record-id))

;;; --- Schema-level relation metadata (Phase 31) ---

(defun list-schema-relations (conn object-name)
  "Return all schema-level relations for an object (both belongs_to and has_many)."
  (cauldron.db:query conn
    "SELECT * FROM _custom_relations
     WHERE source_object = $1
     ORDER BY relation_type, target_object"
    object-name))

(defun find-belongs-to-relations (conn object-name)
  "Return belongs_to relations for an object (for form dropdowns)."
  (cauldron.db:query conn
    "SELECT * FROM _custom_relations
     WHERE source_object = $1 AND relation_type = 'belongs_to'
     ORDER BY target_object"
    object-name))

(defun find-has-many-relations (conn object-name)
  "Return has_many relations for an object (for show page panels)."
  (cauldron.db:query conn
    "SELECT * FROM _custom_relations
     WHERE source_object = $1 AND relation_type = 'has_many'
     ORDER BY target_object"
    object-name))

(defun add-schema-relation (conn &key source-object target-object relation-type foreign-key label on-delete)
  "Add a schema-level relation between two objects."
  (first (cauldron.db:query conn
    "INSERT INTO _custom_relations (source_object, target_object, relation_type, foreign_key, label, on_delete)
     VALUES ($1, $2, $3, $4, $5, $6) RETURNING *"
    source-object target-object relation-type foreign-key
    (or label (string-capitalize (substitute #\Space #\_ target-object)))
    (or on-delete "nullify"))))

(defun remove-schema-relation (conn id)
  "Remove a schema-level relation by ID (only non-system relations)."
  (cauldron.db:execute-sql conn
    "DELETE FROM _custom_relations WHERE id = $1 AND system_p = FALSE" id))

(defun get-fk-options (conn target-object &key (limit 200))
  "Fetch id + primary display field from target table for FK dropdowns.
Returns alist of (id . display-name) pairs, capped at LIMIT rows."
  (let* ((obj (find-custom-object conn target-object)))
    (when obj
      (let* ((table (gethash "table_name" obj))
             (fields (list-custom-fields conn target-object))
             (display-field (if fields
                                (gethash "name" (first fields))
                                "id"))
             (rows (cauldron.db:query conn
                     (format nil "SELECT id, ~A AS display_name FROM ~A ORDER BY ~A LIMIT ~D"
                             display-field table display-field limit))))
        (mapcar (lambda (row)
                  (cons (gethash "id" row)
                        (format nil "~A" (or (gethash "display_name" row) (gethash "id" row)))))
                rows)))))
