;;;; kb/tables.lisp — Knowledge base table declarations
(in-package :crucible-works)

(cauldron.grimoire:deftable kb-documents
  (:column path :type text :required t :unique t)
  (:column title :type text :required t)
  (:column body :type textarea)
  (:column doc_type :type text :required t)
  (:column metadata :type json)
  (:index doc_type)
  (:index path))
