# `2dhd` Coordinator 亲笔交接文档（Handoff #2 · 2026-12-19）

- **交接日期**：2026-12-19
- **前任 Coordinator**：`0c4ae59a-077e-4177-99c9-13a79afa9887`
- **项目目录**：`/Users/kaihe/projects/2dhd`
- **主力引擎**：**Godot 4.7（`/Users/kaihe/projects/2dhd/demos/godot-cuihu/`）**（用户已明确拍板以 Godot 4.7 为唯一主力，`demos/threejs-cuihu/` 冻结在 `v3` 快照基线）

---

## 1. 总体里程碑与当前阶段

| 阶段 | 核心产出 | Git 快照 / 验收状态 |
| :--- | :--- | :--- |
| **v1–v3** | 双引擎原型 → Blender 5.3 拆分建模 12 GLB + 9 PNG 总装 → 路线 C 白衣侠客 + OpenGL 切线像素法线实时受光 | 已归档本地 Commit `cca6dcc` / Tag `v3-cuihu-hd2d`（`w1`–`w14` 全部 `resolved`） |
| **v4（Godot 4.7 主力大修）** | 针对用户实机反馈彻底根治两大痛点：<br>1. **入口与全场景 3D 碰撞（`w15`）**：修改 `build_dock_pier.py` 打开木平台西侧 `1.08m` 入口 + 低木踏板/收口柱并重导 GLB；升级 `Player` 为 `CharacterBody3D`（`radius=0.24`）+ `collision_builder.gd` 三层 `StaticBody3D`（Layer 1 下层/台基/箱桶/栏杆、Layer 1\|2 石阶帮、Layer 2 茶楼前廊/立柱/外墙/门扉/茶桌凳），`--verify-collision` **34/34 零穿模**。<br>2. **商业级 HD-2D 水体（`w16`）**：新建 `water_system.gd`（Y=0 正交右手基实时平面镜像反射 `SubViewport` + Layer 1/2 防遮挡拆分）、起伏暗鹅卵石湖床 `pond_bed.gdshader`、贴水飘雾 `water_mist.gdshader` 与重写 `cuihu_water.gdshader`（Godot 4.7 Reverse-Z 水深、深度门控折射、Beer-Lambert 翡翠→深黛青渐变、各向异性细波纹、Contact AO），3 轮 Metal 实机审图过检。 | 已归档本地 Commit `090dd0e` / Tag `v4-cuihu-godot-nav-water`（`w15`–`w17` 全部 `resolved`） |
| **v5（侠客多动作包 · 进行中）** | 用户选择**路线 1（AI 参考锁定扩动作 + 工业清洗 + Godot 4.7 FSM & 3D 剑气特效）**：<br>1. **生原稿（已完成）**：Coordinator 调 3 路 `image-generator` 基于 `ai_raw_1.jpg` 生成纯品红幕 `#FF00FF` 原稿 3 张共 44 帧，全部 1 次过审并备份至 `assets_build/08_char_actions_v5/raw/`。<br>2. **工业清洗与法线（已完成并 `resolve`，`w18-char-actions-clean`）**：产出 `swordsman_run_{sheet,normal}.png` (`256×384`, 4×4, 44色)、`swordsman_combat_{sheet,normal}.png` (`512×384`, 4×4, `128×96`, 50色)、`swordsman_sit_{sheet,normal}.png` (`256×288`, 4×3 右/左/正, 47色) 与 `swordsman_actions.json`，44/44 帧过 QA（二值 Alpha、0 品红、`y=92` 锁底、躯干 X 抖动 `≤1px`、零裁边、色相门控锁 Walk 42 色），已拷贝至 `demos/godot-cuihu/assets/textures/`；质检展板 `assets_build/previews/char_v5_actions_board.jpg` 已审图验收。<br>3. **Godot 4.7 状态机与 3D 剑气集成（正在运行，`w19-godot-action-fsm`）**：最后一步！ | `tasks.md` 20/21 完成；仅第 1 项 (`w19-godot-action-fsm`) 在 `Now` 进行中 |

---

## 2. 活跃 Worker 进度与卡点

- **唯一活跃 Worker**：**`w19-godot-action-fsm`**
  - Conversation ID：`d7df8b6b-46a1-4df0-889a-f305fd0ba10d`
  - 档位 / 模型：`standard` 档 / `gemini-helium-high`（`workspace: inherit`）
  - 看板最新序号：`head = 11`（brief 于 `#11` 派发，运行中无卡点）
  - 任务目标：
    1. 无损导入 6 张新增动作与法线 PNG（`compress/mode=0`、`mipmaps/generate=false`）；
    2. 升级 `player_controller.gd` 多动作 FSM：`IDLE` / `WALK` / `Shift RUN`（4.6m/s + 像素尘烟）/ `E SIT`（茶楼左/右方木凳与栈桥临水边落座饮茶 + 安全起立点 + 交互浮标）/ `Q DRAWING/SWORD_IDLE/SHEATHING` / `J 或左键 SKILL_SLASH`（「翠湖一剑」动态切换 `128×96` 宽 `QuadMesh(2.24, 1.68)` 零跳帧 + 连斩支持）；
    3. 新建 `scripts/sword_vfx.gd` + `shaders/sword_slash_vfx.gdshader`（3D 半月青白像素剑气弧光 + 剑花粒子 + 动态 `OmniLight3D` 刀光，**置于 Layer 1 以在湖面实时倒映剑芒**）；
    4. 更新 `hud.gd` 提示条与 `[E] 落座饮茶` 浮标（点击 UI 按钮不误触发左键挥剑）；
    5. 门禁验收：重跑 `--verify-collision` 保持 **34/34 全通** + 新增 `--verify-actions` 无头断言 + 4 张 `1280×720` Metal 实机图（`files/godot-cuihu-v5-action-{run,sit,slash-day,slash-dusk}.png`）与报告 `files/2026-12-19-godot-cuihu-v5-action-fsm.md`。
- **历史已完成线程**：`w1`–`w18` 全部已验收并 `resolve`，**0 遗留未关线程**。
- **Pending Decisions**：无。

---

## 3. 未尽用户承诺与待确认决策

- **正在兑现的用户承诺**：用户已确认体验并推进路线 1「v5 侠客动作包」（刚询问进展「啊，你做完了吗」），已如实汇报阶段 ② 展板验收完成并派出最后一步 `w19-godot-action-fsm`，承诺待其完成并亲自审图验收后立刻通知用户实机试玩。
- **无待答决策卡**；待 `v5` 交付用户试玩满意后，可顺手询问是否打 `v5` 本地 Git 快照（沿用轻量 Worker 提交，不 push）。

---

## 4. 技术避坑与关键上下文（全部 5 条已入库 `memory/MEMORY.md`）

1. **`memory/local-toolchain-godot47.md`**：Godot `4.7.2` (`/opt/homebrew/bin/godot`，Forward+ / Metal 4.0)；`--headless` 仅跑 `--import`、`--verify-collision`、`--verify-actions`；视觉截屏必须短时 `--windowed --resolution 1280x720`。
2. **`memory/dual-engine-hd2d-architecture.md`**：Godot 4.7 为唯一主力引擎（Three.js 冻结 v3）；无 active IDE workspace，Worker 统一使用默认 `inherit`（禁用 `workspace:"share"`）且禁止并发 `git commit`。
3. **`memory/godot-hd2d-collision-and-water.md`**：任何对 `demos/godot-cuihu/` 的改动都**必须严守两条护栏**：① `--verify-collision` 34/34 断言零回归；② 水上实景与希望入水倒影的特效（如剑气）放 **Layer 1**，水下基座/湖床/水面/飘雾/前景遮挡叶/`GodRays` 放 **Layer 2**。
4. **`memory/hd2d-character-sprite-normal-pipeline.md`**：路线 C/1 多动作流水线已沉淀于 `assets_build/08_char_actions_v5/process_action_sheets.py`；新增角色/动作由 Coordinator 调 `image-generator` 生成纯品红幕原稿再交 Worker 清洗。
5. **当前模型配额提醒**：最近一次 `swarm{action:"models"}` 显示 Gemini 系列配额约 `23%`（Claude 系列 `100%`）。若 `w19-godot-action-fsm` 遇配额报错，**绝不 `swarm kill`**，按 `standard` 同档候选顺位用 `swarm{action:"model"}` 原地切模（如 `claude-sonnet-5-5-high` / `claude-sonnet-5-5-medium` 等可用同档模型）并发送 `@w19-godot-action-fsm resume from plan.md`。
6. **全局回复风格**：始终使用**简体中文**，**简单易懂、多图少字**（优先 Mermaid 与表格），所有引用文件用 `file://` 可点击链接，文末附 `Recap: <=250字` 纯文本总结。

---

## 5. 推荐给下任 Coordinator 的第 1 / 2 / 3 步行动

1. **第 1 步（承接并验收 `w19-godot-action-fsm`）**：接手确认后等待 `w19-godot-action-fsm` 通过 `@coordinator` 汇报完成（当前看板已读至 `#11`）；收到汇报后务必亲自 `read_file` 审查报告 `files/2026-12-19-godot-cuihu-v5-action-fsm.md` 及全部 **4 张 Metal 实机图**（重点核验：① 坐茶凳高度是否贴合凳面无穿模悬空；② 疾跑脚底贴地与尘烟自然度；③ 昼/暮「翠湖一剑」3D 剑气朝向、侠客法线刀光及湖面青白剑芒实时倒影；④ `--verify-collision` 34/34 与 `--verify-actions` 全通）。如有任何视觉瑕疵直接 `@w19-godot-action-fsm` 返修，通过后立即执行 **`proj thread 2dhd resolve w19-godot-action-fsm`**！
2. **第 2 步（向用户交付 v5 实机试玩指南）**：给出清晰的一键启动命令、全套新按键对照表（`WASD` / `Shift` 疾跑 / `E` 落座饮茶 / `Q` 拔剑收剑 / `J` 或左键「翠湖一剑」）与 4 张新实机截图链接，请用户实机开玩验收。
3. **第 3 步（归档与后续扩展）**：若用户对 v5 动作系统满意，按需派轻量 Worker 打 `v5-cuihu-godot-actions` 本地 Git 快照；若用户想继续深挖武侠体验，可推荐下一步：**茶博士/江湖客 NPC 对话气泡（复用路线 C 品红幕生图管线）**、**江南细雨+湖面雨滴涟漪+古琴/剑鸣/脚步音效**，或**扩展茶楼周边新地图/轻功二段跳**。
