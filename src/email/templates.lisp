;;;; email/templates.lisp — HTML email rendering with inline CSS
;;;; Phase 33C: Email-safe HTML templates using cauldron.alembic:html.
(in-package :crucible-works)

;;; --- Email template rendering ---

(defun render-email (template-name &key data)
  "Render an email template by name. Returns HTML string.
DATA is an alist of template variables."
  (funcall (cond
             ((string-equal template-name "notification")       #'email-template-notification)
             ((string-equal template-name "welcome")            #'email-template-welcome)
             ((string-equal template-name "newsletter")         #'email-template-newsletter)
             ((string-equal template-name "password-reset")     #'email-template-password-reset)
             ((string-equal template-name "email-verification") #'email-template-email-verification)
             ((string-equal template-name "invitation")         #'email-template-invitation)
             (t (error "Unknown email template: ~A" template-name)))
           data))

;;; --- Base wrapper ---

(defun email-wrap (title body-html)
  "Wrap email body in a base HTML template with inline CSS."
  (cauldron.alembic:html
    (cauldron.alembic:raw "<!DOCTYPE html>")
    (:html :lang "en"
      (:head
        (:meta :charset "utf-8")
        (:meta :name "viewport" :content "width=device-width, initial-scale=1")
        (:title title))
      (:body :style "margin:0;padding:0;font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Roboto,sans-serif;line-height:1.6;color:#333;background:#f9fafb"
        (:table :width "100%" :cellpadding "0" :cellspacing "0" :style "max-width:600px;margin:0 auto"
          (:tr (:td :style "padding:24px"
            (cauldron.alembic:raw body-html))))))))

;;; --- Notification template ---

(defun email-template-notification (data)
  "Render a notification email: 'New {object}: {summary}'.
DATA keys: :object-name, :record-summary, :fields (alist of label.value)."
  (let ((object-name (or (cdr (assoc :object-name data)) "Record"))
        (summary (or (cdr (assoc :record-summary data)) "New record created"))
        (fields (cdr (assoc :fields data))))
    (email-wrap (format nil "New ~A" object-name)
      (cauldron.alembic:html
        (:h2 :style "color:#1a1a2e;margin:0 0 16px" (format nil "New ~A" object-name))
        (:p :style "color:#555;margin:0 0 16px" summary)
        (when fields
          `(:table :style "width:100%;border-collapse:collapse;margin:16px 0"
             ,@(mapcar (lambda (f)
                         `(:tr
                            (:td :style "padding:8px 12px;border-bottom:1px solid #eee;font-weight:600;color:#555;width:30%" ,(car f))
                            (:td :style "padding:8px 12px;border-bottom:1px solid #eee" ,(or (cdr f) "—"))))
                       fields)))
        (:p :style "color:#999;font-size:0.85rem;margin-top:24px"
          "This notification was sent by Crucible Works.")))))

;;; --- Welcome template ---

(defun email-template-welcome (data)
  "Render a welcome/subscription confirmation email.
DATA keys: :site-name, :subscriber-name."
  (let ((site-name (or (cdr (assoc :site-name data)) "Our Site"))
        (name (or (cdr (assoc :subscriber-name data)) "there")))
    (email-wrap (format nil "Welcome to ~A" site-name)
      (cauldron.alembic:html
        (:h2 :style "color:#1a1a2e;margin:0 0 16px" (format nil "Welcome, ~A!" name))
        (:p :style "color:#555"
          (format nil "Thanks for subscribing to ~A. You'll receive our latest updates and content." site-name))
        (:p :style "color:#999;font-size:0.85rem;margin-top:24px"
          "You can unsubscribe at any time using the link in our emails.")))))

;;; --- Newsletter template ---

(defun email-template-newsletter (data)
  "Render a newsletter email wrapper with unsubscribe link.
DATA keys: :subject, :body-html, :unsubscribe-url, :site-name."
  (let ((subject (or (cdr (assoc :subject data)) "Newsletter"))
        (body-html (or (cdr (assoc :body-html data)) ""))
        (unsub-url (or (cdr (assoc :unsubscribe-url data)) "#"))
        (site-name (or (cdr (assoc :site-name data)) "Site")))
    (email-wrap subject
      (concatenate 'string
        body-html
        (cauldron.alembic:html
          (:hr :style "border:none;border-top:1px solid #eee;margin:32px 0 16px")
          (:p :style "color:#999;font-size:0.8rem;text-align:center"
            (format nil "Sent by ~A" site-name)
            " — "
            (:a :href unsub-url :style "color:#999" "Unsubscribe")))))))

;;; --- Password reset template (Phase 36A) ---

(defun email-template-password-reset (data)
  "Render a password reset email.
DATA keys: :reset-url, :user-name."
  (let ((reset-url (or (cdr (assoc :reset-url data)) "#"))
        (user-name (or (cdr (assoc :user-name data)) "there")))
    (email-wrap "Reset Your Password"
      (cauldron.alembic:html
        (:h2 :style "color:#1a1a2e;margin:0 0 16px" "Reset Your Password")
        (:p :style "color:#555;margin:0 0 16px"
          (format nil "Hi ~A, we received a request to reset your password." user-name))
        (:p :style "margin:0 0 24px"
          (:a :href reset-url
              :style "display:inline-block;padding:12px 24px;background:#1a1a2e;color:#fff;border-radius:6px;text-decoration:none;font-weight:600"
              "Reset Password"))
        (:p :style "color:#999;font-size:0.85rem;margin-top:16px"
          "This link will expire in 1 hour. If you didn't request this, you can safely ignore this email.")))))

;;; --- Email verification template (Phase 36B) ---

(defun email-template-email-verification (data)
  "Render an email verification email.
DATA keys: :verify-url, :user-name."
  (let ((verify-url (or (cdr (assoc :verify-url data)) "#"))
        (user-name (or (cdr (assoc :user-name data)) "there")))
    (email-wrap "Verify Your Email"
      (cauldron.alembic:html
        (:h2 :style "color:#1a1a2e;margin:0 0 16px" "Verify Your Email")
        (:p :style "color:#555;margin:0 0 16px"
          (format nil "Hi ~A, please verify your email address to complete your account setup." user-name))
        (:p :style "margin:0 0 24px"
          (:a :href verify-url
              :style "display:inline-block;padding:12px 24px;background:#1a1a2e;color:#fff;border-radius:6px;text-decoration:none;font-weight:600"
              "Verify Email"))
        (:p :style "color:#999;font-size:0.85rem;margin-top:16px"
          "This link will expire in 24 hours.")))))

;;; --- Invitation template (Phase 36D) ---

(defun email-template-invitation (data)
  "Render a team invitation email.
DATA keys: :invite-url, :inviter-name, :company-name, :role."
  (let ((invite-url (or (cdr (assoc :invite-url data)) "#"))
        (inviter-name (or (cdr (assoc :inviter-name data)) "Someone"))
        (company-name (or (cdr (assoc :company-name data)) "a team"))
        (role (or (cdr (assoc :role data)) "member")))
    (email-wrap (format nil "You're invited to ~A" company-name)
      (cauldron.alembic:html
        (:h2 :style "color:#1a1a2e;margin:0 0 16px"
          (format nil "You're invited to ~A" company-name))
        (:p :style "color:#555;margin:0 0 16px"
          (format nil "~A has invited you to join ~A as a ~A." inviter-name company-name role))
        (:p :style "margin:0 0 24px"
          (:a :href invite-url
              :style "display:inline-block;padding:12px 24px;background:#1a1a2e;color:#fff;border-radius:6px;text-decoration:none;font-weight:600"
              "Accept Invitation"))
        (:p :style "color:#999;font-size:0.85rem;margin-top:16px"
          "This invitation will expire in 7 days.")))))
