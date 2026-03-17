;;;; web/static-gen.lisp — Static HTML file generation from CMS content
;;;; Generates static site files from pages, posts, and settings.
(in-package :crucible-works)

;;; --- Static nav/footer CSS (appended to *public-css* in static pages) ---

(defvar *static-layout-css* "
.site-header{background:#141419;border-bottom:1px solid #2a2a35;padding:16px 24px}
.site-nav{display:flex;gap:24px;align-items:center;max-width:720px;margin:0 auto}
.site-nav a{color:#e8e6e0;font-size:0.9rem}
.site-nav a:hover{color:#c4841d}
.site-nav .brand{font-weight:700;font-size:1.1rem;color:#c4841d}
.site-footer{margin-top:64px;padding:24px;border-top:1px solid #e5e7eb;
  color:#9ca3af;font-size:0.85rem;text-align:center}
")

;;; --- Output directory ---

(defun site-output-dir (schema-name)
  "Return the output directory for a tenant's static site. Ensures it exists."
  (let ((dir (format nil "data/sites/~A/" schema-name)))
    (ensure-directories-exist dir)
    dir))

;;; --- Site context ---

(defun load-site-context (db-conn)
  "Read site_settings, menus, and menu_items to build site context alist.
Returns (:site-name . ...) (:site-description . ...) (:nav-items . ...) (:footer-text . ...)."
  (let ((settings (ignore-errors
                    (cauldron.db:query db-conn "SELECT * FROM site_settings")))
        (menu-items (ignore-errors
                      (cauldron.db:query db-conn
                        "SELECT mi.* FROM menu_items mi JOIN menus m ON m.id = mi.menu_id ORDER BY mi.position"))))
    (let ((site-name "Site")
          (site-description "")
          (footer-text "Powered by Crucible Works")
          (site-url ""))
      ;; Extract settings
      (dolist (row (or settings nil))
        (let ((key (gethash "key" row))
              (val (gethash "value" row)))
          (cond
            ((string= key "site_name") (setf site-name val))
            ((string= key "site_description") (setf site-description val))
            ((string= key "footer_text") (setf footer-text val))
            ((string= key "site_url") (setf site-url val)))))
      ;; Build nav items as (label . url) pairs
      (let ((nav (mapcar (lambda (mi)
                           (cons (or (gethash "label" mi) "Link")
                                 (or (gethash "url" mi) "/")))
                         (or menu-items nil))))
        (list (cons :site-name site-name)
              (cons :site-description site-description)
              (cons :site-url site-url)
              (cons :nav-items nav)
              (cons :footer-text footer-text))))))

;;; --- Static page rendering ---

(defun render-static-page (title body-html &key site-context meta-description has-islands
                                                  canonical-url og-image page-type published-at)
  "Build a complete HTML document string for a static page.
Includes SEO meta tags, Open Graph tags, and JSON-LD structured data."
  (let ((site-name (or (cdr (assoc :site-name site-context)) "Site"))
        (nav-items (cdr (assoc :nav-items site-context)))
        (footer-text (or (cdr (assoc :footer-text site-context)) "Powered by Crucible Works"))
        (schema (or (cdr (assoc :schema site-context)) ""))
        (site-url (or (cdr (assoc :site-url site-context)) "")))
    (cauldron.alembic:html
      (cauldron.alembic:raw "<!DOCTYPE html>")
      (:html :lang "en"
        (:head
          (:meta :charset "utf-8")
          (:meta :name "viewport" :content "width=device-width, initial-scale=1")
          (:title (format nil "~A — ~A" title site-name))
          (when meta-description
            `(:meta :name "description" :content ,meta-description))
          ;; Phase 33B: SEO — canonical + meta tags
          (when canonical-url
            `(:link :rel "canonical" :href ,canonical-url))
          ;; Phase 33B: Open Graph tags
          (cauldron.alembic:og-tags
            :title title
            :description (or meta-description "")
            :url (or canonical-url "")
            :image og-image
            :site-name site-name
            :type (if (string-equal page-type "post") "article" "website"))
          ;; Phase 33B: JSON-LD structured data
          (if (string-equal page-type "post")
              (cauldron.alembic:json-ld-article
                :headline title
                :description (or meta-description "")
                :url (or canonical-url "")
                :image og-image
                :date-published (when published-at (princ-to-string published-at)))
              (cauldron.alembic:json-ld-organization
                :name site-name
                :url site-url
                :description (or meta-description "")))
          (:style (cauldron.alembic:raw (concatenate 'string *public-css* *static-layout-css*))))
        (:body
          (:header :class "site-header"
                   :data-scry-island "site-nav"
                   :data-scry-params (format nil "{\"schema\":\"~A\"}" schema)
            (:nav :class "site-nav"
              (:a :href "/" :class "brand" site-name)
              (mapcar (lambda (item)
                        `(:a :href ,(cdr item) ,(car item)))
                      nav-items)))
          (:main :class "content"
            (:article
              (:h1 title)
              (cauldron.alembic:raw body-html)))
          (:footer :class "site-footer"
                   :data-scry-island "site-footer"
                   :data-scry-params (format nil "{\"schema\":\"~A\"}" schema)
            (:p footer-text))
          (when has-islands
            `(:script (cauldron.alembic:raw
                        ,(concatenate 'string
                           (liveview-js)
                           "
// Auto-discover islands
document.querySelectorAll('[data-scry-island]').forEach(function(el) {
  var name = el.getAttribute('data-scry-island');
  var params = {};
  try { params = JSON.parse(el.getAttribute('data-scry-params') || '{}'); } catch(e) {}
  Scry.connect(name, el.id || name, params);
});
")))))))))

;;; --- File writing helper ---

(defun write-static-file (path html)
  "Write HTML string to PATH, creating directories as needed."
  (ensure-directories-exist path)
  (with-open-file (out path :direction :output :if-exists :supersede
                   :external-format :utf-8)
    (write-string html out))
  path)

;;; --- Page generation ---

(defun generate-static-page (db-conn company page)
  "Generate a static HTML file for a CMS page."
  (let* ((schema-name (gethash "schema_name" company))
         (slug (gethash "slug" page))
         (title (gethash "title" page))
         (body (or (gethash "body" page) ""))
         (meta-desc (gethash "meta_description" page))
         (og-image (gethash "og_image" page))
         (body-html (render-markdown body))
         (has-islands (search ":::island" body))
         (site-ctx (load-site-context db-conn))
         (site-ctx (acons :schema schema-name site-ctx))
         (site-url (or (cdr (assoc :site-url site-ctx)) ""))
         (canonical (when (> (length site-url) 0)
                      (format nil "~A/~A" site-url slug)))
         (html (render-static-page title body-html
                 :site-context site-ctx
                 :meta-description meta-desc
                 :has-islands has-islands
                 :canonical-url canonical
                 :og-image og-image
                 :page-type "page"))
         (path (format nil "~A~A.html" (site-output-dir schema-name) slug)))
    (write-static-file path html)))

;;; --- Post generation ---

(defun generate-static-post (db-conn company post)
  "Generate a static HTML file for a CMS post. Writes to blog/{slug}.html."
  (let* ((schema-name (gethash "schema_name" company))
         (slug (gethash "slug" post))
         (title (gethash "title" post))
         (body (or (gethash "body" post) ""))
         (meta-desc (or (gethash "meta_description" post) (gethash "excerpt" post)))
         (published-at (gethash "published_at" post))
         (body-html (render-markdown body))
         (has-islands (search ":::island" body))
         (site-ctx (load-site-context db-conn))
         (site-ctx (acons :schema schema-name site-ctx))
         (site-url (or (cdr (assoc :site-url site-ctx)) ""))
         (canonical (when (> (length site-url) 0)
                      (format nil "~A/blog/~A" site-url slug)))
         (html (render-static-page title body-html
                 :site-context site-ctx
                 :meta-description meta-desc
                 :has-islands has-islands
                 :canonical-url canonical
                 :page-type "post"
                 :published-at published-at))
         (path (format nil "~Ablog/~A.html" (site-output-dir schema-name) slug)))
    (write-static-file path html)))

;;; --- Blog index ---

(defun generate-blog-index (db-conn company)
  "Generate a blog listing page with links to all published posts."
  (let* ((schema-name (gethash "schema_name" company))
         (posts (cauldron.db:query db-conn
                  "SELECT * FROM posts WHERE status = 'published' ORDER BY published_at DESC"))
         (site-ctx (load-site-context db-conn))
         (site-ctx (acons :schema schema-name site-ctx))
         (cards-html
           (with-output-to-string (s)
             (dolist (post posts)
               (let ((title (or (gethash "title" post) "Untitled"))
                     (slug (gethash "slug" post))
                     (excerpt (or (gethash "excerpt" post)
                                  (gethash "meta_description" post) ""))
                     (date (or (gethash "published_at" post) "")))
                 (format s "<div class=\"blog-card\"><h3><a href=\"/blog/~A\">~A</a></h3><p class=\"blog-date\">~A</p><p>~A</p></div>"
                         (escape-html-str slug)
                         (escape-html-str title)
                         (escape-html-str (princ-to-string date))
                         (escape-html-str excerpt))))))
         (body-html (format nil "~A<div data-scry-island=\"record-list\" data-scry-params='{\"object\":\"posts\",\"schema\":\"~A\",\"layout\":\"cards\"}'></div>"
                            cards-html schema-name))
         (html (render-static-page "Blog" body-html
                 :site-context site-ctx
                 :has-islands t))
         (path (format nil "~Ablog/index.html" (site-output-dir schema-name))))
    (write-static-file path html)))

;;; --- RSS feed ---

(defun generate-static-rss (db-conn company)
  "Generate an RSS XML file for published posts."
  (let* ((schema-name (gethash "schema_name" company))
         (company-name (or (gethash "name" company) "Site"))
         (posts (cauldron.db:query db-conn
                  "SELECT * FROM posts WHERE status = 'published' ORDER BY published_at DESC LIMIT 20"))
         (xml (with-output-to-string (s)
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
         (path (format nil "~Arss.xml" (site-output-dir schema-name))))
    (write-static-file path xml)))

;;; --- Sitemap + robots.txt (Phase 33B) ---

(defun generate-sitemap (db-conn company pages posts)
  "Generate a sitemap.xml from published pages and posts."
  (let* ((schema-name (gethash "schema_name" company))
         (site-ctx (load-site-context db-conn))
         (site-url (or (cdr (assoc :site-url site-ctx)) ""))
         (urls nil))
    ;; Add pages
    (dolist (page pages)
      (let ((slug (gethash "slug" page)))
        (push (list (cons :loc (format nil "~A/~A" site-url slug))
                    (cons :changefreq "weekly")
                    (cons :priority "0.8"))
              urls)))
    ;; Add posts
    (dolist (post posts)
      (let ((slug (gethash "slug" post))
            (published (gethash "published_at" post)))
        (push (list (cons :loc (format nil "~A/blog/~A" site-url slug))
                    (cons :lastmod (when published (princ-to-string published)))
                    (cons :changefreq "monthly")
                    (cons :priority "0.6"))
              urls)))
    ;; Add blog index
    (push (list (cons :loc (format nil "~A/blog" site-url))
                (cons :changefreq "daily")
                (cons :priority "0.7"))
          urls)
    ;; Home page
    (when (> (length site-url) 0)
      (push (list (cons :loc site-url)
                  (cons :changefreq "daily")
                  (cons :priority "1.0"))
            urls))
    (let ((xml (cauldron.alembic:sitemap-xml (nreverse urls)))
          (path (format nil "~Asitemap.xml" (site-output-dir schema-name))))
      (write-static-file path xml))))

(defun generate-robots-txt (db-conn company)
  "Generate a robots.txt file with a link to the sitemap."
  (let* ((schema-name (gethash "schema_name" company))
         (site-ctx (load-site-context db-conn))
         (site-url (or (cdr (assoc :site-url site-ctx)) ""))
         (sitemap-url (when (> (length site-url) 0)
                        (format nil "~A/sitemap.xml" site-url)))
         (txt (cauldron.alembic:robots-txt
                :allow '("/")
                :disallow '("/app/" "/api/")
                :sitemap sitemap-url))
         (path (format nil "~Arobots.txt" (site-output-dir schema-name))))
    (write-static-file path txt)))

;;; --- Full site generation ---

(defun generate-full-site (db-conn company)
  "Generate all static files for a tenant's site. Returns count of files generated."
  (let* ((schema-name (gethash "schema_name" company))
         (count 0)
         (pages (cauldron.db:query db-conn
                  "SELECT * FROM pages WHERE status = 'published'"))
         (posts (cauldron.db:query db-conn
                  "SELECT * FROM posts WHERE status = 'published' ORDER BY published_at DESC")))
    ;; Generate pages
    (dolist (page pages)
      (generate-static-page db-conn company page)
      (incf count))
    ;; Generate posts
    (dolist (post posts)
      (generate-static-post db-conn company post)
      (incf count))
    ;; Blog index
    (generate-blog-index db-conn company)
    (incf count)
    ;; RSS
    (generate-static-rss db-conn company)
    (incf count)
    ;; Phase 33B: Sitemap + robots.txt
    (generate-sitemap db-conn company pages posts)
    (incf count)
    (generate-robots-txt db-conn company)
    (incf count)
    (format t "~&Static site generated for ~A: ~D files~%" schema-name count)
    count))

;;; --- File deletion ---

(defun delete-static-file (schema-name path)
  "Delete a static file at data/sites/{schema-name}/{path}. Silently ignores errors."
  (ignore-errors
    (delete-file (format nil "~A~A" (site-output-dir schema-name) path))))

;;; --- Async regeneration ---

(defun regenerate-page-async (company page)
  "Spawn background thread to regenerate a single page's static file."
  (cauldron.runtime:spawn "static-gen-page"
    (lambda ()
      (cauldron.db:with-pool-connection (db-conn *pool*)
        (let ((schema-name (gethash "schema_name" company)))
          (cauldron.db:execute-sql db-conn
            (format nil "SET search_path TO ~A, public" schema-name))
          (generate-static-page db-conn company page))))))

(defun regenerate-post-async (company post)
  "Spawn background thread to regenerate a post, blog index, and RSS."
  (cauldron.runtime:spawn "static-gen-post"
    (lambda ()
      (cauldron.db:with-pool-connection (db-conn *pool*)
        (let ((schema-name (gethash "schema_name" company)))
          (cauldron.db:execute-sql db-conn
            (format nil "SET search_path TO ~A, public" schema-name))
          (generate-static-post db-conn company post)
          (generate-blog-index db-conn company)
          (generate-static-rss db-conn company))))))

(defun rebuild-site-async (company)
  "Spawn background thread for full site regeneration."
  (cauldron.runtime:spawn "static-gen-full"
    (lambda ()
      (cauldron.db:with-pool-connection (db-conn *pool*)
        (let ((schema-name (gethash "schema_name" company)))
          (cauldron.db:execute-sql db-conn
            (format nil "SET search_path TO ~A, public" schema-name))
          (generate-full-site db-conn company))))))
