#!/bin/bash
# 游戏定时任务：处理科技升级/招募/出征/战斗等队列
#
# 【新方案】该逻辑已融合进核心系统：server/game/common.php 的 game_cron_tick()
# 会在任意玩家请求到达时，按 30 秒节流自动补跑一次 cfg_js.php。
# 因此新部署【无需】再配置系统级 cron。
#
# 本脚本保留为可选工具：
#   1) 兼容旧部署（已有 crontab 条目可继续使用，与内置 tick 幂等共存）；
#   2) 无玩家请求的维护场景（如关服/开服准备）可手动触发一次。
# 如需停用系统 cron：crontab -e 注释掉对应行即可。
cd "$(dirname "$0")"
exec 9>/tmp/rxsg_cron.lock
if flock -n 9; then
    docker exec -w /var/www/html/server/game rxsg-web php cfg_js.php >> "$(pwd)/agents/log/cron.log" 2>&1
fi
