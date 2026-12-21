# 任务 #11：通用数据驱动门派框架

分支 `claude/sect-framework`，PR #16。规格来源：`docs/STORY_OUTLINE.md` 第 1 节、`docs/SYSTEMS_PLAN.md` 2.2。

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

- **#10 GameState（PR #14 未合入）**：`main.gd` 按脚本全局类名找 `GameState` 和 `MartialMeridianSystem` 节点并绑定，银两、善恶、flag 写进 `GameState`，武学点交给 `MartialMeridianSystem.add_martial_points()`，不再另存一份（对应 PR #14 审查第 1 条）。找不到时用 `SectPlayerProfile` 兜底。我在本地把 PR #14 合进来试过：门禁 63/63 通过，含 3 条 GameState 对接断言；本分支单独跑时这 3 条会跳过并打印 `[SECT_INFO]`。
- **#10 存档**：门派状态还没写进 `SaveSlotData`。#10 合入后在存档里加一个 `sect_state` 字段，存 `export_state()` 的结果即可。
- **#15 武当内容**：`sects.json` 里的武当只有框架需要的参数（门槛、门规、3 类日常、阶位、剧情和出师条件）。考核演武、日常任务步骤、对话和剧情演出由 #15 写进 `quests.json` / `dialogues.json`，结束时调用 `pass_trial` / `complete_daily` / `resolve_arc` / `graduate`。日常可以填 `quest_id` 关联任务。
- **UI**：本任务只做逻辑，没有门派面板，所以没有截图。门派面板可以挂到对话管理器的「江湖堪舆」页签，或者交给 #15。

## 验证

- `scripts/run_checks.sh`：import + 11 套门禁全部通过，`sect-loop` 60/60。
- 门禁覆盖：数据校验、框架无硬编码门派、双门槛、考核、单派在籍、换师不算叛师、档位特权、日常派发（定种子、按阶位）、日常奖励进入玩家状态、门规扣罚 / 暂停 / 面壁 / 到期、晋升、中性上限、存档往返、衰落锁 60 与出师、昌盛 ×1.25 与 100 档、屡犯逐出、死律叛门、追杀与赎罪、私投他派。
- 所有日志都有一行 `8 resources still in use at exit`，master 上原有的门禁也一样，不是本次引入的。

## 首版占位数值

支持度初始 20、门忠初始 10；武当日常每条 +4~6 支持度；晋升门槛 40/30、60/50；剧情触发 60 支持度；赎罪银武当 3000、唐门 5000。全部在 `sects.json`，以试玩为准。
