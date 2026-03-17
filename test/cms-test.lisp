;;;; test/crucible-works/cms-test.lisp — CMS template and markdown tests
(in-package :crucible-works.test)

(defsuite :crucible-works-cms)

;;; --- CMS template registration ---

(deftest test-cms-template-exists
  (is (crucible-works:find-template "cms")))

;;; --- CMS table registrations ---

(deftest test-cms-pages-table
  (is (cauldron.grimoire:find-table-spec "pages")))

(deftest test-cms-posts-table
  (is (cauldron.grimoire:find-table-spec "posts")))

(deftest test-cms-categories-table
  (is (cauldron.grimoire:find-table-spec "categories")))

(deftest test-cms-media-table
  (is (cauldron.grimoire:find-table-spec "media")))

(deftest test-cms-menus-table
  (is (cauldron.grimoire:find-table-spec "menus")))

(deftest test-cms-menu-items-table
  (is (cauldron.grimoire:find-table-spec "menu_items")))

(deftest test-cms-site-settings-table
  (is (cauldron.grimoire:find-table-spec "site_settings")))

;;; --- Markdown rendering ---

(deftest test-markdown-heading-h1
  (let ((result (crucible-works::render-markdown "# Hello")))
    (is (search "<h1>Hello</h1>" result))))

(deftest test-markdown-heading-h2
  (let ((result (crucible-works::render-markdown "## World")))
    (is (search "<h2>World</h2>" result))))

(deftest test-markdown-heading-h3
  (let ((result (crucible-works::render-markdown "### Subtitle")))
    (is (search "<h3>Subtitle</h3>" result))))

(deftest test-markdown-paragraph
  (let ((result (crucible-works::render-markdown "Hello world")))
    (is (search "<p>Hello world</p>" result))))

(deftest test-markdown-bold
  (let ((result (crucible-works::render-markdown "This is **bold** text")))
    (is (search "<strong>bold</strong>" result))))

(deftest test-markdown-italic
  (let ((result (crucible-works::render-markdown "This is *italic* text")))
    (is (search "<em>italic</em>" result))))

(deftest test-markdown-inline-code
  (let ((result (crucible-works::render-markdown "Use `code` here")))
    (is (search "<code>code</code>" result))))

(deftest test-markdown-link
  (let ((result (crucible-works::render-markdown "[Click here](https://example.com)")))
    (is (search "<a href=\"https://example.com\">Click here</a>" result))))

(deftest test-markdown-unordered-list
  (let ((result (crucible-works::render-markdown "- Item 1
- Item 2")))
    (is (search "<ul>" result))
    (is (search "<li>Item 1</li>" result))
    (is (search "<li>Item 2</li>" result))))

(deftest test-markdown-ordered-list
  (let ((result (crucible-works::render-markdown "1. First
2. Second")))
    (is (search "<ol>" result))
    (is (search "<li>First</li>" result))
    (is (search "<li>Second</li>" result))))

(deftest test-markdown-code-block
  (let ((result (crucible-works::render-markdown "```
hello
```")))
    (is (search "<pre><code>" result))
    (is (search "hello" result))))

(deftest test-markdown-nil-input
  (is-equal "" (crucible-works::render-markdown nil)))

(deftest test-markdown-html-escaping
  (let ((result (crucible-works::render-markdown "<script>alert('xss')</script>")))
    (is (search "&lt;script&gt;" result))
    (is-nil (search "<script>" result))))

;;; --- Split lines ---

(deftest test-split-lines
  (is-equal '("a" "b" "c") (crucible-works::split-lines "a
b
c")))

(deftest test-split-lines-single
  (is-equal '("hello") (crucible-works::split-lines "hello")))

;;; --- Date format validation (from CMS tables) ---

(deftest test-pages-ddl-has-slug-unique
  (let* ((spec (cauldron.grimoire:find-table-spec "pages"))
         (ddl (cauldron.grimoire:generate-table-ddl spec)))
    (is (some (lambda (s) (search "UNIQUE INDEX" s)) ddl))))
