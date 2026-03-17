;;;; cli/company-commands.lisp — CLI commands for company management
(in-package :crucible-works)

;; cauldron company create --name NAME [--type TYPE] [--slug SLUG]
(cauldron.cli:defcommand "company create"
  (:description "Create a new company"
   :options (("--name" :required t :description "Company display name")
             ("--type" :default "crm" :description "Business template (crm, cms, ecommerce)")
             ("--slug" :description "URL slug (default: derived from name)")))
  (let ((name (cauldron.cli:get-arg args "--name"))
        (btype (cauldron.cli:get-arg args "--type" "crm"))
        (slug (cauldron.cli:get-arg args "--slug")))
    (cauldron.db:with-pool-connection (conn cauldron.cli:*cli-pool*)
      (handler-case
          (let ((company (create-company conn :name name :business-type btype :slug slug)))
            ;; Provision the company schema
            (let ((schema-name (gethash "schema_name" company)))
              (cauldron.db:create-schema conn schema-name)
              ;; Provision with metadata tables and template
              (provision-company-schema conn company))
            (cauldron.cli:emit :data company :message "Company created")
            0)
        (cauldron.db:pg-error (e)
          (cauldron.cli:emit-error
           (format nil "Failed to create company: ~A" (cauldron.db:pg-error-message e))
           :use-hint "cauldron company list")
          1)))))

;; cauldron company list [--limit N]
(cauldron.cli:defcommand "company list"
  (:description "List all companies"
   :options (("--limit" :default "50" :description "Max results")
             ("--offset" :default "0" :description "Offset for pagination")))
  (let ((limit (parse-integer (cauldron.cli:get-arg args "--limit" "50") :junk-allowed t))
        (offset (parse-integer (cauldron.cli:get-arg args "--offset" "0") :junk-allowed t)))
    (cauldron.db:with-pool-connection (conn cauldron.cli:*cli-pool*)
      (let ((companies (list-companies conn :limit limit :offset offset)))
        (cauldron.cli:emit :data companies)
        0))))
