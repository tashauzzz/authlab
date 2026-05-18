# SQL Injection — `/products` Query Construction Boundary (PoC → Fix → Verify)

* **Status:** Fixed
* **Severity:** High
* **Security impact:** SQL query manipulation through unsafe string construction
* **Route:**
  * `GET /products`
* **Parameter:** `q`
* **Environment:** AuthLab (browser flow, authenticated as `admin`)
* **Toggle:** `SQLI_STATE` env var (`poc` = vulnerable branch, `safe` = fixed branch)

---

## 1) Summary

This report verifies the SQL Injection boundary in the HTML products search flow.

* `GET /products` accepts a user-controlled query parameter `q`.
* `poc` mode builds the SQL statement through raw string interpolation.
* SQLi-style input can alter the query logic and return unintended product rows.
* `safe` mode uses a parameterized SQL query and treats the payload as data.
* Relevant verification outcomes are written to `logs/authlab.log` as structured events.

---

## 2) Scope & Preconditions

* complete [SETUP.md](../../../setup/SETUP.md)
* Browser traffic is captured via Burp Suite app
* Browser page screenshots are used to show rendered product result sets.
* Local account used for verification: `admin`
* To reproduce the vulnerable branch, set `SQLI_STATE=poc` and restart the app
* To verify the fixed branch, set `SQLI_STATE=safe` and restart the app

Main implementation files:

* [authlab/web/sqli_html.py](../../../../authlab/web/sqli_html.py)
* [authlab/templates/products.html](../../../../authlab/templates/products.html)

---

## 3) PoC branch: why it is vulnerable

The vulnerable branch inserts user-controlled search input directly into the SQL statement.

Fragment from `sqli_html.py`:

```python
sql = f"SELECT id, name, price FROM products WHERE name LIKE '%{q}%';"
cur.execute(sql)
```

Because `q` is interpolated into the SQL string, characters such as `'`, boolean operators, and SQL comments can change the query structure instead of being treated as search text.

---

## 4) PoC verification

### A) PoC mode allows SQLi query manipulation (expect 200)

Request:  
`GET /products?q=' OR 1=1--`

Payload:

```sql
' OR 1=1--
```

**Expected:**

* `200 OK`
* injected condition changes the SQL query logic
* response shows expanded result count
* rendered page returns unintended product rows

![PoC SQLi request and expanded result count](poc_sqli_request_response_200.png)

![PoC SQLi expanded result set in browser](poc_sqli_all_rows_browser.png)

---

## 5) Fix boundary: parameterized SQL query

Safe mode changes the query construction boundary.

Fragment from `sqli_html.py`:

```python
search = f"%{q}%"
cur.execute(
    "SELECT id, name, price FROM products WHERE name LIKE ?;",
    (search,),
)
```

The SQL statement remains fixed, while the search value is passed separately as a bound parameter. The database treats the payload as data, not as executable SQL syntax.

---

## 6) Safe-mode verification

### B) Safe mode treats SQLi payload as data (expect 200)

Request:  
`GET /products?q=' OR 1=1--` with `SQLI_STATE=safe`

Payload:

```sql
' OR 1=1--
```

**Expected:**

* `200 OK`
* payload is treated as a literal search string
* response does not return unintended product rows

![Safe SQLi payload treated as data](safe_sqli_payload_no_rows_200.png)

### C) Safe mode still accepts normal search input (expect 200)

Request:  
`GET /products?q=key` with `SQLI_STATE=safe`

**Expected:**

* `200 OK`
* normal partial search still works
* matching product rows are returned

![Safe normal products search — 200](safe_products_normal_search_200.png)

---

## 7) Full log artifact

Full server-side trace for the scenarios in this report: [full_log.jsonl](full_log.jsonl)

---

## 8) Result

* The `poc` branch demonstrates SQL Injection by combining user-controlled search input with raw SQL string construction.
* The injected payload changes the SQL query logic and returns unintended product rows.
* The `safe` branch fixes the issue by keeping the SQL statement fixed and binding the search value as a parameter.
* In `safe` mode, SQLi-style input is treated as data, while normal product search remains functional.