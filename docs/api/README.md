# AuthLab API — README

## 1) Scope

This README maps the REST/JSON API branch of AuthLab and links the contract, tools, reports, and code files used to exercise it.

The API branch is a local lab surface for JSON-based security behavior. It uses a lab-only session bootstrap via `DEV_API_KEY`, cookie-backed API sessions, `X-CSRF-Token` protection for JSON writes, strict request validation, predictable JSON error envelopes, and owner-bound resource access.

---

## 2) Start here

* Before reproducing API behavior manually, complete [SETUP.md](../SETUP.md).
* Use the API materials in [section 4](#4-contract-and-tools) for manual testing.

---

## 3) API groups

### Auth

* `POST /api/v1/auth/session`
* `GET /api/v1/auth/session`

Used for local API session bootstrap and session introspection.

### Guestbook

* `GET /api/v1/guestbook/messages`
* `GET /api/v1/guestbook/messages/{id}`
* `POST /api/v1/guestbook/messages`

Covers cookie-backed reads and CSRF-protected JSON writes.

### Products

* `GET /api/v1/products`

Covers validated filtering, sorting, pagination, and safe query behavior.

### Notes

* `GET /api/v1/notes`
* `GET /api/v1/notes/{note_id}`

Covers owner-only list/detail access and masked `404` behavior.

---

## 4) Contract and tools

* OpenAPI contract: [openapi.yaml](openapi.yaml) — machine-readable API contract
* Postman collection: [authlab_collection.json](authlab_collection.json) — ready-made request set for Postman-based API testing; set `devApiKey` from `.env` before running the bootstrap request
* Manual API quickstart: [cURL_QUICKSTART.md](cURL_QUICKSTART.md) — minimal command-line flow for manual API testing with `curl`

---

## 5) API security reports

* [API Auth + JSON Write Protection](reports/api_auth_write_protection/REPORT.md) — lab API bootstrap, cookie session, CSRF-protected JSON writes, validation failures, and rate limiting on the write path
* [API Products — Query Safety + Validation + Pagination](reports/api_products_query_safety/REPORT.md) — parameterized search, SQLi-negative behavior, validated filters and sorting, and RFC 5988 pagination links
* [API Notes — Owner-Only Access + Masked 404](reports/api_notes_owner_only_masked_404/REPORT.md) — owner-only list/detail access, masked `404`, no owner leakage, and enumeration-safe behavior

Each report includes request/response evidence and a `full_log.jsonl` trace for the verified scenarios.

---

## 6) Code map

### Shared runtime files

* [app.py](../../app.py) — starts the Flask app and applies local runtime flags (`HOST`, `PORT`, `DEV_MODE`, `FLASK_DEBUG`)
* [authlab/__init__.py](../../authlab/__init__.py) — app factory, blueprint registration, cookie setup, shared security headers, and API-only JSON error handling
* [core.py](../../authlab/core.py) — shared configuration, auth/bootstrap helpers, CSRF helpers, rate-limit helpers, JSON error helpers, logging, DB path helpers, and feature toggles

### API route modules

* [api/__init__.py](../../authlab/api/__init__.py) — defines `api_bp` and attaches API route modules to the blueprint
* [auth_api.py](../../authlab/api/auth_api.py) — `/api/v1/auth/session`
* [guestbook_api.py](../../authlab/api/guestbook_api.py) — `/api/v1/guestbook/messages`
* [products_api.py](../../authlab/api/products_api.py) — `/api/v1/products`
* [notes_api.py](../../authlab/api/notes_api.py) — `/api/v1/notes`, `/api/v1/notes/{note_id}`

---

## 7) Cross-reference

* Web branch README: [README.md](../web/README.md)