;;;; templates/crm.lisp — CRM business template (declarative, no hand-written SQL)
(in-package :crucible-works)

;;; --- CRM table definitions ---

(cauldron.grimoire:deftable contacts
  (:column first_name :type text :required t)
  (:column last_name :type text :required t)
  (:column email :type email)
  (:column phone :type phone)
  (:column company_name :type text)
  (:column title :type text)
  (:column source :type text))

(cauldron.grimoire:deftable crm-companies
  (:column name :type text :required t)
  (:column domain :type text)
  (:column industry :type text)
  (:column size :type text))

(cauldron.grimoire:deftable pipelines
  (:column name :type text :required t))

(cauldron.grimoire:deftable pipeline-stages
  (:column pipeline_id :type integer :references pipelines :on-delete "CASCADE")
  (:column name :type text :required t)
  (:column position :type integer :default 0))

(cauldron.grimoire:deftable deals
  (:column name :type text :required t)
  (:column stage_id :type integer :references pipeline-stages)
  (:column value :type money)
  (:column currency :type text :default "USD")
  (:column contact_id :type integer :references contacts)
  (:column company_id :type integer :references crm-companies)
  (:column status :type text :default "open")
  (:column expected_close_date :type date))

(cauldron.grimoire:deftable activities
  (:column activity_type :type text :required t)
  (:column subject :type text :required t)
  (:column body :type textarea)
  (:column contact_id :type integer :references contacts)
  (:column deal_id :type integer :references deals)
  (:column completed_at :type datetime)
  (:column due_at :type datetime))

(cauldron.grimoire:deftable notes
  (:column body :type textarea :required t)
  (:column notable_type :type text :required t)
  (:column notable_id :type integer :required t))

(cauldron.grimoire:deftable tags
  (:column name :type text :required t)
  (:unique name))

(cauldron.grimoire:deftable taggings
  (:column tag_id :type integer :references tags :on-delete "CASCADE")
  (:column taggable_type :type text :required t)
  (:column taggable_id :type integer :required t)
  (:unique tag_id taggable_type taggable_id))

;;; --- Template registration ---

(deftemplate "crm"
  (:description "Customer Relationship Management template")
  (:tables contacts crm-companies pipelines pipeline-stages
           deals activities notes tags taggings audit-log
           notification-rules email-log)
  (:seed "INSERT INTO pipelines (name) VALUES ('Sales Pipeline')")
  (:seed "INSERT INTO pipeline_stages (pipeline_id, name, position) VALUES
     ((SELECT id FROM pipelines WHERE name='Sales Pipeline'), 'Lead', 0),
     ((SELECT id FROM pipelines WHERE name='Sales Pipeline'), 'Qualified', 1),
     ((SELECT id FROM pipelines WHERE name='Sales Pipeline'), 'Proposal', 2),
     ((SELECT id FROM pipelines WHERE name='Sales Pipeline'), 'Negotiation', 3),
     ((SELECT id FROM pipelines WHERE name='Sales Pipeline'), 'Closed Won', 4),
     ((SELECT id FROM pipelines WHERE name='Sales Pipeline'), 'Closed Lost', 5)"))
