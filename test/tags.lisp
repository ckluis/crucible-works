;;;; test/tags.lisp — Suite tag registry for Crucible Works
;;;; All suites default to :unit unless explicitly tagged here.

(in-package :crucible-works.test)

;;; All Crucible Works tests are unit tests (they mock DB interactions).
;;; No integration tag overrides needed.
