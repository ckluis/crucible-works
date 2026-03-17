;;;; agent/loop.lisp — Prompt assembly + app-specific agent wrapper
;;;; Phase 34C: Conversation CRUD, message format, and agent-turn moved to cauldron.llm
(in-package :crucible-works)

;;; --- Prompt Assembly ---

(defun build-agent-system-prompt (conn &key agent-name)
  "Build a complete system prompt with agent direction, schema, and instructions."
  (let ((result (make-array 0 :element-type 'character :adjustable t :fill-pointer 0)))
    ;; Agent-specific direction (from KB docs at /agents/{name})
    (when agent-name
      (let ((agent-prompt (build-agent-prompt conn agent-name)))
        (when (and agent-prompt (> (length agent-prompt) 0))
          (loop for c across agent-prompt do (vector-push-extend c result))
          (loop for c across (format nil "~%~%") do (vector-push-extend c result)))))
    ;; Schema information
    (let* ((schema (export-schema-json conn))
           (schema-json (cauldron.json:encode schema))
           (schema-section (format nil "# Data Schema~%~%```json~%~A~%```~%~%" schema-json)))
      (loop for c across schema-section do (vector-push-extend c result)))
    ;; Relation graph summary
    (handler-case
        (let ((relations (list-schema-relations conn)))
          (when relations
            (let ((rel-section (format nil "# Object Relations~%~%")))
              (loop for c across rel-section do (vector-push-extend c result)))
            (dolist (rel relations)
              (let ((line (format nil "- ~A ~A ~A (via ~A)~%"
                                  (gethash "source_object" rel)
                                  (gethash "relation_type" rel)
                                  (gethash "target_object" rel)
                                  (gethash "foreign_key" rel))))
                (loop for c across line do (vector-push-extend c result))))
            (loop for c across (format nil "~%") do (vector-push-extend c result))))
      (error () nil))
    ;; Tool usage instructions
    (let ((instructions "# Instructions

You are an AI assistant with access to tools for managing business data.
Use the tools provided to answer questions and perform actions.
Always confirm destructive actions (delete) before executing.
When listing records, summarize key fields rather than dumping raw data.
If a tool returns an error, explain the issue to the user.
"))
      (loop for c across instructions do (vector-push-extend c result)))
    (coerce result 'string)))

;;; --- App-specific Agent Wrapper ---

(defun run-agent-turn (conn provider user-message &key conversation-id tools agent-name (max-rounds 10))
  "Execute an agent turn with Crucible Works system prompt.
Thin wrapper around cauldron.llm:agent-turn that builds the app-specific system prompt."
  (let ((system-prompt (build-agent-system-prompt conn :agent-name agent-name)))
    (cauldron.llm:agent-turn conn provider user-message
      :conversation-id conversation-id :tools tools
      :system-prompt system-prompt :max-rounds max-rounds)))
