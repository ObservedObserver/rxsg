#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")"

SQL_SRC="database/bloodwar.sql"
SQL_EXPECTED=71010020
NET="rxsg-net"

# --- 1. database dump ---
if [ ! -f "$SQL_SRC" ]; then
  echo "ERROR: $SQL_SRC not found. Restore it from the git repo or download:"
  echo "  https://ghfast.top/https://raw.githubusercontent.com/lgren/rxsg/master/database/bloodwar.sql"
  exit 1
fi
if [ "$(stat -c%s "$SQL_SRC")" -lt "$SQL_EXPECTED" ]; then
  echo "ERROR: $SQL_SRC incomplete ($(stat -c%s "$SQL_SRC") / $SQL_EXPECTED bytes)."
  exit 1
fi
echo "SQL dump ready."

# --- 2. runtime dirs writable by container (www-data uid 33) ---
mkdir -p server/sessions server/game/sessions db_data
chmod -R 777 server/sessions server/game/sessions 2>/dev/null || true

# --- 3. network + containers (raw docker, no compose) ---
docker network create "$NET" >/dev/null 2>&1 || true

echo "Building web image..."
docker build -t rxsg-web .

docker rm -f rxsg-web rxsg-db >/dev/null 2>&1 || true

echo "Starting MySQL..."
docker run -d --name rxsg-db --network "$NET" \
  -e MYSQL_ROOT_PASSWORD=123456 -e MYSQL_DATABASE=bloodwar \
  -v "$PWD/db_data:/var/lib/mysql" \
  mysql:5.7 --character-set-server=utf8mb4 --collation-server=utf8mb4_unicode_ci \
  --lower_case_table_names=1 --sql_mode=NO_ENGINE_SUBSTITUTION

echo "Waiting for MySQL..."
for i in $(seq 1 60); do
  docker exec rxsg-db mysqladmin ping -uroot -p123456 --silent >/dev/null 2>&1 && break
  sleep 3
done

echo "Starting web (port 8080)..."
docker run -d --name rxsg-web --network "$NET" \
  -e DB_HOST=rxsg-db \
  -v "$PWD:/var/www/html" \
  -p 8080:80 rxsg-web

# --- 4. import database ---
echo "Importing $SQL_SRC ..."
docker exec -i rxsg-db mysql -uroot -p123456 --default-character-set=utf8mb4 bloodwar < "$SQL_SRC"

tables=$(docker exec rxsg-db mysql -uroot -p123456 -N -e "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='bloodwar';" 2>/dev/null)
echo "Done. bloodwar has $tables tables."
echo "  Game:      http://localhost:8080/"
echo "  GM admin:  http://localhost:8080/manage/"

# --- 5. install game cron (every 1s, idempotent) ---
# 自动写入/更新 crontab，避免迁移后遗忘。crontab 最小粒度是分钟，
# 故用 60 条 "sleep 0..59" 条目实现每 1 秒触发一次 run_cron.sh。
setup_cron() {
  local project_dir="$1"
  local marker="# --- rxsg cron (auto-managed by deploy.sh) ---"
  local tmp
  tmp="$(mktemp)"

  # 清除旧式 rxsg 条目（旧 marker 块 / end marker / 无标记的 run_cron.sh 行），保证幂等
  crontab -l 2>/dev/null | grep -v "rxsg cron" | grep -v "run_cron.sh" > "$tmp" || true

  if ! grep -q "run_cron.sh" "$tmp"; then
    {
      echo "$marker"
      for s in $(seq 0 1 59); do
        echo "* * * * * sleep $s; $project_dir/run_cron.sh > /dev/null 2>&1"
      done
      echo "# --- end rxsg cron ---"
    } >> "$tmp"
    crontab "$tmp"
    echo "Installed rxsg cron: run_cron.sh every 1s (60 triggers)."
  else
    echo "rxsg cron already present; skipped."
  fi
  rm -f "$tmp"
}

setup_cron "$PWD"
