;;;; cli/link-commands.lisp — CLI commands for entity graph (links)
(in-package :crucible-works)

(defun parse-record-ref (ref)
  "Parse a record reference like 'contacts:1' into (values object-name id)."
  (let ((pos (position #\: ref)))
    (unless pos
      (error "Invalid record reference ~S. Use format: object:id" ref))
    (values (subseq ref 0 pos)
            (parse-integer (subseq ref (1+ pos)) :junk-allowed t))))

;; cauldron link --company SLUG --source OBJ:ID --target OBJ:ID [--type TYPE]
(cauldron.cli:defcommand "link"
  (:description "Link two records"
   :options (("--company" :required t :description "Company slug")
             ("--source" :required t :description "Source record (object:id)")
             ("--target" :required t :description "Target record (object:id)")
             ("--type" :default "related" :description "Relation type")))
  (let ((slug (cauldron.cli:get-arg args "--company"))
        (source-ref (cauldron.cli:get-arg args "--source"))
        (target-ref (cauldron.cli:get-arg args "--target"))
        (rel-type (cauldron.cli:get-arg args "--type" "related")))
    (with-company-context (conn schema slug cauldron.cli:*cli-pool*)
      (declare (ignore schema))
      (handler-case
          (multiple-value-bind (src-obj src-id) (parse-record-ref source-ref)
            (multiple-value-bind (tgt-obj tgt-id) (parse-record-ref target-ref)
              (let ((link (link-records conn
                            :source-object src-obj :source-id src-id
                            :target-object tgt-obj :target-id tgt-id
                            :relation-type rel-type)))
                (cauldron.cli:emit :data link :message "Records linked")
                0)))
        (error (e)
          (cauldron.cli:emit-error (format nil "~A" e)) 1)))))

;; cauldron unlink --company SLUG --source OBJ:ID --target OBJ:ID
(cauldron.cli:defcommand "unlink"
  (:description "Remove a link between records"
   :options (("--company" :required t :description "Company slug")
             ("--source" :required t :description "Source record (object:id)")
             ("--target" :required t :description "Target record (object:id)")))
  (let ((slug (cauldron.cli:get-arg args "--company"))
        (source-ref (cauldron.cli:get-arg args "--source"))
        (target-ref (cauldron.cli:get-arg args "--target")))
    (with-company-context (conn schema slug cauldron.cli:*cli-pool*)
      (declare (ignore schema))
      (handler-case
          (multiple-value-bind (src-obj src-id) (parse-record-ref source-ref)
            (multiple-value-bind (tgt-obj tgt-id) (parse-record-ref target-ref)
              (unlink-records conn
                :source-object src-obj :source-id src-id
                :target-object tgt-obj :target-id tgt-id)
              (cauldron.cli:emit :message "Link removed")
              0))
        (error (e)
          (cauldron.cli:emit-error (format nil "~A" e)) 1)))))

;; cauldron links --company SLUG --record OBJ:ID
(cauldron.cli:defcommand "links"
  (:description "List links for a record"
   :options (("--company" :required t :description "Company slug")
             ("--record" :required t :description "Record reference (object:id)")))
  (let ((slug (cauldron.cli:get-arg args "--company"))
        (record-ref (cauldron.cli:get-arg args "--record")))
    (with-company-context (conn schema slug cauldron.cli:*cli-pool*)
      (declare (ignore schema))
      (handler-case
          (multiple-value-bind (obj-name rec-id) (parse-record-ref record-ref)
            (let ((links (all-links conn :object-name obj-name :record-id rec-id)))
              (cauldron.cli:emit :data links)
              0))
        (error (e)
          (cauldron.cli:emit-error (format nil "~A" e)) 1)))))
