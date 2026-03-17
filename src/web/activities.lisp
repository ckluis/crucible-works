;;;; web/activities.lisp — Activity feed handler
(in-package :crucible-works)

(defun activity-type-icon (activity-type)
  "Return a text icon for activity type."
  (cond
    ((string-equal activity-type "call") "[Call]")
    ((string-equal activity-type "email") "[Email]")
    ((string-equal activity-type "meeting") "[Meeting]")
    ((string-equal activity-type "note") "[Note]")
    ((string-equal activity-type "task") "[Task]")
    (t "[Activity]")))

(defun activities-index (conn)
  "GET /app/:slug/activities — reverse-chronological activity feed."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (company (cauldron.crucible:conn-get-assign conn :current-company))
         (slug (gethash "slug" company))
         (activities (handler-case
                         (list-records db-conn "activities" :limit 50 :sort "created_at:desc")
                       (error () nil)))
         (content (cauldron.alembic:html
                    (:div :class "page-header"
                      (:h2 "Activities"))
                    (:div :class "activity-feed"
                      (if activities
                          (mapcar (lambda (a)
                                    (let ((activity-type (or (gethash "activity_type" a) ""))
                                          (subject (or (gethash "subject" a) ""))
                                          (body-text (gethash "body" a))
                                          (timestamp (or (gethash "created_at" a) "")))
                                      `(:div :class "activity-item"
                                         (:span :class "activity-icon"
                                           ,(activity-type-icon activity-type))
                                         (:div :class "activity-content"
                                           (:div :class "activity-subject" ,subject)
                                           ,(when body-text
                                              `(:div :class "activity-body"
                                                 ,(if (> (length body-text) 200)
                                                      (concatenate 'string (subseq body-text 0 200) "...")
                                                      body-text)))
                                           (:div :class "activity-meta"
                                             (:span :class "activity-type" ,activity-type)
                                             (:span :class "activity-time" ,timestamp))))))
                                  activities)
                          (list `(:div :class "empty-state"
                                   (:p "No activities yet."))))))))
    (cauldron.crucible:conn-put-resp-body conn (app-layout conn "Activities" content))
    conn))
