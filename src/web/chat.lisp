;;;; web/chat.lisp — Tenant agent web chat (LiveView)
;;;; Phase 32D: Dual Agent Runtime
(in-package :crucible-works)

;;; --- Background Agent Execution ---

(defun run-tenant-agent-async (pool slug user-id role conversation-id user-message &key agent-name model)
  "Spawn background thread to execute agent-turn with tenant RBAC scoping.
Broadcasts result via PubSub when complete."
  (let ((topic (format nil "agent:~A:~A" slug (or conversation-id "new"))))
    (cauldron.runtime:spawn "agent-turn"
      (lambda ()
        (handler-case
            (cauldron.db:with-pool-connection (conn pool)
              (let* ((company (find-company-by-slug conn slug))
                     (schema-name (when company (gethash "schema_name" company))))
                (when schema-name
                  (cauldron.db:set-search-path conn schema-name "public")
                  (unwind-protect
                      (let* ((tools (wrap-tools-with-rbac
                                     (generate-all-tools conn)
                                     role))
                             (provider (cauldron.llm:make-claude-provider :model model)))
                        (multiple-value-bind (response new-conv-id)
                            (run-agent-turn conn provider user-message
                                        :conversation-id conversation-id
                                        :tools tools
                                        :agent-name (or agent-name "default"))
                          (handler-case
                              (cauldron.ether:broadcast
                               cauldron.ether:*pubsub* topic
                               (let ((ht (make-hash-table :test 'equal)))
                                 (setf (gethash "type" ht) "agent-response"
                                       (gethash "conversation_id" ht) new-conv-id
                                       (gethash "content" ht) response
                                       (gethash "user_id" ht) user-id)
                                 ht))
                            (error () nil))))
                    (cauldron.db:execute-sql conn "SET search_path TO public")))))
          (error (e)
            (handler-case
                (cauldron.ether:broadcast
                 cauldron.ether:*pubsub* topic
                 (let ((ht (make-hash-table :test 'equal)))
                   (setf (gethash "type" ht) "agent-error"
                         (gethash "error" ht) (format nil "~A" e)
                         (gethash "user_id" ht) user-id)
                   ht))
              (error () nil))))))))

;;; --- Chat Page Handler ---

(defun chat-page (conn)
  "GET /app/:slug/chat — Render the agent chat page with LiveView component."
  (let* ((slug (cdr (assoc "slug" (cauldron.crucible:conn-params conn) :test #'string=)))
         (user (cauldron.crucible:conn-get-assign conn :current-user))
         (user-name (when user (gethash "name" user))))
    (app-layout conn "AI Agent"
      (cauldron.alembic:html
        (:div :class "chat-container"
          (:div :class "chat-header"
            (:h2 "AI Agent")
            (:p :class "text-muted"
              (format nil "Ask questions about your data. Logged in as ~A." (or user-name "user"))))
          (:div :id "agent-chat"
            :data-scry-island "agent-chat"
            :data-slug slug
            (:p :class "text-muted" "Loading chat...")))
        (:style "
.chat-container{max-width:800px;margin:0 auto;padding:24px 0}
.chat-header{margin-bottom:24px}
.chat-header h2{font-size:1.5rem;font-weight:600;margin-bottom:4px}
.chat-messages{
  min-height:400px;max-height:600px;overflow-y:auto;
  border:1px solid #2a2a3e;border-radius:8px;padding:16px;margin-bottom:16px;
  background:#0d0d14;
}
.chat-msg{margin-bottom:16px;padding:12px 16px;border-radius:8px;max-width:85%}
.chat-msg.user{background:#1a1a2e;margin-left:auto;text-align:right}
.chat-msg.assistant{background:#141420}
.chat-msg .role{font-size:0.75rem;color:#706d66;margin-bottom:4px;text-transform:uppercase}
.chat-msg .content{white-space:pre-wrap;line-height:1.5}
.chat-tool{font-size:0.8rem;color:#c4841d;padding:4px 0}
.chat-input-row{display:flex;gap:8px}
.chat-input{
  flex:1;padding:12px 16px;background:#1a1a2e;border:1px solid #2a2a3e;
  border-radius:8px;color:#e8e6e0;font-size:1rem;outline:none;
}
.chat-input:focus{border-color:#c4841d}
.chat-send{
  padding:12px 24px;background:#c4841d;color:#0a0a0f;border:none;
  border-radius:8px;font-weight:600;cursor:pointer;
}
.chat-send:hover{background:#d4941d}
.chat-send:disabled{opacity:0.5;cursor:not-allowed}
.chat-loading{text-align:center;padding:16px;color:#706d66}
")))))

;;; --- Scry LiveView Component ---

(cauldron.scry:defscry :agent-chat
  :mount (lambda (params session socket)
    (declare (ignore session socket))
    (let ((slug (or (gethash "slug" params) "")))
      (list :slug slug :messages nil :input "" :loading nil
            :conversation-id nil :error nil)))
  :render (lambda (assigns)
    (let ((messages (getf assigns :messages))
          (loading (getf assigns :loading))
          (error-msg (getf assigns :error)))
      `(:div :class "chat-widget"
         (:div :class "chat-messages" :id "chat-messages"
           ,@(mapcar (lambda (msg)
                       (let ((role (getf msg :role))
                             (content (getf msg :content)))
                         `(:div :class ,(format nil "chat-msg ~A" role)
                            (:div :class "role" ,role)
                            (:div :class "content" ,content))))
                     messages)
           ,(when loading
              '(:div :class "chat-loading" "Thinking..."))
           ,(when error-msg
              `(:div :class "chat-msg assistant"
                 (:div :class "role" "error")
                 (:div :class "content" ,error-msg))))
         (:form :class "chat-input-row" :scry-submit "send"
           (:input :type "text" :name "message" :class "chat-input"
                   :placeholder "Ask about your data..."
                   :autocomplete "off"
                   :disabled ,(if loading "disabled" nil))
           (:button :type "submit" :class "chat-send"
                    :disabled ,(if loading "disabled" nil)
                    "Send")))))
  :handle-event (lambda (event assigns)
    (cond
      ((string= event "send")
       (let* ((payload (getf assigns :payload))
              (message (when (hash-table-p payload)
                         (gethash "message" payload))))
         (if (and message (> (length message) 0))
             (let ((messages (getf assigns :messages)))
               (list :slug (getf assigns :slug)
                     :messages (append messages
                                       (list (list :role "user" :content message)))
                     :input ""
                     :loading t
                     :conversation-id (getf assigns :conversation-id)
                     :error nil))
             assigns)))
      (t assigns)))
  :handle-info (lambda (info assigns)
    (let ((msg-type (when (hash-table-p info) (gethash "type" info))))
      (cond
        ((and msg-type (string= msg-type "agent-response"))
         (let ((content (gethash "content" info))
               (conv-id (gethash "conversation_id" info))
               (messages (getf assigns :messages)))
           (list :slug (getf assigns :slug)
                 :messages (append messages
                                   (list (list :role "assistant" :content content)))
                 :input ""
                 :loading nil
                 :conversation-id conv-id
                 :error nil)))
        ((and msg-type (string= msg-type "agent-error"))
         (list :slug (getf assigns :slug)
               :messages (getf assigns :messages)
               :input ""
               :loading nil
               :conversation-id (getf assigns :conversation-id)
               :error (gethash "error" info)))
        (t assigns)))))
