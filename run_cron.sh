#!/bin/bash
# 游戏定时任务：处理科技升级/招募/出征/战斗等队列（每30秒由crontab触发，flock防重入）
cd /home/ms/programs/rxsg
exec 9>/tmp/rxsg_cron.lock
if flock -n 9; then
    docker exec -w /var/www/html/server/game rxsg-web php cfg_js.php >> /home/ms/programs/rxsg/cron.log 2>&1
fi
