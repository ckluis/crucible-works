;;;; web/plugs.lisp — Application-level plugs for Crucible Works
(in-package :crucible-works)

(defun plug-db-conn (conn)
  "Check out a DB connection from the pool, store in :db-conn assign.
The connection is returned to the pool after the response via the bridge wrapper."
  (let ((db-conn (cauldron.db:checkout *pool*)))
    (cauldron.crucible:conn-put-assign conn :db-conn db-conn)
    (cauldron.crucible:conn-put-assign conn :db-pool *pool*)
    conn))

(defun plug-company-context (conn)
  "Load company from :slug param, verify membership, set search_path.
Checks: 1) slug present, 2) user authenticated, 3) company exists, 4) membership."
  (let ((slug (cdr (assoc "slug" (cauldron.crucible:conn-params conn) :test #'string=))))
    (unless slug
      (return-from plug-company-context
        (cauldron.crucible:halt-conn conn :status 404 :body "Not Found")))
    ;; Check user before doing any DB work
    (let* ((user (cauldron.crucible:conn-get-assign conn :current-user))
           (user-id (when user (gethash "id" user))))
      (unless user-id
        (return-from plug-company-context
          (cauldron.crucible:halt-conn conn :status 401 :body "Unauthorized")))
      ;; Look up company
      (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
             (company (find-company-by-slug db-conn slug)))
        (unless company
          (return-from plug-company-context
            (cauldron.crucible:halt-conn conn :status 404 :body "Company not found")))
        ;; Check membership
        (let ((membership (check-membership db-conn
                                            :user-id user-id
                                            :company-id (gethash "id" company))))
          (unless membership
            (return-from plug-company-context
              (cauldron.crucible:halt-conn conn :status 403 :body "Forbidden: not a member")))
          ;; Set search_path to company schema
          (let ((schema-name (gethash "schema_name" company)))
            (cauldron.db:execute-sql db-conn
              (format nil "SET search_path TO ~A, public" schema-name)))
          (cauldron.crucible:conn-put-assign conn :current-company company)
          (cauldron.crucible:conn-put-assign conn :current-role (gethash "role" membership))
          conn)))))

(defun cleanup-db-conn (conn)
  "Return the DB connection to the pool. Called after response."
  (let ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
        (pool (cauldron.crucible:conn-get-assign conn :db-pool)))
    (when (and db-conn pool)
      (ignore-errors (cauldron.db:checkin pool db-conn))))
  conn)

;;; --- Role-based access control ---

(defun make-plug-require-role (required-role)
  "Create a plug that checks the current user's membership role.
Requires plug-company-context to have run first (sets :current-company).
REQUIRED-ROLE is the minimum role needed (e.g. \"member\", \"admin\", \"owner\").
Viewers can only see data; members can CRUD; admins manage members; owners manage company."
  (lambda (conn)
    (let* ((user (cauldron.crucible:conn-get-assign conn :current-user))
           (company (cauldron.crucible:conn-get-assign conn :current-company))
           (db-conn (cauldron.crucible:conn-get-assign conn :db-conn)))
      (unless (and user company db-conn)
        (return-from make-plug-require-role
          (cauldron.crucible:redirect-with-flash conn "/dashboard" "error" "Access denied")))
      (let* ((membership (check-membership db-conn
                           :user-id (gethash "id" user)
                           :company-id (gethash "id" company)))
             (user-role (when membership (gethash "role" membership))))
        (unless (and user-role (role-at-least-p user-role required-role))
          (return-from make-plug-require-role
            (cauldron.crucible:redirect-with-flash conn
              (format nil "/app/~A/contacts" (gethash "slug" company))
              "error"
              (format nil "Permission denied: requires ~A role" required-role))))
        ;; Store role for downstream use
        (cauldron.crucible:conn-put-assign conn :current-role user-role)
        conn))))


(defun viewer-p (conn)
  "Return T if the current user is a viewer (read-only)."
  (string-equal "viewer" (cauldron.crucible:conn-get-assign conn :current-role)))

;;; --- API plugs ---


(defun plug-api-auth (conn)
  "Authenticate API requests via Bearer token in Authorization header.
Looks up user by API token stored in users table."
  (let* ((auth-header (cdr (assoc "Authorization" (cauldron.crucible:conn-headers conn) :test #'string=)))
         (token (when (and auth-header (> (length auth-header) 7)
                          (string-equal "Bearer " (subseq auth-header 0 7)))
                  (string-trim '(#\Space) (subseq auth-header 7)))))
    (unless token
      (return-from plug-api-auth
        (cauldron.crucible:halt-conn conn :status 401
          :body "{\"error\":\"Missing or invalid Authorization header\"}")))
    (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
           (user (first (cauldron.db:query db-conn
                   "SELECT * FROM users WHERE api_token = $1" token))))
      (unless user
        (return-from plug-api-auth
          (cauldron.crucible:halt-conn conn :status 401
            :body "{\"error\":\"Invalid API token\"}")))
      (cauldron.crucible:conn-put-assign conn :current-user user)
      conn)))

;;; --- Domain context plug (for public CMS sites) ---

(defun plug-domain-context (conn)
  "Map Host header to a company via the domains table.
Used for public CMS site rendering on custom domains."
  (let* ((host-header (cdr (assoc "Host" (cauldron.crucible:conn-headers conn) :test #'string=)))
         (host (when host-header
                 ;; Strip port
                 (let ((colon (position #\: host-header)))
                   (if colon (subseq host-header 0 colon) host-header)))))
    (when host
      (let ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn)))
        (when db-conn
          (let ((domain-rec (first (cauldron.db:query db-conn
                              "SELECT * FROM domains WHERE domain = $1" host))))
            (when domain-rec
              (let ((company (find-company-by-id db-conn (gethash "company_id" domain-rec))))
                (when company
                  (let ((schema-name (gethash "schema_name" company)))
                    (cauldron.db:execute-sql db-conn
                      (format nil "SET search_path TO ~A, public" schema-name))
                    (cauldron.crucible:conn-put-assign conn :current-company company))))))))))
  conn)

;;; --- Static site plug ---

(defun make-plug-static-site ()
  "Create a plug that serves pre-generated static HTML files.
Checks data/sites/{schema}/ for a matching HTML file. If found, serves it and halts.
If not found, continues to the next handler (dynamic fallback)."
  (lambda (conn)
    (block serve-static
      (let* ((company (cauldron.crucible:conn-get-assign conn :current-company))
             (path (cauldron.crucible:conn-path conn)))
        (unless company
          (return-from serve-static conn))
        (let* ((schema-name (gethash "schema_name" company))
               ;; Map request path to file path
               (clean-path (if (or (string= path "/") (string= path ""))
                               "index"
                               (string-trim "/" path)))
               (file-path (format nil "data/sites/~A/~A.html" schema-name clean-path))
               (index-path (format nil "data/sites/~A/~A/index.html" schema-name clean-path)))
          ;; Security: prevent path traversal
          (when (or (search ".." clean-path) (search "//" clean-path))
            (return-from serve-static conn))
          ;; Try direct file
          (cond
          ((probe-file file-path)
           (let ((content (cauldron.crucible:read-file-octets file-path)))
             (cauldron.crucible:conn-put-resp-header conn "Content-Type" "text/html; charset=utf-8")
             (cauldron.crucible:conn-put-resp-header conn "Cache-Control" "public, max-age=60")
             (cauldron.crucible:conn-put-resp-body conn content)
             (cauldron.crucible:halt-conn conn)))
          ;; Try index file (for /blog -> blog/index.html)
          ((probe-file index-path)
           (let ((content (cauldron.crucible:read-file-octets index-path)))
             (cauldron.crucible:conn-put-resp-header conn "Content-Type" "text/html; charset=utf-8")
             (cauldron.crucible:conn-put-resp-header conn "Cache-Control" "public, max-age=60")
             (cauldron.crucible:conn-put-resp-body conn content)
             (cauldron.crucible:halt-conn conn)))
          ;; Also check for rss.xml
          ((and (string= clean-path "rss.xml")
                (probe-file (format nil "data/sites/~A/rss.xml" schema-name)))
           (let ((content (cauldron.crucible:read-file-octets
                           (format nil "data/sites/~A/rss.xml" schema-name))))
             (cauldron.crucible:conn-put-resp-header conn "Content-Type" "application/rss+xml; charset=utf-8")
             (cauldron.crucible:conn-put-resp-header conn "Cache-Control" "public, max-age=60")
             (cauldron.crucible:conn-put-resp-body conn content)
             (cauldron.crucible:halt-conn conn)))
          ;; Phase 33B: sitemap.xml
          ((and (string= clean-path "sitemap.xml")
                (probe-file (format nil "data/sites/~A/sitemap.xml" schema-name)))
           (let ((content (cauldron.crucible:read-file-octets
                           (format nil "data/sites/~A/sitemap.xml" schema-name))))
             (cauldron.crucible:conn-put-resp-header conn "Content-Type" "application/xml; charset=utf-8")
             (cauldron.crucible:conn-put-resp-header conn "Cache-Control" "public, max-age=3600")
             (cauldron.crucible:conn-put-resp-body conn content)
             (cauldron.crucible:halt-conn conn)))
          ;; Phase 33B: robots.txt
          ((and (string= clean-path "robots.txt")
                (probe-file (format nil "data/sites/~A/robots.txt" schema-name)))
           (let ((content (cauldron.crucible:read-file-octets
                           (format nil "data/sites/~A/robots.txt" schema-name))))
             (cauldron.crucible:conn-put-resp-header conn "Content-Type" "text/plain; charset=utf-8")
             (cauldron.crucible:conn-put-resp-header conn "Cache-Control" "public, max-age=3600")
             (cauldron.crucible:conn-put-resp-body conn content)
             (cauldron.crucible:halt-conn conn)))
          ;; No static file — fall through to dynamic handler
          (t conn)))))))
