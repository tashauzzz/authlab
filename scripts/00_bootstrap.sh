#!/usr/bin/env bash
set -euo pipefail
IFS=$'\n\t'

# Shared helpers: REPO_ROOT, info(), die()
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &>/dev/null && pwd)/_common.sh"

# New files created here should be private by default (.env contains secrets).
umask 077

FORCE=0
PY=""

VENV_DIR="$REPO_ROOT/.venv"
APP_REQ="$REPO_ROOT/requirements.txt"

SRC="$REPO_ROOT/.env.example"
FINAL_DST="$REPO_ROOT/.env"
WORK_DST="${FINAL_DST}.tmp"

# If env is rebuilt, previous DB-ready state should not be trusted.
STATE_DIR="$REPO_ROOT/.state"
READY_FILE="$STATE_DIR/db-ready"

for arg in "$@"; do
  case "$arg" in
    --force)
      FORCE=1
      ;;
    *)
      die "Unknown arg: $arg (use: [--force])"
      ;;
  esac
done

# Remove incomplete temp env on failure.
cleanup_tmp() {
  local status=$?
  if [[ "$status" -ne 0 && -f "$WORK_DST" ]]; then
    rm -f "$WORK_DST" || true
    info "Removed incomplete temp file: $WORK_DST"
  fi
}
trap cleanup_tmp EXIT

info "Repo root: $REPO_ROOT"
info "Virtual env: $VENV_DIR"
info "Env template: $SRC"
info "Env output: $FINAL_DST"

ensure_host_venv() {
  if [[ -x "$VENV_DIR/bin/python" ]]; then
    info "Using existing .venv"
  else
    command -v python3 >/dev/null 2>&1 || die "python3 not found (required to create .venv)"
    info "Creating .venv"
    python3 -m venv "$VENV_DIR" || die "Failed to create .venv"
  fi

  PY="$VENV_DIR/bin/python"
  [[ -x "$PY" ]] || die "Python not found in .venv: $PY"

  info "Python selected: $PY"
  info "Python version: $("$PY" -V 2>&1)"

  info "Upgrading pip in .venv"
  "$PY" -m pip install --upgrade pip || die "Failed to upgrade pip in .venv"

  info "pip version: $("$PY" -m pip --version 2>&1)"
}

install_app_requirements() {
  [[ -s "$APP_REQ" ]] || die "Requirements file missing or empty: $APP_REQ"

  info "Installing $(basename "$APP_REQ") into .venv"
  "$PY" -m pip install -r "$APP_REQ" || die "Failed to install: $APP_REQ"
}

# Replace KEY=VALUE if present, otherwise append it.
set_kv() {
  local file="$1" key="$2" val="$3"
  local tmp="${file}.tmp"

  awk -v k="$key" -v v="$val" '
    BEGIN { found=0 }
    $0 ~ ("^" k "=") { print k "=" v; found=1; next }
    { print }
    END { if (found==0) print k "=" v }
  ' "$file" > "$tmp" || return 1

  mv "$tmp" "$file" || return 1
  return 0
}

get_kv() {
  local file="$1" key="$2"
  grep -E "^${key}=" "$file" 2>/dev/null | head -n 1 | cut -d= -f2-
}

rand_hex() {
  od -An -N "$1" -tx1 /dev/urandom | tr -d ' \n'
}

is_true() {
  local v
  v="$(printf "%s" "${1:-}" | tr '[:upper:]' '[:lower:]')"
  [[ "$v" == "true" ]]
}

MIN_ADMIN_PASS_LEN=12

password_is_forbidden() {
  local pwd="$1"
  local lowered

  lowered="$(printf "%s" "$pwd" | tr '[:upper:]' '[:lower:]')"

  case "$lowered" in
    admin|password|adminadmin|passwordpassword|qwerty|letmein|1|11111111|12345678|123456789|1234567890)
      return 0
      ;;
    *)
      return 1
      ;;
  esac
}

validate_admin_password() {
  local pwd="$1"

  [[ -n "$pwd" ]] || die "Admin password must not be empty"

  # Reject passwords made only of whitespace.
  [[ -n "${pwd//[[:space:]]/}" ]] || die "Admin password must not be blank or whitespace-only"

  if [[ "${#pwd}" -lt "$MIN_ADMIN_PASS_LEN" ]]; then
    die "Admin password must be at least $MIN_ADMIN_PASS_LEN characters long"
  fi

  if password_is_forbidden "$pwd"; then
    die "Admin password is too weak or too common"
  fi
}

prompt_admin_password() {
  local pwd1="" pwd2=""

  while true; do
    read -r -s -p "Admin password (hidden): " pwd1
    printf "\n" >&2
    read -r -s -p "Repeat admin password: " pwd2
    printf "\n" >&2

    [[ "$pwd1" == "$pwd2" ]] || {
      printf "[ERROR] Passwords do not match. Try again.\n" >&2
      continue
    }

    validate_admin_password "$pwd1"
    printf "%s" "$pwd1"
    return 0
  done
}

# Key must exist, be non-empty, and not remain a template placeholder.
require_kv_ready() {
  local file="$1" key="$2" val
  val="$(get_kv "$file" "$key")"

  [[ -n "${val// }" ]] || die "Required key '$key' is empty or missing in: $file"

  case "$val" in
    CHANGE_ME|*EXAMPLE*|*example*|*PLACEHOLDER*)
      die "Key '$key' still looks like a placeholder in: $file"
      ;;
  esac
}

validate_final_env() {
  local file="$1"
  [[ -f "$file" ]] || die "Env file not found: $file"

  require_kv_ready "$file" "SECRET_KEY"
  require_kv_ready "$file" "DEV_API_KEY"
  require_kv_ready "$file" "DB_PATH"
  require_kv_ready "$file" "ADMIN_PWHASH"

  local mfa_enabled
  mfa_enabled="$(get_kv "$file" "ADMIN_MFA_ENABLED")"
  if is_true "$mfa_enabled"; then
    require_kv_ready "$file" "ADMIN_MFA_SECRET"
  fi
}

# Prepare project-local Python runtime.
ensure_host_venv
install_app_requirements

[[ -f "$SRC" ]] || die "Template not found: $SRC"

# Keep existing .env unless overwrite was requested explicitly.
if [[ -f "$FINAL_DST" && "$FORCE" -ne 1 ]]; then
  info "File already exists, not touching: $FINAL_DST (use --force to overwrite)"
  validate_final_env "$FINAL_DST"
  info "Validated existing env file: $FINAL_DST"
  info "Bootstrap complete"
  info "To activate .venv in current shell, run: source .venv/bin/activate"
  exit 0
fi

mkdir -p "$STATE_DIR"
rm -f "$READY_FILE"
info "Cleared stale DB ready marker: $READY_FILE"

# Build env through a temp file first, then move it into place.
cp -f "$SRC" "$WORK_DST" || die "Failed to copy template to temp file: $WORK_DST"
info "Created temp file: $WORK_DST"

# Normalize line endings and remove blank lines from the template.
sed -i 's/\r$//' "$WORK_DST" 2>/dev/null || true
sed -i '/^[[:space:]]*$/d' "$WORK_DST" 2>/dev/null || true
chmod 600 "$WORK_DST" 2>/dev/null || true

SECRET_KEY="$(rand_hex 32)"
DEV_API_KEY="dev-$(rand_hex 12)"

set_kv "$WORK_DST" "SECRET_KEY" "$SECRET_KEY" || die "Failed to set SECRET_KEY"
set_kv "$WORK_DST" "DEV_API_KEY" "$DEV_API_KEY" || die "Failed to set DEV_API_KEY"
info "Generated: SECRET_KEY, DEV_API_KEY"

# Store only the admin password hash, never the raw password.
"$PY" -c 'import werkzeug.security' >/dev/null 2>&1 || die "Missing Python module: werkzeug"

ADMIN_PASSWORD="$(prompt_admin_password)"

ADMIN_PWHASH="$(
  ADMIN_PASSWORD="$ADMIN_PASSWORD" "$PY" -c '
from werkzeug.security import generate_password_hash
import os
print(generate_password_hash(os.environ["ADMIN_PASSWORD"], method="scrypt"))
'
)"

unset ADMIN_PASSWORD

set_kv "$WORK_DST" "ADMIN_PWHASH" "'$ADMIN_PWHASH'" || die "Failed to set ADMIN_PWHASH"
info "Generated: ADMIN_PWHASH"

# MFA secret is required only when MFA is enabled in config.
MFA_ENABLED="$(get_kv "$WORK_DST" "ADMIN_MFA_ENABLED")"
if is_true "$MFA_ENABLED"; then
  "$PY" -c 'import pyotp' >/dev/null 2>&1 || die "Missing Python module: pyotp"
  MFA_SECRET="$("$PY" -c 'import pyotp; print(pyotp.random_base32())')"
  set_kv "$WORK_DST" "ADMIN_MFA_SECRET" "$MFA_SECRET" || die "Failed to set ADMIN_MFA_SECRET"
  info "Generated: ADMIN_MFA_SECRET"
else
  info "MFA disabled -> not generating ADMIN_MFA_SECRET"
fi

chmod 600 "$WORK_DST" 2>/dev/null || true
mv -f "$WORK_DST" "$FINAL_DST" || die "Failed to move temp file into place: $FINAL_DST"

validate_final_env "$FINAL_DST"
info "Validated env file: $FINAL_DST"
info "Bootstrap complete"
info "To activate .venv in current shell, run: source .venv/bin/activate"
exit 0