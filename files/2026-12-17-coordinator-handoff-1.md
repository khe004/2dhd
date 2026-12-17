# `2dhd` Coordinator 亲笔交接文档（Handoff #1）

- **交接日期**：2026-12-17
- **项目目录**：`/Users/kaihe/projects/2dhd`
- **参考蓝本**：`/Users/kaihe/.gemini/antigravity/brain/7e6af96a-da28-42e4-a2e6-37e1624435c6/.user_uploaded/media_1797476269314_e10b7cc8.jpg`（国风武侠场景《翠湖小筑》）

---

## 1. 总体里程碑与当前阶段

项目已圆满完成从零到商业级 HD-2D 实机原型的 **3 轮大版本迭代（v1 → v2 → v3）**，全部 14 项 `tasks.md` 任务均已完成归档：

| 阶段 | 核心产出 | 验收状态与关键路径 |
| :--- | :--- | :--- |
| **v1（双引擎代码原型）** | 验证 Godot 4.7 与 Three.js 的 HD-2D 渲染管线（Nearest 像素采样、水体 Shader、丁达尔光束、移轴 DoF、昼/暮切换、可控行走） | 全部零报错验收 Resolve：`demos/godot-cuihu/`、`demos/threejs-cuihu/` |
| **v2（Blender 5.3 拆分建模 + 同资产双引擎总装）** | 锁定全局真理源 [`assets_build/parts.json`](file:///Users/kaihe/projects/2dhd/assets_build/parts.json) 与 [`RULES.md`](file:///Users/kaihe/projects/2dhd/assets_build/RULES.md)，5 路并行产出 12 份无压缩 Y-up `.glb`（茶楼 84 道 3D 筒瓦+斗拱+牌匾+4 宫灯、21 块楔形拱券石桥+5 护岸石、栈桥+落地灯+曲面木舟+箱桶篱笆、双垂柳+青竹丛+3 悬崖+3 灌木）与 9 张二值 Alpha 2D `.png`，全部过 `blender_qa_check.py` (0 errors) 后完整总装进双引擎 | 双引擎实机 1280×720 全景/过桥/暮色全部验收 Resolve |
| **v3（商业级 2D 纸片侠客 + OpenGL 像素法线实时受光）** | 并行完成路线 B（Blender 3D 68 部件 30 骨转 2D 像素+真 3D 法线）与路线 C（Nano Banana AI 纯品红幕 `#FF00FF` 原稿 + 洪泛去背/相位网格采样/EPX/42 色量化 + 推导法线）双路线对比打样；**用户拍板选用路线 C**，已同步集成至 Godot 4.7（`QuadMesh` + `shaders/pixel_sprite_normal.gdshader`）与 Three.js（`MeshStandardMaterial.normalMap` `NoColorSpace` + `customDepthMaterial` 同步 UV），在栈桥暖橙落地灯旁实现鲜明立体的实时法线侧光与 3D 轮廓阴影 | 双引擎 6 张 v3 实机图（`v3-main`、`v3-walk`、`v3-dusk-lantern`）全部零报错验收 Resolve |

### 核心文件快速索引
- **Godot 4.7 v3 工程**：`/Users/kaihe/projects/2dhd/demos/godot-cuihu/`
  - 启动：`/opt/homebrew/bin/godot --path /Users/kaihe/projects/2dhd/demos/godot-cuihu --windowed --resolution 1280x720`
  - 自动截屏参数：`-- --capture=<path>` / `-- --capture-walk=<path>` / `-- --capture-dusk=<path>` / `-- --capture-lantern=<path>`
  - 最新验收图：`files/godot-cuihu-v3-{main,walk,dusk-lantern}.png`；报告：`files/2026-12-16-godot-cuihu-v3-char-normal.md`
- **Three.js v3 工程**：`/Users/kaihe/projects/2dhd/demos/threejs-cuihu/`
  - 启动：`cd /Users/kaihe/projects/2dhd/demos/threejs-cuihu && npm run dev`（`http://127.0.0.1:4173`）
  - 最新验收图：`files/threejs-cuihu-v3-{main,walk,dusk-lantern}.png`；报告：`files/2026-12-16-threejs-cuihu-v3-char-normal.md`
- **拆分建模资产库**：`/Users/kaihe/projects/2dhd/assets_build/`
  - 导出模型与贴图：`assets_build/exports/*.glb`、`assets_build/exports/textures/*.png`、`assets_build/exports/char_compare/`
  - 路线 B 备选 30 骨 3D 角色源工程：`assets_build/06_char_3d2px/swordsman_3d.blend`（6 秒一键重渲）
  - 路线 C 清洗脚本：`assets_build/07_char_ai_sprite/clean_and_normalize_sprite.py`

---

## 2. 各活跃 Worker 进度与卡点

- **当前活跃 Worker 数**：**0**（无进行中线程，无阻塞卡点，无待决 `decision.json`）。
- 全部 13 条历史 Worker 线程（`w1-threejs-cuihu`、`w2-godot-cuihu`、`w3-glb-teahouse`、`w4-glb-bridge-rock`、`w5-glb-dock-boat`、`w6-glb-nature`、`w7-2d-sprites-tex`、`w8-asm-godot`、`w9-asm-threejs`、`w10-char-3d2px`、`w11-char-ai-sprite`、`w12-char-godot`、`w13-char-threejs`）均已验收产物并执行 `proj thread 2dhd resolve`。
- **注意仓库 Git 状态**：因并行期间禁止 Worker 执行 `git add/commit` 以防 `.git/index.lock` 冲突，当前 `demos/`、`assets_build/`、`files/` 中大量新增产出尚未 commit 到本地 git（如后续用户希望打里程碑快照 commit，需派单独 Worker 执行，不可由 Coordinator 直接跑 `git commit`）。

---

## 3. 未尽用户承诺与待确认决策

- **当前等待用户回复**：已将 v3 最终实机截图（含两版暮色灯笼法线受光特写）与启动方式交付给用户，并抛出了下一步玩法扩展方向供用户点菜：
  1. 选定主引擎（推荐 **Godot 4.7** 作为完整游戏主力，或继续双引擎同步）；
  2. 扩展玩法模块（茶博士/剑客 NPC 与对话气泡、茶楼室内无缝切镜交互、飘雨+水面涟漪动态天气、武侠古琴 BGM/脚步环境音效、或延伸下一张江湖场景地图）。
- **无挂起承诺或未答决策**。

---

## 4. 技术避坑与关键上下文（全部已同步入库 `memory/MEMORY.md`）

1. **本机工具链 (`memory/local-toolchain-godot47.md`)**：
   - macOS Apple Silicon：Godot `4.7.2.stable.official` (`/opt/homebrew/bin/godot`，Forward+ / Metal 4.0)、Blender `5.3.0` (`/opt/homebrew/bin/blender`)、Node `v26.8.2`、Python `3.13`。
   - Godot `--headless` 只能用于 `--import` 和 `--quit-after` 零报错校验，截屏必出黑图；视觉验收必须用短时 `--windowed --resolution 1280x720` 渲染稳定后自动保存退出。
   - Web 无头验证必须使用 `~/.local/bin/chrome-headless-shell` + Playwright，严禁反复拉起 `/Applications/Google Chrome.app`。
2. **并行与工作区边界 (`memory/dual-engine-hd2d-architecture.md`)**：
   - 本会话无 IDE active workspace，`swarm{action:"add", workspace:"share"}` 会报 `no workspace available to share from`；并行 Worker 统一使用默认 `inherit` 模式，通过目录严格隔离并禁止 Worker 并发执行 `git add/commit`。
3. **Blender 5.3 拆分建模铁律 (`memory/blender-by-parts-asset-pipeline.md`)**：
   - 正面朝 Blender `-Y`，导出 `export_yup=True` 且 **`export_draco_mesh_compression_enable=False`**（标准无压缩 GLB 让 Godot 4.7 与 Three.js 零配置共用）；所有贴图设 `Closest` 并 `img.pack()`；`parts.json` 桥面公式 `y(lx) = 0.67 + 0.94 * (1 - (lx/2.60)^2)` 必须严格对齐避免浮空穿模。
4. **角色生图与法线接力 (`memory/hd2d-character-sprite-normal-pipeline.md`)**：
   - Swarm Worker 没有 `invoke_subagent`，且 shell `GEMINI_API_KEY` 返回 HTTP 402；后续需 Nano Banana 生成 NPC/角色 4×4 原稿时，**必须由 Coordinator 调用内置 `image-generator`** 产出纯品红幕 `#FF00FF`（避免绿幕误抠玉佩与溢色）原稿，再交给 Worker 复用 `assets_build/07_char_ai_sprite/clean_and_normalize_sprite.py` 清洗。
   - Godot 4.7 角色采用 `QuadMesh` + `shaders/pixel_sprite_normal.gdshader`（显式 OpenGL 切线基 `TANGENT=(1,0,0), BINORMAL=(0,1,0)` + `hint_normal, filter_nearest` + `ALPHA_SCISSOR_THRESHOLD=0.5` + `swordsman_*.png.import` 关闭压缩与 mipmap）；Three.js 对 `normalMap` 必须设 `THREE.NoColorSpace` + `NearestFilter` 并每帧与 `map` 及 `customDepthMaterial` 同步 UV 偏移。
   - 回复风格严格遵循用户全局规范：**简体中文、简单易懂、多图少字（优先 Mermaid 图与结构化表格）**。

---

## 5. 推荐给下任 Coordinator 的第 1 / 2 / 3 步行动

1. **第 1 步（承接用户反馈）**：等待用户试玩 `v3` 双引擎 Demo 后的反馈；先确认用户是否决定锁定单一主力引擎（如 Godot 4.7）以及想优先扩展哪项玩法/美术特性，避免盲目在双引擎同时堆砌大量玩法代码。
2. **第 2 步（若继续加 NPC / 新角色或新场景部件）**：
   - 加 NPC/角色：按 `hd2d-character-sprite-normal-pipeline` 由 Coordinator 先调 `image-generator` 生成纯品红幕 `#FF00FF` 4×4 动作原稿，再派 Worker 复用 `clean_and_normalize_sprite.py` 清洗出 Albedo + Normal 并接入 `pixel_sprite_normal.gdshader`（Godot）或 `player.js` 同构材质（Three.js）。
   - 加新建筑/家具/新场景：先扩展 `assets_build/parts.json` 定死尺寸与世界坐标接口，再沿用 `blender-by-parts` 并行派 Blender 5.3 Builder 跑通 QA + 多视角预览后再总装。
3. **第 3 步（版本里程碑归档）**：在下一阶段大改动前，可询问用户是否先派一个轻量 Worker 将目前高质量的 `v3` 里程碑全量资产与双引擎代码 `git commit` 存档一次，便于后续自由实验与回滚。
