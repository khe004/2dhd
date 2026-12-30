# 翠湖小筑 · HD-2D 国风武侠原型 (`2dhd`)

> 以国风武侠场景《翠湖小筑》为视觉蓝本，采用 **HD-2D（低多边形像素纹理 3D 微缩实景 + 2D 像素法线精灵 + 现代动态光影/景深/平面倒影）** 打造的交互与战棋战斗原型。
>
> - **主力引擎**：**Godot 4.7 (Forward+ / Metal)**（[`demos/godot-cuihu/`](demos/godot-cuihu/)，持续迭代至 **v8.1**）
> - **对比基线**：**Three.js (WebGL / Vite)**（[`demos/threejs-cuihu/`](demos/threejs-cuihu/)，冻结在 **v3** 对比基线）
> - **当前质量状态**：5 套自动化回归门禁 **207 / 207 全绿**（`--import` 0 报错）

---

## 一、快速入手（Quick Start）

### 1. 环境准备

| 依赖 | 推荐版本 / 路径 | 用途 |
| :--- | :--- | :--- |
| **Godot 4** | `4.7.2+`（本机 macOS：`/opt/homebrew/bin/godot`） | 运行、编辑与自动化验证主力 Demo |
| **Node.js**（可选） | `v20+` | 启动 `demos/threejs-cuihu/` WebGL v3 对比原型 |
| **Python 3**（可选） | `3.11+`（Pillow / NumPy） | 复用 `assets_build/` 像素精灵清洗与 OpenGL 法线管线 |
| **Blender**（可选） | `5.3` | 重建或微调 `assets_build/` 模块化 `.glb` 场景套件 |

### 2. 启动 Godot 4.7 主力 Demo（推荐）

**命令行一键窗口化运行（1280×720）：**

```bash
/opt/homebrew/bin/godot --windowed --resolution 1280x720 --path /Users/kaihe/projects/2dhd/demos/godot-cuihu
```

**使用 Godot 编辑器打开：**
1. 打开 Godot 4.7 项目管理器 → 点击 **导入（Import）**。
2. 选择 `demos/godot-cuihu/project.godot` → 打开后按 `F5` 运行主场景。

### 3. 启动 Three.js 对比 Demo（v3 冻结基线）

```bash
cd /Users/kaihe/projects/2dhd/demos/threejs-cuihu
npm install
npm run dev
# 浏览器打开 http://127.0.0.1:4173
```

---

## 二、核心操作指南

### 1. 探索模式（《翠湖小筑》漫游）

| 按键 / 交互 | 功能说明 |
| :--- | :--- |
| `WASD` / 方向键 | 四向漫步（支持跨越石拱桥、进出木平台西侧入口、登青石阶入茶楼、行至栈桥尽头） |
| `Shift` + 移动 | 轻功前倾疾跑（附轻量暖灰像素脚尘） |
| 按住 `空格` + 移动 | 疾行：比跑步快六成，耗精力，要装轻功 |
| `E` | 场景交互：靠近茶楼木凳/栈桥临水处 **`落座饮茶`**（坐下后按 `Space` 主动轻啜）；靠近中岛广场木桩 **`演武切磋`** 进战 |
| `P` / `N` | 全屏**人物页**（属性、立绘、装备、背包）/ **经脉页**（六脉总览、单脉冲穴、洗穴）；也可点右上角图标 |
| `K` / `G` / `O` / `M` | 武学（心法与流派预设）/ 门派 / 任务 / 江湖全图（在大路上时，点去过的地方自己走过去） |
| `Esc` | 系统菜单：声音开关、3 个手动档、自动存档，以及前两局的自动存档。进度有变化会自动存；关掉游戏再打开，可以从启动菜单接着上次玩。战斗和对话中不能存读 |
| `J` / 左键 / `Q` | 挥斩「翠湖一剑」3D 剑气（护体斗气下继承三色并强化 `1.18×`）；`Q` 手动拔/收剑 |
| 右键拖拽 / `H` | 自由微调视角 / 隐藏或显示界面 |

演示用的功能（正式界面已收起）：启动时加 `-- --demo-controls`，底部出现按键说明，可用 `B` 演武、`U` 运功、`V` 换斗气、`C` 四季、`T` 天气、`L` 昼暮、`F` 景深、`1`–`5` 机位。战斗里的 `V`、`N`、`C`、`T`、`L`、`F` 和对应按钮也只在演示模式出现。

### 2. 战斗模式（《逸剑风云决》风格棋盘回合制演武）

| 按键 / 交互 | 功能说明 |
| :--- | :--- |
| **左键点击雾蓝格** | 沿 A* 路径疾步走位（BFS 菱形自动挖空占格，支持**同回合先移后打**） |
| **`1`–`6` 或点击倾斜招式卡** | 选中武学预览金黄射程与朱红 AOE（悬停招式卡弹出带 **`5×5` 红格迷你 AOE 图**的深墨详情卡；悬停木桩时右下角弹出敌方镜像状态与 **`侧击 +15%` / `背击 +30%`** 预估伤害） |
| `1` 普攻 · 青锋直刺 | 单体回气，**严格保持 ~37° 战棋俯视**不切镜、利落闪白顿帧 |
| `2` 二式 · 游龙穿云 | 直线 3 格穿透，**骤切 ~10° 低平视浅景深** + 泼墨大字 + 龙焰贯通剑气 |
| `3` 三式 · 翠湖横扫 | 前方 `3×2` 扇面，低平视 + 双层 `4.8m` 翠玉月牙狂浪 **2 段连斩** |
| `4` 绝式 · 翠湖剑阵 | 射程 3 格 `3×3` 九宫格，**`3.33s` 四幕电影演出**（前摇慢放举剑穹顶 → 压暗 7 道通天剑柱 + 34 道剑雷 → `7m` 绯红水平光盘 **3 段连爆伤害守恒** → 丝滑抬镜） |
| `5` 轻功 · 踏雪无痕 | 4 格内残影瞬跃绕背并获「轻身 移+2」，**不结束本回合行动** |
| `6` 心法 · 运功聚气 | 低平视 **`8.6m` 通天旋转炽焰光柱** + 风暴环 + 回血回气 + `+25%` 增伤护体（可按 `V` 切三色） |
| `Z` / `R` / `X` / `右键` | `Z` 调息回血气结束回合 / `R` 重开木桩 / `X` 撤离回探索 / `右键` 或 `Esc` 取消选招 |
| `WASD`（或右键拖） / `滚轮`（触控板两指上下滑） / `Q` `E`（触控板两指开合） / `空格` | 战斗中平移镜头 / 上下转（23° 到 58°） / 拉近拉远 / 复位 |
| `Tab`、头像旁「查看」、点棋盘上的人 | 打开敌我查看页，战斗停住；`↑` `↓` 换人，`Tab` 或 `Esc` 关上 |
| 右上菱形钮 | 切换 **`手动↔自动`**、**`一倍↔二倍` 速度** |

---

## 三、开发进度与里程碑总览

```mermaid
flowchart LR
    V1["v1–v3<br/>双引擎原型<br/>Blender 12 GLB + 路线C法线侠客"] --> V4["v4<br/>Godot 锁定主力<br/>分层 3D 碰撞 + 平面倒影水体"]
    V4 --> V5["v5 / v5.1<br/>60帧多动作 FSM<br/>前倾疾跑 / 慢品茶 / 3D 剑气"]
    V5 --> V6["v6<br/>默认微风 × 四季 × 天气<br/>室内防雪防湿 / 53 植被风动"]
    V6 --> V7["v7<br/>运功聚气精灵<br/>五层 Layer1 动态 3D 斗气"]
    V7 --> V8["v8 / v8.1 (当前最新)<br/>12×7 棋盘回合制演武<br/>俯视↔平视切镜 & 3.33s 四幕绝式"]
```

| 阶段 | 核心交付内容 | 归档状态（Git Tag / Commit） | 详细报告 |
| :--- | :--- | :--- | :--- |
| **v1–v3** | Godot 4.7 & Three.js 双引擎原型、Blender 5.3 拆件 12 个无压缩 GLB、路线 C 白衣侠客精灵与 OpenGL 切线法线受光 | `v3-cuihu-hd2d` (`cca6dcc`) | [v3 Godot](files/2026-12-16-godot-cuihu-v3-char-normal.md) / [v3 Three.js](files/2026-12-16-threejs-cuihu-v3-char-normal.md) |
| **v4** | 锁定 Godot 4.7 主力；打通木平台西侧入口与三层 `StaticBody3D`/`CharacterBody3D` 零穿模碰撞；Y=0 正交平面镜像反射 + Reverse-Z 商业级翠湖水体 | `v4-cuihu-godot-nav-water` (`090dd0e`) | [碰撞](files/2026-12-17-godot-cuihu-v4-nav-collision.md) / [水体](files/2026-12-17-godot-cuihu-v4-water-overhaul.md) |
| **v5 / v5.1** | 侠客动作 FSM（疾跑/拔收剑/「翠湖一剑」3D 剑气/茶凳悠闲慢品茶+茶烟），精修前倾轻功疾跑与头身比锁缩放 | 随 v6 归档 (`2481ae3`) | [v5 FSM](files/2026-12-19-godot-cuihu-v5-action-fsm.md) / [v5.1 精修](files/2026-12-19-godot-cuihu-v5-polish-run-tea.md) |
| **v6** | 运行时材质升级零改 `.glb`：53 植被面耦合微风、四季更迭（春夏秋冬覆雪）× 4 态天气 × 昼暮、茶楼室内防雪防湿、湖面雨滴涟漪与宫灯单摆 | `v6-cuihu-godot-actions-weather` (`2481ae3`) | [v6 氛围天气](files/2026-12-19-godot-cuihu-v6-wind-season-weather.md) |
| **v7** | 运功聚气精灵（`320×384` 无死特效）+ 五层 Layer 1 动态 3D 斗气（碧海青莲/紫霄玄功/纯阳金罡、震屏、气浪吹柳、强化剑气与湖面倒影同步） | `v7-cuihu-godot-qi-aura` (`b6f9f8d`) | [v7 运功斗气](files/2026-12-19-godot-cuihu-v7-qi-aura.md) |
| **v8 / v8.1** | 练功木人桩 4×4 精灵/法线 + 双古铜金菱形头像 + 6 枚招式图标；同源翠湖演武坪 `12×7` 棋盘回合制、ATB 同回合移+打、古风 HUD；**v8.1 重铸技能俯视→8.4° 平视浅景深切镜、前摇慢放、纯白闪白/顿帧/击退、泼墨飞白大字与 `3.33s` 四幕绝式** | `v8-cuihu-godot-battle-grid` | [v8 资产](files/2026-12-20-battle-v8-assets.md) / [v8 棋盘](files/2026-12-20-godot-cuihu-v8-battle-grid.md) / [v8.1 打击感](files/2026-12-20-godot-cuihu-v8-1-battle-impact.md) |

### 后续演进方向（Roadmap）
- [x] **v8 本地 Git 快照归档**（Tag：`v8-cuihu-godot-battle-grid`）
- [ ] **真实武侠敌人与队友协同**：引入带 AI 走位与独立招式的江湖剑客/山贼、双人或三人小队编组与合击
- [ ] **武侠音效与环境声景**：湖水蝉鸣/风雪雨声、剑啸/木桩击打/破空雷鸣与古筝琵琶战斗配乐
- [ ] **轻功踏水与更多交互**：湖面轻功踏波涟漪、茶楼 NPC 对话与任务面板

---

## 四、项目目录与核心代码地图

```text
2dhd/
├── README.md                      # 本说明文档
├── instructions.md                # 项目目标与视觉拆解规范
├── tasks.md                       # 待办与已完成任务看板（28/28）
├── memory/                        # 长期架构决策与工程红线索引（MEMORY.md + 10 条目）
├── files/                         # 各里程碑验收报告与 1280×720 Metal 实机截图
├── docs/hd2d-playbook/            # HD-2D 制作手册：像素规范、Blender 建模、角色精灵、镜头后期、技能演出（可复用到新项目）
├── tools/hd2d/                    # 通用脚本：pixel_unify、sprite_tool、Blender 建模库与 GLB 质检、Godot 相机/倒影/门禁模板
├── .claude/skills/hd2d-*/         # 对应的 6 个 Claude Code 技能
├── assets_build/                  # 美术源管线（Blender 拆分建模脚本、像素精灵清洗与法线推导）
│   ├── 01_teahouse/ ... 05_sprites/  # Blender 5.3 建筑/石桥/栈桥/植被套件与导出 GLB
│   ├── 08_char_actions_v5/        # 路线 C/1 侠客 60 帧动作清洗与 OpenGL 法线脚本
│   └── 09_battle_v8/              # v8 练功木人桩、菱形头像与 6 枚招式图标清洗脚本
└── demos/
    ├── threejs-cuihu/             # Three.js (WebGL) v3 对比原型（冻结基线）
    └── godot-cuihu/               # Godot 4.7 Forward+ 主力工程（v8.1 最新）
        ├── project.godot
        ├── assets/                # 导入的无压缩 GLB 与 Nearest/无损 PNG 贴图
        ├── scenes/                # 主场景
        ├── scripts/               # 16 个核心模块脚本（详见下表）
        └── shaders/               # 15 个定制像素/水体/四季/斗气/战棋着色器
```

### Godot 4.7 核心模块分工（`demos/godot-cuihu/scripts/`）

| 分层 | 脚本 | 职责 |
| :--- | :--- | :--- |
| **场景与水体** | `main.gd`、`architecture_builder.gd`、`environment_builder.gd`、`glb_loader.gd`、`texture_loader.gd`、`water_system.gd` | 模块化 GLB 装配、Nearest 像素 PBR 升级、Y=0 正交平面倒影（Layer 1 水上实景 / Layer 2 水面湖床粒子分层）与探索/战斗双态切换 |
| **物理与角色** | `collision_builder.gd`、`player_controller.gd`、`sword_vfx.gd`、`qi_aura_vfx.gd`、`hud.gd` | 分层 `StaticBody3D` 碰撞、60 帧侠客动作 FSM、茶凳慢品茶、「翠湖一剑」与五层动态 3D 斗气 |
| **四季与天气** | `atmosphere_system.gd` | 默认微风、四季 × 天气 × 昼暮正交调度、室内防雪防湿与电影聚光压暗 |
| **演武战斗（v8/v8.1）** | `battle_stage.gd`、`battle_grid.gd`、`battle_unit.gd`、`battle_manager.gd`、`battle_cinematic_vfx.gd`、`battle_hud.gd` | 共享底座翠湖演武坪、15×11 内缩地格、ATB 回合与 6 槽武学、俯视↔低平视切镜、抗泛白电影 VFX 与 1:1 古风战棋 HUD |

---

## 五、自动化回归门禁（207 / 207）

修改 `demos/godot-cuihu/` 下任意脚本或着色器后，可一键运行全部 5 套无头回归门禁确认零回归：

```bash
GODOT=/opt/homebrew/bin/godot
PROJ=/Users/kaihe/projects/2dhd/demos/godot-cuihu

$GODOT --headless --path "$PROJ" --import
$GODOT --headless --path "$PROJ" -- --verify-collision   # 34/34 全场景连通与零穿模碰撞
$GODOT --headless --path "$PROJ" -- --verify-actions     # 39/39 疾跑/拔收剑/连招/慢品茶/安全起身
$GODOT --headless --path "$PROJ" -- --verify-atmosphere  # 36/36 微风/四季/天气/防雪遮罩/Layer2 粒子
$GODOT --headless --path "$PROJ" -- --verify-qi-aura     # 37/37 五层斗气/三色切功法/1.18x 强化剑气
$GODOT --headless --path "$PROJ" -- --verify-battle      # 61/61 棋盘/ATB/6招/平视切镜/3.33s 绝式伤害守恒
```

> **开发避坑速查**：在 macOS 上，`--headless` 模式无 GPU 帧缓冲仅用于 `--import` 与逻辑门禁；视觉截屏验收请使用 `--windowed --resolution 1280x720`（Metal Forward+）。更多跨会话工程契约见 [`memory/MEMORY.md`](memory/MEMORY.md)。

---

## 六、精选实机视觉预览

| 探索昼景与平面倒影（v4） | 冬夜飞雪与紫霄斗气（v7） |
| :---: | :---: |
| ![翠湖水体与倒影](files/godot-cuihu-v4-water-day.png) | ![冬雪运功斗气](files/godot-cuihu-v7-qi-snow-purple.png) |
| **翠湖演武坪 12×7 战棋走位（v8）** | **心法平视通天光柱（v8.1）** |
| ![演武棋盘走位](files/godot-cuihu-v8-battle-move.png) | ![心法通天光柱](files/godot-cuihu-v8-cinematic-qi-pillar.png) |
| **绝式前摇慢放平视切镜（v8.1）** | **绝式「翠湖剑阵」四幕高潮连爆（v8.1）** |
| ![绝式前摇慢放](files/godot-cuihu-v8-cinematic-windup.png) | ![绝式高潮连爆](files/godot-cuihu-v8-cinematic-ult-peak.png) |
