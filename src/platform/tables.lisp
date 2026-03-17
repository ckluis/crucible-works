;;;; platform/tables.lisp — Platform table declarations (deftable)
;;;;
;;;; These declarations serve as the canonical source of truth for platform tables.
;;;; The actual migration (migrations/001-platform.lisp) still handles the initial
;;;; CREATE TABLE for existing databases. These declarations are used for:
;;;; - Documentation: the schema is visible in code
;;;; - DDL generation: new installations can use generate-table-ddl
;;;; - Future migrations: diffs between declared and actual schema
(in-package :crucible-works)

(cauldron.grimoire:deftable users
  (:column email :type email :required t :unique t)
  (:column name :type text :required t)
  (:column password_hash :type text :required t)
  (:column email_verified_at :type datetime))

(cauldron.grimoire:deftable companies
  (:column name :type text :required t)
  (:column slug :type text :required t :unique t)
  (:column schema_name :type text :required t :unique t)
  (:column business_type :type text :default "crm")
  (:column templates :type json :default "'[]'::jsonb"))

(cauldron.grimoire:deftable company-members
  (:column user_id :type integer :references users)
  (:column company_id :type integer :references companies)
  (:column role :type text :default "member")
  (:unique user_id company_id))

;;; Phase 36: User lifecycle tables

(cauldron.grimoire:deftable password-reset-tokens
  (:column user_id :type integer :references users)
  (:column token :type text :required t :unique t)
  (:column expires_at :type datetime :required t)
  (:column used_at :type datetime))

(cauldron.grimoire:deftable email-verifications
  (:column user_id :type integer :references users)
  (:column token :type text :required t :unique t)
  (:column expires_at :type datetime :required t)
  (:column verified_at :type datetime))

(cauldron.grimoire:deftable invitations
  (:column company_id :type integer :references companies)
  (:column inviter_id :type integer :references users)
  (:column email :type text :required t)
  (:column role :type text :default "member")
  (:column token :type text :required t :unique t)
  (:column expires_at :type datetime :required t)
  (:column accepted_at :type datetime))
