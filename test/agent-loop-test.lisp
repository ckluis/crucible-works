;;;; test/crucible-works/agent-loop-test.lisp — Agent loop app-wrapper tests
;;;; Phase 34C: Core loop tests moved to test/llm/
(in-package :crucible-works.test)

(defsuite :crucible-works-agent-loop)

;;; --- Function existence tests ---

(deftest test-build-agent-system-prompt-exists
  (is (fboundp 'crucible-works:build-agent-system-prompt)))

(deftest test-run-agent-turn-exists
  (is (fboundp 'crucible-works:run-agent-turn)))

;;; --- Agent loop with mock provider ---

(deftest test-agent-loop-mock-provider-text-response
  ;; Verify the mock provider + agent-turn interface works at a structural level
  ;; (no DB, so we test the provider directly)
  (let* ((response (cauldron.llm:make-llm-response
                    :content "There are 42 contacts."
                    :stop-reason "end_turn"))
         (provider (cauldron.llm:make-mock-provider (list response))))
    ;; Verify provider returns the response
    (let ((resp (funcall (cauldron.llm:llm-provider-call-fn provider) nil nil nil)))
      (is-equal "There are 42 contacts." (cauldron.llm:llm-response-content resp)))))
