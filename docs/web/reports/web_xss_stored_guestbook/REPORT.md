# Stored XSS — `/guestbook` Storage + Rendering Boundary (PoC → Fix → Verify)

* **Status:** Fixed
* **Severity:** High
* **Security impact:** Stored client-side script execution through persisted user content
* **Routes:**
  * `GET /guestbook`
  * `POST /guestbook`
* **Parameter:** `message`
* **Environment:** AuthLab (browser flow, authenticated as `admin`)
* **Toggle:** `XSS_S_STATE` env var (`poc` = vulnerable branch, `safe` = fixed branch)

---

## 1) Summary

This report verifies the Stored XSS boundary in the HTML guestbook flow.

* `POST /guestbook` stores user-controlled messages in `guestbook_messages`.
* `GET /guestbook` renders stored messages back into HTML.
* `poc` mode demonstrates unsafe rendering and browser execution.
* `safe` mode verifies escaped rendering and rejection of new markup submissions.
* Relevant verification outcomes are written to `logs/authlab.log` as structured events.

---

## 2) Scope & Preconditions

* complete [SETUP.md](../../../setup/SETUP.md)
* Browser traffic is captured via Burp Suite app
* Browser page screenshots are used to show script execution / non-execution
* Local account used for verification: `admin`
* To reproduce the vulnerable branch, set `XSS_S_STATE=poc` and restart the app
* To verify the fixed branch, set `XSS_S_STATE=safe` and restart the app

Main implementation files:

* [authlab/web/xss_stored_html.py](../../../../authlab/web/xss_stored_html.py)
* [authlab/templates/guestbook.html](../../../../authlab/templates/guestbook.html)

---

## 3) PoC branch: why it is vulnerable

The guestbook template disables Jinja autoescaping for stored message content:

Fragment from `guestbook.html`:

```jinja2
{% autoescape false %}{{ m["message"] }}{% endautoescape %}
```

Because `m["message"]` comes from user-controlled guestbook input, disabling autoescape causes stored text to be interpreted by the browser as HTML/JavaScript when `/guestbook` is rendered.

---

## 4) PoC verification

### A) PoC mode accepts stored XSS payload (expect 302)

Request:
`POST /guestbook` with valid session, valid `csrf_token`, and XSS payload in `message`

Payload:

```html
<img src=x onerror=alert(1)>
```

**Expected:**

* `302 Found`
* `Location: /guestbook`
* payload is accepted for storage

![PoC payload submit — 302](poc_post_payload_302.png)

### B) PoC mode renders stored payload without escaping (expect 200)

Request:
`GET /guestbook`

**Expected:**

* `200 OK`
* response body contains the stored payload as HTML markup
* payload is not encoded as plain text

![PoC guestbook response — 200](poc_get_guestbook_200.png)

![PoC raw payload in response](poc_get_raw_payload_200.png)

### C) Stored payload executes in browser (PoC impact)

Action:
open `/guestbook` in the browser after the payload has been stored in `poc` mode

**Expected:**

* browser renders the guestbook page
* stored payload executes when the message is displayed

![PoC payload executes](poc_payload_executes.png)

---

## 5) Fix boundary: safe rendering and markup rejection

Safe mode changes two boundaries: stored message rendering and new markup submission.

Fragment from `guestbook.html`:

```jinja2
{{ m["message"] }}
```

This makes previously stored markup appear as text instead of executable HTML.  
Safe mode also rejects new markup submissions before storage.

Fragment from `xss_stored_html.py`:

```python
if core.XSS_S_STATE != "poc" and ("<" in message or ">" in message):
    token = core.ensure_csrf_token()
    ...
    return (
        render_template(
            "guestbook.html",
            messages=messages,
            csrf_token=token,
            state=core.XSS_S_STATE,
            error="Markup is not allowed in safe mode",
            max_len=core.MAX_MSG_LEN,
        ),
        400,
    )
```

---

## 6) Safe-mode verification

### D) Safe mode renders previously stored markup as text (expect 200)

Request:
`GET /guestbook` with `XSS_S_STATE=safe`

**Expected:**

* `200 OK`
* previously stored markup is rendered as text
* payload does not execute in the browser

![Safe render — no execution](safe_render_no_execution.png)

### E) Safe mode rejects new markup submission (expect 400)

Request:
`POST /guestbook` with valid session, valid `csrf_token`, and XSS payload in `message`

Payload:

```html
<img src=x onerror=alert(1)>
```

**Expected:**

* `400 Bad Request`
* submitted markup is rejected
* guestbook page is re-rendered with an error
* the submitted payload is not added as a new raw guestbook message

![Safe mode rejects markup — 400](safe_reject_markup_400.png)

![Safe mode reject response — existing payload remains encoded](safe_reject_existing_payload_encoded.png)

### F) Safe mode still accepts normal text (expect 302)

Request:
`POST /guestbook` with valid session, valid `csrf_token`, and plain text message

Message:

```text
hello
```

**Expected:**

* `302 Found`
* `Location: /guestbook`
* plain text message is accepted

![Safe text message — 302](safe_text_message_302.png)

---

## 7) Full log artifact

Full server-side trace for the scenarios in this report: [full_log.jsonl](full_log.jsonl)

---

## 8) Result

* The `poc` branch demonstrates Stored XSS by combining persistent guestbook storage with unsafe template rendering.
* The browser execution confirms that stored message content reached an executable HTML context.
* The `safe` branch fixes the issue at two boundaries: escaped rendering for existing stored content and rejection of new markup submissions.
* Normal text submissions remain accepted in `safe` mode.

