(defsystem "crucible-works"
  :description "Crucible Works -- multi-tenant business platform on Cauldron"
  :version "0.1.0"
  :depends-on ("cauldron")
  :serial t
  :components
  ((:module "src"
    :serial t
    :components
    ((:file "packages")
     (:file "config")
     (:module "migrations"
      :serial t
      :components ((:file "001-platform")
                   (:file "002-user-lifecycle")))
     (:module "platform"
      :serial t
      :components ((:file "tables")
                   (:file "user")
                   (:file "company")
                   (:file "member")
                   (:file "domains")
                   (:file "tokens")
                   (:file "invitations")))
     (:module "templates"
      :serial t
      :components ((:file "registry")
                   (:file "crm")
                   (:file "cms")
                   (:file "ecommerce")
                   (:file "project-mgmt")))
     (:module "custom-objects"
      :serial t
      :components ((:file "metadata")
                   (:file "ddl")
                   (:file "relations")))
     (:module "data"
      :serial t
      :components ((:file "queries")
                   (:file "filters")
                   (:file "audit")
                   (:file "validation")))
     (:module "kb"
      :serial t
      :components ((:file "tables")
                   (:file "documents")
                   (:file "context")))
     (:module "agent"
      :serial t
      :components ((:file "tools")
                   (:file "loop")))
     (:module "email"
      :serial t
      :components ((:file "tables")
                   (:file "transport")
                   (:file "templates")
                   (:file "queue")
                   (:file "newsletter")))
     (:module "notifications"
      :serial t
      :components ((:file "tables")
                   (:file "hooks")))
     (:module "web"
      :serial t
      :components ((:file "css")
                   (:file "plugs")
                   (:file "pipelines")
                   (:file "layouts")
                   (:file "auth")
                   (:file "dashboard")
                   (:file "contacts")
                   (:file "deals")
                   (:file "activities")
                   (:file "audit")
                   (:file "generic")
                   (:file "admin")
                   (:file "cms")
                   (:file "kb")
                   (:file "api")
                   (:file "errors")
                   (:file "liveview-js")
                   (:file "static-gen")
                   (:file "liveview")
                   (:file "islands")
                   (:file "chat")
                   (:file "domain-admin")
                   (:file "notification-admin")
                   (:file "newsletter-admin")
                   (:file "newsletter-public")
                   (:file "settings")
                   (:file "team-admin")
                   (:file "router")))
     (:file "boot")
     (:module "cli"
      :serial t
      :components ((:file "user-commands")
                   (:file "company-commands")
                   (:file "object-commands")
                   (:file "record-commands")
                   (:file "link-commands")
                   (:file "agent-commands")))))))

(defsystem "crucible-works/test"
  :description "Crucible Works test suite"
  :depends-on ("crucible-works")
  :serial t
  :components
  ((:module "test"
    :serial t
    :components
    ((:file "runner")
     (:file "tags")
     (:file "platform-test")
     (:file "cli-commands-test")
     (:file "custom-objects-test")
     (:file "data-test")
     (:file "rbac-test")
     (:file "validation-test")
     (:file "cms-test")
     (:file "kb-test")
     (:file "liveview-test")
     (:file "integration-test")
     (:file "templates-test")
     (:file "web-plugs-test")
     (:file "web-router-test")
     (:file "web-auth-test")
     (:file "web-contacts-test")
     (:file "web-deals-test")
     (:file "api-hypermedia-test")
     (:file "static-gen-test")
     (:file "schema-relations-test")
     (:file "agent-tools-test")
     (:file "agent-loop-test")
     (:file "agent-cli-test")
     (:file "agent-web-test")
     (:file "domains-test")
     (:file "seo-integration-test")
     (:file "email-test")
     (:file "notifications-test")
     (:file "newsletter-test")
     (:file "password-reset-test")
     (:file "email-verification-test")
     (:file "settings-test")
     (:file "invitations-test")))))
