;;;; web/router.lisp — Top-level router for Crucible Works
(in-package :crucible-works)

(defvar *app-router* nil "The application router.")

(defun build-router ()
  "Build and return the application router."
  (let ((router (cauldron.crucible:make-router :name 'crucible-works-router)))

    ;; --- Auth routes (browser pipeline) ---
    (cauldron.crucible:add-route router :get "/login" #'login-page :pipeline :browser)
    (cauldron.crucible:add-route router :post "/login" #'login-submit :pipeline :browser)
    (cauldron.crucible:add-route router :get "/signup" #'signup-page :pipeline :browser)
    (cauldron.crucible:add-route router :post "/signup" #'signup-submit :pipeline :browser)
    ;; Password reset (Phase 36A)
    (cauldron.crucible:add-route router :get "/forgot-password" #'forgot-password-page :pipeline :browser)
    (cauldron.crucible:add-route router :post "/forgot-password" #'forgot-password-submit :pipeline :browser)
    (cauldron.crucible:add-route router :get "/reset-password" #'reset-password-page :pipeline :browser)
    (cauldron.crucible:add-route router :post "/reset-password" #'reset-password-submit :pipeline :browser)
    ;; Email verification (Phase 36B)
    (cauldron.crucible:add-route router :get "/verify-email" #'verify-email-handler :pipeline :browser)
    ;; Invitation acceptance (Phase 36D)
    (cauldron.crucible:add-route router :get "/accept-invite" #'accept-invite-page :pipeline :browser)
    (cauldron.crucible:add-route router :post "/accept-invite" #'accept-invite-submit :pipeline :browser)

    ;; --- Authenticated routes (auth pipeline) ---
    (cauldron.crucible:add-route router :get "/logout" #'logout-handler :pipeline :auth)
    (cauldron.crucible:add-route router :get "/dashboard" #'dashboard-page :pipeline :auth)
    (cauldron.crucible:add-route router :post "/dashboard/companies"
      #'dashboard-create-company :pipeline :auth)
    ;; Email verification resend (Phase 36B)
    (cauldron.crucible:add-route router :post "/resend-verification"
      #'resend-verification :pipeline :auth)
    ;; User settings (Phase 36C)
    (cauldron.crucible:add-route router :get "/settings" #'settings-page :pipeline :auth)
    (cauldron.crucible:add-route router :post "/settings/profile"
      #'settings-update-profile :pipeline :auth)
    (cauldron.crucible:add-route router :post "/settings/password"
      #'settings-change-password :pipeline :auth)

    ;; --- Health check (no pipeline) ---
    (cauldron.crucible:add-route router :get "/health" #'health-check :pipeline :browser)

    ;; --- Root redirect ---
    (cauldron.crucible:add-route router :get "/" #'root-redirect :pipeline :browser)

    ;; --- CRM routes (company pipeline) ---
    ;; Contacts
    (cauldron.crucible:add-route router :get "/app/:slug/contacts"
      #'contacts-index :pipeline :company)
    (cauldron.crucible:add-route router :get "/app/:slug/contacts/new"
      #'contacts-new :pipeline :company)
    (cauldron.crucible:add-route router :post "/app/:slug/contacts"
      #'contacts-create :pipeline :company)
    (cauldron.crucible:add-route router :get "/app/:slug/contacts/:id"
      #'contacts-show :pipeline :company)
    (cauldron.crucible:add-route router :get "/app/:slug/contacts/:id/edit"
      #'contacts-edit :pipeline :company)
    (cauldron.crucible:add-route router :post "/app/:slug/contacts/:id"
      #'contacts-update :pipeline :company)
    (cauldron.crucible:add-route router :post "/app/:slug/contacts/:id/delete"
      #'contacts-delete :pipeline :company)

    ;; Deals
    (cauldron.crucible:add-route router :get "/app/:slug/deals"
      #'deals-index :pipeline :company)
    (cauldron.crucible:add-route router :get "/app/:slug/deals/new"
      #'deals-new :pipeline :company)
    (cauldron.crucible:add-route router :post "/app/:slug/deals"
      #'deals-create :pipeline :company)
    (cauldron.crucible:add-route router :get "/app/:slug/deals/:id"
      #'deals-show :pipeline :company)

    ;; Activities
    (cauldron.crucible:add-route router :get "/app/:slug/activities"
      #'activities-index :pipeline :company)

    ;; Audit log
    (cauldron.crucible:add-route router :get "/app/:slug/audit"
      #'audit-index :pipeline :company)

    ;; --- Generic object CRUD ---
    (cauldron.crucible:add-route router :get "/app/:slug/objects"
      #'objects-index :pipeline :company)
    (cauldron.crucible:add-route router :get "/app/:slug/objects/:object_name"
      #'generic-index :pipeline :company)
    (cauldron.crucible:add-route router :get "/app/:slug/objects/:object_name/new"
      #'generic-new :pipeline :company)
    (cauldron.crucible:add-route router :post "/app/:slug/objects/:object_name"
      #'generic-create :pipeline :company)
    (cauldron.crucible:add-route router :get "/app/:slug/objects/:object_name/:id"
      #'generic-show :pipeline :company)
    (cauldron.crucible:add-route router :get "/app/:slug/objects/:object_name/:id/edit"
      #'generic-edit :pipeline :company)
    (cauldron.crucible:add-route router :post "/app/:slug/objects/:object_name/:id"
      #'generic-update :pipeline :company)
    (cauldron.crucible:add-route router :post "/app/:slug/objects/:object_name/:id/delete"
      #'generic-delete :pipeline :company)

    ;; --- Admin: Object management ---
    (cauldron.crucible:add-route router :get "/app/:slug/admin/objects"
      #'admin-objects-index :pipeline :company)
    (cauldron.crucible:add-route router :get "/app/:slug/admin/objects/new"
      #'admin-objects-new :pipeline :company)
    (cauldron.crucible:add-route router :post "/app/:slug/admin/objects"
      #'admin-objects-create :pipeline :company)
    (cauldron.crucible:add-route router :post "/app/:slug/admin/objects/:name/delete"
      #'admin-objects-delete :pipeline :company)
    (cauldron.crucible:add-route router :get "/app/:slug/admin/objects/:name/fields"
      #'admin-fields-index :pipeline :company)
    (cauldron.crucible:add-route router :post "/app/:slug/admin/objects/:name/fields"
      #'admin-fields-create :pipeline :company)

    ;; --- Admin: Company settings ---
    (cauldron.crucible:add-route router :get "/app/:slug/admin/settings"
      #'admin-settings :pipeline :company)
    (cauldron.crucible:add-route router :post "/app/:slug/admin/templates/add"
      #'admin-add-template :pipeline :company)

    ;; --- KB routes ---
    (cauldron.crucible:add-route router :get "/app/:slug/kb"
      #'kb-index :pipeline :company)
    (cauldron.crucible:add-route router :get "/app/:slug/kb/new"
      #'kb-new :pipeline :company)
    (cauldron.crucible:add-route router :post "/app/:slug/kb"
      #'kb-create :pipeline :company)
    (cauldron.crucible:add-route router :get "/app/:slug/kb/view"
      #'kb-view :pipeline :company)
    (cauldron.crucible:add-route router :get "/app/:slug/kb/edit"
      #'kb-edit :pipeline :company)
    (cauldron.crucible:add-route router :post "/app/:slug/kb/delete"
      #'kb-delete :pipeline :company)

    ;; --- API routes (JSON, no CSRF) ---
    ;; Discovery + help
    (cauldron.crucible:add-route router :get "/api/:slug"
      #'api-root :pipeline :api)
    (cauldron.crucible:add-route router :get "/api/:slug/help"
      #'api-help-index :pipeline :api)
    (cauldron.crucible:add-route router :get "/api/:slug/help/:object_name"
      #'api-help-object :pipeline :api)
    ;; Per-record actions
    (cauldron.crucible:add-route router :get "/api/:slug/actions/:object_name/:id"
      #'api-actions :pipeline :api)
    ;; Existing endpoints (enhanced with _links)
    (cauldron.crucible:add-route router :get "/api/:slug/context"
      #'api-context :pipeline :api)
    (cauldron.crucible:add-route router :get "/api/:slug/schema"
      #'api-schema :pipeline :api)
    (cauldron.crucible:add-route router :get "/api/:slug/records/:object_name"
      #'api-list-records :pipeline :api)
    (cauldron.crucible:add-route router :post "/api/:slug/records/:object_name"
      #'api-create-record :pipeline :api)
    ;; Single record CRUD
    (cauldron.crucible:add-route router :get "/api/:slug/records/:object_name/:id"
      #'api-get-record :pipeline :api)
    (cauldron.crucible:add-route router :put "/api/:slug/records/:object_name/:id"
      #'api-update-record :pipeline :api)
    (cauldron.crucible:add-route router :delete "/api/:slug/records/:object_name/:id"
      #'api-delete-record :pipeline :api)
    ;; Record linking
    (cauldron.crucible:add-route router :post "/api/:slug/records/:object_name/:id/link"
      #'api-link-record :pipeline :api)
    (cauldron.crucible:add-route router :delete "/api/:slug/records/:object_name/:id/link"
      #'api-unlink-record :pipeline :api)

    ;; --- Team admin (Phase 36D) ---
    (cauldron.crucible:add-route router :get "/app/:slug/admin/team"
      #'team-admin-index :pipeline :company)
    (cauldron.crucible:add-route router :post "/app/:slug/admin/team/invite"
      #'team-admin-invite :pipeline :company)
    (cauldron.crucible:add-route router :post "/app/:slug/admin/team/invite/:id/revoke"
      #'team-admin-revoke-invite :pipeline :company)
    (cauldron.crucible:add-route router :post "/app/:slug/admin/team/:user_id/role"
      #'team-admin-update-role :pipeline :company)
    (cauldron.crucible:add-route router :post "/app/:slug/admin/team/:user_id/remove"
      #'team-admin-remove-member :pipeline :company)

    ;; --- Domain admin (Phase 33A) ---
    (cauldron.crucible:add-route router :get "/app/:slug/admin/domains"
      #'domain-admin-index :pipeline :company)
    (cauldron.crucible:add-route router :post "/app/:slug/admin/domains"
      #'domain-admin-create :pipeline :company)
    (cauldron.crucible:add-route router :post "/app/:slug/admin/domains/:id/delete"
      #'domain-admin-delete :pipeline :company)
    (cauldron.crucible:add-route router :post "/app/:slug/admin/domains/:id/set-primary"
      #'domain-admin-set-primary :pipeline :company)

    ;; --- Agent chat ---
    (cauldron.crucible:add-route router :get "/app/:slug/chat"
      #'chat-page :pipeline :company)

    ;; --- CMS routes ---
    (cauldron.crucible:add-route router :post "/app/:slug/cms/pages/:id/publish"
      #'cms-publish-page :pipeline :company)
    (cauldron.crucible:add-route router :post "/app/:slug/cms/pages/:id/unpublish"
      #'cms-unpublish-page :pipeline :company)
    (cauldron.crucible:add-route router :post "/app/:slug/cms/posts/:id/publish"
      #'cms-publish-post :pipeline :company)
    (cauldron.crucible:add-route router :get "/app/:slug/rss"
      #'cms-rss-feed :pipeline :company)
    (cauldron.crucible:add-route router :post "/app/:slug/cms/posts/:id/unpublish"
      #'cms-unpublish-post :pipeline :company)
    (cauldron.crucible:add-route router :post "/app/:slug/cms/rebuild"
      #'cms-rebuild-site :pipeline :company)

    ;; --- Notification admin (Phase 33D) ---
    (cauldron.crucible:add-route router :get "/app/:slug/admin/notifications"
      #'notification-admin-index :pipeline :company)
    (cauldron.crucible:add-route router :post "/app/:slug/admin/notifications"
      #'notification-admin-create :pipeline :company)
    (cauldron.crucible:add-route router :post "/app/:slug/admin/notifications/:id/delete"
      #'notification-admin-delete :pipeline :company)

    ;; --- Newsletter admin (Phase 33E) ---
    (cauldron.crucible:add-route router :get "/app/:slug/admin/newsletters"
      #'newsletter-admin-index :pipeline :company)
    (cauldron.crucible:add-route router :get "/app/:slug/admin/newsletters/new"
      #'newsletter-admin-new :pipeline :company)
    (cauldron.crucible:add-route router :post "/app/:slug/admin/newsletters"
      #'newsletter-admin-create :pipeline :company)
    (cauldron.crucible:add-route router :post "/app/:slug/admin/newsletters/:id/send"
      #'newsletter-admin-send :pipeline :company)
    (cauldron.crucible:add-route router :get "/app/:slug/admin/subscribers"
      #'newsletter-admin-subscribers :pipeline :company)

    ;; --- Public newsletter endpoints (Phase 33E) ---
    (cauldron.crucible:add-route router :post "/site/:slug/subscribe"
      #'newsletter-public-subscribe :pipeline :browser)
    (cauldron.crucible:add-route router :get "/site/:slug/unsubscribe"
      #'newsletter-public-unsubscribe :pipeline :browser)

    ;; --- Public site catch-all (Phase 33A) ---
    (cauldron.crucible:add-route router :get "/site/:slug/*path"
      #'public-page-handler :pipeline :public-site)

    (setf *app-router* router)
    router))

(defun root-redirect (conn)
  "GET / — redirect to /login."
  (redirect conn "/login"))
