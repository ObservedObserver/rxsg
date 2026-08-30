#!/bin/bash
# 游戏定时任务：处理科技升级/招募/出征/战斗等队列（每1秒由crontab触发，flock防重入）
# crontab 条目由 deploy.sh 自动安装（见 "# --- rxsg cron" 标记块）。
# 项目目录在此动态推导，迁移仓库位置后无需改本脚本。
PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOCK_FILE="/tmp/rxsg_cron.lock"
LOG_FILE="$PROJECT_DIR/agents/log/cron.log"

mkdir -p "$PROJECT_DIR/agents/log"
exec 9>"$LOCK_FILE"
if flock -n 9; then
    docker exec -w /var/www/html/server/game rxsg-web php cfg_js.php >> "$LOG_FILE" 2>&1
fi
