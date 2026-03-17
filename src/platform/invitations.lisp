;;;; platform/invitations.lisp — Team invitation CRUD (Phase 36D)
(in-package :crucible-works)

(defun create-invitation (conn &key company-id inviter-id email role)
  "Create a team invitation. Checks for existing member/pending invite.
Returns the invitation record hash-table."
  (unless (and company-id email)
    (error "create-invitation requires :company-id and :email"))
  ;; Check if already a member
  (let ((existing-user (find-user-by-email conn email)))
    (when existing-user
      (let ((membership (check-membership conn
                          :user-id (gethash "id" existing-user)
                          :company-id company-id)))
        (when membership
          (error "User is already a member of this company.")))))
  ;; Check for pending invitation
  (let ((pending (first
                  (cauldron.db:query conn
                    "SELECT id FROM invitations
                     WHERE company_id = $1 AND email = $2
                       AND accepted_at IS NULL AND expires_at > NOW()"
                    company-id email))))
    (when pending
      (error "A pending invitation already exists for this email.")))
  (let* ((token (cauldron.crypto:generate-token))
         (final-role (or role "member"))
         (expiry-days (or (config :invitation-expiry-days) 7)))
    (first
     (cauldron.db:query conn
       "INSERT INTO invitations (company_id, inviter_id, email, role, token, expires_at)
        VALUES ($1, $2, $3, $4, $5, NOW() + ($6 || ' days')::INTERVAL)
        RETURNING *"
       company-id inviter-id email final-role token expiry-days))))

(defun find-valid-invitation (conn token)
  "Find a valid (unaccepted, unexpired) invitation with company info.
Returns hash-table or NIL."
  (first
   (cauldron.db:query conn
     "SELECT i.*, c.name AS company_name, c.slug AS company_slug
      FROM invitations i
      JOIN companies c ON c.id = i.company_id
      WHERE i.token = $1 AND i.accepted_at IS NULL AND i.expires_at > NOW()"
     token)))

(defun accept-invitation (conn invitation-id user-id)
  "Accept an invitation: mark as accepted and add user as company member."
  (let ((invitation (first
                     (cauldron.db:query conn
                       "UPDATE invitations SET accepted_at = NOW()
                        WHERE id = $1 RETURNING *"
                       invitation-id))))
    (when invitation
      (add-member conn
        :user-id user-id
        :company-id (gethash "company_id" invitation)
        :role (gethash "role" invitation)))))

(defun list-pending-invitations (conn company-id)
  "List pending (unaccepted, unexpired) invitations for a company."
  (cauldron.db:query conn
    "SELECT i.*, u.name AS inviter_name
     FROM invitations i
     LEFT JOIN users u ON u.id = i.inviter_id
     WHERE i.company_id = $1 AND i.accepted_at IS NULL AND i.expires_at > NOW()
     ORDER BY i.created_at DESC"
    company-id))

(defun revoke-invitation (conn invitation-id)
  "Delete an invitation by ID."
  (cauldron.db:execute-sql conn
    "DELETE FROM invitations WHERE id = $1"
    invitation-id))

(defun pending-invitations-for-email (conn email)
  "List pending invitations for a given email address."
  (cauldron.db:query conn
    "SELECT i.*, c.name AS company_name
     FROM invitations i
     JOIN companies c ON c.id = i.company_id
     WHERE i.email = $1 AND i.accepted_at IS NULL AND i.expires_at > NOW()
     ORDER BY i.created_at DESC"
    email))
