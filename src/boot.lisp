;;;; src/boot.lisp — Application boot and shutdown
(in-package :crucible-works)

(defvar *pool* nil "Application database pool.")

(defun boot (&key (migrate t))
  "Boot the application: load config, create pool, optionally run migrations."
  (load-config)
  (setf *pool* (cauldron.db:make-pool
                :host (config :db-host)
                :port (config :db-port)
                :database (config :db-name)
                :user (config :db-user)
                :password (config :db-password)
                :min-size 2
                :max-size 10))
  (when migrate
    (cauldron.db:with-pool-connection (conn *pool*)
      (cauldron.grimoire:migrate
       :execute-fn (lambda (sql) (cauldron.db:execute-sql conn sql))
       :query-fn (lambda (sql) (cauldron.db:query conn sql)))))
  *pool*)

(defvar *server* nil "Application HTTP server.")

(defvar *admin-hosts* '("localhost" "127.0.0.1")
  "Hosts that always route to the admin router (never treated as custom domains).")

(defun admin-host-p (host)
  "Return T if HOST is a known admin/operator host."
  (or (null host)
      (member host *admin-hosts* :test #'string-equal)
      ;; Treat hosts with ports (dev) as admin
      (search ":" host)))

(defun make-handler (router)
  "Create an HTTP handler that dispatches through ROUTER and cleans up DB connections.
Dual-dispatch: domain-mapped requests go to :public-site pipeline,
everything else goes through the admin router."
  (lambda (request)
    (let* ((conn (cauldron.crucible:request-to-conn request))
           (conn (cauldron.crucible:conn-put-assign conn :request request))
           (result nil))
      (unwind-protect
          (setf result (cauldron.crucible:dispatch router conn))
        ;; Always return DB connection to pool
        (let ((final (or result conn)))
          (cleanup-db-conn final)))
      (cauldron.crucible:conn-to-response result))))

(defun start-web (&key (port nil))
  "Start the web server. Requires boot to have been called first."
  (unless *pool*
    (error "Application not booted. Call (boot) first."))
  ;; Set session secret
  (setf cauldron.crucible:*session-secret* (config :secret-key))
  ;; Register pipelines and build router
  (register-pipelines)
  ;; Start background workers (Phase 33)
  (start-email-worker)
  (start-notification-worker *pool*)
  (let* ((router (build-router))
         (handler (make-handler router))
         (web-port (or port (config :port) 4000)))
    (setf *server* (cauldron.http:start-server
                    :port web-port
                    :handler handler
                    :dev-mode t))
    (format t "~&Crucible Works web server started on port ~D~%" web-port)
    *server*))

(defun stop-web ()
  "Stop the web server."
  (when *server*
    (cauldron.http:stop-server *server*)
    (setf *server* nil)))

(defun shutdown ()
  "Shutdown the application: stop web server and pool."
  (stop-web)
  (when *pool*
    (cauldron.db:shutdown-pool *pool*)
    (setf *pool* nil)))

;;; --- Marketing site server ---

(defvar *site-server* nil "Marketing site HTTP server.")

(defun make-site-handler (site-root)
  "Create an HTTP handler that serves static files from SITE-ROOT with clean URL support.
If a path has no extension and path/index.html exists, serve that file."
  (lambda (request)
    (let* ((path (cauldron.http:request-path request))
           ;; Normalize: strip trailing slash for lookup (except root)
           (clean-path (if (and (> (length path) 1)
                               (char= (char path (1- (length path))) #\/))
                           (subseq path 0 (1- (length path)))
                           path))
           ;; Root path → index.html
           (relative (cond
                       ((string= clean-path "/") "index.html")
                       (t (subseq clean-path 1)))))  ; strip leading /
      ;; Security: prevent path traversal
      (when (or (search ".." relative) (search "//" relative))
        (return-from make-site-handler
          (cauldron.http:make-response :status 403 :body "Forbidden")))
      ;; Try direct file first
      (let ((file-path (format nil "~A~A" (namestring site-root) relative)))
        (cond
          ;; Direct file exists
          ((and (probe-file file-path)
                (not (cauldron.crucible:directory-pathname-p (pathname file-path))))
           (let ((content (cauldron.crucible:read-file-octets file-path))
                 (mime (cauldron.crucible:guess-mime-type file-path)))
             (cauldron.http:make-response
              :status 200
              :headers (list (cons "Content-Type" mime)
                             (cons "Cache-Control" "public, max-age=3600"))
              :body content)))
          ;; Clean URL: try path/index.html
          ((let ((index-path (format nil "~A~A/index.html" (namestring site-root) relative)))
             (when (probe-file index-path)
               (let ((content (cauldron.crucible:read-file-octets index-path))
                     (mime "text/html; charset=utf-8"))
                 (cauldron.http:make-response
                  :status 200
                  :headers (list (cons "Content-Type" mime)
                                 (cons "Cache-Control" "public, max-age=3600"))
                  :body content)))))
          ;; 404
          (t (cauldron.http:make-response
              :status 404
              :headers (list (cons "Content-Type" "text/html; charset=utf-8"))
              :body "<!DOCTYPE html><html><body><h1>404 Not Found</h1></body></html>")))))))

(defun start-site (&key (port 3000) (site-root nil))
  "Start a server for the marketing site. SITE-ROOT defaults to site/ relative to project root."
  (let* ((root (or site-root
                   (merge-pathnames "site/"
                     (asdf:system-source-directory (asdf:find-system "cauldron")))))
         (handler (make-site-handler root)))
    (setf *site-server* (cauldron.http:start-server
                         :port port
                         :handler handler
                         :dev-mode t))
    (format t "~&Marketing site server started on port ~D (serving ~A)~%" port root)
    *site-server*))

(defun stop-site ()
  "Stop the marketing site server."
  (when *site-server*
    (cauldron.http:stop-server *site-server*)
    (setf *site-server* nil)))
