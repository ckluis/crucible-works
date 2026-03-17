;;;; custom-objects/ddl.lisp — DDL generation for custom objects
(in-package :crucible-works)

(defun generate-create-table-ddl (object-name fields)
  "Generate CREATE TABLE DDL for a custom object.
FIELDS is a list of plists with :name, :field-type, :required-p, :default-value."
  (with-output-to-string (s)
    (format s "CREATE TABLE ~A (~%" (substitute #\_ #\- (string-downcase object-name)))
    (format s "  id SERIAL PRIMARY KEY")
    (dolist (field fields)
      (let ((col-name (substitute #\_ #\- (string-downcase (getf field :name))))
            (pg-type (field-type-to-pg (getf field :field-type "text")))
            (required (getf field :required-p))
            (default (getf field :default-value)))
        (format s ",~%  ~A ~A" col-name pg-type)
        (when required (format s " NOT NULL"))
        (when default (format s " DEFAULT '~A'" default))))
    (format s ",~%  created_at TIMESTAMPTZ DEFAULT NOW()")
    (format s ",~%  updated_at TIMESTAMPTZ DEFAULT NOW()")
    (format s "~%)")))

(defun generate-add-column-ddl (table-name column-name field-type &key default-value)
  "Generate ALTER TABLE ADD COLUMN DDL."
  (format nil "ALTER TABLE ~A ADD COLUMN ~A ~A~A"
          table-name
          (substitute #\_ #\- (string-downcase column-name))
          (field-type-to-pg field-type)
          (if default-value
              (format nil " DEFAULT '~A'" default-value)
              "")))
