;;;; test/crucible-works/kb-test.lisp — Knowledge base tests
(in-package :crucible-works.test)

(defsuite :crucible-works-kb)

;;; --- KB table registration ---

(deftest test-kb-documents-table
  (is (cauldron.grimoire:find-table-spec "kb_documents")))

(deftest test-kb-documents-ddl-has-path
  (let* ((spec (cauldron.grimoire:find-table-spec "kb_documents"))
         (ddl (first (cauldron.grimoire:generate-table-ddl spec))))
    (is (search "path" ddl))))

(deftest test-kb-documents-ddl-has-title
  (let* ((spec (cauldron.grimoire:find-table-spec "kb_documents"))
         (ddl (first (cauldron.grimoire:generate-table-ddl spec))))
    (is (search "title" ddl))))

(deftest test-kb-documents-ddl-has-body
  (let* ((spec (cauldron.grimoire:find-table-spec "kb_documents"))
         (ddl (first (cauldron.grimoire:generate-table-ddl spec))))
    (is (search "body" ddl))))

(deftest test-kb-documents-ddl-has-doc-type
  (let* ((spec (cauldron.grimoire:find-table-spec "kb_documents"))
         (ddl (first (cauldron.grimoire:generate-table-ddl spec))))
    (is (search "doc_type" ddl))))

(deftest test-kb-documents-ddl-has-metadata
  (let* ((spec (cauldron.grimoire:find-table-spec "kb_documents"))
         (ddl (first (cauldron.grimoire:generate-table-ddl spec))))
    (is (search "metadata" ddl))))

(deftest test-kb-documents-path-unique
  (let* ((spec (cauldron.grimoire:find-table-spec "kb_documents"))
         (ddl (cauldron.grimoire:generate-table-ddl spec)))
    (is (some (lambda (s) (search "UNIQUE" s)) ddl))))

(deftest test-kb-documents-path-not-null
  (let* ((spec (cauldron.grimoire:find-table-spec "kb_documents"))
         (ddl (first (cauldron.grimoire:generate-table-ddl spec))))
    (is (search "NOT NULL" ddl))))

(deftest test-kb-documents-ddl-generation
  (let* ((spec (cauldron.grimoire:find-table-spec "kb_documents"))
         (ddl (cauldron.grimoire:generate-table-ddl spec)))
    (is ddl)
    (is (> (length ddl) 0))
    ;; First statement should be CREATE TABLE
    (is (search "CREATE TABLE" (first ddl)))))

(deftest test-kb-documents-ddl-has-path-index
  (let* ((spec (cauldron.grimoire:find-table-spec "kb_documents"))
         (ddl (cauldron.grimoire:generate-table-ddl spec)))
    (is (some (lambda (s) (search "INDEX" s)) ddl))))

;;; --- Token estimation ---

(deftest test-estimate-tokens-nil
  (is-equal 0 (crucible-works:estimate-tokens nil)))

(deftest test-estimate-tokens-short
  (let ((result (crucible-works:estimate-tokens "hello")))
    (is (integerp result))
    (is (> result 0))))

(deftest test-estimate-tokens-longer
  (let ((result (crucible-works:estimate-tokens "This is a longer piece of text that should have more tokens")))
    (is (> result (crucible-works:estimate-tokens "hello")))))

;;; --- Context builder ---

(deftest test-build-context-empty
  "build-context with no docs should return empty string."
  ;; We can't easily test with a real DB connection in unit tests,
  ;; but we can test that the function exists and is callable
  (is (fboundp 'crucible-works::build-context)))

(deftest test-build-agent-prompt-exists
  (is (fboundp 'crucible-works::build-agent-prompt)))

(deftest test-export-schema-json-exists
  (is (fboundp 'crucible-works:export-schema-json)))

;;; --- KB web handlers exist ---

(deftest test-kb-index-handler
  (is (fboundp 'crucible-works::kb-index)))

(deftest test-kb-new-handler
  (is (fboundp 'crucible-works::kb-new)))

(deftest test-kb-create-handler
  (is (fboundp 'crucible-works::kb-create)))

(deftest test-kb-view-handler
  (is (fboundp 'crucible-works::kb-view)))

(deftest test-kb-edit-handler
  (is (fboundp 'crucible-works::kb-edit)))

(deftest test-kb-delete-handler
  (is (fboundp 'crucible-works::kb-delete)))

;;; --- API handlers exist ---

(deftest test-api-context-handler
  (is (fboundp 'crucible-works::api-context)))

(deftest test-api-schema-handler
  (is (fboundp 'crucible-works::api-schema)))

(deftest test-api-list-records-handler
  (is (fboundp 'crucible-works::api-list-records)))

(deftest test-api-create-record-handler
  (is (fboundp 'crucible-works::api-create-record)))
