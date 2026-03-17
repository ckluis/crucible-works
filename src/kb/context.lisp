;;;; kb/context.lisp — LLM context builder
(in-package :crucible-works)

;;; --- Token estimation ---

(defun estimate-tokens (text)
  "Estimate token count from text. ~0.75 tokens per word, ~4 chars per token."
  (if (null text) 0
      (ceiling (length text) 4)))

;;; --- Context assembly ---

(defun build-context (conn &key doc-types (max-tokens 4000))
  "Assemble KB documents into a prompt-ready context string.
DOC-TYPES is a list of doc_type strings to include. If nil, include all.
MAX-TOKENS limits the total estimated tokens."
  (let* ((docs (if doc-types
                   (loop for dt in doc-types
                         append (list-documents conn :doc-type dt))
                   (list-documents conn)))
         (result (make-array 0 :element-type 'character :adjustable t :fill-pointer 0))
         (total-tokens 0))
    (dolist (doc docs)
      (let* ((path (gethash "path" doc))
             (title (gethash "title" doc))
             (body (or (gethash "body" doc) ""))
             (doc-type (gethash "doc_type" doc))
             (section (format nil "~%## ~A (~A)~%Path: ~A~%~%~A~%"
                              title doc-type path body))
             (section-tokens (estimate-tokens section)))
        (when (> (+ total-tokens section-tokens) max-tokens)
          (return))
        (loop for c across section do (vector-push-extend c result))
        (incf total-tokens section-tokens)))
    (coerce result 'string)))

(defun build-agent-prompt (conn agent-name)
  "Build a system prompt for a named agent by loading its direction document
and relevant memory documents."
  (let* ((agent-doc (get-document conn (format nil "/agents/~A" agent-name)))
         (memories (list-documents conn :doc-type "memory"))
         (result (make-array 0 :element-type 'character :adjustable t :fill-pointer 0)))
    ;; Agent direction
    (when agent-doc
      (let ((section (format nil "# Agent: ~A~%~%~A~%"
                             (gethash "title" agent-doc)
                             (or (gethash "body" agent-doc) ""))))
        (loop for c across section do (vector-push-extend c result))))
    ;; Memories
    (when memories
      (let ((header (format nil "~%# Business Context~%~%")))
        (loop for c across header do (vector-push-extend c result)))
      (dolist (mem memories)
        (let ((section (format nil "## ~A~%~A~%~%"
                               (gethash "title" mem)
                               (or (gethash "body" mem) ""))))
          (loop for c across section do (vector-push-extend c result)))))
    (coerce result 'string)))

;;; --- Schema export for LLMs ---

(defun export-schema-json (conn)
  "Export all custom objects and their fields as a JSON-encodable structure.
Returns an alist suitable for cauldron.json:encode."
  (let ((objects (list-custom-objects conn))
        (result nil))
    (dolist (obj objects)
      (let* ((name (gethash "name" obj))
             (fields (list-custom-fields conn name))
             (field-list (mapcar (lambda (f)
                                   (list (cons "name" (gethash "name" f))
                                         (cons "type" (gethash "field_type" f))
                                         (cons "required" (gethash "required_p" f))
                                         (cons "label" (gethash "label" f))))
                                 fields)))
        (push (list (cons "name" name)
                    (cons "label" (gethash "label" obj))
                    (cons "system" (gethash "system_p" obj))
                    (cons "fields" field-list))
              result)))
    (list (cons "objects" (nreverse result)))))
