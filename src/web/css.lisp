;;;; web/css.lisp — Inline CSS for Crucible Works
(in-package :crucible-works)

(defun app-css ()
  "Return the application CSS string."
  "
/* === Reset === */
*, *::before, *::after { box-sizing: border-box; margin: 0; padding: 0; }

/* === Base === */
body {
  font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif;
  font-size: 14px;
  line-height: 1.5;
  color: #e8e6e0;
  background: #0a0a0f;
  -webkit-font-smoothing: antialiased;
}
a { color: #c4841d; text-decoration: none; }
a:hover { color: #d9962e; }

/* === Auth Layout === */
.auth-body { display: flex; align-items: center; justify-content: center; min-height: 100vh; }
.auth-container { width: 100%; max-width: 400px; padding: 20px; }
.auth-card {
  background: #141419;
  border: 1px solid #2a2a35;
  border-radius: 8px;
  padding: 32px;
}
.auth-title { font-size: 24px; font-weight: 600; margin-bottom: 24px; color: #e8e6e0; }
.auth-link { margin-top: 16px; text-align: center; color: #8a8a95; font-size: 13px; }

/* === App Layout === */
.app-body { min-height: 100vh; }

/* Topbar */
.topbar {
  height: 48px;
  background: #141419;
  border-bottom: 1px solid #2a2a35;
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 0 16px;
  position: sticky;
  top: 0;
  z-index: 100;
}
.topbar-left { display: flex; align-items: center; gap: 8px; }
.topbar-brand { font-weight: 600; color: #e8e6e0; font-size: 15px; }
.topbar-separator { color: #4a4a55; }
.topbar-company { color: #8a8a95; font-size: 13px; }
.topbar-right { display: flex; align-items: center; gap: 12px; }
.topbar-user { color: #8a8a95; font-size: 13px; }
.topbar-logout { color: #8a8a95; font-size: 13px; }
.topbar-logout:hover { color: #e8e6e0; }

/* Wrapper */
.app-wrapper { display: flex; min-height: calc(100vh - 48px); }

/* Sidebar */
.sidebar {
  width: 220px;
  background: #111116;
  border-right: 1px solid #2a2a35;
  padding: 12px 0;
  flex-shrink: 0;
}
.nav-link {
  display: block;
  padding: 8px 16px;
  color: #8a8a95;
  font-size: 13px;
  transition: background 0.15s, color 0.15s;
}
.nav-link:hover { background: #1a1a22; color: #e8e6e0; }
.nav-link.active { color: #c4841d; background: #1a1a22; border-right: 2px solid #c4841d; }

/* Main content */
.main-content { flex: 1; padding: 24px; max-width: 1200px; }
.main-content.with-sidebar { margin-left: 0; }

/* === Page Components === */
.page-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
  margin-bottom: 24px;
}
.page-header h2 { font-size: 20px; font-weight: 600; }
.header-actions { display: flex; gap: 8px; }

/* === Tables === */
.data-table {
  width: 100%;
  border-collapse: collapse;
  font-size: 13px;
}
.data-table th {
  text-align: left;
  padding: 8px 12px;
  border-bottom: 1px solid #2a2a35;
  color: #8a8a95;
  font-weight: 500;
  font-size: 12px;
  text-transform: uppercase;
  letter-spacing: 0.05em;
}
.data-table td {
  padding: 8px 12px;
  border-bottom: 1px solid #1a1a22;
  color: #c8c6c0;
}
.data-row:hover { background: #1a1a22; }
.empty-cell { color: #6a6a75; text-align: center; padding: 32px 12px; }

/* === Forms === */
.field { margin-bottom: 16px; }
.field label {
  display: block;
  margin-bottom: 4px;
  font-size: 13px;
  font-weight: 500;
  color: #8a8a95;
}
.field input, .field select, .field textarea {
  width: 100%;
  padding: 8px 12px;
  background: #0a0a0f;
  border: 1px solid #2a2a35;
  border-radius: 4px;
  color: #e8e6e0;
  font-size: 14px;
  font-family: inherit;
}
.field input:focus, .field select:focus, .field textarea:focus {
  outline: none;
  border-color: #c4841d;
  box-shadow: 0 0 0 2px rgba(196, 132, 29, 0.15);
}
.field-error input, .field-error select, .field-error textarea {
  border-color: #e54545;
}
.field-error-message { color: #e54545; font-size: 12px; margin-top: 4px; display: block; }
.form-actions { display: flex; gap: 8px; margin-top: 24px; }
.inline-form { display: inline; }

/* === Buttons === */
.btn {
  display: inline-block;
  padding: 6px 14px;
  border-radius: 4px;
  font-size: 13px;
  font-weight: 500;
  cursor: pointer;
  border: 1px solid transparent;
  transition: background 0.15s;
  font-family: inherit;
  text-align: center;
}
.btn-primary { background: #c4841d; color: #fff; border-color: #c4841d; }
.btn-primary:hover { background: #d9962e; color: #fff; }
.btn-secondary { background: transparent; color: #8a8a95; border-color: #2a2a35; }
.btn-secondary:hover { background: #1a1a22; color: #e8e6e0; }
.btn-danger { background: transparent; color: #e54545; border-color: #e54545; }
.btn-danger:hover { background: #e54545; color: #fff; }

/* === Flash Messages === */
.flash {
  padding: 10px 14px;
  border-radius: 4px;
  margin-bottom: 16px;
  font-size: 13px;
}
.flash-success { background: rgba(34, 197, 94, 0.1); border: 1px solid rgba(34, 197, 94, 0.3); color: #22c55e; }
.flash-error { background: rgba(229, 69, 69, 0.1); border: 1px solid rgba(229, 69, 69, 0.3); color: #e54545; }
.flash-info { background: rgba(59, 130, 246, 0.1); border: 1px solid rgba(59, 130, 246, 0.3); color: #3b82f6; }

/* === Detail Views === */
.detail-grid { display: grid; gap: 24px; }
.detail-section {
  background: #141419;
  border: 1px solid #2a2a35;
  border-radius: 8px;
  padding: 20px;
}
.detail-section h3 { font-size: 14px; font-weight: 600; margin-bottom: 16px; color: #8a8a95; }
.detail-list { display: grid; grid-template-columns: 120px 1fr; gap: 8px 16px; }
.detail-list dt { color: #6a6a75; font-size: 13px; }
.detail-list dd { color: #c8c6c0; font-size: 13px; }

/* === Company Cards === */
.company-grid { display: grid; grid-template-columns: repeat(auto-fill, minmax(280px, 1fr)); gap: 16px; }
.company-card {
  display: block;
  background: #141419;
  border: 1px solid #2a2a35;
  border-radius: 8px;
  padding: 20px;
  transition: border-color 0.15s;
}
.company-card:hover { border-color: #c4841d; }
.company-card h3 { font-size: 16px; font-weight: 600; color: #e8e6e0; margin-bottom: 4px; }
.company-type { color: #6a6a75; font-size: 12px; text-transform: uppercase; letter-spacing: 0.05em; }

/* === Activity Feed === */
.activity-feed { display: flex; flex-direction: column; gap: 1px; }
.activity-item {
  display: flex;
  gap: 12px;
  padding: 12px;
  background: #141419;
  border: 1px solid #2a2a35;
  border-radius: 4px;
  margin-bottom: 4px;
}
.activity-icon { color: #6a6a75; font-size: 12px; font-weight: 600; white-space: nowrap; }
.activity-content { flex: 1; }
.activity-subject { font-weight: 500; color: #e8e6e0; }
.activity-body { color: #8a8a95; font-size: 13px; margin-top: 4px; }
.activity-meta { display: flex; gap: 12px; margin-top: 6px; font-size: 12px; color: #6a6a75; }

/* === Links === */
.link-list { list-style: none; }
.link-list li { padding: 4px 0; font-size: 13px; }

/* === Empty State === */
.empty-state { text-align: center; padding: 48px 24px; color: #6a6a75; }
.empty-state code { background: #1a1a22; padding: 2px 6px; border-radius: 3px; font-size: 13px; }

/* === Pagination === */
.pagination { display: flex; gap: 8px; margin-top: 16px; justify-content: center; }
")
