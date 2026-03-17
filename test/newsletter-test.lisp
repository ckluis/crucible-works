;;;; test/crucible-works/newsletter-test.lisp — Newsletter tests (Phase 33E)
(in-package :crucible-works.test)

(defsuite :crucible-works-newsletter)

;;; --- Exports ---

(deftest test-newsletter-subscribe-exported
  (is (fboundp 'crucible-works:newsletter-subscribe)))

(deftest test-newsletter-unsubscribe-by-token-exported
  (is (fboundp 'crucible-works:newsletter-unsubscribe-by-token)))

(deftest test-list-active-subscribers-exported
  (is (fboundp 'crucible-works:list-active-subscribers)))

(deftest test-send-newsletter-exported
  (is (fboundp 'crucible-works:send-newsletter)))

(deftest test-newsletter-send-async-exported
  (is (fboundp 'crucible-works:newsletter-send-async)))

;;; --- Token generation ---

(deftest test-generate-token-returns-string
  "Token generation returns a non-empty string."
  (let ((token (crucible-works::%generate-token)))
    (is (stringp token))
    (is (> (length token) 10))))

(deftest test-generate-token-unique
  "Two tokens are different."
  (let ((t1 (crucible-works::%generate-token))
        (t2 (crucible-works::%generate-token)))
    (is (not (string= t1 t2)))))

;;; --- Table specs ---

(deftest test-subscribers-table-registered
  "subscribers deftable is registered."
  (is (cauldron.grimoire:find-table-spec "subscribers")))

(deftest test-newsletters-table-registered
  "newsletters deftable is registered."
  (is (cauldron.grimoire:find-table-spec "newsletters")))

;;; --- CMS template includes newsletter tables ---

(deftest test-cms-template-has-subscribers
  "CMS template includes subscribers table."
  (let ((template (crucible-works:find-template "cms")))
    (is (member "subscribers"
                (crucible-works::template-def-table-names template)
                :test #'string=))))

(deftest test-cms-template-has-newsletters
  "CMS template includes newsletters table."
  (let ((template (crucible-works:find-template "cms")))
    (is (member "newsletters"
                (crucible-works::template-def-table-names template)
                :test #'string=))))

;;; --- Admin handlers ---

(deftest test-newsletter-admin-index-exists
  (is (fboundp 'crucible-works::newsletter-admin-index)))

(deftest test-newsletter-admin-new-exists
  (is (fboundp 'crucible-works::newsletter-admin-new)))

(deftest test-newsletter-admin-create-exists
  (is (fboundp 'crucible-works::newsletter-admin-create)))

(deftest test-newsletter-admin-send-exists
  (is (fboundp 'crucible-works::newsletter-admin-send)))

(deftest test-newsletter-admin-subscribers-exists
  (is (fboundp 'crucible-works::newsletter-admin-subscribers)))

;;; --- Public handlers ---

(deftest test-newsletter-public-subscribe-exists
  (is (fboundp 'crucible-works::newsletter-public-subscribe)))

(deftest test-newsletter-public-unsubscribe-exists
  (is (fboundp 'crucible-works::newsletter-public-unsubscribe)))

;;; --- Subscribe form island ---

(deftest test-subscribe-form-island-registered
  "subscribe-form island is registered."
  (is (cauldron.scry::find-scry-view :subscribe-form)))

;;; --- Email template integration ---

(deftest test-newsletter-email-template
  "Newsletter email template renders with unsubscribe link."
  (let ((html (crucible-works:render-email "newsletter"
                :data (list (cons :subject "Weekly")
                            (cons :body-html "<p>Hello readers</p>")
                            (cons :unsubscribe-url "https://site.com/unsub?token=abc123")
                            (cons :site-name "My Blog")))))
    (is (search "Hello readers" html))
    (is (search "Unsubscribe" html))
    (is (search "token=abc123" html))
    (is (search "My Blog" html))))

(deftest test-welcome-email-template
  "Welcome email template renders subscriber name."
  (let ((html (crucible-works:render-email "welcome"
                :data (list (cons :site-name "Tech Blog")
                            (cons :subscriber-name "Bob")))))
    (is (search "Bob" html))
    (is (search "Tech Blog" html))))

;;; --- Markdown rendering in newsletter ---

(deftest test-render-markdown-for-newsletter
  "Newsletter body is rendered from Markdown."
  (let ((html (crucible-works::render-markdown "# Hello

This is a **newsletter** body.")))
    (is (search "<h1>Hello</h1>" html))
    (is (search "<strong>newsletter</strong>" html))))

;;; --- Email log table ---

(deftest test-email-log-table-in-cms
  "CMS template includes email_log."
  (let ((template (crucible-works:find-template "cms")))
    (is (member "email_log"
                (crucible-works::template-def-table-names template)
                :test #'string=))))

;;; --- Background send ---

(deftest test-spawn-function-exists
  "cauldron.runtime:spawn is available for async newsletter send."
  (is (fboundp 'cauldron.runtime:spawn)))
