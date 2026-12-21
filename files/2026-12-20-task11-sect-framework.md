# 任务 #11：通用数据驱动门派框架

分支 `claude/sect-framework`，PR #16。第二轮已按审查意见修改，见文末。规格来源：`docs/STORY_OUTLINE.md` 第 1 节、`docs/SYSTEMS_PLAN.md` 2.2。

## 做了什么

| 文件 | 作用 |
| :--- | :--- |
| `demos/godot-cuihu/scripts/sect_manager.gd` | `SectManager` 节点：门派生命周期的全部规则，代码里不出现任何具体门派 |
| `scripts/resources/sect_data.gd`、`sect_rule_data.gd`、`sect_daily_data.gd` | `SectData` / `SectRuleData` / `SectDailyData` 三个 `Resource`，从 JSON 生成 |
| `scripts/sect_player_profile.gd` | 玩家状态最小接口与兜底实现（字段、方法与 #10 `GameState` 同名） |
| `data/sects.json` | 全局刻度（5 档支持度、兴衰上限、昌盛倍率）+ 武当、唐门两派配置 |
| `scripts/sect_loop_verify.gd` + `main.gd` | `--verify-sect-loop` 门禁，已加入 `scripts/run_checks.sh` |

门派闭环：

```mermaid
stateDiagram-v2
    [*] --> 未入门
    未入门 --> 在籍 : can_enter 入山门槛 + pass_trial 考核 + join_sect 拜师门槛
    在籍 --> 在籍 : 日常派发/结算、grant_support、try_promote、change_master、门规受罚
    在籍 --> 逐出 : 同一门规屡犯达 expel_after
    在籍 --> 叛出 : 死律 / betray / defect_to 私投他派
    在籍 --> 出师 : resolve_arc(昌盛|衰落) 后 graduate(考核通过)
    叛出 --> 叛出 : atone 赎罪，停止追杀（不能回归）
    出师 --> [*] : 保留特权，可再拜他派兼学
```

## 规则落地

- **双门槛**：入山看 `entry_min/max_morality`，拜师另看 `join_min/max_morality`、禁止立场、允许性别、是否通过考核、是否已在别派在籍。`check_join()` 返回全部不满足的原因，方便 UI 一次说清。
- **支持度 5 档**：拜师即 20 档外门。上限：中性 80、昌盛 100、衰落 60；昌盛后获取量 ×1.25。`is_privilege_available()` 同时看档位、门规暂停和身份。
- **门忠**：日常和门派活动加，门规扣，叛师清零，上限 100。阶位晋升（外门 → 内门 → 真传）同时看支持度和门忠，`try_promote()` 由门派大比或师父考校调用。
- **日常派发**：每派每天按 `(门派, 日期)` 定种子抽 `slots_per_day` 条，同一天结果固定，跨天轮换；带 `min_rank` 的日常只派给够格弟子。面壁期间不能做日常。
- **门规**：其他系统用 `report_deed("kill_innocent")` 这类事件标签上报，所有在籍门派按各自门规处罚（扣门忠/支持度、暂停特权 N 天、面壁 N 天、屡犯逐出）；`death` 级直接叛门。
- **兴衰**：阶位和支持度达标后 `can_trigger_arc()`，剧情演完调用 `resolve_arc(prosper|decline)`，写入数据里配置的剧情 flag。
- **出师 / 叛师**：出师要剧情已落定 + 阶位 + 支持度 + 大考；衰落线（上限 60）也能出师。叛师：门忠 0、好感 −80、追杀、不能入山，`atone()` 可自废心法或缴赎罪银平息追杀。
- **存档**：`export_state()` / `import_state()` 是纯字典，经过 JSON 往返验证。

## 与其他任务的接口

- **#10 GameState（已合入）**：`main.gd` 直接把 `/root/GameState` 和 `MartialMeridianSystem` 交给 `SectManager.bind_player()`。日常奖励走 `GameState.grant_rewards()`，银两和武学点只写一处。门派日期按 `world_calendar` 换算（每季 30 天），接 `calendar_advanced` 信号推进，门规暂停和面壁会随年历到期。
- **#10 存档**：门派状态还没写进 `SaveSlotData`。需要在存档里加一个 `sect_state` 字段，存 `export_state()` 的结果即可，读档走 `import_state()`（已做校验和钳制）。
- **#15 武当内容**：`sects.json` 里的武当只有框架需要的参数（门槛、专属特权、门规、3 类日常、阶位、剧情和出师条件）。考核演武、日常任务步骤、对话和剧情演出由 #15 写进 `quests.json` / `dialogues.json`，结束时调用 `pass_trial` / `complete_daily` / `resolve_arc` / `graduate`。日常可以填 `quest_id` 关联任务。
- **废功**：`atone(sect, "forfeit_art", art_id)` 会确认玩家会这门心法，但真正删掉心法要等 `MartialMeridianSystem` 提供删除接口，目前由调用方在确认界面执行。
- **UI**：本任务只做逻辑，没有门派面板，所以没有截图。

## 验证

- `scripts/run_checks.sh`：import + 14 套门禁全部通过，`sect-loop` 79/79。
- 门禁覆盖：数据校验、框架无硬编码门派、双门槛、考核、单派在籍、换师不算叛师、档位特权、日常派发（定种子、按阶位）、日常奖励进入玩家状态、门规扣罚 / 暂停 / 面壁 / 到期、晋升、中性上限、存档往返、衰落锁 60 与出师、昌盛 ×1.25 与 100 档、屡犯逐出、死律叛门、追杀与赎罪、私投他派。
- 所有日志都有一行 `8 resources still in use at exit`，master 上原有的门禁也一样，不是本次引入的。

## 首版占位数值

支持度初始 20、门忠初始 10；武当日常每条 +4~6 支持度；晋升门槛 40/30、60/50；剧情触发 60 支持度；赎罪银武当 3000、唐门 5000。全部在 `sects.json`，以试玩为准。

## 第二轮：按 PR #16 审查意见修改

| 意见 | 处理 |
| :--- | :--- |
| rebase 到最新 master | 已 rebase 到 #14 合入后的 master，`main.gd`、`run_checks.sh`、看板冲突两边都保留 |
| 兼容 `/root/GameState` Autoload | `main.gd` 直接绑定 `/root/GameState` + `MartialMeridianSystem`，去掉按类名扫描；门禁断言主场景绑定的就是这两个节点 |
| 门规暂停的特权 key 与档位脱节 | 新增门派专属特权 `privileges`（如武当丹房 20 档、高阶研习 60 档），`validate_data()` 要求门规暂停的 key 必须是通用或专属特权；门禁补"罚前可用 → 罚后不可用 → 到期恢复" |
| `defect_to()` 先叛后查 | 先校验目标门派存在和拜师门槛，不过就不动原门派 |
| `forfeit_art` 免费消追杀 | 必须传要废的心法 id，并由武学系统确认玩家会这门心法 |
| `import_state()` 脏数据与浮点 | 先整体校验再替换，结构错整体拒绝；整型字段强转、数值钳制、未知枚举 / 门规 / 日常丢弃 |
| `complete_daily()` 缺空值保护 | 未知日常返回 `unknown_daily` |
| 面壁中能出师 | `check_graduation()` 面壁期间返回 `confined` |
| `validate_data()` 补强 | 补上下限颠倒、`join_max > entry_max`、空性别、重复 id、`slots_per_day <= 0`、剧情支持度高于中性上限、暂停未定义特权 |
| 门禁断言补强 | 银两和武学点改为精确等于入账值；补性别和善恶上限门槛、脏存档、坏配置；硬编码扫描扩到 5 个框架脚本 |
| 时间源 | 跟 `GameState.world_calendar` / `calendar_advanced` 走 |
