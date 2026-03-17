;;;; email/transport.lisp — Email sending via curl (Resend, Postmark, SendGrid, or log)
;;;; Phase 33C: Follows the %curl-json-post pattern from agent/provider.lisp.
(in-package :crucible-works)

;;; --- Email message struct ---

(defstruct email-message
  "An email message to be sent."
  (to "" :type string)
  (from "" :type string)
  (from-name "" :type string)
  (subject "" :type string)
  (body-html "" :type string)
  (body-text "" :type string)
  (reply-to nil :type (or null string)))

;;; --- Provider dispatch ---

(defun send-email (message &key provider api-key)
  "Send an email message. Dispatches to the configured provider.
PROVIDER defaults to config :email-provider (or \"log\").
Returns (values success-p status-or-message)."
  (let ((prov (or provider (config :email-provider) "log"))
        (key (or api-key (config :email-api-key) ""))
        (from (if (> (length (email-message-from message)) 0)
                  (email-message-from message)
                  (or (config :from-email) "noreply@crucibleworks.dev"))))
    ;; Ensure from is set
    (setf (email-message-from message) from)
    (cond
      ((string-equal prov "resend")   (%send-via-resend message key))
      ((string-equal prov "postmark") (%send-via-postmark message key))
      ((string-equal prov "sendgrid") (%send-via-sendgrid message key))
      (t                              (%send-via-log message)))))

;;; --- Resend ---

(defun %send-via-resend (message api-key)
  "Send email via Resend API (POST https://api.resend.com/emails)."
  (let* ((body (cauldron.runtime:ht "from" (if (> (length (email-message-from-name message)) 0)
                                (format nil "~A <~A>"
                                        (email-message-from-name message)
                                        (email-message-from message))
                                (email-message-from message))
                     "to" (vector (email-message-to message))
                     "subject" (email-message-subject message)
                     "html" (email-message-body-html message)))
         (headers (list (cons "Content-Type" "application/json")
                        (cons "Authorization" (format nil "Bearer ~A" api-key)))))
    (when (email-message-reply-to message)
      (setf (gethash "reply_to" body) (email-message-reply-to message)))
    (when (> (length (email-message-body-text message)) 0)
      (setf (gethash "text" body) (email-message-body-text message)))
    (multiple-value-bind (resp status)
        (cauldron.http-client:http-post-json "https://api.resend.com/emails" headers
                         (cauldron.json:encode body))
      (values (and (>= status 200) (< status 300))
              (format nil "Resend ~A: ~A" status resp)))))

;;; --- Postmark ---

(defun %send-via-postmark (message api-key)
  "Send email via Postmark API."
  (let* ((body (cauldron.runtime:ht "From" (email-message-from message)
                     "To" (email-message-to message)
                     "Subject" (email-message-subject message)
                     "HtmlBody" (email-message-body-html message)))
         (headers (list (cons "Content-Type" "application/json")
                        (cons "Accept" "application/json")
                        (cons "X-Postmark-Server-Token" api-key))))
    (when (email-message-reply-to message)
      (setf (gethash "ReplyTo" body) (email-message-reply-to message)))
    (when (> (length (email-message-body-text message)) 0)
      (setf (gethash "TextBody" body) (email-message-body-text message)))
    (multiple-value-bind (resp status)
        (cauldron.http-client:http-post-json "https://api.postmarkapp.com/email" headers
                         (cauldron.json:encode body))
      (values (and (>= status 200) (< status 300))
              (format nil "Postmark ~A: ~A" status resp)))))

;;; --- SendGrid ---

(defun %send-via-sendgrid (message api-key)
  "Send email via SendGrid v3 API."
  (let* ((personalizations (vector (cauldron.runtime:ht "to" (vector (cauldron.runtime:ht "email" (email-message-to message))))))
         (body (cauldron.runtime:ht "personalizations" personalizations
                     "from" (cauldron.runtime:ht "email" (email-message-from message)
                                  "name" (or (email-message-from-name message) ""))
                     "subject" (email-message-subject message)
                     "content" (vector (cauldron.runtime:ht "type" "text/html"
                                            "value" (email-message-body-html message)))))
         (headers (list (cons "Content-Type" "application/json")
                        (cons "Authorization" (format nil "Bearer ~A" api-key)))))
    (when (email-message-reply-to message)
      (setf (gethash "reply_to" body) (cauldron.runtime:ht "email" (email-message-reply-to message))))
    (multiple-value-bind (resp status)
        (cauldron.http-client:http-post-json "https://api.sendgrid.com/v3/mail/send" headers
                         (cauldron.json:encode body))
      (values (and (>= status 200) (< status 300))
              (format nil "SendGrid ~A: ~A" status resp)))))

;;; --- Log (dev/test mode) ---

(defun %send-via-log (message)
  "Log email to stdout instead of sending. Default dev/test mode."
  (format t "~&[EMAIL] To: ~A | From: ~A | Subject: ~A~%"
          (email-message-to message)
          (email-message-from message)
          (email-message-subject message))
  (format t "  Body: ~A~%" (subseq (email-message-body-html message)
                                     0 (min 200 (length (email-message-body-html message)))))
  (values t "logged"))
