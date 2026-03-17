;;;; cli/user-commands.lisp — CLI commands for user management
(in-package :crucible-works)

;; cauldron user create --email EMAIL --name NAME --password PASSWORD
(cauldron.cli:defcommand "user create"
  (:description "Create a new user"
   :options (("--email" :required t :description "User email address")
             ("--name" :required t :description "User display name")
             ("--password" :required t :description "User password")))
  (let ((email (cauldron.cli:get-arg args "--email"))
        (name (cauldron.cli:get-arg args "--name"))
        (password (cauldron.cli:get-arg args "--password")))
    (cauldron.db:with-pool-connection (conn cauldron.cli:*cli-pool*)
      (handler-case
          (let ((user (create-user conn :email email :name name :password password)))
            ;; Remove password_hash from output
            (remhash "password_hash" user)
            (cauldron.cli:emit :data user :message "User created")
            0)
        (cauldron.db:pg-error (e)
          (cauldron.cli:emit-error
           (format nil "Failed to create user: ~A" (cauldron.db:pg-error-message e))
           :use-hint "cauldron user list")
          1)))))

;; cauldron user list [--limit N] [--offset N]
(cauldron.cli:defcommand "user list"
  (:description "List all users"
   :options (("--limit" :default "50" :description "Max results")
             ("--offset" :default "0" :description "Offset for pagination")))
  (let ((limit (parse-integer (cauldron.cli:get-arg args "--limit" "50") :junk-allowed t))
        (offset (parse-integer (cauldron.cli:get-arg args "--offset" "0") :junk-allowed t)))
    (cauldron.db:with-pool-connection (conn cauldron.cli:*cli-pool*)
      (let ((users (list-users conn :limit limit :offset offset)))
        ;; Strip password hashes from output
        (dolist (u users)
          (remhash "password_hash" u))
        (cauldron.cli:emit :data users)
        0))))
