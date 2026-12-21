# 任务看板（PROGRESS）

开工、卡住、完成都要更新这张表。规则见 [`AGENTS.md`](../AGENTS.md)。
状态只用：`待认领` / `进行中` / `待 review` / `已完成` / `搁置`。负责人写 AI 或人的名字（如 `claude-1`、`codex`、`Kai`）。

当前版本：v8.1（tag `v8-cuihu-godot-battle-grid`），7 套门禁 264/264 全绿。

## 进行中 / 待认领

路线按 [`docs/SYSTEMS_PLAN.md`](SYSTEMS_PLAN.md) 第 4 节和 [`docs/WORLD_MAP.md`](WORLD_MAP.md) 第 2 节：先做完 Phase 2 垂直切片，再做 **Phase 3A（洛阳城 + 武当派一派闭环）**，
3A 验证好玩之前不开 3B。#9（可复用 HD-2D 工具包）已完成，见下方「已完成」。

### Phase 2：通用垂直切片（当前）

| # | 任务 | 优先级 | 负责人 | 状态 | 分支 | 范围 | PR / 备注 |
| :- | :--- | :- | :- | :- | :- | :--- | :--- |
| 6 | 战斗默认机位拉近：演武坪战斗相机更近，角色占比与探索镜头（#2）一致 | P1 | gemini | 已完成 | `gemini/battle-camera-closer` | `battle_stage.gd` 相机/景深、`main.gd` 门禁校验、`docs/hd2d-playbook/` 同步 | [PR #11](https://github.com/khe004/2dhd/pull/11)；分段缩放默认 16.6m/32.5°/FOV31.5°/z=-1.52/DoF 0.15（12 列全入镜且第 0 行血条与飘字避开行动顺序条），8 门禁 365/365 + playbook 自测全绿，报告 `files/2026-12-20-task6-battle-camera.md` |
| 3 | 第一个真实敌人 + 回合顺序条 + 半透明地格：黑风寨劫匪小队（头目雷彪 + 刀客 + 枪哨），敌方 AI 走位与独立招式，顶部行动顺序条，地格改半透明 | P1 | claude-4 | 已完成 | `claude/bandit-enemies` | `battle_*.gd`、`battle_grid.gdshader`、新增敌人资产与 `data/encounter_tables.json` | [PR #8](https://github.com/khe004/2dhd/pull/8)，报告 `files/2026-12-20-bandit-enemies.md`；精灵为配色占位，待换正式原稿 |
| 5 | 对话 / 任务面板 / 第二张地图：通用对话与任务面板，`WorldRouter` 切图，新增野外官道测试图 `T02`（黑风官道）并与水乡原型 `T01` 互通 | P1 | gemini | 待 review | `gemini/dialogue-world-t02` | 新增 `scripts/world_router.gd`、`scripts/dialogue_quest_manager.gd`、`scripts/region_heifeng_road.gd`、`scripts/dialogue_world_verify.gd`、`data/*.json`、NPC 精灵资产 | [PR #12](https://github.com/khe004/2dhd/pull/12)；已 rebase 至最新 master（含 #3），8 套门禁 363/363 全绿（`--verify-dialogue-world` 64/64，`--verify-battle` 94/94），任务面板改绑 `O` 键（`physical_keycode` 统一，保留 `J` 出招），T02 路障已直连雷彪 3 人劫匪小队，4 张 720p 实机截图已重审 |
| 16 | 黑风寨劫匪精灵重绘：雷彪（魁梧、旧铜护臂、黑铁厚刀）、刀客、枪哨（长枪 + 暗红枪缨）三套正式走路 / 出招动作表与头像，替换 #3 的配色占位 | P1 | - | 待认领 | - | `assets_build/11_heifeng_bandits/`、`demos/godot-cuihu/assets/textures/enemy_heifeng_*`、`portrait_heifeng_*` | Kai 在 #3 试玩后提出；走 `08_char_actions_v5` 管线（品红底原稿 → 清洗 → 法线），文件名和格子尺寸不变即可直接替换；配色见 `STORY_OUTLINE.md` 4.1 |

### Phase 3A：洛阳城 + 武当派最小闭环（等 Phase 2 主体完成再开工）

| # | 任务 | 优先级 | 负责人 | 状态 | 分支 | 范围 | PR / 备注 |
| :- | :--- | :- | :- | :- | :- | :--- | :--- |
| 10 | 角色成长底座：`GameState` 全局状态与存档；自由出身、四维、善恶与立场；武学点、五脉内力心法（1 主 3 副）、六脉经脉无损洗点 | P2 | - | 待认领 | - | 新增 `scripts/game_state.gd`、`scripts/martial_meridian_system.gd`、对应 `Resource` | 规格见 `WORLDVIEW.md` 第 3–4 节、`SYSTEMS_PLAN.md` 2.1/2.4；只用一套主角动作表，装备不改外观；新增 `--verify-meridian`；依赖 #3 #5 |
| 11 | 通用门派框架：拜师双门槛、门规与受罚、日常派发、门忠与 5 档支持度、昌盛/衰落状态、合法出师与叛师 | P2 | - | 待认领 | - | 新增 `scripts/sect_manager.gd` 与 `SectData` 等 `Resource` | 规格见 `STORY_OUTLINE.md` 第 1 节、`SYSTEMS_PLAN.md` 2.2；全部数据驱动，不写死武当；新增 `--verify-sect-loop`；依赖 #5 #10 |
| 12 | 洛阳城场景：首座枢纽城，含武馆、书院、布告栏、客栈，接入 `WorldRouter` 与黑风官道 | P2 | - | 待认领 | - | Blender 新资产 `assets_build/`、洛阳城场景 | 遵守像素规范与 `assets_build/RULES.md`；尽量复用现有 13 个 GLB；附 1280×720 截图；建模可随时开工，接入切图依赖 #5 |
| 13 | 武当山门场景：九曲松道、太极广场、玉虚宫、丹房、悬崖静室 | P2 | - | 待认领 | - | Blender 新资产 `assets_build/`、武当场景 | 复用现有瀑布、雾气、松竹、石阶；视觉要点见 `WORLD_MAP.md` 3.3；附截图；建模可随时开工，接入切图依赖 #5 |
| 14 | 洛阳与武当角色精灵：武馆教头、武当掌教 / 执法弟子 / 丹房道童、外门弟子等 NPC 精灵与法线 | P2 | - | 待认领 | - | `assets_build/` 角色管线产物、`demos/godot-cuihu/assets/` | 走 `08_char_actions_v5` 管线，NPC 只需待机 + 对话动作；名单见 `STORY_OUTLINE.md` 3.1 与第 5 节；`#5` 的 3 个 NPC（周铁拳、清风使、赵镖头）为占位，要用正式管线重做 |
| 15 | 武当门派内容：入门考核、3 类师门日常、门规、《真武大典》剧情与昌盛 / 衰落双结局、出师大考 | P2 | - | 待认领 | - | `data/` 下武当门派、任务、对话数据，必要的剧情演出 | 规格见 `STORY_OUTLINE.md` 3.1 与第 2 节；按 AGENTS.md 1.1 版权边界自查；依赖 #4 #11 #12 #13 #14 |

### 后续阶段（3A 验证通过后再拆编号）

- **Phase 3B**：NPC 五步社交与 3 人队友战棋；精力与六大生活技能、图纸打造、丹药上限；复制门派框架到少林、华山、唐门；第二套性别动作表。
- **Phase 4**：其余 8 派与 7 板块全图、时序提醒与传闻补救、武林大会、多周目继承、可选江湖大势主线。

## 已完成

| 任务 | 负责人 | 完成日期 | PR / 备注 |
| :--- | :- | :- | :--- |
| 音效与配乐系统（#4）：原创物理建模合成 21 音频（CC0-1.0，2.24 MB，单文件 max 337.4 KB）、`AudioManager`（分层总线、江南+中原声景+预留 7 板块、信号优先 `unit_damaged` + 回退、unhover 防误触、OGG 原生 `loop=true`）与 `--verify-audio` 门禁 | gemini | 2026-12-20 | [PR #10](https://github.com/khe004/2dhd/pull/10)，报告 `files/2026-12-20-task4-audio-system.md`、`files/2026-12-20-pr10-fix-and-merge.md` |
| 沉淀 HD-2D 可复用工具包（#9）：`docs/hd2d-playbook/` 7 篇手册、`tools/hd2d/` 通用脚本与自测、`.claude/skills/hd2d-*` 6 个技能 | claude-3 | 2026-12-20 | [PR #6](https://github.com/khe004/2dhd/pull/6)，自测 `tools/hd2d/selftest/run_selftest.sh` |
| 按设计文档拆分 Phase 2 / 3A 任务，更新看板 | claude | 2026-12-20 | [PR #7](https://github.com/khe004/2dhd/pull/7) |
| 世界观与系统设计（#8）：开放沙盒门派方向、IP 红线、12 派矩阵、Phase 3A/3B 路线 | gemini | 2026-12-20 | [PR #2](https://github.com/khe004/2dhd/pull/2)，报告 `files/2026-12-20-world-lore-outline.md` |
| 同步项目目标（#7）：AGENTS.md 改为开放沙盒门派方向，加入版权红线与范围控制规则 | claude | 2026-12-20 | [PR #5](https://github.com/khe004/2dhd/pull/5) |
| 统一像素美术（#1）：全场景统一 0.0175 m/px、国风调色、`--verify-pixel-density` 门禁 | claude-1 | 2026-12-20 | [PR #3](https://github.com/khe004/2dhd/pull/3)，报告 `files/2026-12-20-pixel-art-unify.md` |
| 镜头拉近（#2）：探索跟随侠客、角色 1.70 倍、机位级景深、`--verify-camera` 门禁 | claude-2 | 2026-12-20 | [PR #4](https://github.com/khe004/2dhd/pull/4)，报告 `files/2026-12-20-camera-closer.md`；战斗相机拆到 #6 |
| 搭建多 AI 协作流程（AGENTS.md、看板、门禁脚本、CI） | claude | 2026-12-20 | 本次初始化提交 |
| v1–v8.1 历史里程碑 | 多个 AI 线程 | 2026-12-16 ~ 12-20 | 见 [`tasks.md`](../tasks.md) 和 README 里程碑表 |
