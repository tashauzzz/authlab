# IDOR — `/note/<note_id>` Owner Check Boundary (PoC → Fix → Verify)

* **Status:** Fixed
* **Severity:** High
* **Security impact:** Unauthorized access to another user's note through direct object reference
* **Routes:**
  * `GET /notes`
  * `GET /note/<note_id>`
* **Parameter:** `note_id`
* **Environment:** AuthLab (browser flow, authenticated as `admin`)
* **Toggle:** `IDOR_STATE` env var (`poc` = vulnerable branch, `safe` = fixed branch)

---

## 1) Summary

This report verifies the IDOR boundary in the HTML notes flow.

* `GET /notes` lists notes owned by the current user.
* `GET /note/<note_id>` opens a note detail page by numeric note ID.
* `poc` mode performs note detail lookup by `id` only.
* In `poc` mode, direct access to a foreign note ID exposes another user's note.
* `safe` mode binds note detail lookup to both `id` and current `owner`.
* Relevant verification outcomes are written to `logs/authlab.log` as structured events.

---

## 2) Scope & Preconditions

* complete [SETUP.md](../../../setup/SETUP.md)
* Browser traffic is captured via Burp Suite app
* Browser page screenshots are used to show rendered note access / blocked access
* Local account used for verification: `admin`
* Seeded foreign note used for verification: `note_id = 4`, owned by `alice`
* To reproduce the vulnerable branch, set `IDOR_STATE=poc` and restart the app
* To verify the fixed branch, set `IDOR_STATE=safe` and restart the app

**Fixture note:** `note_id = 4` is a seeded foreign note owned by `alice` and used for IDOR authorization testing. `alice` is not a separately bootstrapped interactive demo account.

Main implementation files:

* [authlab/web/idor_html.py](../../../../authlab/web/idor_html.py)
* [authlab/templates/notes.html](../../../../authlab/templates/notes.html)
* [authlab/templates/note.html](../../../../authlab/templates/note.html)

---

## 3) PoC branch: why it is vulnerable

The notes index is owner-scoped, but the vulnerable detail view performs lookup by note ID only.

Fragment from `idor_html.py`:

```python
cur.execute(
    "SELECT id, title, body, owner FROM notes WHERE id = ? LIMIT 1",
    (note_id,),
)
```

Because the detail query does not include the current authenticated owner, a user can request a valid note ID that is not listed on their own notes index and still receive the foreign note.

---

## 4) PoC verification

The notes index is owner-scoped in both modes. It is used here only to establish the expected access context: authenticated `admin` sees notes `1–3`.

![PoC notes index — own notes only](poc_notes_index_own_notes_200.png)

### A) PoC mode exposes foreign note through direct object access (expect 200)

Action:  
open an owned note, such as `/note/1`, then manually change the object ID in the URL to `/note/4`.

Request:  
`GET /note/4` with `IDOR_STATE=poc`

**Expected:**

* `200 OK`
* foreign note is rendered
* response exposes `Owner: alice`
* authenticated `admin` can read a note not listed on `/notes`

![PoC IDOR exposes foreign note](poc_idor_foreign_note_200.png)

---

## 5) Fix boundary: owner-bound note lookup

Safe mode changes the object lookup boundary.

Fragment from `idor_html.py`:

```python
cur.execute(
    "SELECT id, title, body, owner FROM notes WHERE id = ? AND owner = ? LIMIT 1",
    (note_id, owner),
)
```

The note ID is no longer sufficient by itself. The selected note must also belong to the current authenticated user.

If no matching row is found, the route returns `404`, which avoids revealing whether the note exists under another owner.

---

## 6) Safe-mode verification

### B) Safe mode blocks foreign note access with masked 404 (expect 404)

Request:
`GET /note/4` with `IDOR_STATE=safe`

**Expected:**

* `404 Not Found`
* foreign note content is not rendered
* response does not distinguish a foreign note from an unavailable note

![Safe foreign note blocked — 404](safe_foreign_note_404.png)

### C) Safe mode still allows access to own notes (expect 200)

Request:  
`GET /note/1` with `IDOR_STATE=safe`

**Expected:**

* `200 OK`
* own note is rendered
* response shows `Owner: admin`

![Safe own note allowed — 200](safe_own_note_200.png)

---

## 7) Full log artifact

Full server-side trace for the scenarios in this report: [full_log.jsonl](full_log.jsonl)

---

## 8) Result

* The `poc` branch demonstrates IDOR by allowing note detail lookup with only a numeric object ID.
* The foreign note is not listed on the current user's index, but direct access to `/note/4` exposes `alice`'s note.
* The `safe` branch fixes the issue by binding note detail lookup to both `note_id` and the authenticated owner.
* In `safe` mode, foreign and unavailable note access is blocked with `404`, while access to the current user's own notes remains functional.

