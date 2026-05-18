# API Auth + JSON Write Protection

* **Status:** Adopted
* **Security impact:** Lab session bootstrap, CSRF enforcement on JSON writes, strict input handling, predictable failures, abuse throttling
* **Routes:**

  * `POST /api/v1/auth/session`
  * `GET /api/v1/auth/session`
  * `POST /api/v1/guestbook/messages`
* **Environment:** AuthLab (`DEV_MODE=true`, session bootstrap via `DEV_API_KEY`)

---

## 1) Summary

This report verifies security controls on the API write path:

* `POST /api/v1/auth/session` establishes or refreshes a cookie session and returns `csrf_token`.
* `GET /api/v1/auth/session` is introspection-only.
* `POST /api/v1/guestbook/messages` requires:

  * valid session cookie,
  * valid `X-CSRF-Token`,
  * `Content-Type: application/json`,
  * valid JSON body,
  * non-empty message,
  * message without markup (`<` / `>`).
* Repeated writes are throttled with `429 ratelimited` and `Retry-After`.
* Successful create returns `201 Created` and `Location`.
* Failures use a consistent JSON error envelope.
* Relevant verification outcomes are written to `logs/authlab.log` as structured events.

---

## 2) Scope & Preconditions

* complete [SETUP.md](../../../SETUP.md)
* Postman Desktop used as client.
* Collection configured with:
  * `baseUrl = http://127.0.0.1:5000/api/v1`
  * `devApiKey = <DEV_API_KEY from .env>`
  
---

## 3) Verification procedure

### A) Bootstrap session (expect 200)

Request:
`POST {{baseUrl}}/auth/session`
Header:
`Authorization: Bearer {{devApiKey}}`

**Expected:**

* `200 OK`
* session cookie set
* body contains `user` and `csrf_token`

![Bootstrap session — code 200](post_auth_200.png)

**Body JSON:**

```json
{
  "csrf_token": "<redacted>",
  "user": "admin"
}
```

### B) Session status after bootstrap (expect 200)

Request:
`GET {{baseUrl}}/auth/session`

**Expected:**

* `200 OK`
* body contains `user`
* response is introspection-only

![Session status — code 200](get_auth_200.png)

**Body JSON:**

```json
{
  "user": "admin"
}
```

### C) Missing CSRF on write (expect 400)

Request:
`POST {{baseUrl}}/guestbook/messages`

Headers:

* `Content-Type: application/json`
* no `X-CSRF-Token`

**Expected:** `400 csrf_bad`

![Missing CSRF — code 400](guestbook_csrf_bad_400.png)

**Body JSON:**

```json
{
  "error": {
    "code": "csrf_bad",
    "message": "Invalid CSRF token"
  }
}
```

### D) Wrong Content-Type (expect 415)

Request:
`POST {{baseUrl}}/guestbook/messages`

Headers:

* `Content-Type: text/plain`
* valid `X-CSRF-Token`

**Expected:** `415 bad_json`

![Wrong Content-Type — code 415](guestbook_bad_json_415.png)

**Body JSON:**

```json
{
  "error": {
    "code": "bad_json",
    "message": "Expected application/json"
  }
}
```

### E) Invalid JSON body (expect 400)

Request:
`POST {{baseUrl}}/guestbook/messages`

Headers:

* `Content-Type: application/json`
* valid `X-CSRF-Token`

Broken body:

```json
{
  "message": "broken json"
```

**Expected:** `400 invalid_json`

![Invalid JSON — code 400](guestbook_invalid_json_400.png)

**Body JSON:**

```json
{
  "error": {
    "code": "invalid_json",
    "message": "Invalid JSON body"
  }
}
```

### F) Empty message (expect 400)

Request body:

```json
{
  "message": "   "
}
```

**Expected:** `400 empty`

![Empty message — code 400](guestbook_empty_400.png)

**Body JSON:**

```json
{
  "error": {
    "code": "empty",
    "message": "Message required"
  }
}
```

### G) Markup rejected (expect 400)

Request body:

```json
{
  "message": "<b>hello</b>"
}
```

**Expected:** `400 invalid_param`

![Markup rejected — code 400](guestbook_invalid_param_400.png)

**Body JSON:**

```json
{
  "error": {
    "code": "invalid_param",
    "message": "Bad parameter"
  }
}
```

### H) Happy path create (expect 201 + Location)

Request:
`POST {{baseUrl}}/guestbook/messages`

Headers:

* `Content-Type: application/json`
* valid `X-CSRF-Token`

Body:

```json
{
  "message": "hello from postman"
}
```

**Expected:**

* `201 Created`
* `Location: /api/v1/guestbook/messages/{id}`
* body contains created item

![Guestbook create — code 201](guestbook_create_201.png)

**Body JSON:**

```json
{
    "id": 1,
    "message": "hello from postman",
    "ts": "2026-04-19T21:14:37.922054Z",
    "user": "admin"
}
```

### I) Repeated writes are rate-limited (expect 429)

Action:
run the valid create request repeatedly until the write limit is exceeded.

**Expected:**

* `429 ratelimited`
* `Retry-After` header present

![Guestbook rate-limit — code 429](guestbook_ratelimit_429.png)

**Body JSON:**

```json
{
  "error": {
    "code": "ratelimited",
    "message": "Too many requests"
  }
}
```

---

## 4) Full log artifact

Full server-side trace for the scenarios in this report: [full_log.jsonl](full_log.jsonl)

---

## 5) Result

* The verified API write flow uses cookie session, CSRF, strict JSON validation, and rate limiting.
* Invalid requests fail with predictable JSON errors; successful create returns `201 Created` and `Location`.
* The observed behavior is consistent with the documented lab-only API bootstrap and write controls.
