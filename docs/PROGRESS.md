# 任务看板（PROGRESS）

开工、卡住、完成都要更新这张表。规则见 [`AGENTS.md`](../AGENTS.md)。
状态只用：`待认领` / `进行中` / `待 review` / `已完成` / `搁置`。负责人写 AI 或人的名字（如 `claude-1`、`codex`、`Kai`）。

当前版本：v8.1（tag `v8-cuihu-godot-battle-grid`），7 套门禁 264/264 全绿。

## 进行中 / 待认领

| # | 任务 | 优先级 | 负责人 | 状态 | 分支 | 范围 | PR / 备注 |
| :- | :--- | :- | :- | :- | :- | :--- | :--- |
| 6 | 战斗默认机位拉近：演武坪战斗相机更近，角色占比与探索镜头（#2）一致 | P1 | - | 待认领 | - | `battle_stage.gd` 相机部分 | 从 #2 拆出：#2 只改了探索镜头 |
| 3 | 第一个真实敌人 + 回合顺序条 + 半透明地格：带 AI 走位和独立招式的江湖敌人，顶部行动顺序条，地格改半透明 | P1 | - | 待认领 | - | `battle_*.gd`、`battle_grid.gdshader`、新增敌人资产 | 需要新增 `--verify-battle` 检查项 |
| 4 | 音效与配乐：环境声（湖水、蝉鸣、风雨雪）、剑啸与击打音效、古筝琵琶战斗配乐 | P1 | - | 待认领 | - | 新增音频系统脚本与 `assets/audio/` | 注意音频授权来源，写进报告 |
| 5 | 对话 / NPC / 第二张地图：茶楼 NPC 对话框、简单任务面板、可切换的第二张地图 | P2 | - | 待认领 | - | 新增对话系统与场景 | 依赖 #1 #2 的像素和镜头规范 |
| 6 | 世界观、大地图、剧情大纲与全游戏系统规划：制定《翠湖小筑》世界观/门派武学人物志、大地图分阶段场景契约、三幕主线与序章/第一章细纲、对标《逸剑风云决》全系统规划与痛点防线 | P1 | gemini | 待 review | `gemini/world-lore-outline` | `docs/WORLDVIEW.md`、`docs/WORLD_MAP.md`、`docs/STORY_OUTLINE.md`、`docs/SYSTEMS_PLAN.md`、`docs/PROGRESS.md`、`files/2026-12-20-world-lore-outline.md` | PR [#2](https://github.com/khe004/2dhd/pull/2)；纯顶层设计文档，不改代码；为 #3/#4/#5 及后续 Beta/Full 提供统一设定与架构契约 |

## 已完成

| 任务 | 负责人 | 完成日期 | PR / 备注 |
| :--- | :- | :- | :--- |
| 统一像素美术（#1）：全场景统一 0.0175 m/px、国风调色、`--verify-pixel-density` 门禁 | claude-1 | 2026-12-20 | [PR #3](https://github.com/khe004/2dhd/pull/3)，报告 `files/2026-12-20-pixel-art-unify.md` |
| 镜头拉近（#2）：探索跟随侠客、角色 1.70 倍、机位级景深、`--verify-camera` 门禁 | claude-2 | 2026-12-20 | [PR #4](https://github.com/khe004/2dhd/pull/4)，报告 `files/2026-12-20-camera-closer.md`；战斗相机拆到 #6 |
| 搭建多 AI 协作流程（AGENTS.md、看板、门禁脚本、CI） | claude | 2026-12-20 | 本次初始化提交 |
| v1–v8.1 历史里程碑 | 多个 AI 线程 | 2026-12-16 ~ 12-20 | 见 [`tasks.md`](../tasks.md) 和 README 里程碑表 |
