#!/usr/bin/env sbcl --script
;;;; run-tests.lisp — Crucible Works test orchestrator
;;;; Requires Cauldron framework on ASDF path.
;;;;
;;;; Usage:
;;;;   sbcl --script run-tests.lisp              — all tests
;;;;   sbcl --script run-tests.lisp --unit       — unit tests only
;;;;   sbcl --script run-tests.lisp --quiet      — suppress per-test output

(require :asdf)

;; Add this project to ASDF search path
(push (truename ".") asdf:*central-registry*)

;; Add Cauldron framework (check CAULDRON_DIR env var, then ../cauldron)
(let* ((env-dir (sb-ext:posix-getenv "CAULDRON_DIR"))
       (cauldron-dir (if env-dir
                        (truename (pathname env-dir))
                        (let ((default (merge-pathnames "../cauldron/" (truename "."))))
                          (when (probe-file default) default)))))
  (if cauldron-dir
      (progn
        (push cauldron-dir asdf:*central-registry*)
        (format t "~&Cauldron framework: ~A~%" cauldron-dir))
      (progn
        (format *error-output* "~%ERROR: Cauldron framework not found.~%")
        (format *error-output* "Set CAULDRON_DIR or clone to ../cauldron~%")
        (format *error-output* "  git clone https://github.com/ckluis/cauldron.git ../cauldron~%")
        (sb-ext:exit :code 2))))

;;; --- Argument parsing ---

(defun parse-args (argv)
  (let ((mode :default) (quiet nil) (i 0))
    (loop while (< i (length argv))
          for arg = (nth i argv)
          do (cond
               ((string= arg "--unit") (setf mode :unit))
               ((string= arg "--quiet") (setf quiet t)))
             (incf i))
    (list :mode mode :quiet quiet)))

;;; --- Load system ---

(handler-case
    (asdf:load-system "crucible-works/test")
  (error (c)
    (format *error-output* "~%LOAD FAILED: ~A~%" c)
    (sb-ext:exit :code 2)))

;;; --- Main ---

(let* ((argv (rest sb-ext:*posix-argv*))
       (opts (parse-args argv))
       (mode (getf opts :mode))
       (quiet (getf opts :quiet)))

  (when quiet
    (setf crucible-works.test:*verbose* nil))

  (let ((suites (sort (loop for k being the hash-keys of crucible-works.test::*suites*
                            collect k)
                      #'string< :key #'symbol-name)))
    (multiple-value-bind (total passed failed)
        (crucible-works.test:run-suites suites :verbose (not quiet))
      (declare (ignore total passed))
      (when (plusp failed)
        (sb-ext:exit :code 1))
      (sb-ext:exit :code 0))))
