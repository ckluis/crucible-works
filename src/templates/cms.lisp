;;;; templates/cms.lisp — CMS business template (declarative, no hand-written SQL)
(in-package :crucible-works)

;;; --- CMS table definitions ---

(cauldron.grimoire:deftable pages
  (:column slug :type text :required t :unique t)
  (:column title :type text :required t)
  (:column body :type textarea)
  (:column status :type text :default "draft")
  (:column template_name :type text)
  (:column meta_description :type textarea)
  (:column og_image :type url)
  (:index status))

(cauldron.grimoire:deftable posts
  (:column slug :type text :required t :unique t)
  (:column title :type text :required t)
  (:column body :type textarea)
  (:column excerpt :type textarea)
  (:column status :type text :default "draft")
  (:column published_at :type datetime)
  (:column author_id :type integer :references users)
  (:column category_id :type integer :references categories)
  (:index status)
  (:index published_at))

(cauldron.grimoire:deftable categories
  (:column name :type text :required t)
  (:column slug :type text :required t :unique t)
  (:column description :type textarea))

(cauldron.grimoire:deftable media
  (:column filename :type text :required t)
  (:column mime_type :type text)
  (:column size_bytes :type integer)
  (:column url_path :type text)
  (:column alt_text :type text))

(cauldron.grimoire:deftable menus
  (:column name :type text :required t)
  (:column location :type text :default "header"))

(cauldron.grimoire:deftable menu-items
  (:column menu_id :type integer :references menus :on-delete "CASCADE")
  (:column label :type text :required t)
  (:column url :type url)
  (:column position :type integer :default 0)
  (:index menu_id))

(cauldron.grimoire:deftable site-settings
  (:column key :type text :required t :unique t)
  (:column value :type textarea))

;;; --- Template registration ---

(deftemplate "cms"
  (:description "Content Management System template")
  (:tables pages posts categories media menus menu-items site-settings audit-log
           notification-rules email-log subscribers newsletters)
  (:seed "INSERT INTO site_settings (key, value) VALUES ('site_url', '') ON CONFLICT (key) DO NOTHING"))
