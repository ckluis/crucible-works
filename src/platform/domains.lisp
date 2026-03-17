;;;; platform/domains.lisp — Domain CRUD for custom domain mapping
;;;; Phase 33A: Maps custom domains to companies for public site routing.
(in-package :crucible-works)

;;; --- Domain CRUD ---

(defun create-domain (conn &key company-id domain)
  "Create a domain mapping for a company.
Returns the created domain record."
  (first (cauldron.db:query conn
           "INSERT INTO domains (company_id, domain) VALUES ($1, $2) RETURNING *"
           company-id domain)))

(defun delete-domain (conn domain-id)
  "Delete a domain mapping by ID. Returns the deleted record."
  (first (cauldron.db:query conn
           "DELETE FROM domains WHERE id = $1 RETURNING *"
           domain-id)))

(defun list-domains (conn company-id)
  "List all domains for a company."
  (cauldron.db:query conn
    "SELECT * FROM domains WHERE company_id = $1 ORDER BY created_at"
    company-id))

(defun find-domain-by-host (conn host)
  "Find a domain record by hostname. Used by plug-domain-context."
  (first (cauldron.db:query conn
           "SELECT * FROM domains WHERE domain = $1" host)))

(defun set-primary-domain (conn company-id domain-id)
  "Set a domain as the primary domain for a company.
Clears is_primary on all other domains for this company first."
  (cauldron.db:execute-sql conn
    "UPDATE domains SET is_primary = FALSE WHERE company_id = $1"
    company-id)
  (first (cauldron.db:query conn
           "UPDATE domains SET is_primary = TRUE WHERE id = $1 AND company_id = $2 RETURNING *"
           domain-id company-id)))

(defun find-primary-domain (conn company-id)
  "Find the primary domain for a company, or the first domain if none is primary."
  (or (first (cauldron.db:query conn
               "SELECT * FROM domains WHERE company_id = $1 AND is_primary = TRUE"
               company-id))
      (first (cauldron.db:query conn
               "SELECT * FROM domains WHERE company_id = $1 ORDER BY created_at LIMIT 1"
               company-id))))
