# API Products — Query Safety + Validation + Pagination

* **Status:** Adopted
* **Security impact:** Safe query construction, strict parameter validation, predictable pagination behavior
* **Route:**

  * `GET /api/v1/products`
* **Environment:** AuthLab (cookie session established via `POST /api/v1/auth/session`)

---

## 1) Summary

This report verifies security controls on the `/api/v1/products` query interface.

* Baseline search returns a bounded, paginated result set and exposes RFC 5988 `Link` navigation when applicable.
* Search input `q` is handled through parameterized SQL and SQLi-style input is treated as data.
* Numeric filters `min_price` and `max_price` are validated before query execution.
* Pagination parameters `limit` and `offset` are validated and bounded.
* Sorting is restricted to an allowlist: `id | name | price` and `asc | desc`.
* Invalid range and invalid sort input fail with predictable JSON errors.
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

### A) Baseline search (expect 200)

Request:
`GET {{baseUrl}}/products?q=lap&limit=2&offset=0&sort_by=name&sort_dir=asc`
**Expected:**

* `200 OK`
* filtered product list returned
* `total` reflects normal search semantics
* first page exposes `Link: ... rel="next"`

![Products baseline search — code 200](products_baseline_200.png)

**Body JSON:**

```json
{
    "count": 2,
    "items": [
        {
            "id": 2,
            "name": "Laptop Air 13",
            "price": 999.0
        },
        {
            "id": 12,
            "name": "Laptop Edge 14",
            "price": 1149.0
        }
    ],
    "limit": 2,
    "offset": 0,
    "total": 12
}
```

### B) Pagination links (middle page)

Request:
`GET {{baseUrl}}/products?q=lap&limit=2&offset=2&sort_by=name&sort_dir=asc`

**Expected:**

* `200 OK`
* `Link` header contains both `rel="prev"` and `rel="next"`
* response body keeps the same paginated shape

![Products middle page  — code 200](products_middle_page_200.png)

**Body JSON:**

```json
{
    "count": 2,
    "items": [
        {
            "id": 6,
            "name": "Laptop Flex 14",
            "price": 1049.0
        },
        {
            "id": 10,
            "name": "Laptop Flex 16",
            "price": 1399.0
        }
    ],
    "limit": 2,
    "offset": 2,
    "total": 12
}
```

### C) SQLi-negative check on `q` (expect safe behavior)

Request:
`GET {{baseUrl}}/products?q=' OR 1=1--&limit=2&offset=0&sort_by=name&sort_dir=asc`

**Expected:**

* `200 OK`
* payload is treated as data, not SQL syntax
* observed `total` is not greater than baseline

![Products SQLi negative check — code 200](products_sqli_negative_200.png)


**Body JSON:**

```json
{
    "count": 0,
    "items": [],
    "limit": 2,
    "offset": 0,
    "total": 0
}
```

**Verification note:**
Observed `Ti <= T0`, where:

* `T0` = baseline `total`
* `Ti` = injection-case `total`


### D) Valid numeric filters (expect 200)

Request:
`GET {{baseUrl}}/products?q=lap&min_price=1000&max_price=1500&limit=20&offset=0&sort_by=price&sort_dir=asc`

**Expected:**

* `200 OK`
* only products within the requested range are returned
* response remains paginated in the same shape

![Products valid numeric filters — code 200](products_valid_filters_200.png)

**Body JSON:**

```json
{
    "count": 6,
    "items": [
        {
            "id": 6,
            "name": "Laptop Flex 14",
            "price": 1049.0
        },
        {
            "id": 5,
            "name": "Laptop Work 14",
            "price": 1099.0
        },
        {
            "id": 12,
            "name": "Laptop Edge 14",
            "price": 1149.0
        },
        {
            "id": 4,
            "name": "Laptop Pro 14",
            "price": 1299.0
        },
        {
            "id": 10,
            "name": "Laptop Flex 16",
            "price": 1399.0
        },
        {
            "id": 7,
            "name": "Laptop Gamer 15",
            "price": 1499.0
        }
    ],
    "limit": 20,
    "offset": 0,
    "total": 6
}
```

### E) Invalid range (expect 400)

Request:
`GET {{baseUrl}}/products?min_price=1500&max_price=1000&limit=20&offset=0&sort_by=name&sort_dir=asc`

**Expected:** `400 invalid_range`

![Products invalid range — code 400](products_invalid_range_400.png)

**Body JSON:**

```json
{
    "error": {
        "code": "invalid_range",
        "message": "Invalid range"
    }
}
```

### F) Invalid sort field (expect 400)

Request:
`GET {{baseUrl}}/products?q=lap&limit=20&offset=0&sort_by=owner&sort_dir=asc`

**Expected:** `400 invalid_sort_by`

![Products invalid sort — code 400](products_invalid_sort_400.png)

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

## 5) Full log artifact

Full server-side trace for the scenarios in this report: [full_log.jsonl](full_log.jsonl)

---

## 6) Result

* `/products` enforces parameterized search, validated filters, bounded pagination, and allowlisted sorting.
* SQLi-style input in `q` is handled as data and does not widen query semantics.
* Invalid inputs fail with predictable JSON errors.
* Pagination remains explicit and discoverable through RFC 5988 `Link` headers.
