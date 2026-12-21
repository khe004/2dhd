# 看板 #5 交付报告：对话 / 任务面板 / WorldRouter 与第二张地图 T02 黑风官道

- **任务编号**：`docs/PROGRESS.md` `#5`（关联 `tasks.md` 第 3 项）
- **分支 / Worktree**：`gemini/dialogue-world-t02`（`/Users/kaihe/projects/2dhd-world-t02`，保留待评审）
- **Pull Request**：[PR #12](https://github.com/khe004/2dhd/pull/12)（已转为 Ready for Review）
- **自动化门禁**：**9/9 套 399/399 全绿**（既有 8 套 333/333 含 `#3` 黑风寨 94/94、`#6` 战斗相机 24/24、`#4` 音频 26/26 零回归 + `--verify-dialogue-world` 66/66，0 报错）

---

## 1. 模块架构与解耦设计

```mermaid
flowchart LR
    DATA["data/*.json\nworld_regions (v3)\ndialogues / quests (v1)"] --> WR["WorldRouter\n0.40s 墨幕切图\nPortalArea3D\nencounter_triggered"]
    DATA --> DQM["DialogueQuestManager\n宣纸墨金 UI / O任务面板\nNPC 精灵生成 / E键仲裁"]
    WR -- "region_changed" --> DQM
    WR -- "加载/释放零泄漏" --> T02["RegionHeifengRoad (T02)\n9 GLB高复用 + 0.0175m/px\n翻倒镖车 / 路障 / 3D围栏"]
    WR -- "region_world/veg_materials" --> ATMO["AtmosphereSystem\n四季/天气/昼暮同步"]
    WR -- "encounter_triggered(id, meta)" --> HOOK["main.gd 桥接\nset_encounter(ENCOUNTER_BANDITS)"]
    HOOK --> BM["BattleManager\n(#3 雷彪3人劫匪小队)"]
    BM -- "VICTORY 退出结算" --> DQM
```

| 模块 | 新增 / 改动文件 | 核心职责 |
| :--- | :--- | :--- |
| **数据配置** | `demos/godot-cuihu/data/world_regions.json`、`dialogues.json`、`quests.json` | 对齐 `WORLD_MAP.md` v3 Schema（T01/T02/洛阳/武当/少林 + 5 门派摘要）与 `STORY_OUTLINE.md` 第 5 节 3 名 NPC 对话树（全量校验单页 `≤ 45` 字）及 `[悬赏] 肃清黑风官道`、`[见闻] 江湖门派指引` 任务流 |
| **跨区路由** | `scripts/world_router.gd`（+`.uid`） | T01↔T02 `0.40s` 墨幕切图、出生点与朝向定位、`AtmosphereSystem` 与探索跟随相机同步；T01 西端保留原 `BankWestCap` 碰撞体不变，在其内侧安全点 `(-10.80, 0.67, 3.15)` 挂接 `PortalArea3D`；T02 设东返回门、西洛阳路碑与解耦的 `encounter_triggered(encounter_id, meta)` 遭遇战信号 |
| **第二张地图 T02** | `scripts/region_heifeng_road.gd`（+`.uid`） | 高复用既有统一像素的 9 个 GLB（`cliff_kit`/`bamboo_cluster`/`willow_left`/`willow_right`/`shrub_kit`/`shore_rock_kit`/`prop_fence_seg`/`prop_crate`/`prop_barrel`）+ `0.0175 m/px` 三平面官道/河岸/翻倒镖车现场 + `(0.60, 0.65, 1.90)` 劫镖路障 + 完整 3D 碰撞围栏（切图时完整释放零泄漏） |
| **对话/任务与 NPC** | `scripts/dialogue_quest_manager.gd`（+`.uid`）、`assets_build/11_npc_sprites/generate_npc_sprites.py`、`assets/textures/npc_{zhou,envoy,zhao}_{sheet,normal}.png` | 宣纸墨金对话窗（`1/2/3` 快捷键与鼠标点击、像素头像裁剪）、右上角轻量任务追踪卡（位于右上控制栏下方零重叠）、`O` 键「悬赏任务 / 门派堪舆」双页签面板（统一 `physical_keycode`，保留 `J` 键出招）；E 键优雅礼让既有坐茶凳/演武交互；3 名古风像素占位 NPC（`64×96`、`foot_y=92`、OpenGL 法线、Layer 1 倒影、Nearest 无损导入；已于看板 `#14` 标注后续用 `08_char_actions_v5` 正式管线重做） |
| **最小化接入与门禁** | `scripts/dialogue_world_verify.gd`（+`.uid`）、`scripts/run_checks.sh` 及 `main.gd`/`hud.gd`/`player_controller.gd`/`atmosphere_system.gd`/`pixel_density_audit.gd`/`battle_manager.gd` | `main.gd:_on_world_encounter_triggered` 直连 `battle_manager.set_encounter(BattleManager.ENCOUNTER_BANDITS)` 切入雷彪 3 人劫匪小队并在战后自动还原默认遭遇、推进悬赏与清除 T02 路障；修复 `battle_manager.gd:_refresh_hud_all` 首回合标题更新顺序；接入 `--verify-dialogue-world`（64 项）至 `ALL_CHECKS` |

---

## 2. 自动化门禁实跑结果（8/8 全绿）

执行命令：`bash scripts/run_checks.sh`（Godot `4.7.2.stable.official`）

| 门禁项 | 结果 | 通过项数 | 备注 |
| :--- | :-: | :-: | :--- |
| `--import` | ✓ | - | 0 SCRIPT / Parse / SHADER ERROR |
| `--verify-collision` | ✓ | 34 / 34 | `BankWestCap` 零改动，全路径零穿模 |
| `--verify-actions` | ✓ | 39 / 39 | 坐茶凳 / 演武 / 拔剑 / 冲刺零回归 |
| `--verify-atmosphere` | ✓ | 36 / 36 | T01 材质与室内防雪盒零污染 |
| `--verify-qi-aura` | ✓ | 37 / 37 | 五层斗气与功法切换零回归 |
| `--verify-battle` | ✓ | 94 / 94 | 含 `#3` 黑风寨劫匪 AI / 行动顺序条 / 半透明地格全部断言 |
| `--verify-pixel-density` | ✓ | 43 / 43 | 0 新增违规，全场景 Nearest 采样（`SPRITE_PREFIXES` 同时保留 `enemy_` 与 `npc_`） |
| `--verify-camera` | ✓ | 24 / 24 | 含 `#6` 战斗默认机位拉近与景深对齐零回归 |
| `--verify-audio` | ✓ | 26 / 26 | 含 `#4` 音频系统分层总线与声景切换零回归 |
| `--verify-dialogue-world` | ✓ | **66 / 66** | Schema/引用/≤45字、3 NPC 对话、`O` 键行卷与 `J` 键出招无冲突（`physical_keycode`）、T02 触发 `enc_bandit_heifeng_squad` 刷出雷彪 3 名劫匪、T01↔T02 自动切换江南/中原声景（`AudioManager`）、T02 像素密度（0 违规）、T02 碰撞围栏、重复往返零泄漏 |
| **合计** | **✓** | **399 / 399** | **全部通过** |

---

## 3. 1280×720 Metal 实机审图与精修记录

全部 4 张截图经 `--windowed --resolution 1280x720` 实机抓取并逐张目视审查，单张体积 `450 KB – 1.2 MB`（远小于 5 MB 上限）：

| 截图 | 文件 | 审图发现与已修复项 |
| :--- | :--- | :--- |
| **T01 周铁拳对话分支** | [`files/task5-t01-npc-dialogue.png`](task5-t01-npc-dialogue.png) | 修复 macOS `PingFang.ttc` 缺简体「远」字豆腐块（改为 `Hiragino Sans GB` / `Noto Sans CJK SC` 简体优先回退链）；对话时自动隐藏 3D 头顶名牌避免近景遮挡按钮；优化室内双人机位构图 |
| **O 键江湖行卷任务面板** | [`files/task5-quest-panel.png`](task5-quest-panel.png) | 评审修复后重拍：确认关闭按钮 `[O]`、底部提示栏 `O 任务` 与 `J/左键 剑招`、选中任务项内边距与「威远镖局举荐信」清晰无裁切 |
| **T01 西端传送门提示** | [`files/task5-t01-west-portal.png`](task5-t01-west-portal.png) | 将西端传送光环微调至青石路正中 `(-10.80, 0.67, 3.15)` 避开前景木栅栏视觉遮挡；收敛路牌字号与石帽细节 |
| **T02 黑风官道全景** | [`files/task5-t02-heifeng-road.png`](task5-t02-heifeng-road.png) | 细化翻倒威远镖车（双坡布棚 + 带辐条木轮 + 散落箱桶）；将「黑风寨劫镖路障」3D 标牌下移至旗杆左侧，完全避开右上角任务追踪卡 |

---

## 4. 新增素材来源与合规说明（AGENTS.md 1.1 & 第 3 节）

- **3 名 NPC 像素精灵与法线图**（`npc_zhou_*`、`npc_envoy_*`、`npc_zhao_*`）：由本项目自研脚本 `assets_build/11_npc_sprites/generate_npc_sprites.py` 基于项目既有原型像素结构重新设计剪影/配色/配件（红头带络腮胡短打教头、青铜道冠拂尘道装接引人、宽檐竹编斗笠革甲护臂镖师），并通过 `tools/hd2d/sprite/sprite_tool.py normal` 推导 OpenGL 切线空间法线；严格 `256×384`（`64×96` 格）、二值 Alpha、`foot_y=92`、无损关闭 mipmap。
- **T02 场景模型**：100% 复用本项目既有 9 个 Blender 自建像素统一 GLB 与三平面贴图，无外部第三方版权素材。

---

## 5. 与 #3 / #12 并行协作衔接说明

- **对接 #3（黑风寨劫匪）**：已 rebase 至最新 `master`（含 `#3`），`main.gd:_on_world_encounter_triggered` 在触发 `enc_bandit_heifeng_squad` 时先调用 `battle_manager.set_encounter(BattleManager.ENCOUNTER_BANDITS)` 再切入战斗，战后自动还原默认遭遇；`--verify-dialogue-world` 已新增断言验证战场精确生成雷彪、黑风刀客、黑风长枪哨 3 名劫匪。
- **对接 #12（洛阳城）**：`world_regions.json` 已预置 `C01_luoyang_city` 元数据与 `T02` 西端 `portal_west_worldmap` 路碑节点，待 #12 落地场景后将其 `enabled` 改为 `true` 并在 `WorldRouter._execute_region_switch` 注册加载器即可互通。
