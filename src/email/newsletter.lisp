;;;; email/newsletter.lisp — Newsletter logic: subscribe, unsubscribe, send
;;;; Phase 33E: List building and broadcast email.
(in-package :crucible-works)

;;; --- Token generation ---

(defun %generate-token ()
  "Generate a random unsubscribe token."
  (format nil "~A-~A-~A"
          (random 1000000000)
          (get-universal-time)
          (random 1000000000)))

;;; --- Subscribe ---

(defun newsletter-subscribe (conn &key email name)
  "Subscribe an email to the newsletter. Returns the subscriber record.
Idempotent: reactivates if previously unsubscribed."
  (let ((existing (first (cauldron.db:query conn
                           "SELECT * FROM subscribers WHERE email = $1" email))))
    (if existing
        ;; Reactivate if unsubscribed
        (if (string-equal (gethash "status" existing) "unsubscribed")
            (first (cauldron.db:query conn
                     "UPDATE subscribers SET status = 'active', unsubscribed_at = NULL, name = COALESCE($2, name)
                      WHERE email = $1 RETURNING *"
                     email name))
            existing)
        ;; New subscriber
        (first (cauldron.db:query conn
                 "INSERT INTO subscribers (email, name, token, status, subscribed_at)
                  VALUES ($1, $2, $3, 'active', NOW()) RETURNING *"
                 email (or name "") (%generate-token))))))

;;; --- Unsubscribe ---

(defun newsletter-unsubscribe-by-token (conn token)
  "Unsubscribe by token. Returns the updated record or nil."
  (first (cauldron.db:query conn
           "UPDATE subscribers SET status = 'unsubscribed', unsubscribed_at = NOW()
            WHERE token = $1 AND status = 'active' RETURNING *"
           token)))

;;; --- List subscribers ---

(defun list-active-subscribers (conn)
  "List all active subscribers."
  (cauldron.db:query conn
    "SELECT * FROM subscribers WHERE status = 'active' ORDER BY subscribed_at DESC"))

;;; --- Newsletter sending ---

(defun send-newsletter (conn newsletter-id &key site-name unsubscribe-base-url)
  "Send a newsletter to all active subscribers.
Marks newsletter as sent and returns the count of emails enqueued."
  (let* ((newsletter (first (cauldron.db:query conn
                              "SELECT * FROM newsletters WHERE id = $1" newsletter-id)))
         (subject (gethash "subject" newsletter))
         (body (or (gethash "body" newsletter) ""))
         (body-html (render-markdown body))
         (subscribers (list-active-subscribers conn))
         (count 0)
         (site (or site-name "Site"))
         (base-url (or unsubscribe-base-url "")))
    (dolist (sub subscribers)
      (let* ((token (gethash "token" sub))
             (email (gethash "email" sub))
             (unsub-url (format nil "~A?token=~A" base-url token))
             (html (render-email "newsletter"
                     :data (list (cons :subject subject)
                                 (cons :body-html body-html)
                                 (cons :unsubscribe-url unsub-url)
                                 (cons :site-name site))))
             (msg (make-email-message
                    :to email
                    :subject subject
                    :body-html html)))
        (enqueue-email msg)
        (incf count)))
    ;; Mark as sent
    (cauldron.db:execute-sql conn
      "UPDATE newsletters SET status = 'sent', sent_at = NOW(), recipient_count = $2 WHERE id = $1"
      newsletter-id count)
    count))

(defun newsletter-send-async (pool schema newsletter-id &key site-name unsubscribe-base-url)
  "Send a newsletter asynchronously in a background thread."
  (cauldron.runtime:spawn "newsletter-send"
    (lambda ()
      (handler-case
          (cauldron.db:with-pool-connection (conn pool)
            (cauldron.db:execute-sql conn
              (format nil "SET search_path TO ~A, public" schema))
            (let ((count (send-newsletter conn newsletter-id
                           :site-name site-name
                           :unsubscribe-base-url unsubscribe-base-url)))
              (format t "~&Newsletter ~A sent to ~D subscribers~%" newsletter-id count)))
        (error (e)
          (format t "~&[NEWSLETTER ERROR] ~A~%" e))))))
