;;;; web/kb.lisp — Knowledge base web UI
(in-package :crucible-works)

(defun kb-index (conn)
  "GET /app/:slug/kb — Document tree browser."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (company (cauldron.crucible:conn-get-assign conn :current-company))
         (slug (gethash "slug" company))
         (doc-type (cdr (assoc "type" (cauldron.crucible:conn-query-params conn) :test #'string=)))
         (docs (list-documents db-conn :doc-type doc-type))
         (content
           (cauldron.alembic:html
             (:div :class "page-header"
               (:h2 "Knowledge Base")
               (:a :href (format nil "/app/~A/kb/new" slug)
                   :class "btn btn-primary" "New Document"))
             ;; Type filter
             (:div :class "kb-filters"
               (:a :href (format nil "/app/~A/kb" slug) :class "btn btn-secondary btn-sm" "All")
               (:a :href (format nil "/app/~A/kb?type=memory" slug) :class "btn btn-secondary btn-sm" "Memories")
               (:a :href (format nil "/app/~A/kb?type=prompt" slug) :class "btn btn-secondary btn-sm" "Prompts")
               (:a :href (format nil "/app/~A/kb?type=agent-direction" slug) :class "btn btn-secondary btn-sm" "Agents")
               (:a :href (format nil "/app/~A/kb?type=reference" slug) :class "btn btn-secondary btn-sm" "References")
               (:a :href (format nil "/app/~A/kb?type=guide" slug) :class "btn btn-secondary btn-sm" "Guides"))
             ;; Document list
             (:table :class "data-table"
               (:thead
                 (:tr (:th "Path") (:th "Title") (:th "Type") (:th "Updated")))
               (:tbody
                 (if docs
                     (cauldron.alembic:for-each (doc docs)
                       (let ((path (gethash "path" doc))
                             (title (gethash "title" doc))
                             (dtype (gethash "doc_type" doc))
                             (updated (gethash "updated_at" doc)))
                         `(:tr
                            (:td (:a :href ,(format nil "/app/~A/kb/view?path=~A" slug path) ,path))
                            (:td ,title)
                            (:td ,dtype)
                            (:td ,(if updated (format nil "~A" updated) "—")))))
                     '((:tr (:td :colspan "4" "No documents yet. Create one to get started.")))))))))
    (cauldron.crucible:conn-put-resp-body conn (app-layout conn "Knowledge Base" content))
    conn))

(defun kb-new (conn)
  "GET /app/:slug/kb/new — Create document form."
  (let* ((company (cauldron.crucible:conn-get-assign conn :current-company))
         (slug (gethash "slug" company))
         (content
           (cauldron.alembic:html
             (:div :class "page-header"
               (:h2 "New Document"))
             (:form :method "POST" :action (format nil "/app/~A/kb" slug) :class "record-form"
               (:div :class "form-group"
                 (:label :for "path" "Path")
                 (:input :type "text" :name "path" :id "path" :class "form-control"
                         :required "required" :placeholder "/prompts/customer-support"))
               (:div :class "form-group"
                 (:label :for "title" "Title")
                 (:input :type "text" :name "title" :id "title" :class "form-control"
                         :required "required"))
               (:div :class "form-group"
                 (:label :for "doc_type" "Type")
                 (:select :name "doc_type" :id "doc_type" :class "form-control"
                   (:option :value "memory" "Memory")
                   (:option :value "prompt" "Prompt")
                   (:option :value "agent-direction" "Agent Direction")
                   (:option :value "reference" "Reference")
                   (:option :value "guide" "Guide")))
               (:div :class "form-group"
                 (:label :for "body" "Body (Markdown)")
                 (:textarea :name "body" :id "body" :rows "15" :class "form-control"))
               (:div :class "form-actions"
                 (:button :type "submit" :class "btn btn-primary" "Save")
                 (:a :href (format nil "/app/~A/kb" slug) :class "btn btn-secondary" "Cancel"))))))
    (cauldron.crucible:conn-put-resp-body conn (app-layout conn "New Document" content))
    conn))

(defun kb-create (conn)
  "POST /app/:slug/kb — Create/update a document."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (company (cauldron.crucible:conn-get-assign conn :current-company))
         (slug (gethash "slug" company))
         (path (get-body-field conn "path"))
         (title (get-body-field conn "title"))
         (body (get-body-field conn "body"))
         (doc-type (get-body-field conn "doc_type")))
    (store-document db-conn path title body doc-type)
    (let ((conn (cauldron.crucible:put-flash conn :success "Document saved")))
      (redirect conn (format nil "/app/~A/kb" slug)))))

(defun kb-view (conn)
  "GET /app/:slug/kb/view?path=... — View rendered document."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (company (cauldron.crucible:conn-get-assign conn :current-company))
         (slug (gethash "slug" company))
         (path (cdr (assoc "path" (cauldron.crucible:conn-query-params conn) :test #'string=)))
         (doc (when path (get-document db-conn path))))
    (unless doc
      (cauldron.crucible:conn-put-status conn 404)
      (cauldron.crucible:conn-put-resp-body conn (app-layout conn "Not Found"
        (cauldron.alembic:html (:p "Document not found."))))
      (return-from kb-view conn))
    (let* ((title (gethash "title" doc))
           (body (gethash "body" doc))
           (doc-type (gethash "doc_type" doc))
           (content
             (cauldron.alembic:html
               (:div :class "page-header"
                 (:h2 title)
                 (:span :class "badge" doc-type)
                 (:a :href (format nil "/app/~A/kb/edit?path=~A" slug path)
                     :class "btn btn-secondary" "Edit")
                 (:form :method "POST"
                        :action (format nil "/app/~A/kb/delete" slug)
                        :style "display:inline"
                   (:input :type "hidden" :name "path" :value path)
                   (:button :type "submit" :class "btn btn-danger btn-sm"
                            :onclick "return confirm('Delete this document?')"
                            "Delete")))
               (:div :class "kb-content"
                 (cauldron.alembic:raw (render-markdown body))))))
      (cauldron.crucible:conn-put-resp-body conn (app-layout conn title content))
      conn)))

(defun kb-edit (conn)
  "GET /app/:slug/kb/edit?path=... — Edit document form."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (company (cauldron.crucible:conn-get-assign conn :current-company))
         (slug (gethash "slug" company))
         (path (cdr (assoc "path" (cauldron.crucible:conn-query-params conn) :test #'string=)))
         (doc (when path (get-document db-conn path))))
    (unless doc
      (cauldron.crucible:conn-put-status conn 404)
      (cauldron.crucible:conn-put-resp-body conn (app-layout conn "Not Found"
        (cauldron.alembic:html (:p "Document not found."))))
      (return-from kb-edit conn))
    (let* ((content
             (cauldron.alembic:html
               (:div :class "page-header"
                 (:h2 (format nil "Edit: ~A" (gethash "title" doc))))
               (:form :method "POST" :action (format nil "/app/~A/kb" slug) :class "record-form"
                 (:div :class "form-group"
                   (:label :for "path" "Path")
                   (:input :type "text" :name "path" :id "path" :class "form-control"
                           :value (gethash "path" doc) :readonly "readonly"))
                 (:div :class "form-group"
                   (:label :for "title" "Title")
                   (:input :type "text" :name "title" :id "title" :class "form-control"
                           :value (gethash "title" doc)))
                 (:div :class "form-group"
                   (:label :for "doc_type" "Type")
                   (:input :type "text" :name "doc_type" :class "form-control"
                           :value (gethash "doc_type" doc) :readonly "readonly"))
                 (:div :class "form-group"
                   (:label :for "body" "Body (Markdown)")
                   (:textarea :name "body" :id "body" :rows "15" :class "form-control"
                              (or (gethash "body" doc) "")))
                 (:div :class "form-actions"
                   (:button :type "submit" :class "btn btn-primary" "Save")
                   (:a :href (format nil "/app/~A/kb/view?path=~A" slug path)
                       :class "btn btn-secondary" "Cancel"))))))
      (cauldron.crucible:conn-put-resp-body conn (app-layout conn "Edit Document" content))
      conn)))

(defun kb-delete (conn)
  "POST /app/:slug/kb/delete — Delete a document."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (company (cauldron.crucible:conn-get-assign conn :current-company))
         (slug (gethash "slug" company))
         (path (get-body-field conn "path")))
    (when path (delete-document db-conn path))
    (let ((conn (cauldron.crucible:put-flash conn :success "Document deleted")))
      (redirect conn (format nil "/app/~A/kb" slug)))))
