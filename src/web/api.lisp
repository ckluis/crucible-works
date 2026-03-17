;;;; web/api.lisp — JSON API endpoints for LLM consumption
;;;; Phase 29: Self-documenting hypermedia API
(in-package :crucible-works)

;;; --- Relation Discovery ---

(defun discover-relations (conn object-name)
  "Discover relations for an object from _custom_relations (schema-level) and _relations (instance-level)."
  (let ((db-conn (if (typep conn 'hash-table) conn
                     (cauldron.crucible:conn-get-assign conn :db-conn)))
        (relations nil))
    ;; 1. Check _relations table for existing instance-level links
    (let ((link-rows (ignore-errors
                       (cauldron.db:query db-conn
                         "SELECT DISTINCT target_object, relation_type FROM _relations WHERE source_object = $1
                          UNION
                          SELECT DISTINCT source_object, relation_type FROM _relations WHERE target_object = $1"
                         object-name))))
      (dolist (row link-rows)
        (let ((other (gethash "target_object" row))
              (rel-type (gethash "relation_type" row)))
          (when (and other (not (string= other object-name)))
            (push (list (cons "object" other)
                        (cons "type" (or rel-type "related"))
                        (cons "via" "_relations"))
                  relations)))))
    ;; 2. Check _custom_relations for schema-level FK relations
    (let ((schema-rels (ignore-errors
                         (cauldron.db:query db-conn
                           "SELECT * FROM _custom_relations WHERE source_object = $1"
                           object-name))))
      (dolist (rel schema-rels)
        (push (list (cons "object" (gethash "target_object" rel))
                    (cons "type" (gethash "relation_type" rel))
                    (cons "via" (gethash "foreign_key" rel))
                    (cons "label" (gethash "label" rel))
                    (cons "on_delete" (gethash "on_delete" rel)))
              relations)))
    (nreverse relations)))

;;; --- Record count helper ---

(defun count-records (db-conn object-name)
  "Return the number of records for an object."
  (let ((obj (find-custom-object db-conn object-name)))
    (when obj
      (let ((table (gethash "table_name" obj)))
        (let ((row (first (cauldron.db:query db-conn
                    (format nil "SELECT COUNT(*) AS cnt FROM ~A" table)))))
          (when row (gethash "cnt" row)))))))

;;; ==================================================================
;;; GET /api/:slug — Discovery root (Step 3: 29B)
;;; ==================================================================

(defun api-root (conn)
  "GET /api/:slug — Discovery entry point. Returns company info, all objects with counts and links."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (company (cauldron.crucible:conn-get-assign conn :current-company))
         (role (cauldron.crucible:conn-get-assign conn :current-role))
         (base (cauldron.crucible:api-base-path conn))
         (objects (list-custom-objects db-conn))
         (object-list
           (mapcar (lambda (obj)
                     (let ((name (gethash "name" obj))
                           (label (gethash "label" obj)))
                       (list (cons "name" name)
                             (cons "label" label)
                             (cons "records" (or (ignore-errors (count-records db-conn name)) 0))
                             (cons "href" (format nil "~A/records/~A" base name))
                             (cons "help" (format nil "~A/help/~A" base name)))))
                   objects)))
    (cauldron.crucible:json-response conn
      (list (cons "company" (gethash "name" company))
            (cons "slug" (gethash "slug" company))
            (cons "description" (or (gethash "description" company) ""))
            (cons "objects" object-list)
            (cons "permissions" (list (cons "can_create" (cauldron.crucible:role-allows-p role :create))
                                      (cons "can_update" (cauldron.crucible:role-allows-p role :update))
                                      (cons "can_delete" (cauldron.crucible:role-allows-p role :delete))))
            (cons "_links" (list (cons "self" base)
                                  (cons "schema" (format nil "~A/schema" base))
                                  (cons "context" (format nil "~A/context" base))
                                  (cons "help" (format nil "~A/help" base))))))))

;;; ==================================================================
;;; GET /api/:slug/help — Help index (Step 4: 29C)
;;; ==================================================================

(defun api-help-index (conn)
  "GET /api/:slug/help — List all resources with field counts and links."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (base (cauldron.crucible:api-base-path conn))
         (objects (list-custom-objects db-conn))
         (resource-list
           (mapcar (lambda (obj)
                     (let* ((name (gethash "name" obj))
                            (fields (ignore-errors (list-custom-fields db-conn name))))
                       (list (cons "name" name)
                             (cons "label" (gethash "label" obj))
                             (cons "field_count" (length fields))
                             (cons "href" (format nil "~A/help/~A" base name)))))
                   objects)))
    (cauldron.crucible:json-response conn
      (list (cons "resources" resource-list)
            (cons "_links" (list (cons "self" (format nil "~A/help" base))
                                  (cons "api_root" base)
                                  (cons "schema" (format nil "~A/schema" base))
                                  (cons "context" (format nil "~A/context" base))))))))

;;; ==================================================================
;;; GET /api/:slug/help/:object — Help detail (Step 5: 29C)
;;; ==================================================================

(defun api-help-object (conn)
  "GET /api/:slug/help/:object — Deep-dive help for one object type.
Returns fields, relations, role-filtered actions with example payloads."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (role (cauldron.crucible:conn-get-assign conn :current-role))
         (base (cauldron.crucible:api-base-path conn))
         (object-name (cdr (assoc "object_name" (cauldron.crucible:conn-params conn) :test #'string=)))
         (obj (find-custom-object db-conn object-name)))
    (unless obj
      (return-from api-help-object
        (cauldron.crucible:json-error conn (format nil "Object '~A' not found" object-name) :status 404
                    :hint "Check GET /api/:slug for available objects."
                    :help-link (format nil "~A/help" base))))
    (let* ((fields (list-custom-fields db-conn object-name))
           (field-list (mapcar (lambda (f)
                                 (let ((ft (gethash "field_type" f))
                                       (req (gethash "required_p" f)))
                                   (list (cons "name" (gethash "name" f))
                                         (cons "label" (gethash "label" f))
                                         (cons "type" ft)
                                         (cons "required" (if req t nil))
                                         (cons "validation" (cauldron.crucible:describe-validation ft req))
                                         (cons "example" (cauldron.crucible:generate-example-value ft (gethash "name" f))))))
                               fields))
           (relations (discover-relations conn object-name))
           (relation-list (mapcar (lambda (r)
                                    (let ((obj-name (cdr (assoc "object" r :test #'string=))))
                                      (append r (list (cons "help" (format nil "~A/help/~A" base obj-name))))))
                                  relations))
           (records-href (format nil "~A/records/~A" base object-name))
           (actions (cauldron.crucible:build-help-actions role base object-name fields)))
      (cauldron.crucible:json-response conn
        (list (cons "object" object-name)
              (cons "label" (gethash "label" obj))
              (cons "fields" field-list)
              (cons "relations" relation-list)
              (cons "actions" actions)
              (cons "_links" (list (cons "self" (format nil "~A/help/~A" base object-name))
                                    (cons "help_index" (format nil "~A/help" base))
                                    (cons "records" records-href))))))))


;;; ==================================================================
;;; GET /api/:slug/actions/:object/:id — Per-record actions (Step 6: 29D)
;;; ==================================================================

(defun api-actions (conn)
  "GET /api/:slug/actions/:object/:id — Role-filtered actions for a specific record."
  (let* ((role (cauldron.crucible:conn-get-assign conn :current-role))
         (base (cauldron.crucible:api-base-path conn))
         (object-name (cdr (assoc "object_name" (cauldron.crucible:conn-params conn) :test #'string=)))
         (id-str (cdr (assoc "id" (cauldron.crucible:conn-params conn) :test #'string=)))
         (record-href (format nil "~A/records/~A/~A" base object-name id-str))
         (actions nil))
    ;; Get — always
    (push (cons "get" (list (cons "method" "GET")
                            (cons "href" record-href)))
          actions)
    ;; Update — member+
    (when (cauldron.crucible:role-allows-p role :update)
      (push (cons "update" (list (cons "method" "PUT")
                                  (cons "href" record-href)))
            actions))
    ;; Delete — member+
    (when (cauldron.crucible:role-allows-p role :delete)
      (push (cons "delete" (list (cons "method" "DELETE")
                                  (cons "href" record-href)))
            actions))
    ;; Link — member+
    (when (cauldron.crucible:role-allows-p role :link)
      (push (cons "link" (list (cons "method" "POST")
                                (cons "href" (format nil "~A/link" record-href))))
            actions))
    ;; Unlink — member+
    (when (cauldron.crucible:role-allows-p role :unlink)
      (push (cons "unlink" (list (cons "method" "DELETE")
                                  (cons "href" (format nil "~A/link" record-href))))
            actions))
    ;; Discover linkable objects
    (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
           (all-objs (list-custom-objects db-conn))
           (linkable (remove object-name (mapcar (lambda (o) (gethash "name" o)) all-objs)
                            :test #'string=)))
      (cauldron.crucible:json-response conn
        (list (cons "object" object-name)
              (cons "record_id" (parse-integer id-str :junk-allowed t))
              (cons "actions" (nreverse actions))
              (cons "linkable_objects" linkable)
              (cons "_links" (list (cons "self" (format nil "~A/actions/~A/~A" base object-name id-str))
                                    (cons "record" record-href)
                                    (cons "help" (format nil "~A/help/~A" base object-name)))))))))

;;; ==================================================================
;;; CRUD Endpoints (Step 7: 29E)
;;; ==================================================================

;;; --- GET /api/:slug/records/:object_name/:id ---

(defun api-get-record (conn)
  "GET /api/:slug/records/:object_name/:id — Single record with linked records."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (base (cauldron.crucible:api-base-path conn))
         (object-name (cdr (assoc "object_name" (cauldron.crucible:conn-params conn) :test #'string=)))
         (id-str (cdr (assoc "id" (cauldron.crucible:conn-params conn) :test #'string=)))
         (id (parse-integer id-str :junk-allowed t)))
    (unless id
      (return-from api-get-record
        (cauldron.crucible:json-error conn "Invalid record ID" :status 400)))
    (let ((obj (find-custom-object db-conn object-name)))
      (unless obj
        (return-from api-get-record
          (cauldron.crucible:json-error conn (format nil "Object '~A' not found" object-name) :status 404
                      :hint "Check GET /api/:slug for available objects.")))
      (let ((record (get-record db-conn object-name id)))
        (unless record
          (return-from api-get-record
            (cauldron.crucible:json-error conn "Record not found" :status 404)))
        ;; Fetch linked records
        (let* ((links (all-links db-conn :object-name object-name :record-id id))
               (linked (mapcar (lambda (link)
                                 (let* ((is-source (and (string= (gethash "source_object" link) object-name)
                                                        (= (gethash "source_id" link) id)))
                                        (other-obj (if is-source
                                                       (gethash "target_object" link)
                                                       (gethash "source_object" link)))
                                        (other-id (if is-source
                                                      (gethash "target_id" link)
                                                      (gethash "source_id" link))))
                                   (list (cons "object" other-obj)
                                         (cons "id" other-id)
                                         (cons "href" (format nil "~A/records/~A/~A" base other-obj other-id))
                                         (cons "relation_type" (gethash "relation_type" link)))))
                               links)))
          (cauldron.crucible:json-response conn
            (list (cons "object" object-name)
                  (cons "record" record)
                  (cons "linked" linked)
                  (cons "_links"
                        (list (cons "self" (format nil "~A/records/~A/~A" base object-name id))
                              (cons "collection" (format nil "~A/records/~A" base object-name))
                              (cons "actions" (format nil "~A/actions/~A/~A" base object-name id))
                              (cons "help" (format nil "~A/help/~A" base object-name)))))))))))

;;; --- PUT /api/:slug/records/:object_name/:id ---

(defun api-update-record (conn)
  "PUT /api/:slug/records/:object_name/:id — Update a record (partial)."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (base (cauldron.crucible:api-base-path conn))
         (role (cauldron.crucible:conn-get-assign conn :current-role))
         (object-name (cdr (assoc "object_name" (cauldron.crucible:conn-params conn) :test #'string=)))
         (id-str (cdr (assoc "id" (cauldron.crucible:conn-params conn) :test #'string=)))
         (id (parse-integer id-str :junk-allowed t)))
    (unless (cauldron.crucible:role-allows-p role :update)
      (return-from api-update-record
        (cauldron.crucible:json-error conn "Insufficient permissions" :status 403
                    :hint "Viewer role cannot modify records.")))
    (unless id
      (return-from api-update-record
        (cauldron.crucible:json-error conn "Invalid record ID" :status 400)))
    (let ((obj (find-custom-object db-conn object-name)))
      (unless obj
        (return-from api-update-record
          (cauldron.crucible:json-error conn (format nil "Object '~A' not found" object-name) :status 404)))
      (let ((body (cauldron.crucible:conn-body conn)))
        (let ((data (when body (cauldron.json:decode body))))
          (unless data
            (return-from api-update-record
              (cauldron.crucible:json-error conn "Invalid or missing JSON body")))
          ;; Validate
          (let ((result (validate-record db-conn object-name data)))
            (unless (validation-result-valid-p result)
              (return-from api-update-record
                (cauldron.crucible:json-response conn
                  (list (cons "error" "Validation failed")
                        (cons "errors" (mapcar (lambda (e)
                                                 (list (cons "field" (getf e :field))
                                                       (cons "message" (getf e :message))))
                                               (validation-result-errors result)))
                        (cons "_hint" "Fix errors and retry. See help link for field requirements.")
                        (cons "_links" (list (cons "help" (format nil "~A/help/~A" base object-name)))))
                  :status 422)))
            (let ((record (update-record db-conn object-name id data)))
              (cauldron.crucible:json-response conn
                (list (cons "object" object-name)
                      (cons "record" record)
                      (cons "_links"
                            (list (cons "self" (format nil "~A/records/~A/~A" base object-name id))
                                  (cons "collection" (format nil "~A/records/~A" base object-name))
                                  (cons "help" (format nil "~A/help/~A" base object-name)))))))))))))

;;; --- DELETE /api/:slug/records/:object_name/:id ---

(defun api-delete-record (conn)
  "DELETE /api/:slug/records/:object_name/:id — Delete a record."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (base (cauldron.crucible:api-base-path conn))
         (role (cauldron.crucible:conn-get-assign conn :current-role))
         (object-name (cdr (assoc "object_name" (cauldron.crucible:conn-params conn) :test #'string=)))
         (id-str (cdr (assoc "id" (cauldron.crucible:conn-params conn) :test #'string=)))
         (id (parse-integer id-str :junk-allowed t)))
    (unless (cauldron.crucible:role-allows-p role :delete)
      (return-from api-delete-record
        (cauldron.crucible:json-error conn "Insufficient permissions" :status 403
                    :hint "Viewer role cannot delete records.")))
    (unless id
      (return-from api-delete-record
        (cauldron.crucible:json-error conn "Invalid record ID" :status 400)))
    (let ((obj (find-custom-object db-conn object-name)))
      (unless obj
        (return-from api-delete-record
          (cauldron.crucible:json-error conn (format nil "Object '~A' not found" object-name) :status 404)))
      (let ((deleted (delete-record db-conn object-name id)))
        (unless deleted
          (return-from api-delete-record
            (cauldron.crucible:json-error conn "Record not found" :status 404)))
        (cauldron.crucible:json-response conn
          (list (cons "deleted" t)
                (cons "object" object-name)
                (cons "id" id)
                (cons "_links"
                      (list (cons "collection" (format nil "~A/records/~A" base object-name))
                            (cons "help" (format nil "~A/help/~A" base object-name))))))))))

;;; --- POST /api/:slug/records/:object_name/:id/link ---

(defun api-link-record (conn)
  "POST /api/:slug/records/:object_name/:id/link — Link two records."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (base (cauldron.crucible:api-base-path conn))
         (role (cauldron.crucible:conn-get-assign conn :current-role))
         (object-name (cdr (assoc "object_name" (cauldron.crucible:conn-params conn) :test #'string=)))
         (id-str (cdr (assoc "id" (cauldron.crucible:conn-params conn) :test #'string=)))
         (id (parse-integer id-str :junk-allowed t)))
    (unless (cauldron.crucible:role-allows-p role :link)
      (return-from api-link-record
        (cauldron.crucible:json-error conn "Insufficient permissions" :status 403)))
    (unless id
      (return-from api-link-record
        (cauldron.crucible:json-error conn "Invalid record ID" :status 400)))
    (let ((body (cauldron.crucible:conn-body conn)))
      (let ((data (when body (cauldron.json:decode body))))
        (unless data
          (return-from api-link-record
            (cauldron.crucible:json-error conn "Invalid or missing JSON body")))
        (let ((target-object (cdr (assoc "target_object" data :test #'string=)))
              (target-id (cdr (assoc "target_id" data :test #'string=)))
              (relation-type (or (cdr (assoc "relation_type" data :test #'string=)) "related")))
          (unless (and target-object target-id)
            (return-from api-link-record
              (cauldron.crucible:json-error conn "Required: target_object, target_id"
                          :hint "See help endpoint for link action example."
                          :help-link (format nil "~A/help/~A" base object-name))))
          (let ((link (link-records db-conn
                        :source-object object-name :source-id id
                        :target-object target-object :target-id target-id
                        :relation-type relation-type)))
            (cauldron.crucible:json-response conn
              (list (cons "linked" t)
                    (cons "source" (list (cons "object" object-name) (cons "id" id)))
                    (cons "target" (list (cons "object" target-object) (cons "id" target-id)))
                    (cons "_links"
                          (list (cons "source_record" (format nil "~A/records/~A/~A" base object-name id))
                                (cons "target_record" (format nil "~A/records/~A/~A" base target-object target-id)))))
              :status 201)))))))

;;; --- DELETE /api/:slug/records/:object_name/:id/link ---

(defun api-unlink-record (conn)
  "DELETE /api/:slug/records/:object_name/:id/link — Unlink two records."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (base (cauldron.crucible:api-base-path conn))
         (role (cauldron.crucible:conn-get-assign conn :current-role))
         (object-name (cdr (assoc "object_name" (cauldron.crucible:conn-params conn) :test #'string=)))
         (id-str (cdr (assoc "id" (cauldron.crucible:conn-params conn) :test #'string=)))
         (id (parse-integer id-str :junk-allowed t)))
    (unless (cauldron.crucible:role-allows-p role :unlink)
      (return-from api-unlink-record
        (cauldron.crucible:json-error conn "Insufficient permissions" :status 403)))
    (unless id
      (return-from api-unlink-record
        (cauldron.crucible:json-error conn "Invalid record ID" :status 400)))
    (let ((body (cauldron.crucible:conn-body conn)))
      (let ((data (when body (cauldron.json:decode body))))
        (unless data
          (return-from api-unlink-record
            (cauldron.crucible:json-error conn "Invalid or missing JSON body")))
        (let ((target-object (cdr (assoc "target_object" data :test #'string=)))
              (target-id (cdr (assoc "target_id" data :test #'string=))))
          (unless (and target-object target-id)
            (return-from api-unlink-record
              (cauldron.crucible:json-error conn "Required: target_object, target_id")))
          (unlink-records db-conn
            :source-object object-name :source-id id
            :target-object target-object :target-id target-id)
          (cauldron.crucible:json-response conn
            (list (cons "unlinked" t)
                  (cons "source" (list (cons "object" object-name) (cons "id" id)))
                  (cons "target" (list (cons "object" target-object) (cons "id" target-id)))
                  (cons "_links"
                        (list (cons "source_record" (format nil "~A/records/~A/~A" base object-name id))
                              (cons "collection" (format nil "~A/records/~A" base object-name)))))))))))

;;; ==================================================================
;;; Enhanced existing endpoints (Step 8: 29A)
;;; ==================================================================

;;; --- GET /api/:slug/context ---

(defun api-context (conn)
  "GET /api/:slug/context — Return assembled KB context for LLM consumption.
Query params: types (comma-separated doc_types), max_tokens (integer)."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (base (cauldron.crucible:api-base-path conn))
         (params (cauldron.crucible:conn-query-params conn))
         (types-str (cdr (assoc "types" params :test #'string=)))
         (max-str (cdr (assoc "max_tokens" params :test #'string=)))
         (doc-types (when types-str
                      (loop for start = 0 then (1+ end)
                            for end = (position #\, types-str :start start)
                            collect (string-trim '(#\Space) (subseq types-str start (or end (length types-str))))
                            while end)))
         (max-tokens (if max-str (parse-integer max-str :junk-allowed t) 4000))
         (context (build-context db-conn :doc-types doc-types
                                        :max-tokens (or max-tokens 4000))))
    (cauldron.crucible:json-response conn
      (list (cons "context" context)
            (cons "estimated_tokens" (estimate-tokens context))
            (cons "_links" (list (cons "self" (format nil "~A/context" base))
                                  (cons "api_root" base)
                                  (cons "schema" (format nil "~A/schema" base))))))))

;;; --- GET /api/:slug/schema ---

(defun api-schema (conn)
  "GET /api/:slug/schema — Return object/field metadata as JSON."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (base (cauldron.crucible:api-base-path conn))
         (schema (export-schema-json db-conn)))
    (cauldron.crucible:json-response conn
      (append schema
              (list (cons "_links" (list (cons "self" (format nil "~A/schema" base))
                                          (cons "api_root" base)
                                          (cons "help" (format nil "~A/help" base)))))))))

;;; --- GET /api/:slug/records/:object_name ---

(defun api-list-records (conn)
  "GET /api/:slug/records/:object_name — List records with pagination and _links."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (base (cauldron.crucible:api-base-path conn))
         (object-name (cdr (assoc "object_name" (cauldron.crucible:conn-params conn) :test #'string=)))
         (params (cauldron.crucible:conn-query-params conn))
         (limit-str (cdr (assoc "limit" params :test #'string=)))
         (offset-str (cdr (assoc "offset" params :test #'string=)))
         (parent-object (cdr (assoc "parent_object" params :test #'string=)))
         (parent-id-str (cdr (assoc "parent_id" params :test #'string=)))
         (limit (if limit-str (parse-integer limit-str :junk-allowed t) 50))
         (offset (if offset-str (parse-integer offset-str :junk-allowed t) 0)))
    (setf limit (or limit 50))
    (setf offset (or offset 0))
    ;; Verify object exists
    (let ((obj (find-custom-object db-conn object-name)))
      (unless obj
        (return-from api-list-records
          (cauldron.crucible:json-error conn (format nil "Object '~A' not found" object-name) :status 404
                      :hint "Check GET /api/:slug for available objects."
                      :help-link (format nil "~A/help" base))))
      ;; Parent filter via _custom_relations
      (let* ((parent-where (when (and parent-object parent-id-str)
                             (let ((rels (ignore-errors (find-belongs-to-relations db-conn object-name))))
                               (let ((rel (find parent-object (or rels nil)
                                                :key (lambda (r) (gethash "target_object" r))
                                                :test #'string=)))
                                 (when rel
                                   (list (format nil "~A = ~A" (gethash "foreign_key" rel) parent-id-str)))))))
             (records (list-records db-conn object-name :limit limit :offset offset :where parent-where)))
        (let ((self-href (format nil "~A/records/~A?limit=~D&offset=~D" base object-name limit offset))
              (links (list (cons "self" (format nil "~A/records/~A" base object-name))
                           (cons "help" (format nil "~A/help/~A" base object-name))
                           (cons "api_root" base))))
          ;; Add next link if we got a full page
          (when (= (length records) limit)
            (push (cons "next" (format nil "~A/records/~A?limit=~D&offset=~D"
                                       base object-name limit (+ offset limit)))
                  links))
          ;; Add prev link if offset > 0
          (when (> offset 0)
            (push (cons "prev" (format nil "~A/records/~A?limit=~D&offset=~D"
                                       base object-name limit (max 0 (- offset limit))))
                  links))
          (cauldron.crucible:json-response conn
            (list (cons "object" object-name)
                  (cons "records" records)
                  (cons "count" (length records))
                  (cons "limit" limit)
                  (cons "offset" offset)
                  (cons "_links" (nreverse links)))))))))

;;; --- POST /api/:slug/records/:object_name ---

(defun api-create-record (conn)
  "POST /api/:slug/records/:object_name — Create a record via JSON body."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (base (cauldron.crucible:api-base-path conn))
         (role (cauldron.crucible:conn-get-assign conn :current-role))
         (object-name (cdr (assoc "object_name" (cauldron.crucible:conn-params conn) :test #'string=)))
         (body (cauldron.crucible:conn-body conn)))
    (unless (cauldron.crucible:role-allows-p role :create)
      (return-from api-create-record
        (cauldron.crucible:json-error conn "Insufficient permissions" :status 403
                    :hint "Viewer role cannot create records.")))
    ;; Verify object exists
    (let ((obj (find-custom-object db-conn object-name)))
      (unless obj
        (return-from api-create-record
          (cauldron.crucible:json-error conn (format nil "Object '~A' not found" object-name) :status 404)))
      ;; Parse JSON body
      (let ((data (when body (cauldron.json:decode body))))
        (unless data
          (return-from api-create-record
            (cauldron.crucible:json-error conn "Invalid or missing JSON body")))
        ;; Validate
        (let ((result (validate-record db-conn object-name data)))
          (unless (validation-result-valid-p result)
            (return-from api-create-record
              (cauldron.crucible:json-response conn
                (list (cons "error" "Validation failed")
                      (cons "errors" (mapcar (lambda (e)
                                               (list (cons "field" (getf e :field))
                                                     (cons "message" (getf e :message))))
                                             (validation-result-errors result)))
                      (cons "_hint" "Fix errors and retry. See help link for field requirements.")
                      (cons "_links" (list (cons "help" (format nil "~A/help/~A" base object-name)))))
                :status 422)))
          ;; Create the record
          (let* ((record (create-record db-conn object-name data))
                 (record-id (when (hash-table-p record) (gethash "id" record))))
            (cauldron.crucible:json-response conn
              (list (cons "object" object-name)
                    (cons "record" record)
                    (cons "_links"
                          (list (cons "self" (when record-id
                                               (format nil "~A/records/~A/~A" base object-name record-id)))
                                (cons "collection" (format nil "~A/records/~A" base object-name))
                                (cons "help" (format nil "~A/help/~A" base object-name)))))
              :status 201)))))))
