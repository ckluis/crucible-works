;;;; web/errors.lisp — Error pages and health check
(in-package :crucible-works)

(defun error-page (status title message)
  "Render a standalone error page."
  (cauldron.alembic:html
    (cauldron.alembic:raw "<!DOCTYPE html>")
    (:html :lang "en"
      (:head
        (:meta :charset "utf-8")
        (:meta :name "viewport" :content "width=device-width, initial-scale=1")
        (:title (format nil "~A — Crucible Works" title))
        (cauldron.alembic:raw (format nil "<style>~A</style>" (app-css))))
      (:body :class "auth-body"
        (:div :class "auth-container"
          (:div :class "auth-card"
            (:h1 :class "auth-title" (format nil "~D" status))
            (:p :style "text-align:center;color:#b0ada6;margin-top:16px" title)
            (:p :style "text-align:center;color:#706d66;margin-top:8px;font-size:0.9rem" message)
            (:p :style "text-align:center;margin-top:24px"
              (:a :href "/" "← Go Home"))))))))

(defun not-found-page ()
  "404 error page."
  (error-page 404 "Page Not Found"
    "The page you're looking for doesn't exist or has been moved."))

(defun internal-error-page ()
  "500 error page."
  (error-page 500 "Internal Server Error"
    "Something went wrong. Please try again later."))

(defun health-check (conn)
  "GET /health — Health check endpoint."
  (cauldron.crucible:conn-put-resp-header conn "Content-Type" "application/json; charset=utf-8")
  (cauldron.crucible:conn-put-resp-body conn
    (cauldron.json:encode
      (list (cons "status" "ok")
            (cons "version" "0.5.0")
            (cons "timestamp" (get-universal-time)))))
  conn)
