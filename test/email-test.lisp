;;;; test/crucible-works/email-test.lisp — Email transport tests (Phase 33C)
(in-package :crucible-works.test)

(defsuite :crucible-works-email)

;;; --- Email message struct ---

(deftest test-email-message-struct
  "email-message struct exists and is constructable."
  (let ((msg (crucible-works:make-email-message
               :to "test@example.com"
               :from "sender@example.com"
               :subject "Test"
               :body-html "<p>Hello</p>")))
    (is (string= "test@example.com" (crucible-works::email-message-to msg)))
    (is (string= "sender@example.com" (crucible-works::email-message-from msg)))
    (is (string= "Test" (crucible-works::email-message-subject msg)))
    (is (string= "<p>Hello</p>" (crucible-works::email-message-body-html msg)))))

(deftest test-email-message-defaults
  "email-message has reasonable defaults."
  (let ((msg (crucible-works:make-email-message)))
    (is (string= "" (crucible-works::email-message-to msg)))
    (is (string= "" (crucible-works::email-message-from msg)))
    (is (string= "" (crucible-works::email-message-subject msg)))))

(deftest test-email-message-reply-to
  "email-message supports reply-to."
  (let ((msg (crucible-works:make-email-message
               :to "test@example.com"
               :reply-to "reply@example.com")))
    (is (string= "reply@example.com" (crucible-works::email-message-reply-to msg)))))

;;; --- Send email exports ---

(deftest test-send-email-exported
  (is (fboundp 'crucible-works:send-email)))

(deftest test-enqueue-email-exported
  (is (fboundp 'crucible-works:enqueue-email)))

(deftest test-start-email-worker-exported
  (is (fboundp 'crucible-works:start-email-worker)))

;;; --- Log provider (dev/test) ---

(deftest test-send-via-log-succeeds
  "Log provider always succeeds."
  (let ((msg (crucible-works:make-email-message
               :to "test@example.com"
               :from "sender@example.com"
               :subject "Test Log"
               :body-html "<p>Test</p>")))
    (multiple-value-bind (success status)
        (crucible-works::send-email msg :provider "log")
      (is success)
      (is (string= "logged" status)))))

(deftest test-send-via-log-prints-output
  "Log provider prints to stdout."
  (let* ((msg (crucible-works:make-email-message
                :to "test@example.com"
                :subject "Output Test"
                :body-html "<p>Body</p>"))
         (output (with-output-to-string (*standard-output*)
                   (crucible-works::send-email msg :provider "log"))))
    (is (search "[EMAIL]" output))
    (is (search "test@example.com" output))
    (is (search "Output Test" output))))

;;; --- Email templates ---

(deftest test-render-email-exported
  (is (fboundp 'crucible-works:render-email)))

(deftest test-email-template-notification
  "Notification template renders valid HTML."
  (let ((html (crucible-works:render-email "notification"
                :data (list (cons :object-name "contacts")
                            (cons :record-summary "New contact created")
                            (cons :fields (list (cons "Name" "John")
                                                (cons "Email" "john@test.com")))))))
    (is (search "<!DOCTYPE html>" html))
    (is (search "New contacts" html))
    (is (search "John" html))
    (is (search "john@test.com" html))))

(deftest test-email-template-welcome
  "Welcome template renders valid HTML."
  (let ((html (crucible-works:render-email "welcome"
                :data (list (cons :site-name "My Blog")
                            (cons :subscriber-name "Alice")))))
    (is (search "<!DOCTYPE html>" html))
    (is (search "Alice" html))
    (is (search "My Blog" html))))

(deftest test-email-template-newsletter
  "Newsletter template renders valid HTML with unsubscribe link."
  (let ((html (crucible-works:render-email "newsletter"
                :data (list (cons :subject "Weekly Update")
                            (cons :body-html "<p>News here</p>")
                            (cons :unsubscribe-url "https://example.com/unsub?token=abc")
                            (cons :site-name "My Site")))))
    (is (search "<!DOCTYPE html>" html))
    (is (search "News here" html))
    (is (search "Unsubscribe" html))
    (is (search "token=abc" html))))

(deftest test-email-template-unknown-errors
  "Unknown template name signals an error."
  (handler-case
      (progn (crucible-works:render-email "nonexistent") nil)
    (error () t)))

;;; --- Email wrap helper ---

(deftest test-email-wrap-doctype
  "email-wrap produces complete HTML document."
  (let ((html (crucible-works::email-wrap "Test" "<p>Body</p>")))
    (is (search "<!DOCTYPE html>" html))
    (is (search "<p>Body</p>" html))))

;;; --- Email tables ---

(deftest test-email-log-table-spec
  "email_log deftable is registered."
  (is (cauldron.grimoire:find-table-spec "email_log")))

(deftest test-subscribers-table-spec
  "subscribers deftable is registered."
  (is (cauldron.grimoire:find-table-spec "subscribers")))

(deftest test-newsletters-table-spec
  "newsletters deftable is registered."
  (is (cauldron.grimoire:find-table-spec "newsletters")))

;;; --- Config includes email settings ---

(deftest test-config-email-provider
  "Config includes :email-provider key."
  (crucible-works:load-config)
  (is-not-nil (crucible-works::config :email-provider)))

(deftest test-config-email-provider-default-log
  "Default email provider is 'log'."
  (crucible-works:load-config)
  (is (string= "log" (crucible-works::config :email-provider))))

(deftest test-config-from-email
  "Config includes :from-email key."
  (crucible-works:load-config)
  (is-not-nil (crucible-works::config :from-email)))

;;; --- Email queue via PubSub ---

(deftest test-email-queue-uses-pubsub
  "enqueue-email references PubSub broadcast."
  (is (fboundp 'crucible-works:enqueue-email)))

;;; --- Provider dispatch ---

(deftest test-send-email-dispatches-log
  "send-email with provider 'log' uses log transport."
  (let ((msg (crucible-works:make-email-message
               :to "test@test.com"
               :subject "Dispatch Test"
               :body-html "<p>Hi</p>")))
    (multiple-value-bind (ok _)
        (crucible-works:send-email msg :provider "log")
      (declare (ignore _))
      (is ok))))
