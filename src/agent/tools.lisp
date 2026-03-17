;;;; agent/tools.lisp — Tool auto-generation and RBAC wrapping
;;;; Phase 34C: Structs/format/execute moved to cauldron.llm
(in-package :crucible-works)

;;; --- Tool Auto-Generation from Schema Metadata ---

(defun %field-to-param (field)
  "Convert a _custom_fields hash-table to a tool-parameter."
  (cauldron.llm:make-tool-parameter
   :name (gethash "name" field)
   :type (let ((ft (gethash "field_type" field)))
           (cond
             ((member ft '("integer" "number" "currency") :test #'string=) "integer")
             ((string= ft "boolean") "boolean")
             (t "string")))
   :description (format nil "~A (~A)" (gethash "label" field) (gethash "field_type" field))
   :required-p (gethash "required_p" field)))

(defun %get-arg (args key)
  "Get a value from args hash-table by string key."
  (when (hash-table-p args)
    (gethash key args)))

(defun generate-object-tools (conn object-name)
  "Generate 5 agent-tools (list, get, create, update, delete) for OBJECT-NAME."
  (let* ((fields (list-custom-fields conn object-name))
         (field-params (mapcar #'%field-to-param fields))
         (safe-name (substitute #\_ #\- object-name)))
    (list
     ;; list_{name}
     (cauldron.llm:make-agent-tool
      :name (format nil "list_~A" safe-name)
      :description (format nil "List ~A records. Supports filtering and pagination." object-name)
      :parameters (list
                   (cauldron.llm:make-tool-parameter :name "limit" :type "integer"
                                        :description "Max records to return (default 50)")
                   (cauldron.llm:make-tool-parameter :name "offset" :type "integer"
                                        :description "Number of records to skip"))
      :handler (lambda (conn args)
                 (let ((limit (or (%get-arg args "limit") 50))
                       (offset (or (%get-arg args "offset") 0)))
                   (list-records conn object-name
                                 :limit (if (integerp limit) limit
                                            (parse-integer (princ-to-string limit) :junk-allowed t))
                                 :offset (if (integerp offset) offset
                                             (parse-integer (princ-to-string offset) :junk-allowed t))))))
     ;; get_{name}
     (cauldron.llm:make-agent-tool
      :name (format nil "get_~A" safe-name)
      :description (format nil "Get a single ~A record by ID." object-name)
      :parameters (list
                   (cauldron.llm:make-tool-parameter :name "id" :type "integer"
                                        :description "Record ID" :required-p t))
      :handler (lambda (conn args)
                 (let ((id (%get-arg args "id")))
                   (get-record conn object-name id))))
     ;; create_{name}
     (cauldron.llm:make-agent-tool
      :name (format nil "create_~A" safe-name)
      :description (format nil "Create a new ~A record." object-name)
      :parameters (copy-list field-params)
      :handler (lambda (conn args)
                 (let ((data (make-hash-table :test 'equal)))
                   (when (hash-table-p args)
                     (maphash (lambda (k v)
                                (setf (gethash k data) v))
                              args))
                   (create-record conn object-name data)))
      :destructive-p nil)
     ;; update_{name}
     (cauldron.llm:make-agent-tool
      :name (format nil "update_~A" safe-name)
      :description (format nil "Update an existing ~A record." object-name)
      :parameters (cons (cauldron.llm:make-tool-parameter :name "id" :type "integer"
                                              :description "Record ID" :required-p t)
                        (copy-list field-params))
      :handler (lambda (conn args)
                 (let ((id (%get-arg args "id"))
                       (data (make-hash-table :test 'equal)))
                   (when (hash-table-p args)
                     (maphash (lambda (k v)
                                (unless (string= k "id")
                                  (setf (gethash k data) v)))
                              args))
                   (update-record conn object-name id data)))
      :destructive-p nil)
     ;; delete_{name}
     (cauldron.llm:make-agent-tool
      :name (format nil "delete_~A" safe-name)
      :description (format nil "Delete a ~A record by ID. This is destructive and cannot be undone." object-name)
      :parameters (list
                   (cauldron.llm:make-tool-parameter :name "id" :type "integer"
                                        :description "Record ID" :required-p t))
      :handler (lambda (conn args)
                 (let ((id (%get-arg args "id")))
                   (delete-record conn object-name id)))
      :destructive-p t))))

(defun generate-generic-tools ()
  "Generate generic tools not tied to a specific object."
  (list
   (cauldron.llm:make-agent-tool
    :name "search_kb"
    :description "Search the knowledge base for documents matching a query."
    :parameters (list (cauldron.llm:make-tool-parameter :name "query" :type "string"
                                            :description "Search query" :required-p t))
    :handler (lambda (conn args)
               (search-documents conn (%get-arg args "query"))))
   (cauldron.llm:make-agent-tool
    :name "get_schema"
    :description "Get the full schema definition (all objects and their fields)."
    :parameters nil
    :handler (lambda (conn args)
               (declare (ignore args))
               (export-schema-json conn)))
   (cauldron.llm:make-agent-tool
    :name "list_objects"
    :description "List all available objects (tables) in the current schema."
    :parameters nil
    :handler (lambda (conn args)
               (declare (ignore args))
               (list-custom-objects conn)))
   (cauldron.llm:make-agent-tool
    :name "link_records"
    :description "Create a link between two records."
    :parameters (list
                 (cauldron.llm:make-tool-parameter :name "source_object" :type "string"
                                      :description "Source object name" :required-p t)
                 (cauldron.llm:make-tool-parameter :name "source_id" :type "integer"
                                      :description "Source record ID" :required-p t)
                 (cauldron.llm:make-tool-parameter :name "target_object" :type "string"
                                      :description "Target object name" :required-p t)
                 (cauldron.llm:make-tool-parameter :name "target_id" :type "integer"
                                      :description "Target record ID" :required-p t))
    :handler (lambda (conn args)
               (link-records conn
                             :source-object (%get-arg args "source_object")
                             :source-id (%get-arg args "source_id")
                             :target-object (%get-arg args "target_object")
                             :target-id (%get-arg args "target_id")))
    :destructive-p nil)
   (cauldron.llm:make-agent-tool
    :name "unlink_records"
    :description "Remove a link between two records."
    :parameters (list
                 (cauldron.llm:make-tool-parameter :name "source_object" :type "string"
                                      :description "Source object name" :required-p t)
                 (cauldron.llm:make-tool-parameter :name "source_id" :type "integer"
                                      :description "Source record ID" :required-p t)
                 (cauldron.llm:make-tool-parameter :name "target_object" :type "string"
                                      :description "Target object name" :required-p t)
                 (cauldron.llm:make-tool-parameter :name "target_id" :type "integer"
                                      :description "Target record ID" :required-p t))
    :handler (lambda (conn args)
               (unlink-records conn
                               :source-object (%get-arg args "source_object")
                               :source-id (%get-arg args "source_id")
                               :target-object (%get-arg args "target_object")
                               :target-id (%get-arg args "target_id")))
    :destructive-p nil)
   (cauldron.llm:make-agent-tool
    :name "count_records"
    :description "Count the total number of records for an object."
    :parameters (list (cauldron.llm:make-tool-parameter :name "object_name" :type "string"
                                            :description "Object name" :required-p t))
    :handler (lambda (conn args)
               (let ((count (count-records conn (%get-arg args "object_name"))))
                 (list (cons "count" count)
                       (cons "object" (%get-arg args "object_name"))))))))

(defun generate-all-tools (conn)
  "Generate the complete tool list for a company: per-object + generic."
  (let ((tools (copy-list (generate-generic-tools)))
        (objects (list-custom-objects conn)))
    (dolist (obj objects)
      (let ((name (gethash "name" obj)))
        (setf tools (append tools (generate-object-tools conn name)))))
    tools))

;;; --- RBAC Wrapping ---

(defun %action-for-tool (tool-name)
  "Determine the RBAC action for a tool based on its name prefix."
  (cond
    ((or (search "list_" tool-name) (search "get_" tool-name)
         (string= tool-name "search_kb") (string= tool-name "get_schema")
         (string= tool-name "list_objects") (string= tool-name "count_records"))
     :list)
    ((search "create_" tool-name) :create)
    ((search "update_" tool-name) :update)
    ((search "delete_" tool-name) :delete)
    ((string= tool-name "link_records") :link)
    ((string= tool-name "unlink_records") :unlink)
    (t :list)))

(defun wrap-tools-with-rbac (tools role)
  "Return new tool list where each handler checks role-allows-p before executing.
Read-only tools (list/get) are always allowed."
  (mapcar (lambda (tool)
            (let* ((action (%action-for-tool (cauldron.llm:agent-tool-name tool)))
                   (original-handler (cauldron.llm:agent-tool-handler tool)))
              (if (member action '(:list :get) :test #'eq)
                  tool  ; read tools pass through unchanged
                  (let ((new-tool (cauldron.llm:copy-agent-tool tool)))
                    (setf (cauldron.llm:agent-tool-handler new-tool)
                          (lambda (conn args)
                            (if (cauldron.crucible:role-allows-p role action)
                                (funcall original-handler conn args)
                                (format nil "Permission denied: your role (~A) cannot ~A records"
                                        role (string-downcase (symbol-name action))))))
                    new-tool))))
          tools))
