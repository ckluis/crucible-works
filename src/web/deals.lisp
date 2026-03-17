;;;; web/deals.lisp — Deal CRUD handlers
(in-package :crucible-works)

(defun deals-index (conn)
  "GET /app/:slug/deals — table view of deals."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (company (cauldron.crucible:conn-get-assign conn :current-company))
         (slug (gethash "slug" company))
         (deals (list-records db-conn "deals" :limit 50 :sort "created_at:desc"))
         (content (cauldron.alembic:html
                    (:div :class "page-header"
                      (:h2 "Deals")
                      (:a :href (format nil "/app/~A/deals/new" slug)
                          :class "btn btn-primary"
                          "New Deal"))
                    (:table :class "data-table"
                      (:thead
                        (:tr
                          (:th "Name")
                          (:th "Stage")
                          (:th "Value")
                          (:th "Status")
                          (:th "Created")))
                      (:tbody
                        (if deals
                            (mapcar (lambda (d)
                                      (let ((id (gethash "id" d)))
                                        `(:tr :class "data-row"
                                           (:td (:a :href ,(format nil "/app/~A/deals/~A" slug id)
                                                     ,(or (gethash "name" d) "")))
                                           (:td ,(or (gethash "stage" d) ""))
                                           (:td ,(format nil "~@[~A ~]~@[~A~]"
                                                         (gethash "currency" d)
                                                         (gethash "value" d)))
                                           (:td ,(or (gethash "status" d) ""))
                                           (:td ,(or (gethash "created_at" d) "")))))
                                    deals)
                            (list `(:tr (:td :colspan "5" :class "empty-cell"
                                             "No deals yet.")))))))))
    (cauldron.crucible:conn-put-resp-body conn (app-layout conn "Deals" content))
    conn))

(defun deal-form-html (conn slug &key record action)
  "Render a deal form."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (form-action (or action (format nil "/app/~A/deals" slug)))
         ;; Get pipeline stages for select
         (stages (handler-case
                     (list-records db-conn "pipeline_stages" :limit 100 :sort "position:asc")
                   (error () nil)))
         (stage-options (mapcar (lambda (s)
                                  (cons (gethash "name" s) (gethash "name" s)))
                                (or stages '())))
         ;; Get contacts for select
         (contacts (handler-case
                       (list-records db-conn "contacts" :limit 200)
                     (error () nil)))
         (contact-options
           (cons (cons "" "Select a contact...")
                 (mapcar (lambda (c)
                           (cons (princ-to-string (gethash "id" c))
                                 (format nil "~A ~A"
                                         (or (gethash "first_name" c) "")
                                         (or (gethash "last_name" c) ""))))
                         (or contacts '())))))
    (cauldron.alembic:html
      (:form :action form-action :method "POST"
        (cauldron.alembic:csrf-hidden-field)
        (cauldron.alembic:text-input "name"
          :label "Deal Name" :value (record-field record "name") :required t)
        (cauldron.alembic:text-input "value"
          :label "Value" :type "number"
          :value (record-field record "value"))
        (cauldron.alembic:text-input "currency"
          :label "Currency" :value (record-field record "currency" "USD"))
        (cauldron.alembic:select-input "stage" stage-options
          :label "Pipeline Stage"
          :selected (record-field record "stage"))
        (cauldron.alembic:select-input "contact_id" contact-options
          :label "Contact"
          :selected (record-field record "contact_id"))
        (cauldron.alembic:text-input "expected_close_date"
          :label "Expected Close Date" :type "date"
          :value (record-field record "expected_close_date"))
        (:div :class "form-actions"
          (cauldron.alembic:submit-button :label "Save" :class "btn btn-primary")
          (:a :href (format nil "/app/~A/deals" slug) :class "btn btn-secondary" "Cancel"))))))

(defun deals-new (conn)
  "GET /app/:slug/deals/new — new deal form."
  (let* ((company (cauldron.crucible:conn-get-assign conn :current-company))
         (slug (gethash "slug" company))
         (content (cauldron.alembic:html
                    (:div :class "page-header"
                      (:h2 "New Deal"))
                    (cauldron.alembic:raw (deal-form-html conn slug)))))
    (cauldron.crucible:conn-put-resp-body conn (app-layout conn "New Deal" content))
    conn))

(defun deals-create (conn)
  "POST /app/:slug/deals — create a deal."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (company (cauldron.crucible:conn-get-assign conn :current-company))
         (slug (gethash "slug" company))
         (data (make-hash-table :test 'equal)))
    (dolist (field '("name" "value" "currency" "stage" "contact_id" "expected_close_date" "status"))
      (let ((val (get-body-field conn field)))
        (when (and val (> (length val) 0))
          (setf (gethash field data) val))))
    (let ((deal (create-record db-conn "deals" data)))
      ;; Link to contact if provided
      (let ((contact-id (get-body-field conn "contact_id")))
        (when (and contact-id (> (length contact-id) 0))
          (ignore-errors
            (link-records db-conn
              :source-object "deals"
              :source-id (gethash "id" deal)
              :target-object "contacts"
              :target-id (parse-integer contact-id :junk-allowed t)
              :relation-type "primary_contact"))))
      (cauldron.crucible:put-flash conn :success "Deal created.")
      (redirect conn (format nil "/app/~A/deals/~A" slug (gethash "id" deal))))))

(defun deals-show (conn)
  "GET /app/:slug/deals/:id — deal detail."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (company (cauldron.crucible:conn-get-assign conn :current-company))
         (slug (gethash "slug" company))
         (id (cdr (assoc "id" (cauldron.crucible:conn-params conn) :test #'string=)))
         (deal (get-record db-conn "deals" id)))
    (unless deal
      (return-from deals-show
        (cauldron.crucible:halt-conn conn :status 404 :body "Deal not found")))
    (let* ((links (all-links db-conn :object-name "deals" :record-id id))
           (content (cauldron.alembic:html
                      (:div :class "page-header"
                        (:h2 (or (gethash "name" deal) "Deal"))
                        (:div :class "header-actions"
                          (:a :href (format nil "/app/~A/deals" slug)
                              :class "btn btn-secondary" "Back to Deals")))
                      (:div :class "detail-grid"
                        (:div :class "detail-section"
                          (:h3 "Details")
                          (:dl :class "detail-list"
                            (:dt "Value") (:dd (format nil "~@[~A ~]~@[~A~]"
                                                       (gethash "currency" deal)
                                                       (gethash "value" deal)))
                            (:dt "Stage") (:dd (or (gethash "stage" deal) "—"))
                            (:dt "Status") (:dd (or (gethash "status" deal) "—"))
                            (:dt "Expected Close") (:dd (or (gethash "expected_close_date" deal) "—"))
                            (:dt "Created") (:dd (or (gethash "created_at" deal) "—"))))
                        (when links
                          `(:div :class "detail-section"
                             (:h3 "Related Records")
                             (:ul :class "link-list"
                               ,@(mapcar (lambda (link)
                                           (let ((obj (or (gethash "target_object" link)
                                                          (gethash "source_object" link)))
                                                 (rid (or (gethash "target_id" link)
                                                          (gethash "source_id" link))))
                                             `(:li (:a :href ,(format nil "/app/~A/~A/~A" slug obj rid)
                                                       ,(format nil "~A #~A" obj rid)))))
                                         links))))))))
      (cauldron.crucible:conn-put-resp-body conn (app-layout conn "Deal" content))
      conn)))
