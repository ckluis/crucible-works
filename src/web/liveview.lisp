;;;; web/liveview.lisp — LiveView components for Crucible Works
(in-package :crucible-works)

;;; --- Contact search (live filtering) ---

(cauldron.scry:defscry :contact-search
  :mount (lambda (params session socket)
    (declare (ignore session socket))
    (let* ((slug (or (gethash "slug" params) ""))
           (query ""))
      (list :slug slug :query query :results nil)))
  :render (lambda (assigns)
    (let ((query (getf assigns :query))
          (results (getf assigns :results))
          (slug (getf assigns :slug)))
      `(:div :class "live-search"
         (:form :class "search-form" :scry-submit "search"
           (:input :type "text" :name "q" :class "form-control"
                   :placeholder "Search contacts..."
                   :value ,query
                   :scry-change "search" :scry-debounce "300")
           (:button :type "submit" :class "btn btn-primary btn-sm" "Search"))
         (:div :class "search-results"
           ,(if results
                `(:table :class "data-table"
                   (:thead (:tr (:th "Name") (:th "Email") (:th "Phone")))
                   (:tbody
                     ,@(mapcar (lambda (r)
                                 (let ((id (gethash "id" r)))
                                   `(:tr
                                      (:td (:a :href ,(format nil "/app/~A/contacts/~A" slug id)
                                                ,(format nil "~A ~A"
                                                         (or (gethash "first_name" r) "")
                                                         (or (gethash "last_name" r) ""))))
                                      (:td ,(or (gethash "email" r) "—"))
                                      (:td ,(or (gethash "phone" r) "—")))))
                               results)))
                '(:p :class "text-muted" "Type to search contacts..."))))))
  :handle-event (lambda (event assigns)
    (cond
      ((string= event "search")
       (let* ((query (or (gethash "q" (getf assigns :payload))
                         (gethash "value" (getf assigns :payload))
                         ""))
              (slug (getf assigns :slug)))
         (list :slug slug :query query :results (getf assigns :results))))
      (t assigns))))

;;; --- Dashboard stats (live counters) ---

(cauldron.scry:defscry :dashboard-stats
  :mount (lambda (params session socket)
    (declare (ignore session socket))
    (let ((slug (or (gethash "slug" params) "")))
      (list :slug slug
            :contact-count 0
            :deal-count 0
            :total-value 0
            :activity-count 0)))
  :render (lambda (assigns)
    `(:div :class "stats-grid"
       (:div :class "stat-card"
         (:span :class "stat-number" ,(format nil "~A" (getf assigns :contact-count)))
         (:span :class "stat-label" "Contacts"))
       (:div :class "stat-card"
         (:span :class "stat-number" ,(format nil "~A" (getf assigns :deal-count)))
         (:span :class "stat-label" "Deals"))
       (:div :class "stat-card"
         (:span :class "stat-number" ,(format nil "$~:D" (getf assigns :total-value)))
         (:span :class "stat-label" "Pipeline Value"))
       (:div :class "stat-card"
         (:span :class "stat-number" ,(format nil "~A" (getf assigns :activity-count)))
         (:span :class "stat-label" "Activities"))))
  :handle-info (lambda (info assigns)
    (let ((action (gethash "action" info))
          (object-type (gethash "object_type" info)))
      (cond
        ((string= object-type "contacts")
         (let ((delta (if (string= action "created") 1 (if (string= action "deleted") -1 0))))
           (list :slug (getf assigns :slug)
                 :contact-count (+ (getf assigns :contact-count) delta)
                 :deal-count (getf assigns :deal-count)
                 :total-value (getf assigns :total-value)
                 :activity-count (getf assigns :activity-count))))
        ((string= object-type "deals")
         (let ((delta (if (string= action "created") 1 (if (string= action "deleted") -1 0))))
           (list :slug (getf assigns :slug)
                 :contact-count (getf assigns :contact-count)
                 :deal-count (+ (getf assigns :deal-count) delta)
                 :total-value (getf assigns :total-value)
                 :activity-count (getf assigns :activity-count))))
        ((string= object-type "activities")
         (let ((delta (if (string= action "created") 1 0)))
           (list :slug (getf assigns :slug)
                 :contact-count (getf assigns :contact-count)
                 :deal-count (getf assigns :deal-count)
                 :total-value (getf assigns :total-value)
                 :activity-count (+ (getf assigns :activity-count) delta))))
        (t assigns)))))

;;; --- Activity feed (real-time updates) ---

(cauldron.scry:defscry :activity-feed
  :mount (lambda (params session socket)
    (declare (ignore session socket))
    (let ((slug (or (gethash "slug" params) "")))
      (list :slug slug :activities nil :max-items 20)))
  :render (lambda (assigns)
    (let ((activities (getf assigns :activities)))
      `(:div :class "live-activity-feed"
         (:h3 "Recent Activity")
         ,(if activities
              `(:ul :class "activity-list"
                 ,@(mapcar (lambda (a)
                             `(:li :class "activity-item"
                                (:span :class "activity-type"
                                  ,(or (gethash "activity_type" a) "note"))
                                (:span :class "activity-body"
                                  ,(or (gethash "body" a) ""))
                                (:span :class "activity-time"
                                  ,(or (gethash "created_at" a) ""))))
                           activities))
              '(:p :class "text-muted" "No recent activity.")))))
  :handle-info (lambda (info assigns)
    (let* ((action (gethash "action" info))
           (object-type (gethash "object_type" info)))
      (if (and (string= action "created") (string= object-type "activities"))
          (let* ((record (gethash "record" info))
                 (current (getf assigns :activities))
                 (max-items (getf assigns :max-items))
                 (updated (if record
                              (subseq (cons record current) 0
                                      (min (1+ (length current)) max-items))
                              current)))
            (list :slug (getf assigns :slug)
                  :activities updated
                  :max-items max-items))
          assigns))))

;;; --- Deal pipeline board (kanban columns) ---

(cauldron.scry:defscry :deal-pipeline
  :mount (lambda (params session socket)
    (declare (ignore session socket))
    (let ((slug (or (gethash "slug" params) "")))
      (list :slug slug :stages nil :deals-by-stage nil)))
  :render (lambda (assigns)
    (let ((stages (getf assigns :stages))
          (deals-by-stage (getf assigns :deals-by-stage)))
      `(:div :class "pipeline-board"
         ,@(mapcar (lambda (stage)
                     (let* ((stage-name (gethash "name" stage))
                            (stage-id (format nil "~A" (gethash "id" stage)))
                            (deals (cdr (assoc stage-id deals-by-stage :test #'string=))))
                       `(:div :class "pipeline-column"
                          (:h4 :class "column-header" ,stage-name
                            (:span :class "deal-count" ,(format nil "(~D)" (length deals))))
                          (:div :class "deal-cards"
                            ,@(mapcar (lambda (deal)
                                        `(:div :class "deal-card"
                                               :scry-click "view-deal"
                                               :scry-value ,(format nil "~A" (gethash "id" deal))
                                           (:strong ,(or (gethash "name" deal) "Untitled"))
                                           (:span :class "deal-value"
                                             ,(format nil "$~:D" (or (gethash "value" deal) 0)))))
                                      (or deals nil))))))
                   (or stages nil)))))
  :handle-event (lambda (event assigns)
    (cond
      ((string= event "view-deal")
       (let ((deal-id (gethash "value" (getf assigns :payload)))
             (slug (getf assigns :slug)))
         (list :slug slug :stages (getf assigns :stages)
               :deals-by-stage (getf assigns :deals-by-stage)
               :selected-deal deal-id)))
      (t assigns)))
  :handle-info (lambda (info assigns)
    (declare (ignore info))
    assigns))

;;; --- PubSub wiring ---

(defun publish-crud-event (slug object-type action &optional record)
  "Publish a CRUD event to the Ether PubSub system.
Topic format: company:SLUG:OBJECT-TYPE:ACTION"
  (let ((topic (format nil "company:~A:~A:~A" slug object-type action))
        (payload (make-hash-table :test 'equal)))
    (setf (gethash "action" payload) action)
    (setf (gethash "object_type" payload) object-type)
    (setf (gethash "slug" payload) slug)
    (when record (setf (gethash "record" payload) record))
    (handler-case
        (cauldron.ether:broadcast cauldron.ether:*pubsub* topic payload)
      (error () nil))))

;;; --- LiveView CSS additions ---

(defun liveview-css ()
  "Additional CSS for LiveView components."
  "
/* Live Search */
.live-search .search-form { display: flex; gap: 8px; margin-bottom: 16px; }
.live-search .search-form input { flex: 1; }

/* Stats Grid */
.stats-grid { display: grid; grid-template-columns: repeat(4, 1fr); gap: 16px; margin-bottom: 24px; }
.stat-card {
  background: #0f0f1a; border: 1px solid #1a1a2e; border-radius: 4px;
  padding: 20px; text-align: center;
}
.stat-number { display: block; font-size: 2rem; font-weight: 700; color: #c4841d; }
.stat-label { font-size: 0.75rem; text-transform: uppercase; letter-spacing: 0.1em; color: #706d66; }
@media(max-width:640px) { .stats-grid { grid-template-columns: repeat(2, 1fr); } }

/* Activity Feed */
.live-activity-feed .activity-list { list-style: none; padding: 0; }
.activity-item {
  display: flex; gap: 12px; padding: 8px 0;
  border-bottom: 1px solid #1a1a2e; font-size: 0.9rem;
}
.activity-type {
  background: #1a1a2e; padding: 2px 8px; border-radius: 3px;
  font-size: 0.75rem; color: #c4841d; flex-shrink: 0;
}
.activity-body { flex: 1; color: #b0ada6; }
.activity-time { color: #706d66; font-size: 0.8rem; flex-shrink: 0; }

/* Pipeline Board */
.pipeline-board { display: flex; gap: 16px; overflow-x: auto; padding-bottom: 16px; }
.pipeline-column {
  min-width: 240px; flex: 1;
  background: #0f0f1a; border: 1px solid #1a1a2e; border-radius: 4px;
  padding: 16px;
}
.column-header {
  font-size: 0.95rem; color: #e8e6e0; margin-bottom: 12px;
  padding-bottom: 8px; border-bottom: 1px solid #1a1a2e;
}
.deal-count { color: #706d66; font-weight: 400; margin-left: 4px; }
.deal-cards { display: flex; flex-direction: column; gap: 8px; }
.deal-card {
  background: #0a0a0f; border: 1px solid #1a1a2e; border-radius: 4px;
  padding: 12px; cursor: pointer; transition: border-color 0.15s;
}
.deal-card:hover { border-color: #c4841d; }
.deal-card strong { display: block; font-size: 0.9rem; color: #e8e6e0; margin-bottom: 4px; }
.deal-value { font-size: 0.85rem; color: #c4841d; }
")
