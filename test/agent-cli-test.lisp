;;;; test/crucible-works/agent-cli-test.lisp — CLI agent command tests
;;;; Phase 32C
(in-package :crucible-works.test)

(defsuite :crucible-works-agent-cli)

;;; --- Command registration ---

(deftest test-agent-chat-command-registered
  (is-not-nil (cauldron.cli:find-command "agent chat")))

(deftest test-agent-conversations-command-registered
  (is-not-nil (cauldron.cli:find-command "agent conversations")))

(deftest test-agent-history-command-registered
  (is-not-nil (cauldron.cli:find-command "agent history")))

;;; --- Command options ---

(deftest test-agent-chat-requires-company
  (let ((cmd (cauldron.cli:find-command "agent chat")))
    (is-not-nil cmd)
    (let ((opts (cauldron.cli::cli-command-options cmd)))
      (is (find "--company" opts :test #'string= :key #'first)))))

(deftest test-agent-chat-has-model-option
  (let ((cmd (cauldron.cli:find-command "agent chat")))
    (is-not-nil cmd)
    (let ((opts (cauldron.cli::cli-command-options cmd)))
      (is (find "--model" opts :test #'string= :key #'first)))))

;;; --- Function existence ---

(deftest test-agent-repl-exists
  (is (fboundp 'crucible-works::agent-repl)))
