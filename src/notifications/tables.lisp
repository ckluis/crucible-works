;;;; notifications/tables.lisp — Notification rules table definition
;;;; Phase 33D: Event-driven notification dispatch.
(in-package :crucible-works)

(cauldron.grimoire:deftable notification-rules
  (:column object_name :type text :required t)
  (:column event_type :type text :required t :default "created")
  (:column channel :type text :default "email")
  (:column recipient :type email :required t)
  (:column subject_template :type text :default "New {object_name}: {id}")
  (:column enabled :type boolean :default t)
  (:index object_name)
  (:index enabled))
