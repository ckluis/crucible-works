;;;; test/crucible-works/platform-test.lisp — Unit tests for platform helpers
(in-package :crucible-works.test)

(defsuite :crucible-works-platform)

(deftest test-slugify-simple
  (is-equal "acme-corp" (crucible-works::slugify "Acme Corp")))

(deftest test-slugify-special-chars
  (is-equal "hello-world" (crucible-works::slugify "Hello, World!")))

(deftest test-slugify-consecutive-specials
  (is-equal "a-b" (crucible-works::slugify "a---b")))

(deftest test-slugify-leading-trailing
  (is-equal "abc" (crucible-works::slugify "  abc  ")))

(deftest test-slug-to-schema-name
  (is-equal "company_acme_corp" (crucible-works::slug-to-schema-name "acme-corp")))

(deftest test-slug-to-schema-name-no-hyphens
  (is-equal "company_acme" (crucible-works::slug-to-schema-name "acme")))
