;;;; templates/registry.lisp — Template registry for schema provisioning
(in-package :crucible-works)

(defvar *templates* (make-hash-table :test 'equal)
  "Registry of business templates: name-string -> template struct.")

(defstruct template-def
  "A business template definition."
  (name "" :type string)
  (description "" :type string)
  (table-names nil :type list)
  (provision-fn nil :type (or null function)))

(defmacro deftemplate (name (&key description) &body body)
  "Define a business template.

Two forms supported:

1. Declarative (preferred) — references deftable-registered tables:
   (deftemplate \"crm\"
     (:description \"CRM\")
     (:tables contacts deals pipeline-stages)
     (:seed \"INSERT INTO ...\"))

2. Legacy — raw SQL strings executed in order:
   (deftemplate \"crm\"
     (:description \"CRM\")
     \"CREATE TABLE ...\"
     \"INSERT INTO ...\")

In declarative mode, each table's DDL + metadata is auto-generated from
its deftable spec. :seed clauses provide additional SQL to run after tables."
  (let ((tables-clause (find :tables body :key #'car-if-list))
        (seed-clauses (remove-if-not (lambda (c) (and (listp c) (eq (car c) :seed))) body))
        (raw-sqls (remove-if #'listp body)))
    (if tables-clause
        ;; Declarative mode: use deftable specs
        (let ((table-names (mapcar (lambda (n) (cauldron.grimoire:table-name-string n))
                                   (rest tables-clause))))
          `(setf (gethash ,name *templates*)
                 (make-template-def
                  :name ,name
                  :description ,description
                  :table-names ',table-names
                  :provision-fn (lambda (conn)
                                  (provision-tables conn ',table-names)
                                  ,@(mapcar (lambda (s)
                                              `(cauldron.db:execute-sql conn ,(second s)))
                                            seed-clauses)))))
        ;; Legacy mode: raw SQL strings
        `(setf (gethash ,name *templates*)
               (make-template-def
                :name ,name
                :description ,description
                :provision-fn (lambda (conn)
                                ,@(mapcar (lambda (sql)
                                            `(cauldron.db:execute-sql conn ,sql))
                                          raw-sqls)))))))

(defun car-if-list (x)
  "Return (car x) if x is a list, otherwise nil."
  (when (listp x) (car x)))

(defun provision-tables (conn table-names)
  "Provision tables from deftable registry. Skips tables that already exist.
Generates and executes DDL + metadata SQL."
  (dolist (name table-names)
    (let ((exists (first (cauldron.db:query conn
                   "SELECT 1 FROM _custom_objects WHERE table_name = $1" name))))
      (unless exists
        (let ((spec (cauldron.grimoire:find-table-spec name)))
          (unless spec
            (error "Table ~S not found in deftable registry. Define it with (deftable ~A ...)" name name))
          ;; Execute CREATE TABLE + indexes
          (dolist (sql (cauldron.grimoire:generate-table-ddl spec))
            (cauldron.db:execute-sql conn sql))
          ;; Register in metadata
          (dolist (sql (cauldron.grimoire:generate-table-metadata-sql spec))
            (cauldron.db:execute-sql conn sql)))))))

(defun find-template (name)
  "Look up a template by name string."
  (gethash name *templates*))

(defun provision-company-schema (conn company)
  "Provision a company's schema with metadata tables and all its templates.
COMPANY is a hash-table with schema_name, business_type, and templates keys.
Reads the templates JSONB array; falls back to (list business_type) if empty."
  (let* ((schema-name (gethash "schema_name" company))
         (business-type (gethash "business_type" company))
         (templates-raw (gethash "templates" company))
         (template-names (cond
                           ((and templates-raw (stringp templates-raw))
                            (let ((decoded (cauldron.json:decode templates-raw)))
                              (if (and decoded (listp decoded) (not (null decoded)))
                                  decoded
                                  (list business-type))))
                           ((and (listp templates-raw) templates-raw)
                            templates-raw)
                           (t (list business-type)))))
    ;; Set search_path to the company schema
    (cauldron.db:set-search-path conn schema-name "public")
    (unwind-protect
        (progn
          ;; 1. Create metadata tables (always, for all templates)
          (create-metadata-tables conn)
          ;; 2. Run each template's provision function
          (dolist (tname template-names)
            (let ((template (find-template tname)))
              (when template
                (funcall (template-def-provision-fn template) conn)))))
      ;; Always reset search_path
      (cauldron.db:execute-sql conn "SET search_path TO public"))))

(defun create-metadata-tables (conn)
  "Create the _custom_objects, _custom_fields, and _relations metadata tables."
  (cauldron.db:execute-sql conn
    "CREATE TABLE IF NOT EXISTS _custom_objects (
       id SERIAL PRIMARY KEY,
       name TEXT UNIQUE NOT NULL,
       label TEXT NOT NULL,
       table_name TEXT UNIQUE NOT NULL,
       system_p BOOLEAN DEFAULT FALSE,
       created_at TIMESTAMPTZ DEFAULT NOW()
     )")
  (cauldron.db:execute-sql conn
    "CREATE TABLE IF NOT EXISTS _custom_fields (
       id SERIAL PRIMARY KEY,
       object_id INTEGER REFERENCES _custom_objects(id) ON DELETE CASCADE,
       name TEXT NOT NULL,
       label TEXT NOT NULL,
       field_type TEXT NOT NULL DEFAULT 'text',
       required_p BOOLEAN DEFAULT FALSE,
       default_value TEXT,
       options TEXT,
       position INTEGER DEFAULT 0,
       created_at TIMESTAMPTZ DEFAULT NOW(),
       UNIQUE(object_id, name)
     )")
  (cauldron.db:execute-sql conn
    "CREATE TABLE IF NOT EXISTS _relations (
       id SERIAL PRIMARY KEY,
       source_object TEXT NOT NULL,
       source_id INTEGER NOT NULL,
       target_object TEXT NOT NULL,
       target_id INTEGER NOT NULL,
       relation_type TEXT DEFAULT 'related',
       created_at TIMESTAMPTZ DEFAULT NOW()
     )")
  (cauldron.db:execute-sql conn
    "CREATE INDEX IF NOT EXISTS idx_relations_source ON _relations (source_object, source_id)")
  (cauldron.db:execute-sql conn
    "CREATE INDEX IF NOT EXISTS idx_relations_target ON _relations (target_object, target_id)")
  ;; Schema-level relation metadata (Phase 31)
  (cauldron.db:execute-sql conn
    "CREATE TABLE IF NOT EXISTS _custom_relations (
       id SERIAL PRIMARY KEY,
       source_object TEXT NOT NULL,
       target_object TEXT NOT NULL,
       relation_type TEXT NOT NULL,
       foreign_key TEXT NOT NULL,
       label TEXT,
       on_delete TEXT DEFAULT 'nullify',
       system_p BOOLEAN DEFAULT FALSE,
       created_at TIMESTAMPTZ DEFAULT NOW(),
       UNIQUE(source_object, target_object, foreign_key)
     )")
  (cauldron.db:execute-sql conn
    "CREATE INDEX IF NOT EXISTS idx_custom_relations_source ON _custom_relations (source_object)")
  (cauldron.db:execute-sql conn
    "CREATE INDEX IF NOT EXISTS idx_custom_relations_target ON _custom_relations (target_object)")
  ;; Agent conversation storage (Phase 32)
  (cauldron.db:execute-sql conn
    "CREATE TABLE IF NOT EXISTS agent_conversations (
       id SERIAL PRIMARY KEY,
       title TEXT,
       model TEXT,
       agent_name TEXT,
       total_tokens INTEGER DEFAULT 0,
       created_at TIMESTAMPTZ DEFAULT NOW()
     )")
  (cauldron.db:execute-sql conn
    "CREATE INDEX IF NOT EXISTS idx_agent_conversations_created ON agent_conversations (created_at)")
  (cauldron.db:execute-sql conn
    "CREATE TABLE IF NOT EXISTS agent_messages (
       id SERIAL PRIMARY KEY,
       conversation_id INTEGER NOT NULL REFERENCES agent_conversations(id) ON DELETE CASCADE,
       role TEXT NOT NULL,
       content TEXT,
       tool_calls JSONB,
       tool_call_id TEXT,
       tool_name TEXT,
       created_at TIMESTAMPTZ DEFAULT NOW()
     )")
  (cauldron.db:execute-sql conn
    "CREATE INDEX IF NOT EXISTS idx_agent_messages_conversation ON agent_messages (conversation_id)"))
