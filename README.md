# Crucible Works

> A multi-tenant business platform built on [Cauldron](https://github.com/ckluis/cauldron).

Crucible Works is a full-featured application — CRM, CMS, knowledge base, billing, email, agents — that demonstrates what you can build with Cauldron's zero-dependency framework. It runs as a single binary with no external dependencies beyond SBCL and PostgreSQL.

## Features

- **Multi-tenant** — per-company PostgreSQL schemas with `SET search_path` isolation
- **Template system** — CRM, CMS, ecommerce, project management templates composable per tenant
- **Custom objects** — admin-defined tables and fields with DDL generation at runtime
- **RBAC** — owner > admin > member > viewer role hierarchy
- **CMS** — pages, posts, markdown rendering, static site generation with islands architecture
- **Knowledge base** — documents with LLM context building for agent prompts
- **Autonomous agents** — platform (CLI) and tenant (web) agents with auto-generated tools from schema metadata
- **Hypermedia API** — self-documenting JSON API with `_links`, `_actions`, and type-checked validation
- **Billing** — subscription state machine, metered usage, 402 gating
- **Email** — Resend/Postmark/SendGrid transport, async queue, newsletter system
- **Custom domains** — host-based routing to tenant public sites
- **SEO** — meta tags, Open Graph, JSON-LD, sitemap, robots.txt
- **LiveView** — real-time components (search, dashboard, activity feed, pipeline board)

## Quick Start

```bash
# Prerequisites: SBCL, PostgreSQL

# Clone both repos
git clone https://github.com/ckluis/cauldron.git
git clone https://github.com/ckluis/crucible-works.git
cd crucible-works

# Or use setup.sh to auto-clone Cauldron
./setup.sh

# Run tests (540 tests)
CAULDRON_DIR=../cauldron sbcl --script run-tests.lisp

# Start the application (requires PostgreSQL with crucible_works database)
sbcl --eval '(progn
  (require :asdf)
  (push (truename "../cauldron/") asdf:*central-registry*)
  (push (truename ".") asdf:*central-registry*)
  (asdf:load-system "crucible-works")
  (crucible-works:boot)
  (crucible-works:start-web :port 4000))'
```

## Architecture

```
src/
├── platform/      Users, companies, members, domains, invitations
├── templates/     CRM, CMS, ecommerce, project management
├── custom-objects/ Metadata-driven DDL, runtime field creation
├── data/          Generic CRUD, filters, audit, validation
├── kb/            Knowledge base documents and LLM context
├── agent/         Auto-generated tools, agent loop
├── email/         Transport, templates, queue, newsletters
├── notifications/ Rules engine, PubSub hooks
├── web/           26 modules: routes, views, LiveView, API, static gen
├── cli/           User, company, object, record, link, agent commands
├── config.lisp    Environment and boot configuration
└── boot.lisp      System startup and migration runner
```

## Built on Cauldron

Every feature maps to a framework module:

| Feature | Cauldron Module |
|---------|----------------|
| Schema isolation | DB (multi-schema, `SET search_path`) |
| Table definitions | Grimoire (`deftable`, migrations) |
| Query DSL | Grimoire (`select`, `insert`, `update`) |
| Web routes | Crucible (trie router, pipelines, plugs) |
| Auth + sessions | Crucible (`plug-auth`, `plug-session`) |
| API keys | Crucible (`make-plug-api-key-auth`) |
| HTML views | Alembic (S-expression templates) |
| LiveView | Scry (virtual DOM diff, WebSocket) |
| PubSub | Ether (in-process + PG LISTEN/NOTIFY) |
| Admin panel | Forge (auto-generated CRUD) |
| LLM integration | LLM (provider protocol, tool system) |
| Agents | Agent (`defagent`, triggers, memory) |
| External APIs | Integration (`defintegration`, webhooks) |
| Password hashing | Crypto (bcrypt, PBKDF2) |
| Email signing | Crypto (HMAC-SHA256) |
| CLI | CLI (`defcommand`, fuzzy matching) |

## Stats

| Metric | Value |
|--------|-------|
| Source files | 69 |
| Tests | 540 |
| Cauldron modules used | 16 of 21 |
| External dependencies | 0 (beyond Cauldron + SBCL) |

## License

MIT — see [LICENSE](LICENSE).
