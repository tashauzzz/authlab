# Reflected XSS — `/search` Output Encoding Boundary (PoC → Fix → Verify)

* **Status:** Fixed
* **Severity:** Medium
* **Security impact:** Reflected client-side script execution through unescaped query input
* **Route:**
  * `GET /search`
* **Parameter:** `q`
* **Environment:** AuthLab (browser flow, authenticated as `admin`)
* **Toggle:** `XSS_R_STATE` env var (`poc` = vulnerable branch, `safe` = fixed branch)

---

## 1) Summary

This report verifies the Reflected XSS boundary in the HTML search flow.

* `GET /search` accepts a user-controlled query parameter `q`.
* The value of `q` is reflected back into the HTML response.
* `poc` mode demonstrates unsafe rendering and browser execution.
* `safe` mode verifies escaped rendering through normal Jinja output handling.
* Relevant verification outcomes are written to `logs/authlab.log` as structured events.

---

## 2) Scope & Preconditions

* complete [SETUP.md](../../../setup/SETUP.md)
* Browser traffic is captured via Burp Suite app
* Browser page screenshots are used to show script execution / non-execution
* Local account used for verification: `admin`
* To reproduce the vulnerable branch, set `XSS_R_STATE=poc` and restart the app
* To verify the fixed branch, set `XSS_R_STATE=safe` and restart the app

Main implementation files:

* [authlab/web/xss_reflected_html.py](../../../../authlab/web/xss_reflected_html.py)
* [authlab/templates/search.html](../../../../authlab/templates/search.html)

---

## 3) PoC branch: why it is vulnerable

The search template disables Jinja autoescaping for reflected query input:

Fragment from `search.html`:

```jinja2
{% autoescape false %}{{ q }}{% endautoescape %}
```

Because `q` comes from the user-controlled query string, disabling autoescape causes reflected input to be interpreted by the browser as HTML/JavaScript when `/search` is rendered.

---

## 4) PoC verification

### A) PoC mode reflects XSS payload without escaping (expect 200)

Request:
`GET /search?q=<img src=x onerror=alert(1)>`

Payload:

```html
<img src=x onerror=alert(1)>
```

**Expected:**

* `200 OK`
* response body contains the reflected payload as HTML markup
* payload is not encoded as text

![PoC reflected payload in response](poc_reflected_payload_200.png)

### B) Reflected payload executes in browser (PoC impact)

Action:
open `/search?q=<img src=x onerror=alert(1)>` in the browser with `XSS_R_STATE=poc`

**Expected:**

* browser renders the search page
* reflected payload executes when the page is displayed

![PoC reflected payload executes](poc_reflected_payload_executes.png)

---

## 5) Fix boundary: safe output rendering

Safe mode changes the output rendering boundary.

Fragment from `search.html`:

```jinja2
{{ q }}
```

In safe mode, the template relies on normal Jinja escaping. This keeps reflected input in text context instead of executable HTML.

---

## 6) Safe-mode verification

### C) Safe mode renders reflected payload as text (expect 200)

Request:
`GET /search?q=<img src=x onerror=alert(1)>` with `XSS_R_STATE=safe`

Payload:

```html
<img src=x onerror=alert(1)>
```

**Expected:**

* `200 OK`
* reflected payload is rendered as text
* payload is encoded instead of being interpreted as HTML markup

![Safe reflected payload in response](safe_reflected_payload_200.png)

### D) Safe mode does not execute reflected payload in browser

Action:
open `/search?q=<img src=x onerror=alert(1)>` in the browser with `XSS_R_STATE=safe`

**Expected:**

* browser renders the search page
* payload is visible as text
* payload does not execute

![Safe reflected payload — no execution](safe_reflected_no_execution.png)

---

## 7) Full log artifact

Full server-side trace for the scenarios in this report: [full_log.jsonl](full_log.jsonl)

---

## 8) Result

* The `poc` branch demonstrates Reflected XSS by reflecting query input into an executable HTML context.
* Browser execution confirms that the reflected `q` value reached an executable HTML context.
* The `safe` branch fixes the issue by rendering `q` through normal Jinja escaping.
* In `safe` mode, the payload remains visible as text and does not execute as HTML/JavaScript.

