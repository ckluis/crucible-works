;;;; web/layouts.lisp — Layout functions for Crucible Works
(in-package :crucible-works)

(defun flash-html (conn)
  "Render flash messages from conn assigns. Returns list of s-expression nodes."
  (let ((flash (cauldron.crucible:conn-get-assign conn :flash)))
    (when flash
      (mapcar (lambda (entry)
                (let* ((key (car entry))
                       (msg (cdr entry))
                       (css-class (case key
                                    (:success "flash flash-success")
                                    (:error "flash flash-error")
                                    (:info "flash flash-info")
                                    (t "flash flash-info"))))
                  `(:div :class ,css-class ,msg)))
              flash))))

(defun auth-layout (title &rest body-strings)
  "Centered card layout for login/signup pages.
BODY-STRINGS are pre-rendered HTML strings to embed."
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
            (:h1 :class "auth-title" title)
            (mapcar #'cauldron.alembic:raw body-strings)))))))

(defun app-layout (conn title &rest body-strings)
  "Full application layout with topbar, optional sidebar, and main content.
BODY-STRINGS are pre-rendered HTML strings to embed."
  (let* ((user (cauldron.crucible:conn-get-assign conn :current-user))
         (company (cauldron.crucible:conn-get-assign conn :current-company))
         (user-name (if user (gethash "name" user) ""))
         (company-name (when company (gethash "name" company)))
         (company-slug (when company (gethash "slug" company)))
         (current-path (cauldron.crucible:conn-path conn))
         (flash-nodes (flash-html conn)))
    (cauldron.alembic:html
      (cauldron.alembic:raw "<!DOCTYPE html>")
      (:html :lang "en"
        (:head
          (:meta :charset "utf-8")
          (:meta :name "viewport" :content "width=device-width, initial-scale=1")
          (:title (format nil "~A — Crucible Works" title))
          (cauldron.alembic:raw (format nil "<style>~A</style>" (app-css))))
        (:body :class "app-body"
          (:header :class "topbar"
            (:div :class "topbar-left"
              (:a :href "/dashboard" :class "topbar-brand" "Crucible Works")
              (when company-name
                (list
                  `(:span :class "topbar-separator" "/")
                  `(:span :class "topbar-company" ,company-name))))
            (:div :class "topbar-right"
              (:span :class "topbar-user" user-name)
              (:a :href "/settings" :class "topbar-settings" "Settings")
              (:a :href "/logout" :class "topbar-logout" "Logout")))
          (:div :class "app-wrapper"
            (when company-slug
              `(:nav :class "sidebar"
                (:a :href ,(format nil "/app/~A/contacts" company-slug)
                    :class ,(if (search "/contacts" current-path) "nav-link active" "nav-link")
                    "Contacts")
                (:a :href ,(format nil "/app/~A/deals" company-slug)
                    :class ,(if (search "/deals" current-path) "nav-link active" "nav-link")
                    "Deals")
                (:a :href ,(format nil "/app/~A/activities" company-slug)
                    :class ,(if (search "/activities" current-path) "nav-link active" "nav-link")
                    "Activities")
                (:a :href ,(format nil "/app/~A/kb" company-slug)
                    :class ,(if (search "/kb" current-path) "nav-link active" "nav-link")
                    "Knowledge Base")
                (:hr :class "nav-divider")
                (:a :href ,(format nil "/app/~A/objects" company-slug)
                    :class ,(if (search "/objects" current-path) "nav-link active" "nav-link")
                    "All Objects")
                (:a :href ,(format nil "/app/~A/audit" company-slug)
                    :class ,(if (search "/audit" current-path) "nav-link active" "nav-link")
                    "Audit Log")
                (:a :href ,(format nil "/app/~A/admin/objects" company-slug)
                    :class ,(if (and (search "/admin/objects" current-path))
                                "nav-link active" "nav-link")
                    "Admin")
                (:a :href ,(format nil "/app/~A/admin/domains" company-slug)
                    :class ,(if (search "/admin/domains" current-path) "nav-link active" "nav-link")
                    "Domains")
                (:a :href ,(format nil "/app/~A/admin/notifications" company-slug)
                    :class ,(if (search "/admin/notifications" current-path) "nav-link active" "nav-link")
                    "Notifications")
                (:a :href ,(format nil "/app/~A/admin/newsletters" company-slug)
                    :class ,(if (search "/admin/newsletters" current-path) "nav-link active" "nav-link")
                    "Newsletters")
                (:a :href ,(format nil "/app/~A/admin/team" company-slug)
                    :class ,(if (search "/admin/team" current-path) "nav-link active" "nav-link")
                    "Team")
                (:a :href ,(format nil "/app/~A/admin/settings" company-slug)
                    :class ,(if (search "/admin/settings" current-path) "nav-link active" "nav-link")
                    "Settings")))
            (:main :class (if company-slug "main-content with-sidebar" "main-content")
              flash-nodes
              (mapcar #'cauldron.alembic:raw body-strings))))))))
