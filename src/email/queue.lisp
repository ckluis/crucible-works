;;;; email/queue.lisp — Async email sending via PubSub
;;;; Phase 33C: Enqueue emails for background delivery.
(in-package :crucible-works)

;;; --- Email queue via PubSub ---

(defun enqueue-email (message)
  "Enqueue an email message for background sending.
Broadcasts to the :email-send topic."
  (cauldron.ether:broadcast cauldron.ether:*pubsub* :email-send message))

(defvar *email-worker-running* nil "Whether the email worker is active.")

(defun start-email-worker ()
  "Start the background email worker. Subscribes to :email-send,
sends emails and logs results to email_log."
  (when *email-worker-running*
    (return-from start-email-worker nil))
  (setf *email-worker-running* t)
  (cauldron.ether:subscribe cauldron.ether:*pubsub* :email-send
    (lambda (message)
      (cauldron.runtime:spawn "email-send"
        (lambda ()
          (handler-case
              (multiple-value-bind (success-p status-msg)
                  (send-email message)
                ;; Log to email_log table if pool available
                (when *pool*
                  (ignore-errors
                    (cauldron.db:with-pool-connection (conn *pool*)
                      (cauldron.db:execute-sql conn
                        "INSERT INTO email_log (recipient, sender, subject, status, error_message, sent_at)
                         VALUES ($1, $2, $3, $4, $5, NOW())"
                        (email-message-to message)
                        (email-message-from message)
                        (email-message-subject message)
                        (if success-p "sent" "failed")
                        (unless success-p status-msg)))))
                (unless success-p
                  (format t "~&[EMAIL ERROR] ~A~%" status-msg)))
            (error (e)
              (format t "~&[EMAIL ERROR] ~A~%" e)))))))
  (format t "~&Email worker started~%"))
