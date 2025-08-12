#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

: "${DB_CONN:=}"        # optional: mysql://user:pass@host:3306/dbname
: "${DB_HOST:=localhost}"
: "${DB_PORT:=3306}"
: "${DB_NAME:=}"
: "${DB_USER:=}"
: "${DB_PASS:=}"
: "${GIT_BRANCH:=main}"
: "${GIT_REMOTE:=origin}"
: "${RENDER_CLI:=npx --yes @softwaretechnik/dbml-renderer}"
: "${DBML_CLI:=npx --yes @dbml/cli}"

OUT_DBML="schema.dbml"
OUT_SVG="docs/diagram.svg"
TMP_SQL="schema_dump.sql"

echo "Starting schema update: $(date -Iseconds)"
mkdir -p docs

if [ -n "$DB_CONN" ]; then
  echo "Generating DBML directly from DB (db2dbml)"
  $DBML_CLI db2dbml mysql "$DB_CONN" -o "$OUT_DBML"
else
  echo "Using mysqldump -> sql2dbml fallback"
  if [ -z "$DB_NAME" ] || [ -z "$DB_USER" ]; then
    echo "ERROR: DB_NAME and DB_USER must be provided for fallback mode"
    exit 2
  fi
  mysqldump --no-data --skip-comments -h "$DB_HOST" -P "$DB_PORT" -u "$DB_USER" -p"$DB_PASS" "$DB_NAME" > "$TMP_SQL"
  $DBML_CLI sql2dbml --mysql "$TMP_SQL" -o "$OUT_DBML"
  rm -f "$TMP_SQL"
fi

echo "Generated $OUT_DBML"

# render to SVG
$RENDER_CLI -i "$OUT_DBML" -o "$OUT_SVG"
echo "Rendered $OUT_SVG"

# git commit & push if changed
git config user.email "${GIT_USER_EMAIL:-ci@example.com}"
git config user.name "${GIT_USER_NAME:-ci-bot}"

git add "$OUT_DBML" "$OUT_SVG" || true
if git diff --cached --quiet; then
  echo "No diagram changes — nothing to commit."
else
  git commit -m "Auto-update DB diagram: $(date -Iseconds)" || true
  git push "$GIT_REMOTE" "$GIT_BRANCH"
  echo "Pushed changes."
fi

echo "Done."

