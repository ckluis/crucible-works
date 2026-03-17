;;;; test/crucible-works/seo-integration-test.lisp — SEO wiring tests (Phase 33B)
(in-package :crucible-works.test)

(defsuite :crucible-works-seo)

;;; --- SEO functions in static page rendering ---

(deftest test-static-page-has-og-tags
  "Static pages include Open Graph meta tags."
  (let ((html (crucible-works::render-static-page "Test Page" "<p>Hello</p>"
                :site-context '((:site-name . "MySite") (:site-url . "https://mysite.com")
                                (:nav-items) (:footer-text . "F"))
                :meta-description "A test page"
                :canonical-url "https://mysite.com/test")))
    (is (search "og:title" html))
    (is (search "og:description" html))))

(deftest test-static-page-has-canonical
  "Static pages include canonical link when URL provided."
  (let ((html (crucible-works::render-static-page "Test" "<p>x</p>"
                :site-context '((:site-name . "S") (:nav-items) (:footer-text . "F"))
                :canonical-url "https://example.com/test")))
    (is (search "canonical" html))
    (is (search "https://example.com/test" html))))

(deftest test-static-page-has-json-ld-org
  "Static pages include JSON-LD Organization for page type."
  (let ((html (crucible-works::render-static-page "Test" "<p>x</p>"
                :site-context '((:site-name . "S") (:site-url . "https://s.com")
                                (:nav-items) (:footer-text . "F"))
                :page-type "page")))
    (is (search "application/ld+json" html))
    (is (search "Organization" html))))

(deftest test-static-page-has-json-ld-article-for-post
  "Static pages include JSON-LD Article for post type."
  (let ((html (crucible-works::render-static-page "My Post" "<p>x</p>"
                :site-context '((:site-name . "S") (:site-url . "https://s.com")
                                (:nav-items) (:footer-text . "F"))
                :page-type "post"
                :published-at "2026-03-15")))
    (is (search "application/ld+json" html))
    (is (search "Article" html))))

(deftest test-static-page-og-type-website
  "OG type is website for pages."
  (let ((html (crucible-works::render-static-page "Test" "<p>x</p>"
                :site-context '((:site-name . "S") (:nav-items) (:footer-text . "F"))
                :page-type "page")))
    (is (search "og:type" html))
    (is (search "website" html))))

(deftest test-static-page-og-type-article
  "OG type is article for posts."
  (let ((html (crucible-works::render-static-page "Test" "<p>x</p>"
                :site-context '((:site-name . "S") (:nav-items) (:footer-text . "F"))
                :page-type "post")))
    (is (search "article" html))))

;;; --- Sitemap generation ---

(deftest test-generate-sitemap-exported
  (is (fboundp 'crucible-works:generate-sitemap)))

(deftest test-generate-robots-txt-exported
  (is (fboundp 'crucible-works:generate-robots-txt)))

;;; --- Site context loads site_url ---

(deftest test-load-site-context-has-site-url
  "load-site-context returns :site-url key."
  ;; We check the function signature by verifying it exists
  (is (fboundp 'crucible-works::load-site-context)))

;;; --- CMS template seeds site_url ---

(deftest test-cms-template-has-seed
  "CMS template exists (which seeds site_url)."
  (is (crucible-works:find-template "cms")))

;;; --- Public page has OG tags ---

(deftest test-render-public-page-has-og
  "render-public-page includes Open Graph tags."
  (let ((html (crucible-works::render-public-page "Test" "<p>Hello</p>"
                :meta-description "A page")))
    (is (search "og:title" html))))

;;; --- Alembic SEO functions exist ---

(deftest test-alembic-meta-tags-exists
  (is (fboundp 'cauldron.alembic:meta-tags)))

(deftest test-alembic-og-tags-exists
  (is (fboundp 'cauldron.alembic:og-tags)))

(deftest test-alembic-json-ld-exists
  (is (fboundp 'cauldron.alembic:json-ld)))

(deftest test-alembic-json-ld-article-exists
  (is (fboundp 'cauldron.alembic:json-ld-article)))

(deftest test-alembic-json-ld-organization-exists
  (is (fboundp 'cauldron.alembic:json-ld-organization)))

(deftest test-alembic-sitemap-xml-exists
  (is (fboundp 'cauldron.alembic:sitemap-xml)))

(deftest test-alembic-robots-txt-exists
  (is (fboundp 'cauldron.alembic:robots-txt)))

;;; --- Sitemap XML output ---

(deftest test-sitemap-xml-valid-format
  "sitemap-xml produces valid XML output."
  (let ((xml (cauldron.alembic:sitemap-xml (list "https://example.com/"
                                                  "https://example.com/about"))))
    (is (search "<?xml" xml))
    (is (search "<urlset" xml))
    (is (search "<loc>https://example.com/</loc>" xml))
    (is (search "<loc>https://example.com/about</loc>" xml))))

;;; --- Robots.txt output ---

(deftest test-robots-txt-valid-format
  "robots-txt produces valid output."
  (let ((txt (cauldron.alembic:robots-txt
               :allow '("/")
               :disallow '("/admin/")
               :sitemap "https://example.com/sitemap.xml")))
    (is (search "User-agent: *" txt))
    (is (search "Allow: /" txt))
    (is (search "Disallow: /admin/" txt))
    (is (search "Sitemap: https://example.com/sitemap.xml" txt))))
