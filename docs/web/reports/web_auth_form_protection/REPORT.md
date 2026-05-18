# Web Auth — Sessions, Form CSRF, Rate-Limit, MFA (HTML)

* **Status:** Adopted
* **Security impact:** Cookie session protection, form CSRF enforcement, abuse throttling, optional MFA
* **Routes:**
  * `GET /login`
  * `POST /login`
  * `GET /mfa`
  * `POST /mfa`
  * `POST /guestbook`
  * `POST /logout`
* **Environment:** AuthLab (browser flow, Flask session cookie)

---

## 1) Summary

This report verifies the HTML branch authentication and form-protection behavior.

* `GET /login` and `GET /mfa` render forms with a hidden `csrf_token`.
* `POST /login`, `POST /mfa`, `POST /guestbook`, and `POST /logout` require a valid form CSRF token.
* Login and MFA are protected with fixed-window rate limiting and return `429 Too Many Requests` with `Retry-After` when the limit is exceeded.
* When MFA is enabled, the password step transitions through `pending_user` before a full authenticated session is established.
* Successful login, MFA, guestbook submit, and logout flows use redirect-based responses after `POST` where appropriate.
* Relevant verification outcomes are written to `logs/authlab.log` as structured events.

---

## 2) Scope & Preconditions

* complete [SETUP.md](../../../SETUP.md)
* Browser traffic is captured via Burp Suite app
* Local account used for verification: `admin`
* This report verifies the MFA-enabled browser flow (`ADMIN_MFA_ENABLED=true`)

---

## 3) Verification procedure

### A) Login form renders CSRF token (expect 200)

Request:  
`GET /login`

**Expected:**

* `200 OK`
* response body contains a login form
* form contains hidden `csrf_token`

![Login form with CSRF](login_get_csrf.png)

### B) Login success establishes browser session (expect 302)

Request:  
`POST /login` with valid `username`, valid `password`, and correct `csrf_token`

**Expected:**

* `302 Found`
* response sets or refreshes the session cookie
* `Location: /mfa`

![Login success — 302 with session cookie](login_post_302_set_cookie.png)

### C) Login CSRF negative (expect 400)

Request:  
`POST /login` without `csrf_token` or with a modified token

**Expected:**

* `400 Bad Request`
* login is rejected
* form is re-rendered with an error
* a fresh CSRF token is issued in the response

![Login CSRF bad — 400](login_post_csrf_bad_400.png)

### D) Login bad password (expect 401)

Request:  
`POST /login` with valid username, wrong password, and correct `csrf_token`

**Expected:**

* `401 Unauthorized`
* credentials are rejected
* no authenticated session is established
* form is re-rendered with a generic credentials error

![Login bad password — 401](login_post_bad_password_401.png)

### E) Login rate-limit (expect 429 + Retry-After)

Action:  
repeat invalid login attempts for the same client IP and username within the active rate-limit window

**Expected:**

* `429 Too Many Requests`
* `Retry-After` header present
* login is rejected before a successful session is created
* login form is re-rendered with a generic error

![Login rate-limit — 429](login_post_429_retry_after.png)

### F) MFA form renders CSRF token (expect 200)

Request:  
`GET /mfa`

**Expected:**

* `200 OK`
* MFA form is rendered
* form contains hidden `csrf_token`

![MFA form with CSRF](mfa_get_csrf.png)

### G) MFA success upgrades the session (expect 302)

Request:  
`POST /mfa` with valid one-time code and correct `csrf_token`

**Expected:**

* `302 Found`
* response sets or refreshes the authenticated session cookie
* `Location: /dashboard`

![MFA success — 302 to dashboard](mfa_post_ok_302_dashboard.png)

### H) MFA bad code (expect 401)

Request:  
`POST /mfa` with invalid code and correct `csrf_token`

**Expected:**

* `401 Unauthorized`
* MFA is rejected
* form is re-rendered with an error
* no authenticated session is established from the MFA step

![MFA bad code — 401](mfa_post_bad_code_401.png)

### I) MFA rate-limit (expect 429 + Retry-After)

Action:  
repeat invalid MFA submissions within the active MFA rate-limit window

**Expected:**

* `429 Too Many Requests`
* `Retry-After` header present
* MFA form is re-rendered

![MFA rate-limit — 429](mfa_post_429.png)

### J) Guestbook POST uses CSRF and redirect flow (expect 302)

Request:  
`POST /guestbook` with valid session, valid `csrf_token`, and a valid message

**Expected:**

* `302 Found`
* `Location: /guestbook`
* message is accepted and the browser is redirected back to the guestbook page

![Guestbook POST success — 302](guestbook_post_ok_302.png)

### K) Guestbook POST CSRF negative (expect 400)

Request:  
`POST /guestbook` without `csrf_token` or with a modified token

**Expected:**

* `400 Bad Request`
* request is rejected
* guestbook page is re-rendered with an error
* a fresh CSRF token is issued

![Guestbook CSRF bad — 400](guestbook_csrf_bad_400.png)

---

### L) Guestbook POST rate-limit (expect 429 + Retry-After)

Action:  
repeat valid guestbook submissions within the active rate-limit window

**Expected:**

* `429 Too Many Requests`
* `Retry-After` header present
* guestbook page is re-rendered with a generic error
* request is blocked before the write succeeds

![Guestbook rate-limit — 429](guestbook_post_429_retry_after.png)

### M) Logout succeeds only through POST with valid CSRF (expect 302)

Request:  
`POST /logout` with valid `csrf_token`

**Expected:**

* `302 Found`
* `Location: /login`
* session cookie is cleared

![Logout success — 302 to login](logout_ok_302.png)

### N) Logout CSRF negative (expect 400)

Request:  
`POST /logout` without `csrf_token` or with a modified token

**Expected:**

* `400 Bad Request`
* logout is rejected
* dashboard is re-rendered with an error
* fresh CSRF token is issued

![Logout CSRF bad — 400](logout_csrf_bad_400.png)


## 4) Full log artifact

Full server-side trace for the scenarios in this report: [full_log.jsonl](full_log.jsonl)

---

## 5) Result

* The verified HTML flow uses cookie-backed session state, hidden form CSRF tokens, fixed-window throttling, and MFA-enabled login.
* Login and MFA failures are rejected with predictable `401` / `429` behavior, including `Retry-After` on throttling responses.
* State-changing HTML POST routes reject missing or invalid CSRF tokens.
* Successful login, MFA, guestbook submit, and logout requests use redirect-based responses after `POST`.
* Logout requires a valid CSRF-protected `POST` and clears the session cookie on success.