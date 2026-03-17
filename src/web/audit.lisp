;;;; web/audit.lisp — Audit log viewer
(in-package :crucible-works)

(defun parse-integer-param (conn name default)
  "Parse an integer query parameter, returning DEFAULT if missing or invalid."
  (let ((val (cdr (assoc name (cauldron.crucible:conn-query-params conn)
                         :test #'string=))))
    (if val
        (handler-case (let ((n (parse-integer val :junk-allowed t)))
                        (if n n default))
          (error () default))
        default)))

(defun audit-index (conn)
  "GET /app/:slug/audit — Show audit log."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (company (cauldron.crucible:conn-get-assign conn :current-company))
         (slug (gethash "slug" company))
         (page (parse-integer-param conn "page" 1))
         (per-page 25)
         (offset (* (1- page) per-page))
         (object-type (cdr (assoc "object_type"
                                   (cauldron.crucible:conn-query-params conn)
                                   :test #'string=)))
         (entries (list-audit-log db-conn
                    :limit per-page :offset offset
                    :object-type object-type))
         (content
           (cauldron.alembic:html
             (:div :class "page-header"
               (:h2 "Audit Log")
               (when object-type
                 `(:p "Filtered by: " (:strong ,object-type)
                    " · " (:a :href ,(format nil "/app/~A/audit" slug) "Clear filter"))))
             (:table :class "data-table"
               (:thead
                 (:tr
                   (:th "Time")
                   (:th "Action")
                   (:th "Object Type")
                   (:th "Object ID")
                   (:th "User ID")))
               (:tbody
                 (if entries
                     (cauldron.alembic:for-each (entry entries)
                       (let ((action (gethash "action" entry))
                             (obj-type (gethash "object_type" entry))
                             (obj-id (gethash "object_id" entry))
                             (user-id (gethash "user_id" entry))
                             (created (gethash "created_at" entry)))
                         `(:tr
                            (:td ,(if created (format nil "~A" created) "—"))
                            (:td ,action)
                            (:td (:a :href ,(format nil "/app/~A/audit?object_type=~A" slug obj-type)
                                     ,obj-type))
                            (:td ,(if obj-id (format nil "~A" obj-id) "—"))
                            (:td ,(if user-id (format nil "~A" user-id) "system")))))
                     '((:tr (:td :colspan "5" "No audit entries yet"))))))
             ;; Pagination
             (:div :class "pagination"
               (when (> page 1)
                 `(:a :href ,(format nil "/app/~A/audit?page=~D~A" slug (1- page)
                               (if object-type (format nil "&object_type=~A" object-type) ""))
                      :class "btn btn-secondary" "Previous"))
               (when (>= (length entries) per-page)
                 `(:a :href ,(format nil "/app/~A/audit?page=~D~A" slug (1+ page)
                               (if object-type (format nil "&object_type=~A" object-type) ""))
                      :class "btn btn-secondary" "Next"))))))
    (cauldron.crucible:conn-put-resp-body conn (app-layout conn "Audit Log" content))
    conn))
