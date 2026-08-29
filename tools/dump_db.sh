#!/bin/bash
# Regenerate database/bloodwar.sql from the running rxsg-db container,
# then update the size guard (SQL_EXPECTED) in deploy.sh.
# Usage: tools/dump_db.sh
set -euo pipefail

cd "$(dirname "$0")/.."

SQL="database/bloodwar.sql"
DEPLOY="deploy.sh"
DB_USER="root"
DB_PASS="123456"
DB_NAME="bloodwar"

if ! docker ps --format '{{.Names}}' | grep -qx rxsg-db; then
  echo "ERROR: container rxsg-db is not running." >&2
  exit 1
fi

# Sanity check: the live DB must actually hold the config data.
# A structure-only dump (e.g. after a broken import) must never be
# version-controlled as the canonical schema.
CFG_TASK_ROWS=$(docker exec rxsg-db mysql -u"$DB_USER" -p"$DB_PASS" -N -e "SELECT COUNT(*) FROM $DB_NAME.cfg_task" 2>/dev/null || echo 0)
if [ "$CFG_TASK_ROWS" -lt 5000 ]; then
  echo "ERROR: source DB looks broken (cfg_task has only $CFG_TASK_ROWS rows, expected >= 5000)." >&2
  echo "Refusing to overwrite $SQL. Fix the DB first (re-import a complete dump)." >&2
  exit 1
fi

echo "Dumping $DB_NAME from rxsg-db ..."
# --skip-extended-insert keeps one row per INSERT line, matching the
# upstream/verified dump format and avoiding oversized packet issues on import.
docker exec rxsg-db sh -c "mysqldump -u$DB_USER -p$DB_PASS --default-character-set=utf8mb4 --single-transaction --quick --skip-extended-insert $DB_NAME" > "$SQL"

SIZE=$(stat -c%s "$SQL")
echo "Wrote $SQL ($SIZE bytes)."

# keep the size guard in deploy.sh in sync
sed -i "s/^SQL_EXPECTED=[0-9]*/SQL_EXPECTED=$SIZE/" "$DEPLOY"
echo "Updated SQL_EXPECTED=$SIZE in $DEPLOY."
echo "Done. Review with: git diff --stat database/bloodwar.sql deploy.sh"
