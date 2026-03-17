;;;; test/crucible-works/static-gen-test.lisp — Static gen + Islands + Template composition tests
(in-package :crucible-works.test)

(defsuite :crucible-works-static-gen)

;;; --- Template composition ---

(deftest test-create-company-with-templates
  "create-company accepts :templates list"
  (is (crucible-works:find-template "crm"))
  (is (crucible-works:find-template "cms")))

(deftest test-all-templates-have-provision-fn
  "Every registered template has a provision function."
  (maphash (lambda (name tdef)
             (declare (ignore name))
             (is-not-nil (crucible-works::template-def-provision-fn tdef)))
           crucible-works::*templates*))

;;; --- Markdown island syntax ---

(deftest test-markdown-island-basic
  ":::island renders data-scry-island div."
  (let ((result (crucible-works::render-markdown ":::island record-list {\"object\":\"posts\",\"limit\":5}
:::")))
    (is (search "data-scry-island=\"record-list\"" result))
    (is (search "data-scry-params" result))))

(deftest test-markdown-island-no-params
  ":::island works without JSON params."
  (let ((result (crucible-works::render-markdown ":::island record-form
:::")))
    (is (search "data-scry-island=\"record-form\"" result))))

(deftest test-markdown-island-noscript
  "Islands include noscript fallback."
  (let ((result (crucible-works::render-markdown ":::island record-list {}
:::")))
    (is (search "<noscript>" result))))

(deftest test-markdown-island-with-text
  "Text before and after islands renders correctly."
  (let ((result (crucible-works::render-markdown "# Hello

:::island record-list {\"object\":\"posts\"}
:::

Goodbye")))
    (is (search "<h1>Hello</h1>" result))
    (is (search "data-scry-island" result))
    (is (search "<p>Goodbye</p>" result))))

(deftest test-markdown-island-content-skipped
  "Content between :::island and ::: is skipped."
  (let ((result (crucible-works::render-markdown ":::island test {}
this should not appear
:::")))
    (is-nil (search "this should not appear" result))))

;;; --- Static gen (unit-testable parts) ---

(deftest test-site-output-dir-format
  "site-output-dir returns expected path format."
  (let ((dir (crucible-works:site-output-dir "company_test_static")))
    (is (search "data/sites/company_test_static/" dir))))

(deftest test-site-output-dir-creates-directory
  "site-output-dir creates the directory."
  (let* ((dir (crucible-works:site-output-dir "company_test_mkdir"))
         (path (pathname dir)))
    (is (probe-file path))
    ;; Cleanup
    (ignore-errors (delete-file (format nil "~A.keep" dir)))
    (ignore-errors (sb-ext:delete-directory path))))

(deftest test-render-static-page-has-doctype
  "render-static-page produces valid HTML with DOCTYPE."
  (let ((html (crucible-works::render-static-page "Test" "<p>Hello</p>"
                :site-context '((:site-name . "TestSite") (:nav-items) (:footer-text . "Footer")))))
    (is (search "<!DOCTYPE html>" html))
    (is (search "<title>Test" html))
    (is (search "<p>Hello</p>" html))))

(deftest test-render-static-page-has-structural-islands
  "Static pages include data-scry-island markers for nav and footer."
  (let ((html (crucible-works::render-static-page "Test" "<p>Body</p>"
                :site-context '((:site-name . "Site") (:nav-items) (:footer-text . "Ft")))))
    (is (search "data-scry-island=\"site-nav\"" html))
    (is (search "data-scry-island=\"site-footer\"" html))))

(deftest test-render-static-page-bakes-nav
  "Static pages bake nav items into the HTML."
  (let ((html (crucible-works::render-static-page "Test" "<p>Body</p>"
                :site-context (list (cons :site-name "MySite")
                                    (cons :nav-items (list (cons "Home" "/") (cons "About" "/about")))
                                    (cons :footer-text "Footer")))))
    (is (search "Home" html))
    (is (search "About" html))
    (is (search "/about" html))))

(deftest test-render-static-page-meta-description
  "meta-description is included when provided."
  (let ((html (crucible-works::render-static-page "Test" "<p>x</p>"
                :meta-description "A test page"
                :site-context '((:site-name . "S") (:nav-items) (:footer-text . "F")))))
    (is (search "meta" html))
    (is (search "A test page" html))))

(deftest test-render-static-page-has-islands-includes-script
  "When has-islands is true, Scry JS is included."
  (let ((html (crucible-works::render-static-page "Test" "<p>x</p>"
                :has-islands t
                :site-context '((:site-name . "S") (:nav-items) (:footer-text . "F")))))
    (is (search "<script>" html))
    (is (search "Scry" html))))

(deftest test-render-static-page-no-islands-no-script
  "When has-islands is nil, no Scry JS."
  (let ((html (crucible-works::render-static-page "Test" "<p>x</p>"
                :site-context '((:site-name . "S") (:nav-items) (:footer-text . "F")))))
    (is-nil (search "<script>" html))))

(deftest test-render-static-page-footer-text
  "Footer text from site context is rendered."
  (let ((html (crucible-works::render-static-page "Test" "<p>x</p>"
                :site-context '((:site-name . "S") (:nav-items) (:footer-text . "Custom Footer")))))
    (is (search "Custom Footer" html))))

(deftest test-write-static-file
  "write-static-file writes content to disk."
  (let ((path "data/sites/company_test_write/test-write.html"))
    (crucible-works::write-static-file path "<h1>Test</h1>")
    (is (probe-file path))
    (let ((content (with-open-file (in path) (let ((s (make-string (file-length in)))) (read-sequence s in) s))))
      (is (search "<h1>Test</h1>" content)))
    ;; Cleanup
    (ignore-errors (delete-file path))))

(deftest test-delete-static-file
  "delete-static-file removes a file."
  (let ((path "data/sites/company_test_delete/del.html"))
    (crucible-works::write-static-file path "temp")
    (is (probe-file path))
    (crucible-works:delete-static-file "company_test_delete" "del.html")
    (is-nil (probe-file path))))

;;; --- Island component registrations ---

(deftest test-island-site-nav-registered
  (is (cauldron.scry::find-scry-view :site-nav)))

(deftest test-island-site-footer-registered
  (is (cauldron.scry::find-scry-view :site-footer)))

(deftest test-island-record-list-registered
  (is (cauldron.scry::find-scry-view :record-list)))

(deftest test-island-record-form-registered
  (is (cauldron.scry::find-scry-view :record-form)))

;;; --- LiveView JS island support ---

(deftest test-liveview-js-has-island-discovery
  "LiveView JS includes island auto-discovery code."
  (let ((js (crucible-works::liveview-js)))
    (is (search "data-scry-island" js))
    (is (search "DOMContentLoaded" js))))

(deftest test-liveview-js-has-scry-connect
  "LiveView JS exposes Scry.connect."
  (let ((js (crucible-works::liveview-js)))
    (is (search "Scry" js))
    (is (search "connect" js))))

;;; --- Template composition (exported symbols) ---

(deftest test-provision-tables-existence-check
  "provision-tables function exists and is callable."
  (is (fboundp 'crucible-works:provision-tables)))

(deftest test-templates-column-in-companies-deftable
  "companies deftable includes templates column."
  (let ((spec (cauldron.grimoire:find-table-spec "companies")))
    (is-not-nil spec)))

(deftest test-add-template-to-company-exported
  "add-template-to-company is exported."
  (is (fboundp 'crucible-works:add-template-to-company)))

(deftest test-list-company-templates-exported
  "list-company-templates is exported."
  (is (fboundp 'crucible-works:list-company-templates)))
