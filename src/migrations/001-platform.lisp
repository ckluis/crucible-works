;;;; migrations/001-platform.lisp — Platform tables: users, companies, company_members
(in-package :crucible-works)

(cauldron.grimoire:defmigration create-platform-tables
  (:version "20260314000001")
  (:up
    "CREATE TABLE IF NOT EXISTS users (
       id SERIAL PRIMARY KEY,
       email TEXT UNIQUE NOT NULL,
       name TEXT NOT NULL,
       password_hash TEXT NOT NULL,
       created_at TIMESTAMPTZ DEFAULT NOW()
     )"
    "CREATE TABLE IF NOT EXISTS companies (
       id SERIAL PRIMARY KEY,
       name TEXT NOT NULL,
       slug TEXT UNIQUE NOT NULL,
       schema_name TEXT UNIQUE NOT NULL,
       business_type TEXT NOT NULL DEFAULT 'crm',
       created_at TIMESTAMPTZ DEFAULT NOW()
     )"
    "CREATE TABLE IF NOT EXISTS company_members (
       id SERIAL PRIMARY KEY,
       user_id INTEGER REFERENCES users(id),
       company_id INTEGER REFERENCES companies(id),
       role TEXT NOT NULL DEFAULT 'member',
       created_at TIMESTAMPTZ DEFAULT NOW(),
       UNIQUE(user_id, company_id)
     )"
    "ALTER TABLE companies ADD COLUMN IF NOT EXISTS templates JSONB DEFAULT '[]'::jsonb"
    "UPDATE companies SET templates = jsonb_build_array(business_type) WHERE templates = '[]'::jsonb AND business_type IS NOT NULL"
    ;; Phase 33A: Domain mapping
    "CREATE TABLE IF NOT EXISTS domains (
       id SERIAL PRIMARY KEY,
       company_id INTEGER REFERENCES companies(id) ON DELETE CASCADE,
       domain TEXT UNIQUE NOT NULL,
       is_primary BOOLEAN DEFAULT FALSE,
       verified_at TIMESTAMPTZ,
       created_at TIMESTAMPTZ DEFAULT NOW()
     )"
    "CREATE INDEX IF NOT EXISTS idx_domains_company ON domains (company_id)"
    "CREATE INDEX IF NOT EXISTS idx_domains_domain ON domains (domain)")
  (:down
    "DROP TABLE IF EXISTS domains"
    "DROP TABLE IF EXISTS company_members"
    "DROP TABLE IF EXISTS companies"
    "DROP TABLE IF EXISTS users"))
