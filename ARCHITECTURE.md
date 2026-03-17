# Crucible Works Architecture

## Framework Dependency

Crucible Works depends on [Cauldron](https://github.com/ckluis/cauldron) — a zero-dependency Common Lisp web framework. All imports are unidirectional: `crucible-works` → `cauldron.*`, never the reverse. See Cauldron's [ARCHITECTURE.md](https://github.com/ckluis/cauldron/blob/main/ARCHITECTURE.md) for the framework layer model.

## Module Map

| Module | Package | Purpose |
|--------|---------|---------|
| platform | crucible-works.platform | Users, companies, members, domains, invitations, tokens |
| templates | crucible-works.templates | CRM, CMS, ecommerce, project management template definitions |
| custom-objects | crucible-works.custom-objects | Runtime table/field creation, metadata DDL |
| data | crucible-works.data | Generic record CRUD, filters, audit, validation |
| kb | crucible-works.kb | Knowledge base documents, LLM context building |
| agent | crucible-works.agent | Auto-generated tools from schema, agent loop |
| email | crucible-works.email | Transport (Resend/Postmark/SendGrid), templates, queue, newsletters |
| notifications | crucible-works.notifications | Rules engine, PubSub-based hooks |
| web | crucible-works.web | 26 submodules: routes, views, LiveView, API, static gen |
| cli | crucible-works.cli | User, company, object, record, link, agent commands |

## Key Patterns

### Multi-Tenancy via PostgreSQL Schemas

Each company gets its own schema (`co_{slug}`). The `SET search_path` plug scopes all queries to the current tenant. Platform tables (users, companies, members) live in the `public` schema.

### Declarative Templates

`deftemplate` declares a set of `deftable` references. `provision-company-schema` iterates all active templates and creates tables in the tenant schema. Templates are composable — a single company can have CRM + CMS + ecommerce active simultaneously.

### Metadata-Driven UI

Custom objects and fields are stored in `_custom_objects` and `_custom_fields` metadata tables. The generic CRUD handlers, API endpoints, and Forge admin all read metadata to render forms, tables, and validation — no per-object view code needed.

### Dual Agent Runtime

- **Platform Agent**: CLI-accessible, cross-tenant, no RBAC constraints
- **Tenant Agent**: web-accessible, scoped to one company, RBAC-enforced

Both use auto-generated tools derived from schema metadata.

## Statistics

- 69 source files across 10 modules
- 540 tests
- Uses 16 of Cauldron's 21 modules
