;;;; web/islands.lisp — Island Scry components for static site hydration
;;;;
;;;; Two structural islands (site-nav, site-footer) for layout hydration.
;;;; Two generic content islands (record-list, record-form) that compose with
;;;; the _custom_objects/_custom_fields metadata system — any object defined in
;;;; admin can be listed or submitted from the public site with zero code.
(in-package :crucible-works)

;;; --- Structural islands (injected by layout) ---

(cauldron.scry:defscry :site-nav
  :mount (lambda (params session socket)
    (declare (ignore session socket))
    (let ((schema (or (gethash "schema" params) "")))
      (list :schema schema :nav-items nil)))
  :render (lambda (assigns)
    (let ((nav-items (getf assigns :nav-items)))
      `(:nav :class "site-nav"
         ,@(mapcar (lambda (item)
                     `(:a :href ,(cdr item) ,(car item)))
                   (or nav-items nil)))))
  :handle-info (lambda (info assigns)
    (declare (ignore info))
    assigns))

(cauldron.scry:defscry :site-footer
  :mount (lambda (params session socket)
    (declare (ignore session socket))
    (let ((schema (or (gethash "schema" params) "")))
      (list :schema schema :footer-text "Powered by Crucible Works")))
  :render (lambda (assigns)
    `(:p ,(getf assigns :footer-text)))
  :handle-info (lambda (info assigns)
    (declare (ignore info))
    assigns))

;;; --- Generic content islands ---
;;;
;;; These two components replace all purpose-specific islands (blog-roll,
;;; contact-form, product-catalog, booking-widget) with metadata-driven
;;; rendering. Define an object in admin → embed on public site via markdown:
;;;
;;;   :::island record-list {"object":"posts","layout":"cards","limit":10}
;;;   :::
;;;   :::island record-form {"object":"inquiries","success_message":"Thanks!"}
;;;   :::

(defun field-type-to-input-type (field-type)
  "Map a custom field type to an HTML input type."
  (cond
    ((string-equal field-type "email") "email")
    ((string-equal field-type "url") "url")
    ((string-equal field-type "phone") "tel")
    ((string-equal field-type "number") "number")
    ((string-equal field-type "integer") "number")
    ((string-equal field-type "money") "number")
    ((string-equal field-type "date") "date")
    ((string-equal field-type "datetime") "datetime-local")
    ((string-equal field-type "boolean") "checkbox")
    (t "text")))

(defun render-record-card (record fields layout)
  "Render a single record as a card/row using field metadata."
  (let* ((first-field (first fields))
         (primary-name (if first-field (gethash "name" first-field) "name"))
         (primary-label (if first-field
                            (or (gethash primary-name record)
                                (gethash "title" record)
                                (gethash "name" record)
                                "—")
                            "—"))
         (id (gethash "id" record)))
    (if (string-equal layout "table")
        ;; Table row
        `(:tr
           ,@(mapcar (lambda (f)
                       `(:td ,(or (princ-to-string
                                    (gethash (gethash "name" f) record))
                                  "—")))
                     (subseq fields 0 (min (length fields) 5))))
        ;; Card (default)
        `(:div :class "record-card"
           (:strong ,(princ-to-string primary-label))
           ,@(mapcar (lambda (f)
                       (let ((val (gethash (gethash "name" f) record)))
                         (when val
                           `(:span :class "record-field"
                              (:span :class "field-label" ,(gethash "label" f))
                              " "
                              ,(princ-to-string val)))))
                     (rest (subseq fields 0 (min (length fields) 4))))))))

(cauldron.scry:defscry :record-list
  :mount (lambda (params session socket)
    (declare (ignore session socket))
    (let ((schema (or (gethash "schema" params) ""))
          (object-name (or (gethash "object" params) ""))
          (limit (or (gethash "limit" params) 20))
          (layout (or (gethash "layout" params) "cards"))
          (sort-field (gethash "sort" params))
          (parent-object (gethash "parent_object" params))
          (parent-id (gethash "parent_id" params)))
      (list :schema schema :object-name object-name
            :limit limit :layout layout :sort-field sort-field
            :parent-object parent-object :parent-id parent-id
            :records nil :fields nil :query "")))
  :render (lambda (assigns)
    (let ((records (getf assigns :records))
          (fields (getf assigns :fields))
          (layout (or (getf assigns :layout) "cards"))
          (object-name (getf assigns :object-name)))
      `(:div :class ,(format nil "record-list layout-~A" layout)
         (:div :class "list-controls"
           (:input :type "text" :class "form-control"
                   :placeholder ,(format nil "Search ~A..." object-name)
                   :scry-change "search" :scry-debounce "300"))
         ,(if (string-equal layout "table")
              ;; Table layout
              `(:table :class "data-table"
                 (:thead (:tr
                   ,@(mapcar (lambda (f)
                               `(:th ,(gethash "label" f)))
                             (subseq (or fields nil) 0
                                     (min (length (or fields nil)) 5)))))
                 (:tbody
                   ,@(if records
                         (mapcar (lambda (r)
                                   (render-record-card r fields layout))
                                 records)
                         (list `(:tr (:td :colspan "5" "No records found."))))))
              ;; Cards/list layout
              `(:div :class "record-cards"
                 ,@(if records
                       (mapcar (lambda (r)
                                 (render-record-card r fields layout))
                               records)
                       (list `(:p :class "text-muted"
                                ,(format nil "No ~A yet." object-name)))))))))
  :handle-event (lambda (event assigns)
    (cond
      ((string= event "search")
       (let ((query (or (gethash "value" (getf assigns :payload)) "")))
         (list :schema (getf assigns :schema)
               :object-name (getf assigns :object-name)
               :limit (getf assigns :limit)
               :layout (getf assigns :layout)
               :sort-field (getf assigns :sort-field)
               :parent-object (getf assigns :parent-object)
               :parent-id (getf assigns :parent-id)
               :records (getf assigns :records)
               :fields (getf assigns :fields)
               :query query)))
      (t assigns)))
  :handle-info (lambda (info assigns)
    (declare (ignore info))
    assigns))

;;; --- Subscribe form island (Phase 33E) ---
;;; Embeddable in static pages via: :::island subscribe-form {"slug":"acme"}

(cauldron.scry:defscry :subscribe-form
  :mount (lambda (params session socket)
    (declare (ignore session socket))
    (let ((slug (or (gethash "slug" params) ""))
          (heading (or (gethash "heading" params) "Subscribe to our newsletter"))
          (button-text (or (gethash "button_text" params) "Subscribe")))
      (list :slug slug :heading heading :button-text button-text :submitted nil)))
  :render (lambda (assigns)
    (let ((slug (getf assigns :slug))
          (heading (getf assigns :heading))
          (button-text (getf assigns :button-text))
          (submitted (getf assigns :submitted)))
      (if submitted
          '(:div :class "subscribe-success"
             (:p "Thanks for subscribing! Check your inbox."))
          `(:div :class "subscribe-form"
             (:h3 ,heading)
             (:form :method "POST" :action ,(format nil "/site/~A/subscribe" slug)
               (:div :class "form-group"
                 (:input :type "text" :name "name" :class "form-control"
                         :placeholder "Your name"))
               (:div :class "form-group"
                 (:input :type "email" :name "email" :class "form-control"
                         :placeholder "you@example.com" :required "required"))
               (:button :type "submit" :class "btn btn-primary" ,button-text))))))
  :handle-event (lambda (event assigns)
    (cond
      ((string= event "submit")
       (list :slug (getf assigns :slug)
             :heading (getf assigns :heading)
             :button-text (getf assigns :button-text)
             :submitted t))
      (t assigns)))
  :handle-info (lambda (info assigns)
    (declare (ignore info))
    assigns))

(cauldron.scry:defscry :record-form
  :mount (lambda (params session socket)
    (declare (ignore session socket))
    (let ((schema (or (gethash "schema" params) ""))
          (object-name (or (gethash "object" params) ""))
          (success-message (or (gethash "success_message" params)
                               "Thank you! Your submission has been received.")))
      (list :schema schema :object-name object-name
            :success-message success-message
            :fields nil :relations nil :fk-options nil
            :submitted nil :error nil)))
  :render (lambda (assigns)
    (let ((fields (getf assigns :fields))
          (submitted (getf assigns :submitted))
          (error-msg (getf assigns :error))
          (relations (getf assigns :relations))
          (fk-options (getf assigns :fk-options))
          (success-message (or (getf assigns :success-message) "Submitted!")))
      (if submitted
          `(:div :class "form-success"
             (:p ,success-message))
          `(:form :class "island-form" :scry-submit "submit"
             ,(when error-msg
                `(:div :class "flash flash-error" ,error-msg))
             ,@(if fields
                   ;; Dynamic form from field metadata
                   (mapcar (lambda (f)
                             (let* ((name (gethash "name" f))
                                    (label (gethash "label" f))
                                    (field-type (or (gethash "field_type" f) "text"))
                                    (required (gethash "required_p" f))
                                    ;; Check if this is a FK field
                                    (fk-rel (find name (or relations nil)
                                                  :key (lambda (r) (gethash "foreign_key" r))
                                                  :test #'string=)))
                               `(:div :class "form-group"
                                  (:label ,(or (when fk-rel (gethash "label" fk-rel)) label))
                                  ,(cond
                                     ;; FK dropdown
                                     (fk-rel
                                      (let ((target (gethash "target_object" fk-rel))
                                            (opts (when fk-options
                                                    (cdr (assoc (gethash "target_object" fk-rel)
                                                                fk-options :test #'string=)))))
                                        `(:select :name ,name :class "form-control"
                                                  ,@(when required '(:required "required"))
                                           (:option :value "" ,(format nil "— Select ~A —"
                                                                       (string-capitalize target)))
                                           ,@(mapcar (lambda (opt)
                                                       `(:option :value ,(format nil "~A" (car opt))
                                                                 ,(cdr opt)))
                                                     (or opts nil)))))
                                     ((string-equal field-type "textarea")
                                      `(:textarea :name ,name :class "form-control"
                                                  :placeholder ,label
                                                  ,@(when required '(:required "required"))))
                                     ((string-equal field-type "boolean")
                                      `(:label :class "checkbox-label"
                                         (:input :type "checkbox" :name ,name :value "true")
                                         ,(format nil " ~A" label)))
                                     ((string-equal field-type "enum")
                                      (let ((options (gethash "options" f)))
                                        `(:select :name ,name :class "form-control"
                                           (:option :value "" ,(format nil "Select ~A..." label))
                                           ,@(when (and options (stringp options))
                                               (mapcar (lambda (opt)
                                                         `(:option :value ,opt ,opt))
                                                       (crucible-works::split-lines
                                                         (substitute #\Newline #\, options)))))))
                                     (t
                                      `(:input :type ,(field-type-to-input-type field-type)
                                               :name ,name :class "form-control"
                                               :placeholder ,label
                                               ,@(when required '(:required "required"))))))))
                           fields)
                   ;; Fallback: generic name/email/message form
                   (list '(:div :class "form-group"
                            (:label "Name")
                            (:input :type "text" :name "name" :class "form-control"
                                    :placeholder "Your name"))
                         '(:div :class "form-group"
                            (:label "Email")
                            (:input :type "email" :name "email" :class "form-control"
                                    :placeholder "Your email"))
                         '(:div :class "form-group"
                            (:label "Message")
                            (:textarea :name "message" :class "form-control"
                                       :placeholder "Your message"))))
             (:div :class "form-actions"
               (:button :type "submit" :class "btn btn-primary" "Submit"))))))
  :handle-event (lambda (event assigns)
    (cond
      ((string= event "submit")
       (list :schema (getf assigns :schema)
             :object-name (getf assigns :object-name)
             :success-message (getf assigns :success-message)
             :fields (getf assigns :fields)
             :submitted t :error nil))
      (t assigns)))
  :handle-info (lambda (info assigns)
    (declare (ignore info))
    assigns))
