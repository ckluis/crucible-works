;;;; test/crucible-works/liveview-test.lisp — LiveView component tests
(in-package :crucible-works.test)

(defsuite :crucible-works-liveview)

;;; --- Client JS ---

(deftest test-liveview-js-returns-string
  (is (stringp (crucible-works::liveview-js))))

(deftest test-liveview-js-has-connect
  (is (search "function connect" (crucible-works::liveview-js))))

(deftest test-liveview-js-has-websocket
  (is (search "WebSocket" (crucible-works::liveview-js))))

(deftest test-liveview-js-has-heartbeat
  (is (search "heartbeat" (crucible-works::liveview-js))))

(deftest test-liveview-js-has-scry-click
  (is (search "scry-click" (crucible-works::liveview-js))))

(deftest test-liveview-js-has-scry-submit
  (is (search "scry-submit" (crucible-works::liveview-js))))

(deftest test-liveview-js-has-scry-change
  (is (search "scry-change" (crucible-works::liveview-js))))

;;; --- LiveView component registrations ---

(deftest test-contact-search-view-registered
  (is (cauldron.scry::find-scry-view :contact-search)))

(deftest test-dashboard-stats-view-registered
  (is (cauldron.scry::find-scry-view :dashboard-stats)))

(deftest test-activity-feed-view-registered
  (is (cauldron.scry::find-scry-view :activity-feed)))

(deftest test-deal-pipeline-view-registered
  (is (cauldron.scry::find-scry-view :deal-pipeline)))

;;; --- Contact search mount ---

(deftest test-contact-search-mount
  (let* ((params (make-hash-table :test 'equal)))
    (setf (gethash "slug" params) "acme")
    (multiple-value-bind (session html)
        (cauldron.scry:scry-mount :contact-search params)
      (is session)
      (is (stringp html))
      (is (search "search" html)))))

;;; --- Dashboard stats mount ---

(deftest test-dashboard-stats-mount
  (let* ((params (make-hash-table :test 'equal)))
    (setf (gethash "slug" params) "acme")
    (multiple-value-bind (session html)
        (cauldron.scry:scry-mount :dashboard-stats params)
      (is session)
      (is (stringp html))
      (is (search "Contacts" html))
      (is (search "Deals" html)))))

;;; --- Activity feed mount ---

(deftest test-activity-feed-mount
  (let* ((params (make-hash-table :test 'equal)))
    (setf (gethash "slug" params) "acme")
    (multiple-value-bind (session html)
        (cauldron.scry:scry-mount :activity-feed params)
      (is session)
      (is (stringp html))
      (is (search "Recent Activity" html)))))

;;; --- Deal pipeline mount ---

(deftest test-deal-pipeline-mount
  (let* ((params (make-hash-table :test 'equal)))
    (setf (gethash "slug" params) "acme")
    (multiple-value-bind (session html)
        (cauldron.scry:scry-mount :deal-pipeline params)
      (is session)
      (is (stringp html)))))

;;; --- PubSub helper ---

(deftest test-publish-crud-event-exists
  (is (fboundp 'crucible-works::publish-crud-event)))

;;; --- LiveView CSS ---

(deftest test-liveview-css-returns-string
  (is (stringp (crucible-works::liveview-css))))

(deftest test-liveview-css-has-stats-grid
  (is (search "stats-grid" (crucible-works::liveview-css))))

(deftest test-liveview-css-has-pipeline
  (is (search "pipeline-board" (crucible-works::liveview-css))))
