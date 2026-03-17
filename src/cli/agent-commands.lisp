;;;; cli/agent-commands.lisp — Platform agent CLI commands
;;;; Phase 34C: Updated to use cauldron.llm
(in-package :crucible-works)

;;; --- Interactive REPL ---

(defun agent-repl (conn provider tools &key conversation-id agent-name)
  "Interactive agent REPL. Reads from *standard-input*, prints responses."
  (format t "~%Agent ready. Type /quit to exit, /tools to list tools, /help for commands.~%~%")
  (loop
    (format t "agent> ")
    (finish-output)
    (let ((line (read-line *standard-input* nil nil)))
      (when (null line) (return 0))
      (let ((input (string-trim '(#\Space #\Tab #\Newline) line)))
        (cond
          ((or (string= input "/quit") (string= input "/exit"))
           (format t "~%Goodbye.~%")
           (return 0))
          ((string= input "/tools")
           (format t "~%Available tools (~A):~%" (length tools))
           (dolist (tool tools)
             (format t "  ~A~A — ~A~%"
                     (cauldron.llm:agent-tool-name tool)
                     (if (cauldron.llm:agent-tool-destructive-p tool) " [destructive]" "")
                     (cauldron.llm:agent-tool-description tool)))
           (terpri))
          ((string= input "/history")
           (when conversation-id
             (let ((messages (cauldron.llm:get-conversation-messages conn conversation-id)))
               (dolist (msg messages)
                 (let ((role (gethash "role" msg))
                       (content (gethash "content" msg)))
                   (format t "~A: ~A~%" role (or content ""))))
               (terpri))))
          ((string= input "/new")
           (setf conversation-id nil)
           (format t "Started new conversation.~%"))
          ((string= input "/conversations")
           (let ((convos (cauldron.llm:list-conversations conn)))
             (format t "~%Recent conversations:~%")
             (dolist (c convos)
               (format t "  #~A: ~A (~A, ~A tokens)~%"
                       (gethash "id" c)
                       (or (gethash "title" c) "Untitled")
                       (or (gethash "agent_name" c) "default")
                       (or (gethash "total_tokens" c) 0)))
             (terpri)))
          ((string= input "/help")
           (format t "~%Commands:~%")
           (format t "  /tools          — list available tools~%")
           (format t "  /history        — show conversation history~%")
           (format t "  /new            — start new conversation~%")
           (format t "  /conversations  — list past conversations~%")
           (format t "  /quit           — exit agent~%~%"))
          ((string= input "")
           nil)
          (t
           ;; Send to agent
           (handler-case
               (multiple-value-bind (response new-conv-id)
                   (run-agent-turn conn provider input
                               :conversation-id conversation-id
                               :tools tools
                               :agent-name agent-name)
                 (when new-conv-id
                   (setf conversation-id new-conv-id))
                 (format t "~%~A~%~%" response))
             (error (e)
               (format t "~%Error: ~A~%~%" e)))))))))

;;; --- CLI Commands ---

;; cauldron agent chat --company SLUG [--model MODEL] [--conversation ID] [--agent NAME] [message]
(cauldron.cli:defcommand "agent chat"
  (:description "Chat with the AI agent (platform mode, cross-tenant)"
   :options (("--company" :required t :description "Company slug")
             ("--model" :description "LLM model (default: claude-sonnet-4-20250514)")
             ("--conversation" :description "Resume conversation by ID")
             ("--agent" :description "Agent name (loads direction from KB)")))
  (let* ((slug (cauldron.cli:get-arg args "--company"))
         (model (cauldron.cli:get-arg args "--model"))
         (conv-id-str (cauldron.cli:get-arg args "--conversation"))
         (agent-name (or (cauldron.cli:get-arg args "--agent") "default"))
         (positional (cauldron.cli:get-arg args :positional))
         (conv-id (when conv-id-str
                    (parse-integer conv-id-str :junk-allowed t))))
    (with-company-context (conn schema slug cauldron.cli:*cli-pool*)
      (declare (ignore schema))
      ;; Generate tools (platform mode — no RBAC wrapping)
      (let* ((tools (generate-all-tools conn))
             (provider (cauldron.llm:make-claude-provider :model model)))
        (if positional
            ;; Single-shot mode
            (handler-case
                (multiple-value-bind (response _)
                    (run-agent-turn conn provider positional
                                :conversation-id conv-id
                                :tools tools
                                :agent-name agent-name)
                  (declare (ignore _))
                  (cauldron.cli:emit :data (list (cons "response" response))
                                     :message response)
                  0)
              (error (e)
                (cauldron.cli:emit-error (format nil "Agent error: ~A" e))
                1))
            ;; Interactive REPL mode
            (agent-repl conn provider tools
                        :conversation-id conv-id
                        :agent-name agent-name))))))

;; cauldron agent conversations --company SLUG [--limit N]
(cauldron.cli:defcommand "agent conversations"
  (:description "List agent conversations"
   :options (("--company" :required t :description "Company slug")
             ("--limit" :description "Max conversations (default 20)")))
  (let ((slug (cauldron.cli:get-arg args "--company"))
        (limit-str (cauldron.cli:get-arg args "--limit")))
    (with-company-context (conn schema slug cauldron.cli:*cli-pool*)
      (declare (ignore schema))
      (let* ((limit (if limit-str (parse-integer limit-str :junk-allowed t) 20))
             (convos (cauldron.llm:list-conversations conn :limit limit)))
        (cauldron.cli:emit :data convos)
        0))))

;; cauldron agent history --company SLUG --id ID
(cauldron.cli:defcommand "agent history"
  (:description "Show conversation message history"
   :options (("--company" :required t :description "Company slug")
             ("--id" :required t :description "Conversation ID")))
  (let ((slug (cauldron.cli:get-arg args "--company"))
        (id-str (cauldron.cli:get-arg args "--id")))
    (with-company-context (conn schema slug cauldron.cli:*cli-pool*)
      (declare (ignore schema))
      (let* ((conv-id (parse-integer id-str :junk-allowed t))
             (messages (cauldron.llm:get-conversation-messages conn conv-id)))
        (cauldron.cli:emit :data messages)
        0))))
