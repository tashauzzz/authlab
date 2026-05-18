# AuthLab — Setup

## 1) Purpose

This file covers the required local bootstrap for AuthLab:

* prepare a project-local Python environment,
* generate and validate `.env`,
* recreate and verify the demo database,
* start the Flask app.

---
## 2) Required bootstrap order

Run the local bootstrap in this order:
1. `./scripts/00_bootstrap.sh`
2. `./scripts/01_db_bootstrap.sh`

AuthLab expects a local Python 3.13+ interpreter.

### [./scripts/00_bootstrap.sh](../scripts/00_bootstrap.sh)

Prepares the local runtime:

* creates or reuses `.venv`,
* installs app dependencies from `requirements.txt`,
* builds `.env` from `.env.example`,
* generates `SECRET_KEY` and `DEV_API_KEY`,
* interactively creates `ADMIN_PWHASH` from a validated admin password,
* generates `ADMIN_MFA_SECRET` when MFA is enabled,
* validates the resulting `.env`.

If `.env` already exists, it is reused and not modified.

Use `--force` to rebuild `.env` and regenerate local secrets.

### [./scripts/01_db_bootstrap.sh](../scripts/01_db_bootstrap.sh)

Prepares the demo database.  
This script recreates the SQLite database on every run. It is intentionally destructive: it resets local demo data instead of preserving previous test data.  
This keeps Web and API verification reproducible because every run starts from the same seeded database state.

It:

* loads `DB_PATH` from `.env`,
* orchestrates DB init and verify through [scripts/db/db_init.py](../scripts/db/db_init.py), which:
  * recreates the SQLite database,
  * creates `products`, `notes`, and `guestbook_messages`,
  * seeds demo data,
  * sets schema version,
  * verifies file integrity, schema version, required tables, and seeded row counts,
* writes a ready marker in `.state/db-ready`.

---

## 3) Run the application

Start the app from the repository root:

`python3 app.py`

By default, unless `HOST` or `PORT` are changed in `.env`, the local Flask server listens on:

`http://127.0.0.1:5000`

---

## 4) Expected local state after setup

After a successful bootstrap:

* `.venv/` exists and contains app dependencies,
* `.env` exists and is valid,
* the SQLite database exists at `DB_PATH`,
* `.state/db-ready` exists

---

## 5) Notes

* Seeded note data intentionally includes notes owned by both `admin` and `alice`.  
`alice` is used as a seeded foreign owner for authorization and IDOR test cases and is not modeled as a separately bootstrapped interactive demo account.
* `DEV_MODE=true` enables lab-only behavior such as API session bootstrap via `DEV_API_KEY`.
* `FLASK_DEBUG=true` only affects local debug behavior when used together with `DEV_MODE=true`.

---

## 6) Next steps

After the app is running:

* for HTML routes and web reports, continue in [README.md](web/README.md)
* for REST API routes, OpenAPI, Postman collection, curl quickstart, and API reports, continue in [README.md](api/README.md)