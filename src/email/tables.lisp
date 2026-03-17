;;;; email/tables.lisp — Email-related table definitions
;;;; Phase 33C+E: email_log, subscribers, newsletters
(in-package :crucible-works)

;;; --- Email log (Phase 33C) ---

(cauldron.grimoire:deftable email-log
  (:column recipient :type email :required t)
  (:column sender :type email)
  (:column subject :type text)
  (:column status :type text :default "pending")
  (:column error_message :type textarea)
  (:column sent_at :type datetime)
  (:index status))

;;; --- Subscribers (Phase 33E) ---

(cauldron.grimoire:deftable subscribers
  (:column email :type email :required t :unique t)
  (:column name :type text)
  (:column token :type text :required t :unique t)
  (:column status :type text :default "active")
  (:column subscribed_at :type datetime)
  (:column unsubscribed_at :type datetime)
  (:index status)
  (:index token))

;;; --- Newsletters (Phase 33E) ---

(cauldron.grimoire:deftable newsletters
  (:column subject :type text :required t)
  (:column body :type textarea)
  (:column status :type text :default "draft")
  (:column sent_at :type datetime)
  (:column recipient_count :type integer :default 0)
  (:index status))
