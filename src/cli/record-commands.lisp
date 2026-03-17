;;;; cli/record-commands.lisp - CLI commands for record CRUD
(in-package :crucible-works)

;; cauldron record create --company SLUG --object NAME --data JSON [--field k=v ...]
(cauldron.cli:defcommand "record create"
  (:description "Create a record in any object"
   :options (("--company" :required t :description "Company slug")
             ("--object" :required t :description "Object name")
             ("--data" :description "JSON data")
             ("--field" :description "Field value as name=value (repeatable)")))
  (let ((slug (cauldron.cli:get-arg args "--company"))
        (object-name (cauldron.cli:get-arg args "--object"))
        (json-data (cauldron.cli:get-arg args "--data")))
    (with-company-context (conn schema slug cauldron.cli:*cli-pool*)
      (declare (ignore schema))
      (handler-case
          (let* ((data (if json-data
                           (parse-json-data json-data)
                           (parse-field-args args)))
                 (record (create-record conn object-name data)))
            (cauldron.cli:emit :data record :message "Record created")
            0)
        (error (e)
          (cauldron.cli:emit-error (format nil "~A" e)
                                   :use-hint (format nil "cauldron object list --company ~A" slug))
          1)))))

;; cauldron record list --company SLUG --object NAME [--where FILTER] [--sort SORT] [--limit N] [--offset N]
(cauldron.cli:defcommand "record list"
  (:description "List records with filtering"
   :options (("--company" :required t :description "Company slug")
             ("--object" :required t :description "Object name")
             ("--where" :description "Filter (e.g. email=john@x.com, value>1000)")
             ("--sort" :description "Sort (e.g. created_at:desc)")
             ("--limit" :default "50" :description "Max results")
             ("--offset" :default "0" :description "Offset")))
  (let ((slug (cauldron.cli:get-arg args "--company"))
        (object-name (cauldron.cli:get-arg args "--object"))
        (where-str (cauldron.cli:get-arg args "--where"))
        (sort-str (cauldron.cli:get-arg args "--sort"))
        (limit (parse-integer (cauldron.cli:get-arg args "--limit" "50") :junk-allowed t))
        (offset (parse-integer (cauldron.cli:get-arg args "--offset" "0") :junk-allowed t)))
    (with-company-context (conn schema slug cauldron.cli:*cli-pool*)
      (declare (ignore schema))
      (handler-case
          (let* ((where-clauses (when where-str
                                   (list (parse-where-clause where-str))))
                 (records (list-records conn object-name
                                       :limit (or limit 50)
                                       :offset (or offset 0)
                                       :where where-clauses
                                       :sort sort-str)))
            (cauldron.cli:emit :data records)
            0)
        (error (e)
          (cauldron.cli:emit-error (format nil "~A" e)
                                   :use-hint (format nil "cauldron object list --company ~A" slug))
          1)))))

;; cauldron record get --company SLUG --object NAME --id ID
(cauldron.cli:defcommand "record get"
  (:description "Get a single record by ID"
   :options (("--company" :required t :description "Company slug")
             ("--object" :required t :description "Object name")
             ("--id" :required t :description "Record ID")))
  (let ((slug (cauldron.cli:get-arg args "--company"))
        (object-name (cauldron.cli:get-arg args "--object"))
        (id (parse-integer (cauldron.cli:get-arg args "--id") :junk-allowed t)))
    (with-company-context (conn schema slug cauldron.cli:*cli-pool*)
      (declare (ignore schema))
      (handler-case
          (let ((record (get-record conn object-name id)))
            (if record
                (progn (cauldron.cli:emit :data record) 0)
                (progn (cauldron.cli:emit-error (format nil "Record ~D not found in ~A" id object-name)) 1)))
        (error (e)
          (cauldron.cli:emit-error (format nil "~A" e)) 1)))))

;; cauldron record update --company SLUG --object NAME --id ID --data JSON
(cauldron.cli:defcommand "record update"
  (:description "Update a record"
   :options (("--company" :required t :description "Company slug")
             ("--object" :required t :description "Object name")
             ("--id" :required t :description "Record ID")
             ("--data" :description "JSON data with fields to update")
             ("--field" :description "Field value as name=value (repeatable)")))
  (let ((slug (cauldron.cli:get-arg args "--company"))
        (object-name (cauldron.cli:get-arg args "--object"))
        (id (parse-integer (cauldron.cli:get-arg args "--id") :junk-allowed t))
        (json-data (cauldron.cli:get-arg args "--data")))
    (with-company-context (conn schema slug cauldron.cli:*cli-pool*)
      (declare (ignore schema))
      (handler-case
          (let* ((data (if json-data
                           (parse-json-data json-data)
                           (parse-field-args args)))
                 (record (update-record conn object-name id data)))
            (if record
                (progn (cauldron.cli:emit :data record :message "Record updated") 0)
                (progn (cauldron.cli:emit-error (format nil "Record ~D not found" id)) 1)))
        (error (e)
          (cauldron.cli:emit-error (format nil "~A" e)) 1)))))

;; cauldron record delete --company SLUG --object NAME --id ID
(cauldron.cli:defcommand "record delete"
  (:description "Delete a record"
   :options (("--company" :required t :description "Company slug")
             ("--object" :required t :description "Object name")
             ("--id" :required t :description "Record ID")))
  (let ((slug (cauldron.cli:get-arg args "--company"))
        (object-name (cauldron.cli:get-arg args "--object"))
        (id (parse-integer (cauldron.cli:get-arg args "--id") :junk-allowed t)))
    (with-company-context (conn schema slug cauldron.cli:*cli-pool*)
      (declare (ignore schema))
      (handler-case
          (let ((record (delete-record conn object-name id)))
            (if record
                (progn (cauldron.cli:emit :data record :message "Record deleted") 0)
                (progn (cauldron.cli:emit-error (format nil "Record ~D not found" id)) 1)))
        (error (e)
          (cauldron.cli:emit-error (format nil "~A" e)) 1)))))
