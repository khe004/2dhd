# 看板 #10 交付报告：角色成长底座（GameState 存档 / 五脉心法 / 六脉经脉无损洗点与 `--verify-meridian`）

- **任务编号**：`docs/PROGRESS.md` `#10`（Phase 3A 角色成长底座）
- **开发分支**：`gemini/character-growth`（独立 worktree `/Users/kaihe/projects/2dhd-growth`，基于 `origin/master` `74bf02c`）
- **关联 PR**：[PR #14](https://github.com/khe004/2dhd/pull/14)
- **验收状态**：全套 10 项无头回归门禁 **446 / 446 全绿**（既有 9 套 399/399 零回归 + 新 `meridian` 47/47，0 SCRIPT / Parse / SHADER ERROR），4 张 1280×720 实机截图已审图通过。

---

## 1. 模块架构与文件清单

```mermaid
flowchart LR
    GS["GameState\nscripts/game_state.gd\n5出身·四维·善恶5档·5立场\n年历·Flag·属性丹上限·存档"]
    MS["MartialMeridianSystem\nscripts/martial_meridian_system.gd\n+ data/martial_meridians.json\n武学点→经脉点·五脉环克·1主3副\n六脉无损洗点·3槽预设"]
    UI["GrowthPanelUI\nscripts/growth_panel_ui.gd\nP键宣纸墨金面板\n每页核心数值≤6项(≤8)"]
    VFX["QiAuraVFX\nscripts/qi_aura_vfx.gd\n五脉低饱和国风斗气预设\n保持经典3式V循环零回归"]
    BM["BattleManager / BattleUnit\n25%防御保底精确公式\n五脉克制系数与派生属性挂钩"]
    VER["MeridianVerify\nscripts/meridian_verify.gd\n--verify-meridian (47/47)"]

    GS --> MS
    GS --> UI
    MS --> UI
    MS --> VFX
    MS --> BM
    GS --> BM
    VER -.校验.-> GS
    VER -.校验.-> MS
    VER -.校验.-> UI
    VER -.校验.-> BM
    VER -.校验.-> VFX
```

| 类别 | 文件路径（均在 `demos/godot-cuihu/` 或仓库根目录） | 核心职责 |
| :--- | :--- | :--- |
| **强类型 Resource** | `scripts/resources/character_origin_data.gd` (+ `.uid`) | 5 种自由出身强类型数据结构 |
| **强类型 Resource** | `scripts/resources/save_slot_data.gd` (+ `.uid`) | 存档槽位 Resource，支持 `.tres` 与 `.json` 双向无损读写 |
| **强类型 Resource** | `scripts/resources/internal_art_data.gd` (+ `.uid`) | 五脉内功心法 Resource（品阶/单重经脉点/被动/版权出处） |
| **强类型 Resource** | `scripts/resources/skill_data.gd` (+ `.uid`) | 6 招战斗武学 Resource |
| **强类型 Resource** | `scripts/resources/meridian_profile.gd` (+ `.uid`) | 3 槽一键流派预设 Resource（心法 + 6 招 + 六脉 + 装备快照） |
| **核心系统** | `scripts/game_state.gd` (+ `.uid`) | `GameState` 全局状态与存档底座（5 出身/四维/银两精力/学识/善恶 5 档与双门槛/5 立场/年历/Flag/属性丹生涯衰减上限） |
| **核心系统** | `scripts/martial_meridian_system.gd` (+ `.uid`)<br>`data/martial_meridians.json` | 武学点升重→按品阶（凡1/良2/上3/绝5/宗师8）转经脉点守恒、五脉四象环克 + 归元免疫调和、1 主 3 副心法、六脉加点与非战斗 0 消耗无损洗点、3 槽一键流派预设 |
| **成长界面** | `scripts/growth_panel_ui.gd` (+ `.uid`) | `P` 键（`physical_keycode`）宣纸墨金古风成长/经脉双页签面板；同屏核心数值严格 6 项（`≤ 8`）；战斗中锁定洗点/流派切换 |
| **最小扩展** | `scripts/battle_unit.gd` / `scripts/battle_manager.gd` | 落地 `effective_def = max(base_def * 0.25, base_def * (1.0 - armor_shred_pct) - flat_shred)` 25% 防御保底与五脉克制系数接口，既有 `--verify-battle` 94/94 零回归 |
| **最小扩展** | `scripts/qi_aura_vfx.gd` | 扩展 `VEIN_PRESETS` 5 套低饱和国风五脉斗气预设（暗铜金/黛青紫/冰青靛/暖赭金/素白玉），保留经典 3 式 `V` 循环确保 `--verify-qi-aura` 37/37 零回归 |
| **入口与底栏** | `scripts/main.gd` / `scripts/hud.gd` | 挂载 `#10` 子系统、同步任务奖励与主修五脉斗气、底栏加入 `P 经脉`、注册 `--verify-meridian` 与 4 条实机抓图命令 |
| **回归门禁** | `scripts/meridian_verify.gd` (+ `.uid`)<br>`scripts/run_checks.sh` | 47 项全覆盖无头校验并纳入 `ALL_CHECKS` |

---

## 2. 关键规格落地与工程防线

1. **Phase 3A 外观与工程边界（`WORLDVIEW.md` 3.2）**：
   - `GameState.SINGLE_SPRITE_BASELINE = true`：复用单一 60 帧主角像素精灵基线，性别（男侠/女侠）作用于称谓、对话文本与后续 `#11` 门派分流，不切换精灵贴图。
   - `GameState.EQUIPMENT_CHANGES_SPRITE_APPEARANCE = false`：5 槽装备（主兵刃/衣袍/护腕饰品/履/内佩玉）仅作用于数值与流派快照，不重绘 2D 纸娃娃。
2. **善恶 5 档与双门槛接口（为 `#11` 门派框架就绪）**：
   - 严格钳制 `morality ∈ [-100, +100]`，精确对应 `侠名远扬 (+60~+100)` / `正气 (+20~+59)` / `常人 (-19~+19)` / `恶名 (-59~-20)` / `凶徒 (-100~-60)`。
   - 提供 `can_enter_sect()`、`can_join_sect()`、`check_sect_morality_gates()` 校验 `entry_min_morality`、`join_min_morality`、处世立场禁止项与性别分流。
3. **痛点 (a) 数值防崩坏双防线（`SYSTEMS_PLAN.md` 2.3 / 2.7 / 3）**：
   - **防御保底 25%**：`BattleManager.compute_effective_def` 与 `BattleUnit.get_effective_def` 均采用精确公式 `max(base_def * 0.25, base_def * (1.0 - armor_shred_pct) - flat_shred)`，叠加任意高额百分比/固定破甲均永不归零或变负。
   - **属性丹生涯耐受上限**：单种属性丹前 5 颗 100% 药效、6–10 颗 50% 药效、满 10 颗锁定拦截；支持 `set_pill_cap_bonus(2)` 适配药王谷特权上限 `+2`。
4. **五脉环克与归元调和（`WORLDVIEW.md` 4.1）**：
   - 四象环克：`金刚 → 惊雷 → 玄阴 → 纯阳 → 金刚`（克制伤 `+12%` / 受克减伤 `-8%`）；对角互不相克（`1.00×`）；**归元脉**攻守免疫克制（`1.00×`）。
   - 1 主修 + 3 副挂心法：跨脉互克混挂触发耗气惩罚（每处 `+8%`），挂入任意**归元**心法自动触发「归元调和」完全化解惩罚。
5. **六大经脉无损洗点与 3 槽预设**：
   - 经脉点由已习招式/心法 `(重数 × 品阶单重经脉点)` 精确派生，非战斗状态下随时 0 银两消耗、0 损耗一键洗点，`available + spent == total_earned` 严格守恒；战斗中自动锁定加点、洗点与流派切换。

---

## 3. 自动化门禁实跑结果（10/10 全绿 · 446/446）

实跑命令：`bash scripts/run_checks.sh`（Godot `4.7.2.stable.official.ed1daf0bf`，0 SCRIPT/Parse/SHADER ERROR）：

| 门禁 | 结果 | 通过数 |
| :--- | :-: | :-: |
| `import` | ✓ | — |
| `verify-collision` | ✓ | 34 / 34 |
| `verify-actions` | ✓ | 39 / 39 |
| `verify-atmosphere` | ✓ | 36 / 36 |
| `verify-qi-aura` | ✓ | 37 / 37 |
| `verify-battle` | ✓ | 94 / 94 |
| `verify-pixel-density` | ✓ | 43 / 43 |
| `verify-camera` | ✓ | 24 / 24 |
| `verify-audio` | ✓ | 26 / 26 |
| `verify-dialogue-world` | ✓ | 66 / 66 |
| **`verify-meridian`（新增）** | **✓** | **47 / 47** |
| **合计** | **全绿** | **446 / 446** |

---

## 4. 1280×720 实机截图与审图记录

所有截图均在 `--windowed --resolution 1280x720`（Apple M4 Metal Forward+）实机渲染并通过 `read_file` 逐张核验（单图 578 KB ~ 1.0 MB，远小于 5 MB 上限）：

| 截图 | 说明与审图结论 |
| :--- | :--- |
| `files/2026-12-20-growth-panel-hero.png` | `P` 键成长面板「侠客 · 心法」页：沈青霜（女侠·武林世家遗子）、核心 6 项数值（四维+善恶正气+学识）、五大立场印章、属性丹防线、五脉环克速查、1 主修《武当纯阳功》+ 3 副挂槽与「归元调和（化解 1 处跨脉冲突）」徽章；底栏 `P 经脉` 清晰无溢出 |
| `files/2026-12-20-growth-panel-meridians.png` | `P` 键成长面板「六脉 · 流派」页：3 槽一键流派预设、经脉点守恒统计（可用 16 / 已用 12 / 总计 28）、一键无损洗点（0 消耗）、六大经脉穴位进度与下穴预览（含大穴标注）、底部 6 项派生战斗属性；1280×720 零重叠零截断 |
| `files/2026-12-20-growth-vein-jingang.png` | 切换主修心法至《罗汉金刚诀》（金刚脉）临湖栈桥暮色实机：触发低饱和国风「暗铜金」五层 3D 斗气（HUD 同步 `V 金刚暗铜`），湖面实时 Layer 1 倒影清晰无遮挡 |
| `files/2026-12-20-growth-vein-guiyuan.png` | 切换主修心法至《基础吐纳诀》（归元脉）临湖荷塘暮色实机：触发低饱和国风「素白玉」五层 3D 斗气（HUD 同步 `V 归元玉气`），清雅玉气与湖面实时倒影对比鲜明 |

---

## 5. 版权与素材合规自查（`AGENTS.md` 1.1 & `WORLDVIEW.md` 2）

- **武功心法与招式命名**：全部来自公版古籍（《黄帝内经·灵枢》三十穴位名、《道藏》纯阳/丹鼎意象、《易筋经》《洗髓经》、传统少林/峨眉公版套路名、唐诗华山意象）及本项目原创招式，已在 `data/martial_meridians.json` 逐条附 `source_note`，无任何现当代武侠小说专有武功/人物/桥段照搬。
- **美术与程序资产**：全部 UI 与 5 脉斗气预设均为程序化 Godot 4.7 节点与着色器参数配置，复用项目自有像素精灵与着色器，零第三方未授权素材。
