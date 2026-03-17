;;;; notifications/hooks.lisp — Event-driven notification dispatch
;;;; Phase 33D: Subscribes to record:created:{name} topics, sends emails.
(in-package :crucible-works)

;;; --- Notification worker ---

(defvar *notification-worker-running* nil "Whether the notification worker is active.")

(defun start-notification-worker (db-pool)
  "Start the notification worker. Subscribes to record:created:* topics.
Queries notification_rules and sends emails for matching events."
  (when *notification-worker-running*
    (return-from start-notification-worker nil))
  (setf *notification-worker-running* t)
  ;; Subscribe to a wildcard-style topic for all record creations
  (cauldron.ether:subscribe cauldron.ether:*pubsub* :record-created
    (lambda (payload)
      ;; payload is (:object-name name :record record :schema schema)
      (cauldron.runtime:spawn "notification-dispatch"
        (lambda ()
          (handler-case
              (let* ((object-name (getf payload :object-name))
                     (record (getf payload :record))
                     (schema (getf payload :schema)))
                (when (and object-name record schema)
                  (cauldron.db:with-pool-connection (conn db-pool)
                    (cauldron.db:execute-sql conn
                      (format nil "SET search_path TO ~A, public" schema))
                    ;; Find matching notification rules
                    (let ((rules (ignore-errors
                                   (cauldron.db:query conn
                                     "SELECT * FROM notification_rules WHERE object_name = $1 AND event_type = 'created' AND enabled = TRUE"
                                     object-name))))
                      (dolist (rule rules)
                        (process-notification-rule rule record object-name))))))
            (error (e)
              (format t "~&[NOTIFICATION ERROR] ~A~%" e)))))))
  (format t "~&Notification worker started~%"))

;;; --- Rule processing ---

(defun process-notification-rule (rule record object-name)
  "Process a single notification rule: render email and enqueue."
  (let* ((recipient (gethash "recipient" rule))
         (subject-tpl (or (gethash "subject_template" rule)
                          (format nil "New ~A" object-name)))
         (subject (render-subject-template subject-tpl record object-name))
         ;; Build field summary for email
         (fields nil))
    (maphash (lambda (k v)
               (unless (member k '("id" "created_at" "updated_at") :test #'string=)
                 (push (cons k (princ-to-string v)) fields)))
             record)
    (setf fields (nreverse fields))
    (let* ((summary (format nil "A new ~A record was created." object-name))
           (html (render-email "notification"
                   :data (list (cons :object-name object-name)
                               (cons :record-summary summary)
                               (cons :fields fields))))
           (msg (make-email-message
                  :to recipient
                  :subject subject
                  :body-html html)))
      (enqueue-email msg))))

(defun render-subject-template (template record object-name)
  "Replace {field} placeholders in a subject template with record values.
Also replaces {object_name} with the object name."
  (let ((result (copy-seq template)))
    ;; Replace {object_name}
    (let ((pos (search "{object_name}" result)))
      (when pos
        (setf result (concatenate 'string
                       (subseq result 0 pos)
                       object-name
                       (subseq result (+ pos 13))))))
    ;; Replace {field_name} with record values
    (when (hash-table-p record)
      (maphash (lambda (k v)
                 (let* ((placeholder (format nil "{~A}" k))
                        (pos (search placeholder result)))
                   (when pos
                     (setf result (concatenate 'string
                                    (subseq result 0 pos)
                                    (princ-to-string v)
                                    (subseq result (+ pos (length placeholder))))))))
               record))
    result))
