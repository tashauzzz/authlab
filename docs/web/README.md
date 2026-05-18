# AuthLab Web — README

## 1) Scope

This README maps the HTML/browser branch of AuthLab and links the routes, reports, and code files used to exercise it.

The Web branch is a local lab surface. Several routes can be switched between `poc` and `safe` behavior through `.env` feature toggles. This keeps vulnerable and fixed implementations side by side for controlled PoC → Fix → Verify testing.

---

## 2) Start here

* Before reproducing Web behavior manually, complete [SETUP.md](../SETUP.md).
* After the app is running, open the local browser entry point:

  `http://127.0.0.1:5000/login`

* Use the local `admin` account created during setup.
* Changing a `.env` feature toggle requires restarting the Flask app.

---

## 3) Web route groups

### Auth and session flow

* `GET /login`
* `POST /login`
* `GET /mfa`
* `POST /mfa`
* `GET /dashboard`
* `POST /logout`

Covers cookie-backed browser sessions, hidden form CSRF tokens, optional MFA, login/MFA throttling, redirect-based browser flow, and CSRF-protected logout.

### Reflected XSS

* `GET /search`

Controlled by:

* `XSS_R_STATE=poc`
* `XSS_R_STATE=safe`

Covers reflected query rendering through the `q` parameter.

### Stored XSS / Guestbook

* `GET /guestbook`
* `POST /guestbook`

Controlled by:

* `XSS_S_STATE=poc`
* `XSS_S_STATE=safe`

Covers stored guestbook messages, unsafe/safe rendering behavior, markup rejection in safe mode, form CSRF, and write throttling.

### Products / SQL Injection

* `GET /products`

Controlled by:

* `SQLI_STATE=poc`
* `SQLI_STATE=safe`

Covers unsafe SQL string construction in PoC mode and parameterized query behavior in safe mode.

### Notes / IDOR

* `GET /notes`
* `GET /note/<note_id>`

Controlled by:

* `IDOR_STATE=poc`
* `IDOR_STATE=safe`

Covers owner-scoped note listing, direct object access, owner-bound detail lookup, and masked `404` behavior.

---

## 4) Web security reports

### HTML security controls

* [Web Auth — Sessions, Form CSRF, Rate-Limit, MFA](reports/web_auth_form_protection/REPORT.md) — browser session flow, hidden form CSRF, MFA transition, login/MFA throttling, guestbook write protection, and logout behavior

### PoC → Fix → Verify reports

* [Reflected XSS — `/search`](reports/web_xss_reflected_search/REPORT.md) — reflected query input, unsafe template rendering, browser execution, and safe output encoding
* [Stored XSS — `/guestbook`](reports/web_xss_stored_guestbook/REPORT.md) — stored message persistence, unsafe rendering, browser execution, safe rendering, and markup rejection
* [SQL Injection — `/products`](reports/web_sqli_products/REPORT.md) — unsafe SQL construction, SQLi result expansion, parameterized query fix, and normal search verification
* [IDOR — `/note/<note_id>`](reports/web_idor_notes/REPORT.md) — direct foreign object access, owner-bound lookup, masked `404`, and own-note access verification

Each report includes screenshot evidence and a `full_log.jsonl` trace for the verified scenarios.

---

## 5) Code map

### Shared runtime files

* [app.py](../../app.py) — starts the Flask app and applies local runtime flags (`HOST`, `PORT`, `DEV_MODE`, `FLASK_DEBUG`)
* [authlab/__init__.py](../../authlab/__init__.py) — app factory, blueprint registration, cookie setup, shared security headers, and API-only JSON error handling
* [core.py](../../authlab/core.py) — shared configuration, auth/bootstrap helpers, CSRF helpers, rate-limit helpers, JSON error helpers, logging, DB path helpers, and feature toggles

### Web route modules

* [__init__.py](../../authlab/web/__init__.py) — defines `web_bp` and attaches Web route modules to the blueprint
* [auth_html.py](../../authlab/web/auth_html.py) — login, MFA, dashboard, logout, browser session flow
* [xss_reflected_html.py](../../authlab/web/xss_reflected_html.py) — `/search`
* [xss_stored_html.py](../../authlab/web/xss_stored_html.py) — `/guestbook`
* [sqli_html.py](../../authlab/web/sqli_html.py) — `/products`
* [idor_html.py](../../authlab/web/idor_html.py) — `/notes`, `/note/<note_id>`

### HTML templates

* [login.html](../../authlab/templates/login.html)
* [mfa.html](../../authlab/templates/mfa.html)
* [dashboard.html](../../authlab/templates/dashboard.html)
* [search.html](../../authlab/templates/search.html)
* [guestbook.html](../../authlab/templates/guestbook.html)
* [products.html](../../authlab/templates/products.html)
* [notes.html](../../authlab/templates/notes.html)
* [note.html](../../authlab/templates/note.html)
---

## 6) Cross-reference

* API branch README: [README.md](../api/README.md)