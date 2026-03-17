;;;; platform/company.lisp — Company CRUD operations
(in-package :crucible-works)

(defun slugify (name)
  "Convert NAME to a URL-safe slug.
Downcases, replaces non-alphanumeric with hyphens, strips leading/trailing/consecutive hyphens."
  (let* ((downcased (string-downcase name))
         (len (length downcased))
         (chars '())
         (prev-hyphen t))  ; start true to skip leading hyphens
    (dotimes (i len)
      (let ((ch (char downcased i)))
        (cond
          ((or (alphanumericp ch))
           (push ch chars)
           (setf prev-hyphen nil))
          ((not prev-hyphen)
           (push #\- chars)
           (setf prev-hyphen t)))))
    ;; Strip trailing hyphen
    (when (and chars (char= (first chars) #\-))
      (pop chars))
    (coerce (nreverse chars) 'string)))

(defun slug-to-schema-name (slug)
  "Derive a PostgreSQL schema name from a slug.
Replaces hyphens with underscores and prepends 'company_'."
  (concatenate 'string "company_"
               (substitute #\_ #\- slug)))

(defun create-company (conn &key name (business-type "crm") slug templates)
  "Create a company. Auto-generates slug and schema_name.
If TEMPLATES is provided (list of template name strings), encodes as JSON and sets
business_type to the first template. Otherwise, uses business-type and sets templates
to a single-element list. Returns company hash-table."
  (unless name
    (error "create-company requires :name"))
  (let* ((final-slug (or slug (slugify name)))
         (schema-name (slug-to-schema-name final-slug))
         (final-templates (or templates (list business-type)))
         (final-business-type (if templates (first templates) business-type))
         (templates-json (cauldron.json:encode final-templates)))
    (first
     (cauldron.db:query conn
       "INSERT INTO companies (name, slug, schema_name, business_type, templates) VALUES ($1, $2, $3, $4, $5::jsonb) RETURNING *"
       name final-slug schema-name final-business-type templates-json))))

(defun add-template-to-company (conn company-id template-name)
  "Add a template to a company's templates JSONB array. Returns updated company."
  (let* ((company (find-company-by-id conn company-id))
         (current-json (gethash "templates" company))
         (current (if (and current-json (stringp current-json))
                      (cauldron.json:decode current-json)
                      (or current-json '())))
         (updated (if (member template-name current :test #'string=)
                      current
                      (append current (list template-name))))
         (updated-json (cauldron.json:encode updated)))
    (first
     (cauldron.db:query conn
       "UPDATE companies SET templates = $1::jsonb WHERE id = $2 RETURNING *"
       updated-json company-id))))

(defun list-company-templates (conn company-id)
  "Return the list of template name strings for a company."
  (let* ((company (find-company-by-id conn company-id))
         (templates-raw (gethash "templates" company)))
    (cond
      ((and templates-raw (stringp templates-raw))
       (cauldron.json:decode templates-raw))
      ((listp templates-raw) templates-raw)
      (t nil))))

(defun find-company-by-slug (conn slug)
  "Find a company by slug. Returns hash-table or NIL."
  (first
   (cauldron.db:query conn
     "SELECT * FROM companies WHERE slug = $1"
     slug)))

(defun find-company-by-id (conn id)
  "Find a company by ID. Returns hash-table or NIL."
  (first
   (cauldron.db:query conn
     "SELECT * FROM companies WHERE id = $1"
     id)))

(defun list-companies (conn &key (limit 50) (offset 0))
  "List companies with pagination. Returns list of hash-tables."
  (cauldron.db:query conn
    "SELECT * FROM companies ORDER BY id LIMIT $1 OFFSET $2"
    limit offset))
