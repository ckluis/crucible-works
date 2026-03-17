;;;; web/newsletter-public.lisp — Public newsletter endpoints
;;;; Phase 33E: Subscribe and unsubscribe handlers.
(in-package :crucible-works)

(defun newsletter-public-subscribe (conn)
  "POST /site/:slug/subscribe — Accept email subscription from public form."
  (let* ((slug (cdr (assoc "slug" (cauldron.crucible:conn-params conn) :test #'string=)))
         (email (get-body-field conn "email"))
         (name (get-body-field conn "name")))
    ;; Need to look up company and set schema
    (let ((db-conn (cauldron.db:checkout *pool*)))
      (unwind-protect
          (let ((company (find-company-by-slug db-conn slug)))
            (if (and company email (> (length email) 0))
                (progn
                  (let ((schema (gethash "schema_name" company)))
                    (cauldron.db:execute-sql db-conn
                      (format nil "SET search_path TO ~A, public" schema))
                    (newsletter-subscribe db-conn :email email :name name)
                    ;; Send welcome email
                    (let* ((site-name (or (ignore-errors
                                            (gethash "value"
                                              (first (cauldron.db:query db-conn
                                                       "SELECT value FROM site_settings WHERE key = 'site_name'"))))
                                          (gethash "name" company)))
                           (html (render-email "welcome"
                                   :data (list (cons :site-name site-name)
                                               (cons :subscriber-name (or name "there")))))
                           (msg (make-email-message
                                  :to email
                                  :subject (format nil "Welcome to ~A" site-name)
                                  :body-html html)))
                      (enqueue-email msg)))
                  ;; Respond with success
                  (cauldron.crucible:conn-put-resp-header conn "Content-Type" "text/html; charset=utf-8")
                  (cauldron.crucible:conn-put-resp-body conn
                    (cauldron.alembic:html
                      (cauldron.alembic:raw "<!DOCTYPE html>")
                      (:html (:body
                        (:div :style "max-width:600px;margin:60px auto;text-align:center;font-family:sans-serif"
                          (:h2 "You're subscribed!")
                          (:p "Thanks for signing up. Check your inbox for a welcome email.")
                          (:a :href "/" "Back to site"))))))
                  conn)
                (progn
                  (cauldron.crucible:conn-put-status conn 400)
                  (cauldron.crucible:conn-put-resp-body conn "Email is required")
                  conn)))
        (ignore-errors (cauldron.db:checkin *pool* db-conn))))))

(defun newsletter-public-unsubscribe (conn)
  "GET /site/:slug/unsubscribe?token=X — Unsubscribe via token."
  (let* ((slug (cdr (assoc "slug" (cauldron.crucible:conn-params conn) :test #'string=)))
         (token (cdr (assoc "token" (cauldron.crucible:conn-query-params conn) :test #'string=)))
         )
    (let ((db-conn (cauldron.db:checkout *pool*)))
      (unwind-protect
          (let ((company (find-company-by-slug db-conn slug)))
            (if (and company token)
                (progn
                  (let ((schema (gethash "schema_name" company)))
                    (cauldron.db:execute-sql db-conn
                      (format nil "SET search_path TO ~A, public" schema))
                    (newsletter-unsubscribe-by-token db-conn token))
                  (cauldron.crucible:conn-put-resp-header conn "Content-Type" "text/html; charset=utf-8")
                  (cauldron.crucible:conn-put-resp-body conn
                    (cauldron.alembic:html
                      (cauldron.alembic:raw "<!DOCTYPE html>")
                      (:html (:body
                        (:div :style "max-width:600px;margin:60px auto;text-align:center;font-family:sans-serif"
                          (:h2 "Unsubscribed")
                          (:p "You've been unsubscribed. Sorry to see you go!"))))))
                  conn)
                (progn
                  (cauldron.crucible:conn-put-status conn 400)
                  (cauldron.crucible:conn-put-resp-body conn "Invalid unsubscribe link")
                  conn)))
        (ignore-errors (cauldron.db:checkin *pool* db-conn))))))
