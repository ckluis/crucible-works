;;;; templates/ecommerce.lisp — Ecommerce business template
(in-package :crucible-works)

;;; --- Ecommerce tables (declarative, no hand-written SQL) ---

(cauldron.grimoire:deftable products
  (:column name :type text :required t)
  (:column slug :type text :required t :unique t)
  (:column description :type textarea)
  (:column price :type money :required t)
  (:column sku :type text)
  (:column status :type text :default "'active'")
  (:column category_id :type integer)
  (:column image_url :type url)
  (:index slug)
  (:index category_id)
  (:index status))

(cauldron.grimoire:deftable product-variants
  (:column product_id :type integer :required t :references products)
  (:column name :type text :required t)
  (:column sku :type text)
  (:column price_override :type money)
  (:column stock_quantity :type integer :default "0")
  (:column options :type json)
  (:index product_id))

(cauldron.grimoire:deftable product-categories
  (:column name :type text :required t)
  (:column slug :type text :required t :unique t)
  (:column description :type textarea)
  (:column parent_id :type integer)
  (:index slug)
  (:index parent_id))

(cauldron.grimoire:deftable orders
  (:column order_number :type text :required t :unique t)
  (:column customer_email :type email :required t)
  (:column customer_name :type text)
  (:column status :type text :default "'pending'")
  (:column subtotal :type money :default "0")
  (:column tax :type money :default "0")
  (:column shipping :type money :default "0")
  (:column total :type money :default "0")
  (:column shipping_address :type json)
  (:column billing_address :type json)
  (:column notes :type textarea)
  (:index order_number)
  (:index customer_email)
  (:index status))

(cauldron.grimoire:deftable order-items
  (:column order_id :type integer :required t :references orders)
  (:column product_id :type integer :required t :references products)
  (:column variant_id :type integer)
  (:column quantity :type integer :required t :default "1")
  (:column unit_price :type money :required t)
  (:column total_price :type money :required t)
  (:index order_id)
  (:index product_id))

(cauldron.grimoire:deftable carts
  (:column session_id :type text :required t :unique t)
  (:column customer_email :type email)
  (:index session_id))

(cauldron.grimoire:deftable cart-items
  (:column cart_id :type integer :required t :references carts)
  (:column product_id :type integer :required t :references products)
  (:column variant_id :type integer)
  (:column quantity :type integer :required t :default "1")
  (:index cart_id))

(cauldron.grimoire:deftable shipping-rates
  (:column name :type text :required t)
  (:column rate :type money :required t)
  (:column min_order :type money :default "0")
  (:column max_weight :type number)
  (:column region :type text))

;;; --- Template registration ---

(deftemplate "ecommerce"
  (:description "Ecommerce template with products, orders, carts, and shipping")
  (:tables products product-variants product-categories
           orders order-items carts cart-items shipping-rates
           audit-log))
