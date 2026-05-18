# AuthLab API — cURL Quickstart

**Purpose:** exercise the core API routes locally with `curl`, using cookie session and CSRF correctly.  
**Routes covered:** `/api/v1/auth/session`, `/api/v1/guestbook/messages`, `/api/v1/guestbook/messages/{id}`, `/api/v1/products`, `/api/v1/notes`, `/api/v1/notes/{id}`.

---

## 1) Prerequisites

* complete [SETUP.md](../SETUP.md)
* `curl` available
* `jq` available (used below to capture the `csrf_token`)

---

## 2) One-time shell setup

```bash
export BASE="http://127.0.0.1:5000/api/v1"
export DEV_API_KEY="YOUR_DEV_KEY"
export COOKIE_JAR="./cookies.txt"

rm -f "$COOKIE_JAR"
unset CSRF
```

---

## 3) Bootstrap session and capture CSRF

```bash
export CSRF="$(
  curl -s -c "$COOKIE_JAR" \
    -X POST \
    -H "Authorization: Bearer $DEV_API_KEY" \
    "$BASE/auth/session" | jq -r .csrf_token
)"

echo "CSRF=$CSRF"
```

Result:

* session cookie stored in `cookies.txt`
* CSRF token stored in `$CSRF`

---

## 4) Optional: check current session

`GET /auth/session` is introspection-only.

```bash
curl -i -b "$COOKIE_JAR" \
  "$BASE/auth/session"
```

Possible states:

* `200 OK` — active cookie session
* `401 unauthorized` — no valid cookie session
* `409 bootstrap_required` — session exists but `csrf_token` is missing; call `POST /auth/session` again

---

## 5) Guestbook

### Create message

```bash
curl -i -b "$COOKIE_JAR" \
  -X POST \
  -H "Content-Type: application/json" \
  -H "X-CSRF-Token: $CSRF" \
  -d '{"message":"hello from curl"}' \
  "$BASE/guestbook/messages"
```

Expected: `201 Created` and `Location: /api/v1/guestbook/messages/{id}`

### List messages

```bash
curl -i -b "$COOKIE_JAR" \
  "$BASE/guestbook/messages?limit=5&offset=0"
```

### Read one message

```bash
curl -i -b "$COOKIE_JAR" \
  "$BASE/guestbook/messages/1"
```

---

## 6) Products

### Baseline search

```bash
curl -i -b "$COOKIE_JAR" \
  "$BASE/products?q=lap&limit=2&offset=0&sort_by=name&sort_dir=asc"
```

Expected: `200 OK` and `Link` header when next page exists.

### SQLi-negative check

```bash
curl -i -b "$COOKIE_JAR" \
  "$BASE/products?q=' OR 1=1--&limit=2&offset=0&sort_by=name&sort_dir=asc"
```

Expected: payload handled as data, not SQL syntax.

### Valid numeric filters

```bash
curl -i -b "$COOKIE_JAR" \
  "$BASE/products?q=lap&min_price=1000&max_price=1500&limit=20&offset=0&sort_by=price&sort_dir=asc"
```

### Invalid range

```bash
curl -i -b "$COOKIE_JAR" \
  "$BASE/products?min_price=1500&max_price=1000&limit=20&offset=0&sort_by=name&sort_dir=asc"
```

Expected: `400 invalid_range`

---

## 7) Notes

### Owner-only list

```bash
curl -i -b "$COOKIE_JAR" \
  "$BASE/notes?limit=2&offset=0&sort_by=title&sort_dir=asc"
```

Expected: current user’s notes only; `Link` header when next page exists.

### Own note detail

```bash
curl -i -b "$COOKIE_JAR" \
  "$BASE/notes/1"
```

### Foreign note detail (masked)

```bash
curl -i -b "$COOKIE_JAR" \
  "$BASE/notes/4"
```

Expected: `404 not_found`

### Non-existent note detail (masked)

```bash
curl -i -b "$COOKIE_JAR" \
  "$BASE/notes/999"
```

Expected: `404 not_found`

---

## 8) Reset session

```bash
rm -f "$COOKIE_JAR"
unset CSRF
```

---

## Notes

* In this quickstart, API access starts with the lab-only bootstrap endpoint `POST /auth/session`.
* A valid API session may also already exist through a browser login.
* GET requests use the cookie session; JSON write requests require both the session cookie and `X-CSRF-Token`.
