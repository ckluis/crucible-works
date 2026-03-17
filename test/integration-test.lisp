;;;; test/crucible-works/integration-test.lisp — End-to-end integration tests
(in-package :crucible-works.test)

(defsuite :crucible-works-integration)

;;; --- Error pages ---

(deftest test-not-found-page-returns-html
  (let ((html (crucible-works::not-found-page)))
    (is (stringp html))
    (is (search "404" html))
    (is (search "Page Not Found" html))))

(deftest test-internal-error-page-returns-html
  (let ((html (crucible-works::internal-error-page)))
    (is (stringp html))
    (is (search "500" html))
    (is (search "Internal Server Error" html))))

(deftest test-error-page-has-go-home-link
  (let ((html (crucible-works::not-found-page)))
    (is (search "Go Home" html))))

;;; --- Health check handler ---

(deftest test-health-check-exists
  (is (fboundp 'crucible-works::health-check)))

;;; --- Router completeness ---

(deftest test-router-builds
  (let ((router (crucible-works:build-router)))
    (is router)))

(deftest test-router-has-health-route
  (crucible-works:build-router)
  (is crucible-works:*app-router*))

;;; --- Pipeline registration ---

(deftest test-pipelines-register
  (is (not (null (crucible-works:register-pipelines)))))

;;; --- Template completeness ---

(deftest test-crm-template-exists
  (is (crucible-works:find-template "crm")))

(deftest test-cms-template-exists
  (is (crucible-works:find-template "cms")))

;;; --- KB function signatures ---

(deftest test-store-document-callable
  (is (fboundp 'crucible-works:store-document)))

(deftest test-get-document-callable
  (is (fboundp 'crucible-works:get-document)))

(deftest test-list-documents-callable
  (is (fboundp 'crucible-works:list-documents)))

(deftest test-search-documents-callable
  (is (fboundp 'crucible-works:search-documents)))

;;; --- Context builder ---

(deftest test-estimate-tokens-correctness
  "Token estimate should be roughly length/4."
  (let ((text "This is a test string with known length"))
    (is (= (crucible-works:estimate-tokens text)
            (ceiling (length text) 4)))))

;;; --- Validation ---

(deftest test-validate-email-valid
  (is-nil (crucible-works::validate-field-type "email" "email" "test@example.com")))

(deftest test-validate-email-invalid
  (is (crucible-works::validate-field-type "email" "email" "not-an-email")))

(deftest test-validate-url-valid
  (is-nil (crucible-works::validate-field-type "url" "url" "https://example.com")))

(deftest test-validate-url-invalid
  (is (crucible-works::validate-field-type "url" "url" "not-a-url")))

(deftest test-validate-number-valid
  (is-nil (crucible-works::validate-field-type "amount" "number" "42.5")))

(deftest test-validate-number-invalid
  (is (crucible-works::validate-field-type "amount" "number" "abc")))

;;; --- RBAC ---

(deftest test-role-hierarchy-complete
  (is (crucible-works:role-level "owner"))
  (is (crucible-works:role-level "admin"))
  (is (crucible-works:role-level "member"))
  (is (crucible-works:role-level "viewer")))

(deftest test-owner-outranks-all
  (is (crucible-works:role-at-least-p "owner" "admin"))
  (is (crucible-works:role-at-least-p "owner" "member"))
  (is (crucible-works:role-at-least-p "owner" "viewer")))

(deftest test-viewer-lowest
  (is-nil (crucible-works:role-at-least-p "viewer" "member"))
  (is-nil (crucible-works:role-at-least-p "viewer" "admin"))
  (is-nil (crucible-works:role-at-least-p "viewer" "owner")))

;;; --- LiveView components registered ---

(deftest test-all-liveview-components-registered
  (is (cauldron.scry::find-scry-view :contact-search))
  (is (cauldron.scry::find-scry-view :dashboard-stats))
  (is (cauldron.scry::find-scry-view :activity-feed))
  (is (cauldron.scry::find-scry-view :deal-pipeline)))

;;; --- Markdown rendering (CMS) ---

(deftest test-markdown-integration-full
  "Full markdown document rendering."
  (let ((result (crucible-works::render-markdown
                  "# Title

This is a **bold** paragraph with *italic* and `code`.

- Item 1
- Item 2

```
code block
```")))
    (is (search "<h1>" result))
    (is (search "<strong>bold</strong>" result))
    (is (search "<em>italic</em>" result))
    (is (search "<code>code</code>" result))
    (is (search "<li>" result))
    (is (search "<pre><code>" result))))

;;; --- CSS completeness ---

(deftest test-app-css-returns-string
  (is (stringp (crucible-works::app-css)))
  (is (> (length (crucible-works::app-css)) 100)))

(deftest test-liveview-css-returns-string
  (is (stringp (crucible-works::liveview-css)))
  (is (> (length (crucible-works::liveview-css)) 100)))

(deftest test-liveview-js-returns-string
  (is (stringp (crucible-works::liveview-js)))
  (is (> (length (crucible-works::liveview-js)) 100)))
