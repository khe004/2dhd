# 阶段交付报告：《翠湖小筑》世界观、大地图、剧情大纲与全游戏系统规划

- **日期**：2026-12-20
- **任务编号**：[`docs/PROGRESS.md`](../docs/PROGRESS.md) `#6`
- **负责人 / 分支**：`gemini` / `gemini/world-lore-outline`
- **独立 Worktree**：`/Users/kaihe/projects/2dhd-world-lore`（严格隔离主目录 `/Users/kaihe/projects/2dhd`）
- **对应 PR**：[#2](https://github.com/khe004/2dhd/pull/2)
- **修改范围**：仅新增/更新 `docs/` 与 `files/` 下文档，**零改动 `demos/godot-cuihu/`、`demos/threejs-cuihu/`、`assets_build/` 及 `README.md`**

---

## 一、交付清单总览

```mermaid
flowchart LR
    WV["docs/WORLDVIEW.md\n世界观 / 七大势力 / 三内功六式 / 人物配色"]
    WM["docs/WORLD_MAP.md\n5板块14节点 / Phase2 M02契约 / 声景卡 / Schema"]
    SO["docs/STORY_OUTLINE.md\n三幕三结局 / 序章第一章 / #3敌人 / #5NPC / 7奇遇"]
    SP["docs/SYSTEMS_PLAN.md\n10大系统闭环 / 逸剑5痛点防线 / Godot契约门禁"]

    WV --> WM
    WV --> SO
    WM --> SO
    WV --> SP
    WM --> SP
    SO --> SP
```

| 交付文件 | 核心设计内容 | 直接服务的下游任务 |
| :--- | :--- | :--- |
| [`docs/WORLDVIEW.md`](../docs/WORLDVIEW.md) | 大靖景和年间与十年前「翠湖旧案」悬案；7 大差异化门派/势力关系网；完整收编现有 3 内功（碧海青莲/紫霄玄功/纯阳金罡）与既有 6 招式并确立三功相克与战棋映射；主角/掌柜/4 伙伴/3 反派人物志及低饱和国风 Hex 像素配色锚点。 | `#1` 调色规范、`#3` 敌人外观、`#5` NPC 外观与对话 |
| [`docs/WORLD_MAP.md`](../docs/WORLD_MAP.md) | 5 大地理板块 14 节点连通拓扑；Phase 1→4 落地路线；**Phase 2 第二张地图 `M02 翠湖西岸·青竹官道` 精确 3D 坐标/出入口/高复用 GLB（13 复用 9）场景契约**；各区域低饱和色板/默认四季与声景卡片；Godot 友好 `world_regions.json` 与 `encounter_tables.json` Schema 草案。 | `#5` 第二张地图切图、`#3` 遭遇点、`#4` 环境声与配乐清单 |
| [`docs/STORY_OUTLINE.md`](../docs/STORY_OUTLINE.md) | 序章 + 三卷 + 3 条不同路线终局结局分支；0–100（20 点整档）好感与门派声望系统；序章与第一章逐场拆解；**`#3` 首个真实敌人「铁臂猿·魏三」小队数值、3 招战棋技能与 4 层 AI 决策树**；**`#5` 茶楼温半山/老周示范对话树与任务面板流转**；**7 个深度利用 v6 四季/雨雪/昼暮系统的江湖奇遇**。 | `#3` 战棋 AI 与顺序条、`#5` 对话/任务 UI、后续剧情脚本 |
| [`docs/SYSTEMS_PLAN.md`](../docs/SYSTEMS_PLAN.md) | 深度对标《逸剑风云决》并整合本项目 Godot v6/v7/v8.1 优势的 **10 大系统闭环**：双模式战棋（1000 ATB/侧背击/电影演出）、武学点→心法主副槽→六大经脉无损洗点、四季天气昼暮玩法化、NPC 五步社交闭环、茶楼饮茶回精/栈桥垂钓与六大生活技能、打造分解词条、探索快传、时序提醒与江湖传闻补救、一键流派预设与多周目继承；**专项给出《逸剑》5 大真实玩家痛点防线**、Phase 1–4 看板映射及 Godot 4.7 Autoload / `Resource` / `--verify-*` 门禁规划。 | `#3` `#4` `#5` 及 Phase 3/4 规划拆解（`#7`–`#12`） |

---

## 二、与现有 Demo 实机资产 100% 锚定核对

| 实机基线模块 | 代码 / 资产锚点 | 文档收编与玩法化升级 |
| :--- | :--- | :--- |
| **翠湖场景与 13 GLB** | `teahouse.glb` `(4.2,0.71,-1.4)`、`stone_arch_bridge.glb` `(-3.2,0,1.6)`、`waterside_dock_pier.glb`、`wooden_boat.glb`、左岸 `BankWestCap` | 石拱桥西端接 `M02 青竹官道`（Phase 2 必做，复用 9/13 GLB）；栈桥木舟接 `M03 柳渡集`（Phase 2B）；临水 `pier_edge` 设为首个垂钓点；茶楼 `stool_left/right` 饮茶升级为回精力与制艺专注 Buff。 |
| **白衣侠客与三内功六式** | `BattleUnit`（`清风剑客` HP 1200 / QI 300 / ATK 148 / DEF 58 / SPD 135）、`QiAuraVFX.QiStyle` 0/1/2、`BattleManager.SKILLS[0..5]` | 命名「沈清风（清风剑客）」，三内功锚定青莲/紫霄/纯阳三宗镇派心法与刚柔迅相克；六招精确对齐现有耗气/CD/倍率；魏三「铁臂横江」正面减伤设计引导玩家用 `5 踏雪无痕` 绕背破招。 |
| **v6 四季 × 天气 × 昼暮** | `AtmosphereSystem`（4 季 × 4 天气 × `is_dusk` + 茶楼 `SHELTER` 室内防雪） | 升级为采集/垂钓生态、低数值战棋场地微增益、冬季防寒制衣联动及 7 大专属四季昼暮奇遇（含暴雪天暖室偶遇叶无尘）。 |
| **像素美术规范** | `AGENTS.md` 第 3 节：`PIXEL_SIZE=0.0175`、`foot_y=92`、低饱和国风、特效走 Layer 1 | 所有新增人物与敌人（温半山、4 伙伴、魏三小队、反派）均提供明确像素身高（70–78px）、低饱和 Hex 配色与剪影特征，零死贴图特效。 |

---

## 三、自动化门禁与协作流程验证

- **门禁脚本**：在独立 worktree `/Users/kaihe/projects/2dhd-world-lore` 内运行 `scripts/run_checks.sh`，覆盖 `--import` + 5 套回归门禁（`collision` / `actions` / `atmosphere` / `qi-aura` / `battle`），验证 **207/207 全绿**（详细日志见 PR #2 说明）。
- **Rebase 与防冲突**：提交前执行 `git fetch origin && git rebase origin/master`，确认严格仅改动 `docs/` 与 `files/`，未触及主目录 `/Users/kaihe/projects/2dhd` 及任何其他分支文件。
- **画面截图说明**：本次为纯顶层设计文档 PR，未改动任何着色器、脚本、场景或美术资产，按 PR 模板无需附实机对比截图。
