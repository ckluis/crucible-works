;;;; web/cms.lisp — CMS-specific web handlers
;;;; Pages, posts, media, menus, settings — beyond what generic CRUD provides.
(in-package :crucible-works)

;;; --- Markdown rendering ---
;;; Simple markdown-to-HTML converter (headings, paragraphs, bold, italic, links, code, lists)

(defun render-markdown (text)
  "Convert a subset of Markdown to HTML.
Supports: headings (#-######), paragraphs, **bold**, *italic*, [links](url),
`inline code`, ```code blocks```, unordered lists (- item), ordered lists (1. item)."
  (when (null text) (return-from render-markdown ""))
  (with-output-to-string (out)
    (let ((lines (split-lines text))
          (in-code-block nil)
          (in-island nil)
          (in-list nil)
          (list-type nil))
      (dolist (line lines)
        (cond
          ;; Code block toggle
          ((and (>= (length line) 3) (string= (subseq line 0 3) "```"))
           (if in-code-block
               (progn (write-string "</code></pre>" out) (setf in-code-block nil))
               (progn (write-string "<pre><code>" out) (setf in-code-block t))))
          ;; Inside code block
          (in-code-block
           (write-string (escape-html-str line) out)
           (write-char #\Newline out))
          ;; Headings
          ((heading-line-p line)
           (close-list out in-list list-type)
           (setf in-list nil)
           (write-string (render-heading line) out))
          ;; Unordered list
          ((and (>= (length line) 2) (member (char line 0) '(#\- #\*))
                (char= (char line 1) #\Space))
           (unless (and in-list (eq list-type :ul))
             (close-list out in-list list-type)
             (write-string "<ul>" out)
             (setf in-list t list-type :ul))
           (format out "<li>~A</li>" (render-inline (subseq line 2))))
          ;; Ordered list
          ((ordered-list-line-p line)
           (unless (and in-list (eq list-type :ol))
             (close-list out in-list list-type)
             (write-string "<ol>" out)
             (setf in-list t list-type :ol))
           (let ((dot-pos (position #\. line)))
             (format out "<li>~A</li>" (render-inline (string-trim " " (subseq line (1+ dot-pos)))))))
          ;; Inside island block — skip until closing :::
          (in-island
           (when (string= (string-trim " " line) ":::")
             (setf in-island nil)))
          ;; Island embedding: :::island view-name {json}
          ((and (>= (length line) 10) (string= (subseq line 0 10) ":::island "))
           (close-list out in-list list-type)
           (setf in-list nil)
           (let* ((rest (subseq line 10))
                  (space-pos (position #\Space rest))
                  (view-name (if space-pos (subseq rest 0 space-pos) rest))
                  (params (if space-pos (string-trim " " (subseq rest (1+ space-pos))) "{}")))
             (format out "<div data-scry-island=\"~A\" data-scry-params='~A'><noscript>Loading...</noscript></div>"
                     (escape-html-str view-name) params)
             (setf in-island t)))
          ;; Empty line
          ((string= (string-trim " " line) "")
           (close-list out in-list list-type)
           (setf in-list nil))
          ;; Paragraph
          (t
           (close-list out in-list list-type)
           (setf in-list nil)
           (format out "<p>~A</p>" (render-inline line)))))
      (close-list out in-list list-type))))

(defun close-list (out in-list list-type)
  "Close an open list tag if needed."
  (when in-list
    (write-string (if (eq list-type :ol) "</ol>" "</ul>") out)))

(defun split-lines (text)
  "Split text into lines."
  (let ((lines nil)
        (start 0))
    (dotimes (i (length text))
      (when (char= (char text i) #\Newline)
        (push (subseq text start i) lines)
        (setf start (1+ i))))
    (when (< start (length text))
      (push (subseq text start) lines))
    (nreverse lines)))

(defun heading-line-p (line)
  "Return T if line is a markdown heading."
  (and (> (length line) 0) (char= (char line 0) #\#)))

(defun ordered-list-line-p (line)
  "Return T if line matches N. pattern for ordered lists."
  (and (> (length line) 2)
       (digit-char-p (char line 0))
       (let ((dot-pos (position #\. line)))
         (and dot-pos
              (< dot-pos 4)
              (every #'digit-char-p (subseq line 0 dot-pos))))))

(defun render-heading (line)
  "Render a markdown heading line to HTML."
  (let ((level (loop for c across line
                     while (char= c #\#)
                     count t)))
    (let ((text (string-trim " " (subseq line level))))
      (format nil "<h~D>~A</h~D>" (min level 6) (render-inline text) (min level 6)))))

(defun render-inline (text)
  "Render inline markdown (bold, italic, code, links)."
  (let ((result (escape-html-str text)))
    ;; Inline code: `code`
    (setf result (regex-replace-all "`([^`]+)`" result "<code>\\1</code>"))
    ;; Bold: **text**
    (setf result (regex-replace-all "\\*\\*([^*]+)\\*\\*" result "<strong>\\1</strong>"))
    ;; Italic: *text*
    (setf result (regex-replace-all "\\*([^*]+)\\*" result "<em>\\1</em>"))
    ;; Links: [text](url)
    (setf result (regex-replace-all "\\[([^]]+)\\]\\(([^)]+)\\)" result "<a href=\"\\2\">\\1</a>"))
    result))

(defun escape-html-str (str)
  "Escape HTML special characters in a string."
  (with-output-to-string (out)
    (loop for c across str do
      (case c
        (#\& (write-string "&amp;" out))
        (#\< (write-string "&lt;" out))
        (#\> (write-string "&gt;" out))
        (#\" (write-string "&quot;" out))
        (#\' (write-string "&#39;" out))
        (otherwise (write-char c out))))))

(defun regex-replace-all (pattern text replacement)
  "Simple regex-like replacement. Only supports basic patterns used by render-inline.
This is a simplified implementation — handles the specific patterns we need."
  ;; For now, use iterative string scanning for each pattern
  ;; This is intentionally simple — no regex engine dependency
  (cond
    ;; `code`
    ((string= pattern "`([^`]+)`")
     (replace-delimited text #\` #\` "<code>" "</code>"))
    ;; **bold**
    ((string= pattern "\\*\\*([^*]+)\\*\\*")
     (replace-double-delimited text "**" "**" "<strong>" "</strong>"))
    ;; *italic*
    ((string= pattern "\\*([^*]+)\\*")
     (replace-delimited text #\* #\* "<em>" "</em>"))
    ;; [text](url)
    ((string= pattern "\\[([^]]+)\\]\\(([^)]+)\\)")
     (replace-links text))
    (t text)))

(defun replace-delimited (text open-char close-char open-tag close-tag)
  "Replace `X` or *X* patterns with HTML tags."
  (with-output-to-string (out)
    (let ((i 0) (len (length text)))
      (loop while (< i len) do
        (if (char= (char text i) open-char)
            (let ((end (position close-char text :start (1+ i))))
              (if end
                  (progn
                    (write-string open-tag out)
                    (write-string (subseq text (1+ i) end) out)
                    (write-string close-tag out)
                    (setf i (1+ end)))
                  (progn (write-char (char text i) out) (incf i))))
            (progn (write-char (char text i) out) (incf i)))))))

(defun replace-double-delimited (text open close open-tag close-tag)
  "Replace **X** patterns with HTML tags."
  (let ((olen (length open))
        (clen (length close)))
    (with-output-to-string (out)
      (let ((i 0) (len (length text)))
        (loop while (< i len) do
          (if (and (<= (+ i olen) len)
                   (string= text open :start1 i :end1 (+ i olen)))
              (let ((end (search close text :start2 (+ i olen))))
                (if end
                    (progn
                      (write-string open-tag out)
                      (write-string (subseq text (+ i olen) end) out)
                      (write-string close-tag out)
                      (setf i (+ end clen)))
                    (progn (write-char (char text i) out) (incf i))))
              (progn (write-char (char text i) out) (incf i))))))))

(defun replace-links (text)
  "Replace [text](url) patterns with <a> tags."
  (with-output-to-string (out)
    (let ((i 0) (len (length text)))
      (loop while (< i len) do
        (if (char= (char text i) #\[)
            (let* ((close-bracket (position #\] text :start (1+ i)))
                   (open-paren (when close-bracket
                                 (and (< (1+ close-bracket) len)
                                      (char= (char text (1+ close-bracket)) #\()
                                      (1+ close-bracket))))
                   (close-paren (when open-paren
                                  (position #\) text :start (1+ open-paren)))))
              (if (and close-bracket open-paren close-paren)
                  (let ((link-text (subseq text (1+ i) close-bracket))
                        (url (subseq text (1+ open-paren) close-paren)))
                    (format out "<a href=\"~A\">~A</a>" url link-text)
                    (setf i (1+ close-paren)))
                  (progn (write-char (char text i) out) (incf i))))
            (progn (write-char (char text i) out) (incf i)))))))

;;; --- Public site rendering ---

(defun public-page-handler (conn)
  "Serve a published CMS page or post based on the path.
Route: GET /site/:slug/*path"
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (company (cauldron.crucible:conn-get-assign conn :current-company))
         (path-param (cdr (assoc "path" (cauldron.crucible:conn-params conn) :test #'string=)))
         (slug (or path-param ""))
         ;; Try as page first
         (page (first (cauldron.db:query db-conn
                 "SELECT * FROM pages WHERE slug = $1 AND status = 'published'" slug))))
    (if page
        ;; Render page
        (let* ((title (gethash "title" page))
               (body (gethash "body" page))
               (meta-desc (gethash "meta_description" page))
               (html (render-public-page title (render-markdown body)
                       :meta-description meta-desc)))
          (cauldron.crucible:conn-put-resp-body conn html)
          conn)
        ;; Try as post
        (let ((post (first (cauldron.db:query db-conn
                     "SELECT * FROM posts WHERE slug = $1 AND status = 'published'" slug))))
          (if post
              (let* ((title (gethash "title" post))
                     (body (gethash "body" post))
                     (html (render-public-page title (render-markdown body))))
                (cauldron.crucible:conn-put-resp-body conn html)
                conn)
              (progn
                (cauldron.crucible:conn-put-status conn 404)
                (cauldron.crucible:conn-put-resp-body conn
                  (render-public-page "Not Found" "<p>Page not found.</p>"))
                conn))))))

(defun render-public-page (title body-html &key meta-description og-image)
  "Render a public CMS page with layout and SEO tags."
  (cauldron.alembic:html
    (cauldron.alembic:raw "<!DOCTYPE html>")
    (:html :lang "en"
      (:head
        (:meta :charset "utf-8")
        (:meta :name "viewport" :content "width=device-width, initial-scale=1")
        (:title title)
        (when meta-description
          `(:meta :name "description" :content ,meta-description))
        ;; Phase 33B: Open Graph tags for dynamic pages
        (cauldron.alembic:og-tags
          :title title
          :description (or meta-description "")
          :image og-image)
        (:style (cauldron.alembic:raw *public-css*)))
      (:body
        (:main :class "content"
          (:article
            (:h1 title)
            (cauldron.alembic:raw body-html)))
        (:footer :class "site-footer"
          (:p "Powered by Crucible Works"))))))

(defvar *public-css* "
body{font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Roboto,sans-serif;
  line-height:1.7;color:#333;max-width:720px;margin:0 auto;padding:24px}
h1,h2,h3{margin:1.5em 0 0.5em;line-height:1.3}
p{margin:0.8em 0}
a{color:#2563eb}
code{background:#f3f4f6;padding:2px 6px;border-radius:3px;font-size:0.9em}
pre{background:#f3f4f6;padding:16px;border-radius:6px;overflow-x:auto}
pre code{background:none;padding:0}
ul,ol{margin:0.8em 0;padding-left:2em}
.site-footer{margin-top:64px;padding-top:24px;border-top:1px solid #e5e7eb;
  color:#9ca3af;font-size:0.85rem;text-align:center}
")

;;; --- RSS feed ---

(defun cms-rss-feed (conn)
  "GET /app/:slug/rss — Generate RSS feed for published posts."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (company (cauldron.crucible:conn-get-assign conn :current-company))
         (company-name (gethash "name" company))
         (posts (cauldron.db:query db-conn
                  "SELECT * FROM posts WHERE status = 'published' ORDER BY published_at DESC LIMIT 20")))
    (cauldron.crucible:conn-put-resp-header conn "Content-Type" "application/rss+xml; charset=utf-8")
    (cauldron.crucible:conn-put-resp-body conn
      (with-output-to-string (s)
        (format s "<?xml version=\"1.0\" encoding=\"UTF-8\"?>~%")
        (format s "<rss version=\"2.0\">~%<channel>~%")
        (format s "<title>~A</title>~%" (escape-html-str company-name))
        (format s "<description>~A Blog</description>~%" (escape-html-str company-name))
        (dolist (post posts)
          (format s "<item>~%")
          (format s "<title>~A</title>~%" (escape-html-str (gethash "title" post)))
          (format s "<description>~A</description>~%"
                  (escape-html-str (or (gethash "excerpt" post) "")))
          (let ((pub (gethash "published_at" post)))
            (when pub (format s "<pubDate>~A</pubDate>~%" pub)))
          (format s "</item>~%"))
        (format s "</channel>~%</rss>~%")))
    conn))

;;; --- CMS publish/unpublish ---

(defun cms-publish-page (conn)
  "POST /app/:slug/cms/pages/:id/publish — Publish a page."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (company (cauldron.crucible:conn-get-assign conn :current-company))
         (slug (gethash "slug" company))
         (id (cdr (assoc "id" (cauldron.crucible:conn-params conn) :test #'string=))))
    (cauldron.db:execute-sql db-conn
      "UPDATE pages SET status = 'published' WHERE id = $1" id)
    ;; Regenerate static file
    (let ((page (first (cauldron.db:query db-conn "SELECT * FROM pages WHERE id = $1" id))))
      (when page (regenerate-page-async company page)))
    (let ((conn (cauldron.crucible:put-flash conn :success "Page published")))
      (redirect conn (format nil "/app/~A/objects/pages/~A" slug id)))))

(defun cms-unpublish-page (conn)
  "POST /app/:slug/cms/pages/:id/unpublish — Unpublish a page."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (company (cauldron.crucible:conn-get-assign conn :current-company))
         (slug (gethash "slug" company))
         (id (cdr (assoc "id" (cauldron.crucible:conn-params conn) :test #'string=))))
    ;; Get page slug before status change
    (let ((page (first (cauldron.db:query db-conn "SELECT * FROM pages WHERE id = $1" id))))
      (cauldron.db:execute-sql db-conn
        "UPDATE pages SET status = 'draft' WHERE id = $1" id)
      ;; Delete static file
      (when page
        (delete-static-file (gethash "schema_name" company)
                            (format nil "~A.html" (gethash "slug" page)))))
    (let ((conn (cauldron.crucible:put-flash conn :success "Page unpublished")))
      (redirect conn (format nil "/app/~A/objects/pages/~A" slug id)))))

(defun cms-publish-post (conn)
  "POST /app/:slug/cms/posts/:id/publish — Publish a post."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (company (cauldron.crucible:conn-get-assign conn :current-company))
         (slug (gethash "slug" company))
         (id (cdr (assoc "id" (cauldron.crucible:conn-params conn) :test #'string=))))
    (cauldron.db:execute-sql db-conn
      "UPDATE posts SET status = 'published', published_at = NOW() WHERE id = $1" id)
    ;; Regenerate static files
    (let ((post (first (cauldron.db:query db-conn "SELECT * FROM posts WHERE id = $1" id))))
      (when post (regenerate-post-async company post)))
    (let ((conn (cauldron.crucible:put-flash conn :success "Post published")))
      (redirect conn (format nil "/app/~A/objects/posts/~A" slug id)))))

(defun cms-unpublish-post (conn)
  "POST /app/:slug/cms/posts/:id/unpublish — Unpublish a post."
  (let* ((db-conn (cauldron.crucible:conn-get-assign conn :db-conn))
         (company (cauldron.crucible:conn-get-assign conn :current-company))
         (slug (gethash "slug" company))
         (id (cdr (assoc "id" (cauldron.crucible:conn-params conn) :test #'string=))))
    ;; Get post slug before status change
    (let ((post (first (cauldron.db:query db-conn "SELECT * FROM posts WHERE id = $1" id))))
      (cauldron.db:execute-sql db-conn
        "UPDATE posts SET status = 'draft' WHERE id = $1" id)
      ;; Delete static file + regen blog index/RSS
      (when post
        (delete-static-file (gethash "schema_name" company)
                            (format nil "blog/~A.html" (gethash "slug" post)))
        (rebuild-site-async company)))
    (let ((conn (cauldron.crucible:put-flash conn :success "Post unpublished")))
      (redirect conn (format nil "/app/~A/objects/posts/~A" slug id)))))

(defun cms-rebuild-site (conn)
  "POST /app/:slug/cms/rebuild — Trigger full site regeneration."
  (let* ((company (cauldron.crucible:conn-get-assign conn :current-company))
         (slug (gethash "slug" company)))
    (rebuild-site-async company)
    (let ((conn (cauldron.crucible:put-flash conn :success "Site rebuild started")))
      (redirect conn (format nil "/app/~A/admin/settings" slug)))))
