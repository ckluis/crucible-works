;;;; site/generate.lisp — Generate Crucible Works marketing page
;;;; Dogfoods Cauldron's Alembic HTML engine.
;;;; Usage: CAULDRON_DIR=../cauldron sbcl --script site/generate.lisp

(require :asdf)

(defvar cl-user::*site-script-dir*
  (make-pathname :directory (pathname-directory *load-truename*)))

;; Add Cauldron to ASDF path
(let* ((env-dir (sb-ext:posix-getenv "CAULDRON_DIR"))
       (cauldron-dir (if env-dir
                        (truename (pathname env-dir))
                        (let ((default (merge-pathnames "../../cauldron/"
                                         cl-user::*site-script-dir*)))
                          (when (probe-file default) default)))))
  (when cauldron-dir
    (push cauldron-dir asdf:*central-registry*)))

(push (truename (merge-pathnames "../" cl-user::*site-script-dir*))
      asdf:*central-registry*)

(asdf:load-system "cauldron/core")

(defpackage :crucible-works.site
  (:use :cl))

(in-package :crucible-works.site)

(defvar *script-dir* cl-user::*site-script-dir*)

;;; --- CSS ---

(defvar *css* "
*,*::before,*::after{box-sizing:border-box;margin:0;padding:0}
body{
  background:#0a0a0f;color:#e8e6e0;
  font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Roboto,Oxygen,sans-serif;
  line-height:1.7;font-size:16px;
}
a{color:#2da4a8;text-decoration:none;transition:color 0.15s}
a:hover{color:#4fc4c8;text-decoration:underline}
code{
  font-family:'SF Mono',SFMono-Regular,Consolas,'Liberation Mono',Menlo,monospace;
  font-size:0.85em;background:#13131f;padding:2px 6px;border-radius:3px;color:#4fc4c8;
}
.container{max-width:960px;margin:0 auto;padding:0 24px}

/* Hero */
.hero{text-align:center;padding:96px 0 48px}
.hero h1{
  font-size:clamp(2.5rem,6vw,4.5rem);font-weight:800;
  color:#2da4a8;letter-spacing:-0.03em;margin-bottom:12px;line-height:1.1;
}
.hero .tagline{font-size:1.3rem;color:#b0ada6;margin-bottom:8px}
.hero .subtitle{font-size:0.95rem;color:#706d66;max-width:540px;margin:0 auto}

/* CTAs */
.cta-row{display:flex;gap:16px;justify-content:center;margin-top:32px;flex-wrap:wrap}
.cta-primary{
  display:inline-flex;align-items:center;
  background:#2da4a8;color:#0a0a0f;
  padding:12px 28px;border-radius:6px;font-weight:600;font-size:1rem;
  transition:background 0.15s;text-decoration:none;
}
.cta-primary:hover{background:#4fc4c8;text-decoration:none;color:#0a0a0f}
.cta-ghost{
  display:inline-flex;align-items:center;
  border:1px solid #333;color:#b0ada6;
  padding:12px 28px;border-radius:6px;font-weight:500;font-size:1rem;
  transition:border-color 0.15s;text-decoration:none;
}
.cta-ghost:hover{border-color:#2da4a8;color:#e8e6e0;text-decoration:none}

/* Badge */
.badge{
  display:inline-flex;align-items:center;gap:8px;
  background:#0c1a1a;border:1px solid #1a3333;border-radius:6px;
  padding:8px 16px;margin:24px auto 0;font-size:0.85rem;color:#b0ada6;
}
.badge a{font-weight:500}

/* Stats */
.stats{
  display:flex;justify-content:center;gap:48px;
  padding:32px 0;border-top:1px solid #1a1a2e;border-bottom:1px solid #1a1a2e;
  margin-bottom:80px;
}
.stat{text-align:center}
.stat .number{font-size:2rem;font-weight:700;color:#2da4a8;display:block;line-height:1.2}
.stat .label{font-size:0.7rem;text-transform:uppercase;letter-spacing:0.12em;color:#706d66}

/* Section */
.section{margin-bottom:72px}
.section h2{font-size:1.75rem;color:#e8e6e0;margin-bottom:24px;font-weight:700}

/* Feature grid */
.feature-grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(280px,1fr));gap:16px}
.feature-card{
  background:#0c0c18;border:1px solid #1a1a2e;border-radius:6px;padding:20px 24px;
}
.feature-card h3{font-size:1rem;color:#e8e6e0;margin-bottom:6px}
.feature-card p{font-size:0.88rem;color:#8a8880}

/* Architecture */
.arch-tree{
  background:#0c0c18;border:1px solid #1a1a2e;border-radius:6px;padding:24px 28px;
}
.arch-tree code{font-size:0.85rem;line-height:1.8;display:block;white-space:pre;background:none;padding:0;color:#e8e6e0}

/* Mapping table */
.map-table{width:100%;border-collapse:collapse;margin-top:16px}
.map-table th{
  text-align:left;font-size:0.75rem;text-transform:uppercase;letter-spacing:0.08em;
  color:#706d66;padding:8px 12px;border-bottom:1px solid #1a1a2e;
}
.map-table td{
  padding:10px 12px;font-size:0.9rem;color:#b0ada6;border-bottom:1px solid #0f0f1a;
}
.map-table td:first-child{color:#e8e6e0;font-weight:500}

/* Quick start */
.quickstart{
  background:#0c0c18;border:1px solid #1a1a2e;border-radius:6px;padding:24px 28px;
}
.quickstart code{
  font-size:0.85rem;line-height:1.8;display:block;white-space:pre;background:none;padding:0;color:#e8e6e0;
}
.cmt{color:#555;font-style:italic}

/* Footer */
.footer{
  text-align:center;padding:48px 0;
  border-top:1px solid #1a1a2e;color:#706d66;font-size:0.85rem;
}
.footer p{margin-bottom:8px}
.footer a{color:#2da4a8}

@media(max-width:768px){
  .hero{padding:64px 0 32px}
  .stats{flex-direction:column;gap:16px;align-items:center}
  .feature-grid{grid-template-columns:1fr}
}
")

;;; --- Generate page ---

(defvar *output*
  (cauldron.alembic:html
    (cauldron.alembic:raw "<!DOCTYPE html>")
    (:html :lang "en"
      (:head
        (:meta :charset "utf-8")
        (:meta :name "viewport" :content "width=device-width, initial-scale=1")
        (:title "Crucible Works — Multi-Tenant Business Platform on Cauldron")
        (:meta :name "description" :content "CRM, CMS, knowledge base, billing, agents — a multi-tenant business platform built on the Cauldron zero-dependency Common Lisp framework.")
        (:style (cauldron.alembic:raw *css*)))
      (:body
        (:div :class "container"

          ;; Hero
          (:div :class "hero"
            (:h1 "The business platform that runs on a single binary")
            (:p :class "tagline" "CRM. CMS. Knowledge base. Billing. Agents. Multi-tenant. No dependencies.")
            (:p :class "subtitle" "A complete business platform built on Cauldron — proving that a zero-dependency framework can power real applications.")
            (:div :class "cta-row"
              (:a :class "cta-primary" :href "#quickstart" "Get Started")
              (:a :class "cta-ghost" :href "https://github.com/ckluis/crucible-works" "View on GitHub"))
            (:div :class "badge"
              "Built with "
              (:a :href "https://github.com/ckluis/cauldron" "Cauldron")
              " — zero-dependency Common Lisp web framework"))

          ;; Stats
          (:div :class "stats"
            (:div :class "stat"
              (:span :class "number" "69")
              (:span :class "label" "Source Files"))
            (:div :class "stat"
              (:span :class "number" "540")
              (:span :class "label" "Tests"))
            (:div :class "stat"
              (:span :class "number" "16")
              (:span :class "label" "Cauldron Modules Used"))
            (:div :class "stat"
              (:span :class "number" "0")
              (:span :class "label" "External Dependencies")))

          ;; Features
          (:div :class "section"
            (:h2 "Everything a Business Platform Needs")
            (:div :class "feature-grid"
              (:div :class "feature-card"
                (:h3 "Multi-Tenant Isolation")
                (:p "Per-company PostgreSQL schemas. SET search_path isolation. No data leakage between tenants."))
              (:div :class "feature-card"
                (:h3 "Composable Templates")
                (:p "CRM, CMS, ecommerce, project management. Mix and match — one company can have CRM + CMS, another just CRM."))
              (:div :class "feature-card"
                (:h3 "Custom Objects at Runtime")
                (:p "Admins create new tables and fields from the browser. DDL generated dynamically. Full CRUD and API support immediately."))
              (:div :class "feature-card"
                (:h3 "Role-Based Access Control")
                (:p "Owner > admin > member > viewer hierarchy. Per-endpoint authorization. Agents respect the same RBAC as humans."))
              (:div :class "feature-card"
                (:h3 "Autonomous Agents")
                (:p "Auto-generated tools from schema metadata. Platform agents for CLI administration. Tenant agents for customer-facing chat."))
              (:div :class "feature-card"
                (:h3 "Hypermedia API")
                (:p "Self-documenting JSON API. Every response includes _links and _actions. Two calls to mastery: discover → help → CRUD."))
              (:div :class "feature-card"
                (:h3 "Static Site Generation")
                (:p "Published CMS pages become static HTML. Zero DB queries to serve. Interactive islands hydrate over WebSocket."))
              (:div :class "feature-card"
                (:h3 "Billing + Subscriptions")
                (:p "Subscription state machine. Metered usage tracking. 402 gating for unpaid accounts. Stripe-compatible webhook verification."))
              (:div :class "feature-card"
                (:h3 "Email + Newsletters")
                (:p "Resend, Postmark, SendGrid transport. Async queue with PubSub. Newsletter system with subscriber management."))))

          ;; Architecture
          (:div :class "section"
            (:h2 "Architecture")
            (:div :class "arch-tree"
              (:code
                (cauldron.alembic:raw
"src/
├── platform/       <span class=cmt>Users, companies, members, domains</span>
├── templates/      <span class=cmt>CRM, CMS, ecommerce, project management</span>
├── custom-objects/  <span class=cmt>Metadata-driven DDL, runtime fields</span>
├── data/           <span class=cmt>Generic CRUD, filters, audit, validation</span>
├── kb/             <span class=cmt>Knowledge base, LLM context building</span>
├── agent/          <span class=cmt>Auto-generated tools, agent loop</span>
├── email/          <span class=cmt>Transport, templates, queue, newsletters</span>
├── notifications/  <span class=cmt>Rules engine, PubSub hooks</span>
├── web/            <span class=cmt>26 modules: routes, views, LiveView, API</span>
└── cli/            <span class=cmt>User, company, object, record commands</span>"))))

          ;; Cauldron mapping
          (:div :class "section"
            (:h2 "Powered by Cauldron")
            (:p "Every feature maps directly to a Cauldron framework module.")
            (:table :class "map-table"
              (:thead
                (:tr (:th "Feature") (:th "Cauldron Module")))
              (:tbody
                (:tr (:td "Schema isolation") (:td "DB — multi-schema, SCRAM-SHA-256"))
                (:tr (:td "Table definitions") (:td "Grimoire — deftable, migrations"))
                (:tr (:td "Web routes + auth") (:td "Crucible — trie router, plugs, sessions"))
                (:tr (:td "HTML views") (:td "Alembic — S-expression templates"))
                (:tr (:td "LiveView") (:td "Scry — virtual DOM diff, WebSocket"))
                (:tr (:td "Agents") (:td "Agent — defagent, triggers, memory"))
                (:tr (:td "External APIs") (:td "Integration — defintegration, webhooks"))
                (:tr (:td "Password hashing") (:td "Crypto — bcrypt, PBKDF2, AES-256"))
                (:tr (:td "Admin panel") (:td "Forge — auto-generated CRUD")))))

          ;; Quick start
          (:div :class "section" :id "quickstart"
            (:h2 "Quick Start")
            (:div :class "quickstart"
              (:code
                (cauldron.alembic:raw
"<span class=cmt># Prerequisites: SBCL, PostgreSQL</span>

git clone https://github.com/ckluis/cauldron.git
git clone https://github.com/ckluis/crucible-works.git
cd crucible-works

<span class=cmt># Run 540 tests</span>
CAULDRON_DIR=../cauldron sbcl --script run-tests.lisp"))))

          ;; Footer
          (:div :class "footer"
            (:p (:a :href "https://github.com/ckluis/crucible-works" "GitHub")
                " · "
                (:a :href "https://github.com/ckluis/cauldron" "Cauldron Framework")
                " · MIT License")
            (:p "Built with Cauldron's own Alembic engine.")))))))

;;; --- Write output ---

(let ((output-path (merge-pathnames "index.html" *script-dir*)))
  (ensure-directories-exist output-path)
  (with-open-file (stream output-path
                   :direction :output
                   :if-exists :supersede
                   :if-does-not-exist :create
                   :external-format :utf-8)
    (write-string *output* stream))
  (format t "~&Generated ~A (~D bytes)~%" output-path (length *output*)))
