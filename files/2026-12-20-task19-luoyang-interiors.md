# 看板 #19 交付报告：洛阳第一批内景（武馆演武院 / 客栈大堂 / 书院讲堂）— R2 审查整改完成

> **任务**：Phase 3A 看板 `#19`（关联 `docs/LUOYANG_MAP.md` 第 3 节、`docs/SYSTEMS_PLAN.md` 2.1、`docs/PROGRESS.md`）
> **分支 / PR**：`gemini/luoyang-interiors` · [PR #18](https://github.com/khe004/2dhd/pull/18)（R2 整改完成，待 PR #17 合入后无缝 rebase 合并）
> **独立 Worktree**：`/Users/kaihe/projects/2dhd-ly-int`（已 rebase 至最新 `origin/master` `153a111`，含 `#11` 门派框架与 `sect-loop`）
> **门禁总览**：15 / 15 套无头门禁 **743 / 743 全绿**（`luoyang-interiors` 56 / 56），0 SCRIPT/Parse/SHADER ERROR

---

## 1. R2 审查意见 7 项逐条整改总览

| 编号 | 级别 | 审查意见 | 整改落地与验证 |
| :-: | :-: | :--- | :--- |
| 1 | 🔴 必改 | Rebase 至最新 `master` 并解决 `run_checks.sh` 冲突 | 已 `git rebase origin/master`（`153a111`），`scripts/run_checks.sh` 的 `ALL_CHECKS` 两边保留 `luoyang-interiors` 与 `sect-loop` 共 15 套门禁全过 |
| 2 | 🔴 必改 | 与 PR #17 的环境覆盖合并为统一接口 | 彻底删除 `interior_env_override` / `set_interior_override()` / `clear_interior_override()`；与 PR #17（`df3515f`）100% 同名统一为 `region_env_override` / `set_region_env_override()` / `_restore_env_baseline_props()` / `clear_region_env_override()`，保留覆盖块后回写 `sun_light` 的正确顺序，并在统一接口内额外支持 `enclosed`（室内隐粒子）、`hide_god_rays` 与 `sun_energy_scale`/`ambient_energy_scale`；天空键名统一为 `sky_top_color` / `sky_horizon_color` / `ground_horizon_color`；`region_luoyang_interior.gd` 与 `world_router.gd` 同步改用 `"env_override"` 与统一接口 |
| 3 | 🔴 必改 | 堵死 2 处无限刷资源漏洞 | **(a) 客栈大堂茶水小憩**：改为免费 `+30` 精力、推 `+1` 时辰，按 `GameState.get_calendar_day_stamp()` 每日限 1 次，同日重复点击跳转 `n_tea_limit` 并提示不再回精；付费住店（10 两）才回满精力并推 `+4` 时辰。<br>**(b) 武馆木桩试手**：首胜永久 flag `ly_wuguan_spar_first_win` 给 `+15` 武学点并计入当日次数；次日起每日限 1 次给 `+5` 武学点；同日再胜仅切磋练手不给武学点 |
| 4 | 🟠 建议 | 清理 `main.gd` 与 `dialogue_quest_manager.gd` 中的洛阳硬编码 | **(a) 战斗奖励数据驱动**：在 `data/encounter_tables.json` 新增 `enc_wuguan_dummy_spar` 的 `battle_preset` / `repeatable` / `victory_rewards`（首胜/每日限次/提示文案），由 `EnemyAI.grant_encounter_victory_rewards()` 通用解析并经 `/root/GameState.grant_rewards()` 发放，删除 `main.gd` 中 `if finished_enc == "enc_wuguan_dummy_spar"` 硬编码。<br>**(b) 对话动作数据驱动**：在 `data/dialogues.json` 以通用 Dictionary 结构声明 `cost` / `grant` / `overflow_grant` / `restore_stamina` / `advance_shichen` / `once_flag` / `daily_key` / `daily_limit` / `trigger_encounter` / `fail_next` 与提示文案，由 `DialogueQuestManager._execute_data_driven_action()` 统一执行，彻底删除原 6 条洛阳专属 action 分支 |
| 5 | 🟡 建议 | `region_uses_shared_water()` 去掉区域 ID 硬编码 | `data/world_regions.json` 全部 8 个区域新增必填布尔字段 `uses_shared_water`（`T01`/`T02`/`S05` 为 `true` 以保留翠湖/黑风河道/武当飞瀑潭水与 `luoyang_verify.gd` 既有断言；`C01`/三座内景/`S01` 为 `false`）；`WorldRouter.region_uses_shared_water()` 改为直接读取 JSON，并在 `validate_data()` 校验字段存在 |
| 6 | 🟡 建议 | 客栈大堂降橙低饱和 | 压低 `C01_ly_inn_hall` 5 盏灯笼点光强度（`1.45–2.35` → `0.80–1.15`）与暖橙色偏，引入门窗冷灰天光补光与冷灰石青环境光，并对客栈独立复制的墙面/木地板/木构 `ShaderMaterial` 施加柔和冷灰与中性胡桃木色调平衡，对齐 AGENTS.md 第 3 节低饱和国风色调 |
| 7 | 🟡 建议 | 武馆木桩切战棋防重入锁 | `main.gd` 新增 `_battle_transition_pending` 状态锁与 `is_battle_transition_locked()` / `request_encounter_battle()`，`BattleManager` 暴露 `is_transition_busy()`，墨幕过渡期间快速连按或双信号并发触发会被立即拦截 |

---

## 2. 系统架构与数据驱动闭环

```mermaid
flowchart LR
    C01["C01_luoyang_city\n洛阳中央广场"] -- "portal_enter_wuguan / [1]推门" --> WG["C01_ly_wuguan_yard\n中州武馆·演武院\n周铁拳 + 木桩试手"]
    C01 -- "portal_enter_inn / [1]推门" --> INN["C01_ly_inn_hall\n洛水客栈·大堂\n洛水掌柜 + 住店/茶憩"]
    C01 -- "portal_enter_shuyuan / [1]推门" --> SY["C01_ly_shuyuan_hall\n洛邑书院·讲堂\n洛邑学正 + 诵经/抄书"]

    WG -- "portal_wuguan_exit" --> C01
    INN -- "portal_inn_exit" --> C01
    SY -- "portal_shuyuan_exit" --> C01

    WG -- "request_encounter_battle\n防重入锁" --> BAT["BattleManager\n12x7 棋盘木桩试手"]
    ET["data/encounter_tables.json\n首胜+15 / 每日1次+5 / 同日练手"] -. "EnemyAI.grant_encounter_victory_rewards" .-> GS["/root/GameState\n日历限次 + 唯一真理源"]
    BAT -. "胜利结算" .-> ET
    DLG["data/dialogues.json\n通用 Dictionary action"] -. "DialogueQuestManager\n_execute_data_driven_action" .-> GS
    WR["data/world_regions.json\nuses_shared_water / camera_follow / dof"] -. "WorldRouter" .-> ATMO["AtmosphereSystem\nset_region_env_override（对齐 PR #17）"]
```

---

## 3. 专属 3D 资产与数值 QA（`assets_build/15_luoyang_interiors/`）

全部 6 件 `ly_int_*.glb` 按 Blender 5.3 + `assets_build/RULES.md` 原创生成，137 个提取贴图 `.import` 锁定无损且 `mipmaps/generate=false`：

| GLB 资产 | 用途与包含细节 | 三角面 | `z_min` | QA 错误 / 退化面 / 严格非流形 | 文件体积 |
| :--- | :--- | :-: | :-: | :-: | :-: |
| `ly_int_wuguan_yard.glb` | 半室外青石演武院、演武石台与歇山敞廊「演武堂」、东墙月亮门、木桩石座、练功石锁 | 1,622 | 0.0000 | 0 / 0 / 0 | 212 KB |
| `ly_int_weapon_rack.glb` | 双层中式兵器架（红缨长枪 / 精铁朴刀 / 齐眉棍与底部托槽） | 540 | 0.0000 | 0 / 0 / 0 | 55 KB |
| `ly_int_inn_hall.glb` | 客栈大堂、L 形朱漆柜台、18 只酒坛墙与「洛水佳酿」匾、二楼木楼梯与「二楼修葺」牌、格窗灯笼 | 4,002 | 0.0000 | 0 / 0 / 0 | 356 KB |
| `ly_int_inn_table_set.glb` | 八仙木方桌 + 四只长方凳 + 青瓷茶壶碗盏与小酒坛 | 568 | 0.0000 | 0 / 0 / 0 | 64 KB |
| `ly_int_shuyuan_hall.glb` | 浅檀木讲堂、高台讲席、四扇墨竹山水屏风、讲案笔架、「明德笃学」匾、6 座古籍书架 | 2,046 | 0.0000 | 0 / 0 / 0 | 234 KB |
| `ly_int_scholar_desk.glb` | 书院双人木书案 + 长条坐凳 + 宣纸、线装经卷、砚台 | 156 | 0.0000 | 0 / 0 / 0 | 53 KB |

---

## 4. 自动化回归门禁结果（15 / 15 全绿，743 / 743）

执行命令：`bash scripts/run_checks.sh`（Godot `4.7.2.stable.official.ed1daf0bf`，0 SCRIPT/Parse/SHADER ERROR）：

| 门禁名称 | 状态 | 通过断言数 | 关键校验覆盖 |
| :--- | :-: | :-: | :--- |
| `import` | ✓ | — | 全项目资源与 `.uid` 零报错导入 |
| `verify-collision` | ✓ | 34 / 34 | 翠湖既有分层碰撞零回归 |
| `verify-actions` | ✓ | 39 / 39 | 动作状态机零回归 |
| `verify-atmosphere` | ✓ | 36 / 36 | 四季天气、防雪与统一 `region_env_override` 零回归 |
| `verify-qi-aura` | ✓ | 37 / 37 | 五脉斗气特效零回归 |
| `verify-battle` | ✓ | 94 / 94 | 棋盘战棋系统与 `encounter_tables.json` 零回归 |
| `verify-pixel-density` | ✓ | 44 / 44 | 全项目 `0.0175 m/px` 与 Nearest 零违规 |
| `verify-camera` | ✓ | 24 / 24 | 探索/战斗相机与景深零回归 |
| `verify-audio` | ✓ | 26 / 26 | 声景与 BGM/SFX 零回归 |
| `verify-dialogue-world` | ✓ | 66 / 66 | `world_regions.json`（含 `uses_shared_water`）/`dialogues.json`（含通用 action 与 `<=45` 字）零回归 |
| `verify-luoyang` | ✓ | 46 / 46 | 洛阳城广场、布告栏、门口对白与南门出城至 T02（含共享水面恢复）100% 兼容 |
| **`verify-luoyang-interiors`** | **✓** | **56 / 56** | **新增断言覆盖：统一 `set_region_env_override` 生效与退出恢复（含 `enclosed` 隐粒子与 `sun_light` 回写）、免费茶水 +30 精且同日二次拦截、付费住店银两不足拦截、木桩首胜 +15 / 同日再胜 0 奖 / 次日 +5 限 1 次、奖励源自 `encounter_tables.json`、对话通用 Dictionary action 执行、`region_uses_shared_water` 读自 JSON、墨幕防重入锁拦二次触发** |
| `verify-wudang` | ✓ | 28 / 28 | 武当山门零回归 |
| `verify-npc-sprites` | ✓ | 77 / 77 | 9 名正式 NPC 精灵与头像零回归 |
| `verify-meridian` | ✓ | 57 / 57 | `/root/GameState`（含日历限次接口）与经脉系统零回归 |
| `verify-sect-loop` | ✓ | 79 / 79 | `#11` 门派框架完整闭环零回归 |

---

## 5. 1280×720 实机截图验收（全部 < 5 MB）

| 场景实机图 | 截图文件 | R2 审图结论 |
| :--- | :--- | :--- |
| 洛水客栈·大堂（R2 重抓） | `files/2026-12-20-ly-int-inn.png`（852 KB） | 暖橙过饱和彻底消除：素雅冷灰粉墙 + 沉稳中性胡桃木地板与酒架 + 克制暖灯点光 + 朱红柜台与青瓷茶盏点缀；对话选项清晰展示 `[2] 大堂茶水小憩（免费·+30精·每日1次）` |
| 中州武馆·演武院（R2 重抓） | `files/2026-12-20-ly-int-wuguan.png`（1.1 MB） | 「演武堂」匾额、周铁拳、兵器架、月亮门竹影、木桩与 `[E] 木桩试手 · 演武切磋` 清晰无遮挡 |
| 洛邑书院·讲堂（R2 重抓） | `files/2026-12-20-ly-int-shuyuan.png`（827 KB） | 「明德笃学」匾、墨竹山水屏风、古籍书架、洛邑学正 64×64 头像与诵经/抄书选项清晰 |
| 武馆木桩试手战棋 | `files/2026-12-20-ly-int-wuguan-spar.png`（1.4 MB） | 演武院木桩切入 12×7 战棋棋盘，战后安全返回原位 |
| 洛阳广场武馆门口进门 | `files/2026-12-20-ly-int-city-door.png`（1.1 MB） | 广场门阶进门提示与秋日街景衔接自然 |


---

## 6. R3 最终收尾补充（rebase `c506541` · 书院零套利经济 · 回城断言更新）

已于 2026-12-21 完成 rebase 至含 PR #19 与 PR #17 的 `origin/master`（`c506541`），并落实 Claude R2 复审最后 2 项必改项：

1. **书院零套利经济与逐级学识节奏**：
   - 代抄古籍（`dialogues.json`）：改为耗 15 精、推 +1 时辰、获 **12 两**，`daily_key='ly_shuyuan_copy'`、`daily_limit=2`（单日上限 24 两 < 住店跨 1 天 3 次成本 30 两，零套利），选项文案 `代抄古籍（耗15精·获12两·每日2次）`。
   - 诵读经史（`dialogues.json` + `game_state.gd` + `dialogue_quest_manager.gd`）：`daily_key='ly_shuyuan_study'`、`daily_limit=2`；通用 `progress_key` / `progress_formula='level_plus_one'` 逐级递增（`0→1` 需 1 次、`1→2` 需 2 次、`2→3` 需 3 次……满 10 级共 55 次，复用 `global_flags` `prog_` 前缀保持存档兼容）；满 10 级 `overflow_grant={'martial_points': 5}` 且受同日限 2 次约束；新增 `daily_limit_next` 分流到友好限次节点（`<=45` 字）。
2. **回城环境断言更新 + 新经济断言**：
   - 更新 `exit_wuguan_returns_to_door_spawn_and_restores_outdoor` 与 `exit_inn_returns_to_inn_door_spawn_and_restores_env` 为校验城区覆盖（`not enclosed`、`not hide_god_rays`、`sun_e≈1.42`、室外粒子可见），回 `T01` 校验空覆盖且恢复翠湖光照（`sun_e=1.65`）。
   - 全量门禁 `bash scripts/run_checks.sh`：**15 / 15 全绿（764 / 764，含 `battle` 102/102、`luoyang` 54/54、`luoyang-interiors` 61/61、`sect-loop` 79/79），0 SCRIPT/Parse/SHADER ERROR**。
   - 重拍 `files/2026-12-20-ly-int-shuyuan.png`（829 KB，`1280×720`）审图确认两项新选项文案清晰无截断。详见 `/Users/kaihe/projects/2dhd/files/2026-12-21-task19-luoyang-interiors-r3.md`。
