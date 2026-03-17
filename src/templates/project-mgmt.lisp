;;;; templates/project-mgmt.lisp — Project management business template
(in-package :crucible-works)

;;; --- Project management tables (declarative, no hand-written SQL) ---

(cauldron.grimoire:deftable projects
  (:column name :type text :required t)
  (:column description :type textarea)
  (:column status :type text :default "'active'")
  (:column start_date :type date)
  (:column due_date :type date)
  (:column owner_id :type integer)
  (:index status)
  (:index owner_id))

(cauldron.grimoire:deftable tasks
  (:column title :type text :required t)
  (:column description :type textarea)
  (:column project_id :type integer :required t :references projects)
  (:column sprint_id :type integer)
  (:column assignee_id :type integer)
  (:column status :type text :default "'todo'")
  (:column priority :type text :default "'medium'")
  (:column due_date :type date)
  (:column estimated_hours :type number)
  (:column actual_hours :type number)
  (:index project_id)
  (:index sprint_id)
  (:index assignee_id)
  (:index status)
  (:index priority))

(cauldron.grimoire:deftable sprints
  (:column name :type text :required t)
  (:column project_id :type integer :required t :references projects)
  (:column start_date :type date :required t)
  (:column end_date :type date :required t)
  (:column goal :type textarea)
  (:column status :type text :default "'planning'")
  (:index project_id)
  (:index status))

(cauldron.grimoire:deftable labels
  (:column name :type text :required t)
  (:column color :type text :default "'#c4841d'")
  (:column project_id :type integer :references projects)
  (:index project_id))

(cauldron.grimoire:deftable time-entries
  (:column task_id :type integer :required t :references tasks)
  (:column user_id :type integer :required t)
  (:column hours :type number :required t)
  (:column description :type textarea)
  (:column entry_date :type date :required t)
  (:index task_id)
  (:index user_id)
  (:index entry_date))

;;; --- Template registration ---

(deftemplate "project-management"
  (:description "Project management with tasks, sprints, labels, and time tracking")
  (:tables projects tasks sprints labels time-entries audit-log))
