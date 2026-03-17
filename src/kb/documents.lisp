;;;; kb/documents.lisp — Knowledge base document CRUD
(in-package :crucible-works)

;;; --- Document types ---
;;; memory, prompt, agent-direction, reference, guide

(defun store-document (conn path title body doc-type &optional metadata)
  "Store or update a KB document. Uses upsert on path."
  (let ((meta-json (when metadata (cauldron.json:encode metadata))))
    (first (cauldron.db:query conn
      "INSERT INTO kb_documents (path, title, body, doc_type, metadata)
       VALUES ($1, $2, $3, $4, $5)
       ON CONFLICT (path) DO UPDATE SET
         title = EXCLUDED.title,
         body = EXCLUDED.body,
         doc_type = EXCLUDED.doc_type,
         metadata = EXCLUDED.metadata,
         updated_at = NOW()
       RETURNING *"
      path title body doc-type meta-json))))

(defun get-document (conn path)
  "Get a KB document by path."
  (first (cauldron.db:query conn
    "SELECT * FROM kb_documents WHERE path = $1" path)))

(defun list-documents (conn &key doc-type prefix (limit 100) (offset 0))
  "List KB documents, optionally filtered by doc_type or path prefix."
  (cond
    ((and doc-type prefix)
     (cauldron.db:query conn
       "SELECT * FROM kb_documents WHERE doc_type = $1 AND path LIKE $2 ORDER BY path LIMIT $3 OFFSET $4"
       doc-type (concatenate 'string prefix "%") limit offset))
    (doc-type
     (cauldron.db:query conn
       "SELECT * FROM kb_documents WHERE doc_type = $1 ORDER BY path LIMIT $2 OFFSET $3"
       doc-type limit offset))
    (prefix
     (cauldron.db:query conn
       "SELECT * FROM kb_documents WHERE path LIKE $1 ORDER BY path LIMIT $2 OFFSET $3"
       (concatenate 'string prefix "%") limit offset))
    (t
     (cauldron.db:query conn
       "SELECT * FROM kb_documents ORDER BY path LIMIT $1 OFFSET $2"
       limit offset))))

(defun delete-document (conn path)
  "Delete a KB document by path."
  (cauldron.db:execute-sql conn
    "DELETE FROM kb_documents WHERE path = $1" path))

(defun search-documents (conn query)
  "Search KB documents by title and body (simple ILIKE search).
For full-text search, add tsvector column and use to_tsquery."
  (let ((pattern (concatenate 'string "%" query "%")))
    (cauldron.db:query conn
      "SELECT * FROM kb_documents WHERE title ILIKE $1 OR body ILIKE $1 ORDER BY updated_at DESC LIMIT 50"
      pattern)))
