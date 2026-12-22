# 任务 #45 交付报告：洛阳路人与东市摊主 10 套 4向4帧真实迈步精灵

- **看板**：#45（关联 3A 试玩意见 #18 / #20）
- **分支 / Worktree**：`gemini/luoyang-citizen-sprites`（`/Users/kaihe/projects/2dhd-citizen-sprites`，基线 `3ca1517`）
- **PR**：[#36](https://github.com/khe004/2dhd/pull/36)
- **范围边界**：本任务仅交付 10 套正式精灵资产、法线、头像、清洗管线、`npc_sprite_catalog.json` 扩充及独立门禁 `citizen-sprites`；**未改动** `town_ambient.gd` 或任何地图脚本（接入洛阳场景与闲话留给第三批）。

---

## 1. 交付内容总览

| 模块 | 路径 | 说明 |
| :--- | :--- | :--- |
| 工业清洗与质检脚本 | `assets_build/45_luoyang_citizens/process_citizen_sprites.py` | 复用 Route C / v5 护暗红品红抠图、谷值 4×4 切格、均色重采样、国风低饱和量化、RGBA OpenGL 法线、古风框 64×64 头像、无损 `.png.import` 生成及**反僵尸跳位移不变腿部迈步检测**（含 `--selftest`） |
| 10 张原稿存档 | `assets_build/45_luoyang_citizens/raw/npc_ly_*_raw.jpg` | 经审定的纯 `#FF00FF` 背景 4×4 真实迈步原稿（单文件 ~620–654 KB） |
| 30 张成品贴图 + 30 个 `.import` | `demos/godot-cuihu/assets/textures/` | 10 × (`_sheet.png` `256×384` + `_normal.png` `256×384` RGBA + `portrait_*.png` `64×64`)；全部 `compress/mode=0`、`mipmaps/generate=false`、`detect_3d/compress_to=0`（法线设 `compress/normal_map=1`） |
| 导出归档与质检拼板 | `assets_build/exports/luoyang_citizens/`、`assets_build/previews/luoyang_citizens_board.jpg`、`assets_build/45_luoyang_citizens/qa_report.json` | 含全量 160 帧与 40 行迈步差分指标 |
| 目录向后兼容扩充 | `demos/godot-cuihu/data/npc_sprite_catalog.json` | **完整保留已有 9 名具名 NPC `npcs[]`**；新增 `citizens[]` 10 条，标记 `anim_type: "walk"`、`walk_cols: [0, 1, 2, 3]`、`foot_y: 92` |
| 独立无头门禁与抓拍 | `demos/godot-cuihu/scripts/citizen_sprites_verify.gd`（附 `.uid`） | 接入 `main.gd`（`--verify-citizen-sprites` 与 `--capture-citizens=<out>,<view>`）及 `scripts/run_checks.sh`（`citizen-sprites`） |
| 实机验收截图 | `files/task45-citizen-lineup.png`、`files/task45-walk-strip-walkers.png`、`files/task45-walk-strip-vendors.png` | `1280×720` Forward+/Metal 实机抓拍 |

---

## 2. 10 套角色质检数据

全部 10 套角色（共 **160 帧**）均通过硬校验：`0` 品红/溢边（含头像）、`0` 裁边、二值 Alpha `{0, 255}`、透明像素 RGB=`(0,0,0)`、`foot_y == 92`（160/160）、`sat_max <= 0.62`、`used_colors <= 48`、OpenGL 法线背景 `(128,128,255,0)` 且单位长度 `0.987..1.007`、两两外形差异远高于复制阈值。

| 角色 ID | 名称 | 分类 | 身高(px) | 宽度(px) | 最小边距 L/R/T | 调色数 | 饱和度 均/最大 | 最小相邻帧腿部变化(位移不变) | 最小周期最大变化 | 品红残像素 |
| :--- | :--- | :- | :- | :- | :- | :- | :- | :- | :- | :- |
| `npc_ly_elder_man` | 洛阳大爷 | 路人 | 70..72 | 25..38 | [11, 11, 21] | 45 | 0.290 / 0.604 | 413 px | 537 px | 0 |
| `npc_ly_elder_woman` | 洛阳大妈 | 路人 | 65..68 | 28..37 | [12, 12, 25] | 45 | 0.295 / 0.593 | 196 px | 302 px | 0 |
| `npc_ly_scholar_walker` | 游学书生 | 路人 | 73..75 | 28..39 | [11, 10, 18] | 45 | 0.186 / 0.578 | 414 px | 543 px | 0 |
| `npc_ly_martial_wanderer` | 行脚武者 | 路人 | 72..75 | 35..41 | [7, 6, 18] | 46 | 0.324 / 0.604 | 290 px | 386 px | 0 |
| `npc_ly_townswoman` | 洛阳商妇 | 路人 | 67..70 | 28..35 | [13, 12, 23] | 46 | 0.484 / 0.604 | 340 px | 435 px | 0 |
| `npc_ly_traveling_merchant` | 行脚商 | 路人 | 72..73 | 29..37 | [13, 12, 20] | 45 | 0.416 / 0.598 | 307 px | 420 px | 0 |
| `npc_ly_vendor_fruit` | 果蔬摊主 | 摊主 | 71..75 | 38..39 | [12, 11, 18] | 45 | 0.455 / 0.604 | 281 px | 423 px | 0 |
| `npc_ly_vendor_snack` | 点心摊主 | 摊主 | 71..73 | 30..38 | [13, 12, 20] | 45 | 0.264 / 0.600 | 293 px | 424 px | 0 |
| `npc_ly_vendor_curio` | 古玩摊主 | 摊主 | 70..73 | 24..37 | [14, 12, 20] | 45 | 0.293 / 0.573 | 310 px | 383 px | 0 |
| `npc_ly_vendor_silk` | 绸布摊主 | 摊主 | 68..70 | 28..35 | [12, 11, 23] | 46 | 0.432 / 0.565 | 375 px | 467 px | 0 |

### 专项审图与修复确认
- **`npc_ly_martial_wanderer`**：侧身行（Row 1/2）原稿为 `[迈步, 立正, 迈步, 立正]`，已按列序 `[1, 2, 3, 0]` 环移，统一 `Col 0 = 立正`。
- **`npc_ly_elder_woman`**：侧身行（Row 1/2）已按列序 `[2, 3, 0, 1]` 对齐 `Col 0 = 收脚立正`；背面 4 帧竹篮提手内孔品红已完全挖空清零（经放大复检，`[140, 102, 118]` 为其低饱和藕紫衣色）。
- **`npc_ly_vendor_silk`**：启用护暗红泛洪与去品红算法，砖红夹袄 100% 完整无误抠、无溢色。

---

## 3. 门禁与实机验证

- **Python 管线自测**：`process_citizen_sprites.py --selftest` 通过（合成真实迈步 `292 px` PASS；合成僵尸上下跳 `0 px` REJECTED）。
- **新增独立门禁**：`--verify-citizen-sprites` **98/98 PASS**（含目录兼容、30 贴图/30 `.import`、160 帧透明/品红/脚底/裁边/饱和度/色数/法线、10 角色两两差异、40 行反僵尸跳位移不变迈步校验）。
- **原有具名 NPC 门禁**：`--verify-npc-sprites` **77/77 PASS**（向后兼容零破坏）。
- **本地全量 `scripts/run_checks.sh`**：**23/24 通过（1,207/1,207 checks，0 `SCRIPT ERROR` / `Parse Error` / `SHADER ERROR`）**；唯一未过项为未改动过的 `verify-save`（本机并发多个 Godot 进程共享 `user://saves/` 导致偶发状态竞争，重试失败项漂移，将在 PR #36 GitHub Actions 隔离容器 CI `headless-gates` 中二次确认全绿）。
- **1280×720 实机验收截图**（全部经 `read_file` 人工审图过关）：
  - `files/task45-citizen-lineup.png`：10 名路人/摊主 + 白衣侠客错落列队全景，名字与身体均零遮挡，像素颗粒与光影阴影和场景 100% 统一。
  - `files/task45-walk-strip-walkers.png`：6 名路人 × 4 帧侧面真实迈步分解，每帧腿部交替与摆臂清晰无遮挡。
  - `files/task45-walk-strip-vendors.png`：4 位东市摊主 × 4 帧侧面真实迈步分解，步1~步4 过渡自然、脚底稳贴地面。

---

## 4. 第三批接入说明（供后续任务直接调用）

- `res://data/npc_sprite_catalog.json` 下 `citizens` 数组可直接按 `category`（`walker` / `vendor`）或 `id` 读取：
  - 行序：`row_order = ["front", "left", "right", "back"]`
  - 列序：`walk_cols = [0, 1, 2, 3]`（`Col 0` 为立正/收脚帧，可直接兼作停步/站桩摊主帧 `idle_col: 0`）
  - 像素尺寸与脚底锚点：`cell_size = [64, 96]`、`foot_y = 92`、`pixel_size_m = 0.0175`，统一挂 `shaders/pixel_sprite_normal.gdshader`。
