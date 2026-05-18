# API Notes — Owner-Only Access + Masked 404

* **Status:** Adopted
* **Security impact:** Owner-only access control, masked `404`, enumeration-safe behavior
* **Routes:**
  * `GET /api/v1/notes`
  * `GET /api/v1/notes/{note_id}`
* **Environment:** AuthLab (cookie session established via `POST /api/v1/auth/session`)

---

## 1) Summary

This report verifies security controls on the `/api/v1/notes` interface.

* List and detail access are scoped to the current user.
* Detail lookup is owner-bound and returns the same JSON `404` for foreign and non-existent notes.
* List responses do not expose the `owner` field.
* Pagination uses bounded `limit` / `offset` inputs and may expose RFC 5988 `Link` headers.
* Sorting is restricted to an allowlist: `id | title` and `asc | desc`.
* Invalid sort input fails with predictable JSON errors.
* Relevant verification outcomes are written to `logs/authlab.log` as structured events.

---

## 2) Scope & Preconditions

* complete [SETUP.md](../../../SETUP.md)
* Postman Desktop used as client.
* Collection configured with:
  * `baseUrl = http://127.0.0.1:5000/api/v1`
  * `note_id = 1`
  * `foreign_note_id = 4`

**Fixture note:** `foreign_note_id` points to a seeded note owned by a foreign principal (`alice`) used for authorization test cases. `alice` is not a separately bootstrapped interactive demo account.

---

## 3) Verification procedure

### A) Owner-only list with pagination (expect 200)

Request:  
`GET {{baseUrl}}/notes?limit=2&offset=0&sort_by=title&sort_dir=asc`

**Expected:**

* `200 OK`
* only current user's notes are returned
* response items contain `id` and `title`, but no `owner`
* first page exposes `Link: ... rel="next"`

![Notes list — code 200](notes_list_200.png)

**Body JSON:**

```json
{
    "count": 2,
    "items": [
        {
            "id": 1,
            "title": "Admin note #1"
        },
        {
            "id": 2,
            "title": "Admin note #2"
        }
    ],
    "limit": 2,
    "offset": 0,
    "total": 3
}
```

### B) Owner-only detail (expect 200)

Request:
`GET {{baseUrl}}/notes/{{note_id}}`

**Expected:**

* `200 OK`
* response contains the requested note
* response body contains `id`, `title`, `body`
* no `owner` field is exposed

![Notes own detail — code 200](notes_detail_own_200.png)

**Body JSON:**

```json
{
    "body": "Seeded note 1 for admin",
    "id": 1,
    "title": "Admin note #1"
}
```

### C) Foreign note is masked (expect 404)

Request:
`GET {{baseUrl}}/notes/{{foreign_note_id}}`

**Expected:** `404 not_found`

![Notes foreign detail — masked 404](notes_detail_foreign_404.png)

**Body JSON:**

```json
{
    "error": {
        "code": "not_found",
        "message": "Resource not found"
    }
}
```

### D) Non-existent note is masked the same way (expect 404)

Request:
`GET {{baseUrl}}/notes/999`

**Expected:** `404 not_found`

![Notes missing detail — masked 404](notes_detail_missing_404.png)

**Body JSON:**

```json
{
    "error": {
        "code": "not_found",
        "message": "Resource not found"
    }
}
```

**Verification note:**
Foreign and non-existent note IDs produce the same JSON `404`, reducing enumeration signal.


### E) Invalid sort field (expect 400)

Request:
`GET {{baseUrl}}/notes?limit=20&offset=0&sort_by=owner&sort_dir=asc`

**Expected:** `400 invalid_sort_by`

![Notes invalid sort — code 400](notes_invalid_sort_400.png)

**Body JSON:**

```json
{
    "error": {
        "code": "invalid_sort_by",
        "message": "Invalid sort_by"
    }
}
```

---

## 4) Full log artifact

Full server-side trace for the scenarios in this report: [full_log.jsonl](full_log.jsonl)

---

## 5) Result

* `/notes` and `/notes/{note_id}` enforce owner-only access.
* Detail lookup is owner-bound and masks foreign and non-existent IDs behind the same JSON `404`.
* List and detail responses do not leak the `owner` field.
* Pagination remains explicit through bounded inputs and RFC 5988 `Link` headers.
* Invalid sort input fails with a predictable JSON error.
