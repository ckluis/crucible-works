;;;; platform/user.lisp — User CRUD operations
(in-package :crucible-works)

(defun create-user (conn &key email name password)
  "Create a user. Hashes password with bcrypt. Returns user hash-table or signals error."
  (unless (and email name password)
    (error "create-user requires :email, :name, and :password"))
  (let ((password-hash (cauldron.crucible:hash-password password)))
    (first
     (cauldron.db:query conn
       "INSERT INTO users (email, name, password_hash) VALUES ($1, $2, $3) RETURNING *"
       email name password-hash))))

(defun find-user-by-email (conn email)
  "Find a user by email. Returns hash-table or NIL."
  (first
   (cauldron.db:query conn
     "SELECT * FROM users WHERE email = $1"
     email)))

(defun find-user-by-id (conn id)
  "Find a user by ID. Returns hash-table or NIL."
  (first
   (cauldron.db:query conn
     "SELECT * FROM users WHERE id = $1"
     id)))

(defun list-users (conn &key (limit 50) (offset 0))
  "List users with pagination. Returns list of hash-tables."
  (cauldron.db:query conn
    "SELECT * FROM users ORDER BY id LIMIT $1 OFFSET $2"
    limit offset))

(defun update-user-password (conn user-id new-password)
  "Hash NEW-PASSWORD and update the user's password_hash. Returns updated user."
  (let ((password-hash (cauldron.crucible:hash-password new-password)))
    (first
     (cauldron.db:query conn
       "UPDATE users SET password_hash = $1 WHERE id = $2 RETURNING *"
       password-hash user-id))))

(defun update-user-profile (conn user-id &key name email)
  "Update user profile fields. Returns updated user hash-table."
  (first
   (cauldron.db:query conn
     "UPDATE users SET name = $1, email = $2 WHERE id = $3 RETURNING *"
     name email user-id)))
