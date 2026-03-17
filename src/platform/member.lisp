;;;; platform/member.lisp — Company membership operations
(in-package :crucible-works)

(defun add-member (conn &key user-id company-id (role "member"))
  "Add a user as a member of a company. Returns membership hash-table."
  (unless (and user-id company-id)
    (error "add-member requires :user-id and :company-id"))
  (first
   (cauldron.db:query conn
     "INSERT INTO company_members (user_id, company_id, role) VALUES ($1, $2, $3) RETURNING *"
     user-id company-id role)))

(defun remove-member (conn &key user-id company-id)
  "Remove a user's membership from a company."
  (unless (and user-id company-id)
    (error "remove-member requires :user-id and :company-id"))
  (cauldron.db:execute-sql conn
    "DELETE FROM company_members WHERE user_id = $1 AND company_id = $2"
    user-id company-id))

(defun list-members (conn company-id &key (limit 50))
  "List members of a company with user info (JOIN). Returns list of hash-tables."
  (cauldron.db:query conn
    "SELECT cm.id, cm.user_id, cm.company_id, cm.role, cm.created_at,
            u.email, u.name
     FROM company_members cm
     JOIN users u ON u.id = cm.user_id
     WHERE cm.company_id = $1
     ORDER BY cm.created_at
     LIMIT $2"
    company-id limit))

(defun check-membership (conn &key user-id company-id)
  "Return membership record or NIL."
  (unless (and user-id company-id)
    (error "check-membership requires :user-id and :company-id"))
  (first
   (cauldron.db:query conn
     "SELECT * FROM company_members WHERE user_id = $1 AND company_id = $2"
     user-id company-id)))

(defun check-role (conn &key user-id company-id role)
  "Return T if user has the specified role in company."
  (unless (and user-id company-id role)
    (error "check-role requires :user-id, :company-id, and :role"))
  (let ((member (first
                 (cauldron.db:query conn
                   "SELECT role FROM company_members WHERE user_id = $1 AND company_id = $2"
                   user-id company-id))))
    (when member
      (string= (gethash "role" member) role))))

;;; --- Role hierarchy ---
;;; owner > admin > member > viewer

(defvar *role-hierarchy*
  '("owner" "admin" "member" "viewer")
  "Roles ordered from most privileged to least.")

(defun role-level (role)
  "Return the privilege level for a role (lower = more privileged)."
  (or (position role *role-hierarchy* :test #'string-equal)
      (length *role-hierarchy*)))

(defun role-at-least-p (user-role required-role)
  "Return T if USER-ROLE is at least as privileged as REQUIRED-ROLE."
  (<= (role-level user-role) (role-level required-role)))

(defun update-member-role (conn &key user-id company-id role)
  "Update a member's role. Returns updated membership or NIL."
  (unless (and user-id company-id role)
    (error "update-member-role requires :user-id, :company-id, and :role"))
  (unless (member role *role-hierarchy* :test #'string-equal)
    (error "Invalid role ~S. Must be one of: ~{~A~^, ~}" role *role-hierarchy*))
  (first
   (cauldron.db:query conn
     "UPDATE company_members SET role = $1 WHERE user_id = $2 AND company_id = $3 RETURNING *"
     role user-id company-id)))
