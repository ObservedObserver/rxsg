# rxsg

热血三国（Flash）游戏服务端部署与运维说明。

## 定时任务（游戏队列结算）

游戏内科技升级 / 募兵 / 出征 / 战斗结算由 `server/game/cfg_js.php` 处理，
通过系统 cron 每 **5 秒** 触发一次 `run_cron.sh`（crontab 最小粒度是分钟，
因此用 12 条 `sleep 0..55` 的条目实现秒级间隔），`flock` 防止重复进入。

### 自动安装（推荐）

`./deploy.sh` 末尾会自动检测并写入 crontab，幂等（重复部署不会产生重复条目）：

- 安装前会清掉所有旧式 rxsg 条目（包括无标记的旧条目），再写入新条目；
- 新条目位于标记块内：

```
# --- rxsg cron (auto-managed by deploy.sh) ---
* * * * * sleep 0;  <项目路径>/run_cron.sh > /dev/null 2>&1
* * * * * sleep 5;  <项目路径>/run_cron.sh > /dev/null 2>&1
...（步长 5，共 12 条）
# --- end rxsg cron ---
```

### 手动安装

```bash
cd <项目路径>
tmp=$(mktemp)
crontab -l 2>/dev/null | grep -v "rxsg cron" | grep -v "run_cron.sh" > "$tmp" || true
{
  echo "# --- rxsg cron (auto-managed by deploy.sh) ---"
  for s in $(seq 0 5 55); do
    echo "* * * * * sleep $s; $(pwd)/run_cron.sh > /dev/null 2>&1"
  done
  echo "# --- end rxsg cron ---"
} >> "$tmp"
crontab "$tmp"
rm -f "$tmp"
```

### 卸载

```bash
crontab -l | sed '/# --- rxsg cron/,/# --- end rxsg cron ---/d' | crontab -
```

### 说明

- 触发脚本 `run_cron.sh` 会动态推导自身所在目录，迁移仓库位置后**无需修改**，重新执行 `./deploy.sh` 即可；
- 日志输出到 `agents/log/cron.log`；
- 容器运行前提：`rxsg-web` 容器需存在（deploy.sh 已创建）。
