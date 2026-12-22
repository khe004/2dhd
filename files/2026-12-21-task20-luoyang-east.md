# 看板 #20 交付报告：洛阳东市与街市生活

- **分支**：`gemini/luoyang-east-market`（基于 `origin/master` `74bdd84`）
- **Worktree**：`/Users/kaihe/projects/2dhd-ly-east`（保留待审查）
- **状态**：待 review（17/17 无头门禁 **872/872 全绿**）

## 一、交付内容总览

| 模块 | 新增 / 修改文件 | 关键规格 |
| :--- | :--- | :--- |
| 像素纹理与 Blender 建模 | `assets_build/18_luoyang_east/gen_east_textures.py`、`build_east_market.py`、`luoyang_east.blend` | 0.0175 m/px、低饱和国风量化（饱和度 ≤ 0.58）；Blender 5.3 QA `qa_errors=0`；未压缩 Y-up GLB |
| 东市 3D 资产（6 件 GLB） | `ly_teahouse.glb`、`ly_stall_{fruit,snack,curio,silk}.glb`、`ly_east_road.glb` + 110 张 `.png.import` | 全部 `compress/mode=0`、`mipmaps/generate=false`、`detect_3d/compress_to=0`、`Nearest` 过滤；与 `ly_ground.glb` 零重叠防 Z-fighting |
| 市井环境声（CC0） | `assets_build/18_luoyang_east/gen_market_ambient.py` → `ambient_luoyang_market.ogg` + `audio_manifest.json`（22 项） | 44100 Hz 立体声、14.0s、97.5 KB（<400 KB）、OGG 原生 `loop=true`、`ogg_edge_delta=0.00352`（<0.02） |
| 街市生活氛围 | `demos/godot-cuihu/scripts/town_ambient.gd`（附 `.uid`） | 7 名复用 `#14` 正式 NPC 精灵与法线（`foot_y=92`、四向巡游、遇玩家 `<1.25 m` 自动礼让停步并转向）；Layer 2 枯黄/赭红像素秋叶（156 粒，`vertex_color_is_srgb=true`） |
| 东市模块化场景 | `demos/godot-cuihu/scripts/region_luoyang_east.gd`（附 `.uid`） | 清茗茶楼（外立面+露天茶桌+「清茗茶楼」黑底金字匾额+「茗茶」茶旗）、4 差异化摊位、暖光灯笼、5 交互点（含嵩阳东门暂锁提示） |
| 薄挂接与红线隔离 | `region_luoyang_city.gd`、`audio_manager.gd`、`luoyang_verify.gd` | 严守北街红线（`x<=20.5 && z<=-10.0` 零侵入）；东市 `BACKDROP_KEEP_OUT` 全清占位民居；广场东侧仅留 `z∈[-2.6,2.6]` 路口，`luoyang_verify.gd` 改在 `z=5.0` 验证东南边界挡停 |
| 门禁与 CI | `luoyang_east_verify.gd`（附 `.uid`）、`audio_verify.gd`、`main.gd`、`scripts/run_checks.sh` | 新增 `--verify-luoyang-east`（27 项）与 `--capture-luoyang-east=<png>,{overview,teahouse,stalls}`；共 17 套门禁 |

## 二、实机审图与迭代修复

1. **首轮发现并修复问题**：
   - `build_east_market.py` 中 `pot()` 硬编码贴图宽度 `32`，导致 `stone`/`plaster` 像素密度为 `0.57×` → 改为 `self.tw(slot)`，全资产回归 `1.00×`。
   - `town_ambient.gd` 秋叶缺少 `vertex_color_is_srgb = true`，导致叶片偏白 → 开启 sRGB 顶点色并加深枯黄/赭红/褐橙色板。
   - `ly_teahouse` 与摊位灯笼/窗格自发光过强（`1.6`/`0.85`）略泛奶白 → 降至 `0.65`/`0.42`，呈现温润琥珀灯火。
   - 调整 `teahouse` 与 `stalls` 抓拍机位，完整框入双层飞檐屋顶、「茗茶」茶旗、4 座差异化摊位、行人及嵩阳门匾额。
2. **三张实机截图（`1280×720`）**：
   - `files/2026-12-21-task20-east-overview.png`：东大街 + 清茗茶楼 + 4 摊位 + 行人 + 落叶 + 嵩阳门全景
   - `files/2026-12-21-task20-east-teahouse.png`：清茗茶楼门面近景 + 匾额 + 露天茶座 + 交互对白与 `[E]` 提示
   - `files/2026-12-21-task20-east-stalls.png`：果蔬/点心/古玩/绸布 4 摊位错落街景 + 行人 + 秋叶近景
   - 审图结论：零穿模、零悬空、零 Z-fighting、零过曝，文字清晰。

## 三、全量无头门禁结果（17/17 · 872/872）

| 门禁 | 结果 |
| :--- | :--- |
| `import` | ✓ |
| `collision` | 34/34 |
| `actions` | 39/39 |
| `atmosphere` | 36/36 |
| `qi-aura` | 37/37 |
| `battle` | 102/102 |
| `pixel-density` | 44/44 |
| `camera` | 24/24 |
| `audio` | 26/26 |
| `dialogue-world` | 66/66 |
| `luoyang` | 54/54 |
| `luoyang-interiors` | 61/61 |
| `luoyang-east` | **27/27** |
| `wudang` | 28/28 |
| `npc-sprites` | 77/77 |
| `meridian` | 57/57 |
| `sect-loop` | 79/79 |
| `wudang-sect` | 81/81 |
| **合计** | **872/872（0 SCRIPT/Parse/SHADER ERROR）** |

## 四、备注与后续

- 嵩阳东门保持暂锁（提示通往嵩山少林，Phase 3B 前不开放）。
- 清茗茶楼当前为外立面 + 门口品茗交互占位，内景按 `docs/LUOYANG_MAP.md` 留至后续批次。
- 严格未触碰主目录 `/Users/kaihe/projects/2dhd` 任何已追踪文件，仅在主目录 `files/` 写入本报告副本。
