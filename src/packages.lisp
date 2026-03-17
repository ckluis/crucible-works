;;;; Crucible Works package definitions
(defpackage :crucible-works
  (:use :cl)
  (:export
   ;; Config
   #:*config*
   #:load-config
   ;; Boot
   #:boot
   #:shutdown
   ;; Marketing site server
   #:start-site
   #:stop-site
   ;; Platform - Users
   #:create-user
   #:find-user-by-email
   #:find-user-by-id
   #:list-users
   #:update-user-password
   #:update-user-profile
   ;; Platform - Tokens (Phase 36)
   #:create-password-reset-token
   #:find-valid-reset-token
   #:consume-reset-token
   #:create-email-verification
   #:find-valid-verification
   #:verify-email
   #:user-email-verified-p
   ;; Platform - Invitations (Phase 36)
   #:create-invitation
   #:find-valid-invitation
   #:accept-invitation
   #:list-pending-invitations
   #:revoke-invitation
   #:pending-invitations-for-email
   ;; Platform - Companies
   #:create-company
   #:find-company-by-slug
   #:find-company-by-id
   #:list-companies
   #:add-template-to-company
   #:list-company-templates
   ;; Platform - Members
   #:add-member
   #:remove-member
   #:list-members
   #:check-membership
   #:check-role
   #:role-at-least-p
   #:role-level
   #:update-member-role
   #:*role-hierarchy*
   ;; Templates
   #:deftemplate
   #:find-template
   #:provision-company-schema
   #:provision-tables
   ;; Custom Objects
   #:create-custom-object
   #:list-custom-objects
   #:find-custom-object
   #:delete-custom-object
   ;; Custom Fields
   #:add-custom-field
   #:list-custom-fields
   #:field-type-to-pg
   ;; DDL Generation
   #:generate-create-table-ddl
   #:generate-add-column-ddl
   ;; Relations (instance-level)
   #:link-records
   #:unlink-records
   #:linked-to
   #:linked-from
   #:all-links
   ;; Relations (schema-level)
   #:list-schema-relations
   #:find-belongs-to-relations
   #:find-has-many-relations
   #:add-schema-relation
   #:remove-schema-relation
   #:get-fk-options
   ;; Generic Record CRUD
   #:list-records
   #:get-record
   #:create-record
   #:update-record
   #:delete-record
   ;; Audit logging
   #:log-action
   #:list-audit-log
   #:count-audit-log
   ;; Validation
   #:validate-record
   #:validation-result
   #:validation-result-valid-p
   #:validation-result-errors
   #:validation-errors-html
   #:field-error
   ;; Filters & Parsing
   #:parse-where-clause
   #:parse-sort-clause
   #:parse-json-data
   #:parse-field-args
   #:parse-record-ref
   ;; Web
   #:start-web
   #:stop-web
   #:*app-router*
   #:build-router
   #:register-pipelines
   ;; Role plugs
   #:make-plug-require-role
   #:viewer-p
   ;; KB - Documents
   #:store-document
   #:get-document
   #:list-documents
   #:delete-document
   #:search-documents
   ;; KB - Context
   #:build-context
   #:build-agent-prompt
   #:export-schema-json
   #:estimate-tokens
   ;; Hypermedia API helpers (app-specific)
   #:discover-relations
   #:count-records
   ;; Static site generation
   #:site-output-dir
   #:generate-static-page
   #:generate-static-post
   #:generate-blog-index
   #:generate-full-site
   #:delete-static-file
   #:regenerate-page-async
   #:regenerate-post-async
   #:rebuild-site-async
   ;; Agent - Tool generators (app-specific)
   #:generate-object-tools
   #:generate-generic-tools
   #:generate-all-tools
   #:wrap-tools-with-rbac
   ;; Agent - Prompt + wrapper
   #:build-agent-system-prompt
   #:run-agent-turn
   ;; Agent - Web
   #:run-tenant-agent-async
   ;; Platform - Domains (Phase 33A)
   #:create-domain
   #:delete-domain
   #:list-domains
   #:find-domain-by-host
   #:set-primary-domain
   #:find-primary-domain
   ;; Email (Phase 33C)
   #:email-message
   #:make-email-message
   #:send-email
   #:enqueue-email
   #:start-email-worker
   #:render-email
   ;; Notifications (Phase 33D)
   #:start-notification-worker
   #:process-notification-rule
   #:render-subject-template
   ;; Newsletter (Phase 33E)
   #:newsletter-subscribe
   #:newsletter-unsubscribe-by-token
   #:list-active-subscribers
   #:send-newsletter
   #:newsletter-send-async
   ;; SEO generation (Phase 33B)
   #:generate-sitemap
   #:generate-robots-txt))
