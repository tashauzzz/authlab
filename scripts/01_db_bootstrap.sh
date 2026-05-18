#!/usr/bin/env bash
set -euo pipefail
IFS=$'\n\t'

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &>/dev/null && pwd)/_common.sh"

ENV_FILE="$REPO_ROOT/.env"
DB_INIT="$REPO_ROOT/scripts/db/db_init.py"
PY="$REPO_ROOT/.venv/bin/python"

STATE_DIR="$REPO_ROOT/.state"
READY_FILE="$STATE_DIR/db-ready"

[[ -f "$ENV_FILE" ]] || die "Missing env file: $ENV_FILE (run ./scripts/00_bootstrap.sh first)"
[[ -f "$DB_INIT" ]] || die "DB init script not found: $DB_INIT"
[[ -x "$PY" ]] || die "Python not found in .venv: $PY (run ./scripts/00_bootstrap.sh first)"

info "Env file: $ENV_FILE"
info "Python: $PY"
info "DB init script: $DB_INIT"
info "Ready marker: $READY_FILE"

mkdir -p "$STATE_DIR"
rm -f "$READY_FILE"

set -a
# shellcheck disable=SC1090
source "$ENV_FILE"
set +a

[[ -n "${DB_PATH:-}" ]] || die "DB_PATH is empty or missing after loading: $ENV_FILE"
info "DB_PATH=$DB_PATH"

info "Initializing database (existing DB will be recreated)..."
"$PY" "$DB_INIT" init || die "DB init failed"

info "Verifying database..."
"$PY" "$DB_INIT" verify || die "DB verify failed"

cat > "$READY_FILE" <<EOF
ENV_FILE=$ENV_FILE
DB_PATH=$DB_PATH
STATUS=ready
EOF

info "DB init + verify complete"
info "Ready marker written: $READY_FILE"
exit 0