;;;; web/pipelines.lisp — Pipeline definitions for Crucible Works
(in-package :crucible-works)

(defun user-loader (user-data)
  "Load full user from session data. Used by make-plug-authenticate."
  (when (and user-data (hash-table-p user-data))
    (let ((id (gethash "id" user-data)))
      (when id
        (cauldron.db:with-pool-connection (conn *pool*)
          (find-user-by-id conn id))))))

(defun register-pipelines ()
  "Register all application pipelines."
  ;; :browser — public pages (login, signup)
  (cauldron.crucible:make-pipeline :browser
    (list #'cauldron.crucible:plug-parse-body
          #'cauldron.crucible:plug-parse-cookies
          #'cauldron.crucible:plug-session
          #'cauldron.crucible:plug-csrf
          #'cauldron.crucible:plug-flash
          #'cauldron.crucible:plug-html-content-type))

  ;; :auth — authenticated pages (dashboard, logout)
  (cauldron.crucible:make-pipeline :auth
    (list #'cauldron.crucible:plug-parse-body
          #'cauldron.crucible:plug-parse-cookies
          #'cauldron.crucible:plug-session
          #'cauldron.crucible:plug-csrf
          #'cauldron.crucible:plug-flash
          #'cauldron.crucible:plug-html-content-type
          (cauldron.crucible:make-plug-authenticate :user-loader #'user-loader)
          #'cauldron.crucible:plug-require-auth))

  ;; :company — company-scoped pages (contacts, deals, etc.)
  (cauldron.crucible:make-pipeline :company
    (list #'cauldron.crucible:plug-parse-body
          #'cauldron.crucible:plug-parse-cookies
          #'cauldron.crucible:plug-session
          #'cauldron.crucible:plug-csrf
          #'cauldron.crucible:plug-flash
          #'cauldron.crucible:plug-html-content-type
          (cauldron.crucible:make-plug-authenticate :user-loader #'user-loader)
          #'cauldron.crucible:plug-require-auth
          #'plug-db-conn
          #'plug-company-context))

  ;; :api — JSON API endpoints (no CSRF, no session, token auth)
  (cauldron.crucible:make-pipeline :api
    (list #'cauldron.crucible:plug-parse-body
          #'cauldron.crucible:plug-json-content-type
          #'plug-api-auth
          #'plug-db-conn
          #'plug-company-context))

  ;; :public-site — public CMS site (domain-mapped, static files + dynamic fallback)
  (cauldron.crucible:make-pipeline :public-site
    (list #'cauldron.crucible:plug-parse-body
          #'plug-db-conn
          #'plug-domain-context
          (make-plug-static-site))))
