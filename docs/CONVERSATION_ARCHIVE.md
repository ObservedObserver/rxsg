# 对话历史归档（2026-08-29，持续追加至 2026-09-05）

> 本文件是 AI 协作会话的压缩归档，供后续会话快速恢复上下文。
> 原工作区 `/home/ms/projects/rxsg` 已删除，本仓库 `/home/ms/programs/rxsg` 为唯一工作目录。

## 项目概况

热血三国（rxsg）网页游戏：PHP + MySQL 5.7 + Flash(AS2/AS3)。
部署方式：Docker（`deploy.sh` 为主流程，`docker-compose.yml` 备用）。
数据库：容器 `rxsg-db`，root/123456，库名 `bloodwar`，表全部 MyISAM。

## 核心结论（最重要）

1. **`database/bloodwar.sql` 是部署核心文件**：PHP 代码无动态建表逻辑，全新环境的表结构 + 配置数据完全依赖此 dump 导入。现已纳入 git 版本管理。
2. **旧 dump（431 张表）是残缺的**：缺 47 张表（含 `sys_battle`、`sys_battle_city`、`sys_battle_report`、`sys_battle_winpoint`、`mem_battle_event` 等战斗核心表）。已用当前库完整导出（478 张表）替换，全表对比验证无数据丢失（仅运行时自然增长）。
3. **改库后同步基准**：运行 `./tools/dump_db.sh` 一键重新生成 dump 并自动更新 `deploy.sh` 的 `SQL_EXPECTED` 大小校验值。脚本带健康检查（`cfg_task` < 5000 行拒绝覆盖），防止残缺库被固化。
4. **MySQL 数据文件自动生成**：`db_data/` 由 mysqld 自动初始化，业务数据依赖 `bloodwar.sql` 导入，不在 git 中。

## 本次会话完成的任务

| # | 任务 | 结果 |
|---|------|------|
| 1 | 清理数据库残留 | 删除卡死部队(state=3)、僵尸战斗(battleid 1~5)、孤儿备份(bak_troops 5/7) |
| 2 | CodeBuddy 插件调研 | 无支持 Flash 的插件；Chromium 内核不支持，Ruffle 对 AS3/AMF 支持不完整 |
| 3 | run_cron.sh 调研 | PHP 无内置定时机制，依赖系统 crontab；`cfg_js.php` 入口，`server/game/cron/` 定时任务，`uptroop` 为状态文件 |
| 4 | 提交 + 生成 git patch | 交付 `rxsg-code-fixes.patch`（25 个纯代码/配置文件，已验证可应用） |
| 5 | .gitignore 运行时产物 | 忽略 `db_data/`、`.ua/`、`report_data/`、`sessions/`、`server/tmp/`、`cron/uptroop` 等 |
| 6 | 确认数据文件迁移行为 | 系统文件自动生成，业务数据靠 dump 导入；建议 dump 纳入版本管理 |
| 7 | bloodwar.sql 更新 | 战斗/地图表结构固化：补 `mem_battle`(22 字段)、`mem_battle_attack_lock`、`mem_battle_event_mark`，`mem_maneuver` 增 `attackadd/resistadd/wallhp`；临时库导入验证 |
| 8 | 纳入版本管理 | `database/bloodwar.sql`(64M)+`deploy.sh` 改读仓库内文件，提交 `30a27b8` |
| 9 | 补全部署链路 | `tools/dump_db.sh` 一键重新生成；`docker-compose.yml` 挂载 `./database` 为 initdb 目录 + 补齐 mysqld 参数；提交 `3c8b5f3` |
| 10 | cron 融合进核心系统 | PHP 无内置定时器，改为请求驱动惰性执行：`cfg_js.php` 相对路径改 `__DIR__` 前缀；`common.php` 内置 `game_cron_tick()`（30s 节流 + flock 防重入，任意请求触发补跑）；`run_cron.sh` 降级为可选工具（兼容旧部署/无人值守），新部署零系统级 cron |

## 关键 git 提交

- `3c8b5f3` — 完整 schema 基准 + 部署链路（最新）
- `30a27b8` — bloodwar.sql 纳入版本管理
- `b4048f0` — 停止追踪运行时产物
- `861658a` — 移除 cron.log

## 关键技术细节

- **MySQL 5.7 / MyISAM**：`mem_battle`、`mem_maneuver`、`mem_battle_attack_lock`、`mem_battle_event_mark`、`sys_battle` 等战斗表。
- **地图黑屏运行时修复**：`server/lib/DB.php` 放大 `group_concat_max_len`（运行时配置，非表结构）。
- **db_data 权限炸弹**：容器内 mysqld 以 uid 999 运行，宿主 bind mount 属主不一致会 EACCES（0 字节表、CREATE TABLE errno 13）；修复：`chown -R mysql:mysql /var/lib/mysql`。
- **dump 格式**：统一逐行 INSERT（`--skip-extended-insert`），与上游格式一致，规避超长行导入时 max_allowed_packet 风险。
- **部署差异**：`deploy.sh` 用 `--lower_case_table_names=1 --sql_mode=NO_ENGINE_SUBSTITUTION`；docker-compose 已对齐。
- **上游 dump 来源**：`https://github.com/lgren/rxsg`（GitHub），raw 地址含战斗/地图表结构。

## 日常维护速查

```bash
# 重新生成 schema 基准（改库后必做）
cd /home/ms/programs/rxsg && ./tools/dump_db.sh

# 部署全新环境
./deploy.sh   # 自动从 database/bloodwar.sql 导入

# 游戏定时任务（2026-08-29 起无需系统级 cron）
# 已内置：common.php 的 game_cron_tick() 在任意请求到达时按 30s 节流自动补跑 cfg_js.php
# 可选：无人值守推进可保留 run_cron.sh + crontab（与内置 tick 幂等共存）
# 移除系统 cron：crontab -e 注释 /home/ms/programs/rxsg/run_cron.sh 两行即可

# 容器内直接查库
docker exec rxsg-db mysql -uroot -p123456 bloodwar -e "SELECT ..."
```

---

# 后续会话归档（2026-08-30 ~ 2026-09-05）

## 8-30 ~ 9-03 各会话要点（按提交记录）

- `8631b6c`/`23ca4f9`(8-30) — GM 后台硬编码配置化、修改密码/蛮夷开放设置、修复名将结交/建筑拆除 bug、删用户踢下线、cron 改 1 秒。
- `751d291`(8-30) — **fix: 占领县城后建筑被清空**（与本次 NPC 城建筑话题同源）。
- `fc17ae3`(8-30) — **清理预置测试账号并完善软删号/恢复**：初始化脚本预置的 1001/1002/1003/1008 与 1004(admin) 全部从 `bloodwar.sql` 剔除（1004 保留在运行库），bloodwar.sql 中 uid>1000 仅剩 uid=1000 系统 npc；运行库 uid>1000 仅 1004。
- `fd12e13`(8-31) — 修复退出跳转百度/重开服后建角问题，新增 GM 后台登录。
- `bc8d24b`/`6e702ea`/`2536ebe`/`11fc93d`(9-02) — GM 玩家列表加铜钱列、充值网络错误提示；amfphp 移除 var_dump/exit 调试输出；出征载重提示/经验书自动升级/动态礼包容错/战报合并驻防军/烽火台文案；各站外链接 URL 指向本地服务地址。
- `777216d`(9-03) — fix: 反引号误写导致 SQL 语法错误（黄巾/董卓/洛阳进度等）、君主任务查询去掉非法 g.* as id 别名。

## 2026-09-05 会话：NPC 城初始默认值落地（建筑统一重建）

### 背景与决策

摸底发现 NPC 城建筑分布：type1 县城 2120 座（各 67 格玩家式布局，等级参差 1-10）、type2 郡城 112 座、type3 州城 17 座、type4 洛阳 1 座 —— **后三者 sys_building 全空**；type5 皇城 2 座（唐 374367/宋 332245，各 73 格全 10 级，唐城 5 块 11 级农田）。

用户决策（官网口径）：**type1-4 全部 2250 座按唐城(374367) 73 格模板重建；外族巢穴（15 部落 type2 + 5 主寨 type3）一并补齐；皇城 type5 保持现状不动**。

### 模板与等级规则

- 布局模板：唐城 73 格 = 39 资源田（农田15/伐木10/采石7/铁矿7，xy 1~82 区间）+ 34 城内建筑（民房18/官府/书院/校场/军营×2/客栈/招贤馆/鸿胪寺/市场/铁匠铺/工匠作坊/马厩/仓库/驿站/烽火台/城墙，xy 100~199 区间）。
- 等级换算（对齐代码 `getBuildingMaxLevel()`，BuildingFunc.php）：资源田 bid<5 → 县城12/郡城15/州城18/都城20；城内建筑 bid≥5 → 一律 10（仅皇城 type5=15）。

### 执行与验证

- 运行库：`DELETE` type1-4 旧建筑后 `INSERT...SELECT` 从唐城取 xy/bid 模板 JOIN sys_city 批量重建，共 2250 城 × 73 行 = 164,250 行。
- 验证通过：各类型行数精确（2120/112/17/1 × 73）；等级无超限（资源 12/15/18/20、城内 10）；皇城 type5 原样未动（唐城 11 级农田保留）；洛阳抽样 39 条 20 级资源 + 城墙 10 级。
- 重新 dump：`database/bloodwar.sql` 71.6MB（sys_building 共 164,396 行 INSERT），`deploy.sh` 的 `SQL_EXPECTED=71624675` 已自动同步。

### 本会话 git 提交

- `0d50591` — fix: 守城箭塔射程按抛射科技(tid14)与城墙等级加成，与官网 `defcityadd` 规则一致；仅远程箭塔(type15 且射程>=600)受加成（`OLdBattleCron.php`）。
- `ac97e2e` — db: NPC 城 type1-4 建筑统一重建 + 同步 SQL_EXPECTED（`database/bloodwar.sql` + `deploy.sh`）。

### 环境陷阱（重要）

**zsh 环境变量过大导致外部命令 E2BIG**：`PATH` 长达 138KB + `snap` 变量 177KB（均超单参数 128KB `MAX_ARG_STRLEN`），使所有 `execve` 报 `参数列表过长`，`/bin/true` 都崩。规避：`export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin; unset snap`，或 `env -i /usr/bin/docker ...`（env -i 需用绝对路径命令）。症状特征：zsh 内置(echo)正常、外部命令全失败。
