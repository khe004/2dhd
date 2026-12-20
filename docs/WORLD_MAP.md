# 《翠湖小筑》大地图拓扑、分阶段落地路线与场景契约（WORLD_MAP）

> **文档定位**：定义《翠湖小筑》全作大地图连通架构、Phase 1→Phase 4 分阶段落地路线，并重点给出 **Phase 2 第二张地图（直接对接 `#5` 场景切换与 `#3` 首个真实敌人遭遇点）的 3D 坐标/出口/资产复用契约**、各区域 HD-2D 视觉与声景卡片（对接 `#4` 音频），以及 Godot 友好的数据 Schema 草案（纯设计文档，不改代码）。

---

## 1. 全作大地图拓扑（5 大板块 · 14 核心节点）

### 1.1 区域连通拓扑图

```mermaid
flowchart LR
    subgraph R1["板块一：翠湖清境（新手起手）"]
        M01["M01 翠湖小筑\n(Phase 1 已有实机)"]
        M02["M02 翠湖西岸·青竹官道\n(Phase 2 首推新图 · #3/#5)"]
        M03["M03 柳渡集·太湖古渡\n(Phase 2B 水路商集)"]
    end

    subgraph R2["板块二：太湖苇荡（第一卷）"]
        M04["M04 芦花烟荡"]
        M05["M05 赤蛟水寨"]
        M06["M06 寒山古寺外苑"]
    end

    subgraph R3["板块三：江南三宗（第二卷·正道）"]
        M07["M07 云栖竹谷\n(青莲剑宗)"]
        M08["M08 紫霄孤峰\n(紫霄道宫)"]
        M09["M09 镇江赤阳坊\n(纯阳武馆)"]
    end

    subgraph R4["板块四：暗线旧址（第二卷·谜影）"]
        M10["M10 听松废窑\n(墨影阁旧址)"]
        M11["M11 沉船暗湾\n(旧案铁证)"]
    end

    subgraph R5["板块五：金陵烟雨（第三卷·终局）"]
        M12["M12 秦淮画舫街"]
        M13["M13 听雨司署\n(玄衣司)"]
        M14["M14 终局决战地\n(钟山雪台 / 翠湖雪夜)"]
    end

    M01 <== "石拱桥西陆路（主出口）" ==> M02
    M01 <== "栈桥木舟水路（Phase 2B）" ==> M03
    M02 <==> M03
    M02 <==> M06
    M03 <== "水路渡船" ==> M04
    M04 <==> M05
    M04 -. "隐藏暗潮" .-> M11
    M06 <==> M07
    M06 <==> M10
    M07 <==> M08
    M03 <==> M09
    M08 <==> M09
    M10 -. "密道图纸" .-> M11
    M09 <== "漕运官船" ==> M12
    M12 <==> M13
    M13 --> M14
    M14 -. "结局C回环" .-> M01
```

### 1.2 全作 14 节点规划总览

| 编号 | 节点名称 | 所属板块 | 落地阶段 | 场景类型 | 核心玩法功能 |
| :- | :--- | :--- | :- | :--- | :--- |
| `M01` | **翠湖小筑** | 翠湖清境 | **Phase 1（已实装）** | 安全据点 + 演武坪 | 探索出生点、茶楼饮茶/NPC 对话（`#5`）、木桩演武、四季奇遇枢纽 |
| `M02` | **翠湖西岸·青竹官道** | 翠湖清境 | **Phase 2（首推新图）** | 野外官道 + 首战遭遇 | 衔接石拱桥西岸、`#5` 首张切换地图、`#3` 首个真实敌人「魏三」首战 |
| `M03` | **柳渡集·太湖古渡** | 翠湖清境 | Phase 2B / 3 | 水乡城镇 | 乘木舟直达；客栈、铁匠铺、药铺、商船沉没案现场、初遇苏晚晴/陆燃 |
| `M04` | **芦花烟荡** | 太湖苇荡 | Phase 3 | 迷雾迷宫 | 水上木栈道、轻功踏水探索、水匪巡逻潜行或接战 |
| `M05` | **赤蛟水寨** | 太湖苇荡 | Phase 3 | 敌方据点 | 第一卷终局战，迎战赤蛟帮主屠万海，获取玄衣司密函 |
| `M06` | **寒山古寺外苑** | 太湖苇荡 | Phase 3 | 古刹遗址 | 听钟解谜、寻访旧案见证老僧、打通通往青莲/废窑的陆路 |
| `M07` | **云栖竹谷** | 江南三宗 | Phase 3 | 门派山门 | 青莲剑宗主地；进修《碧海青莲》高阶、苏晚晴支线 |
| `M08` | **紫霄孤峰** | 江南三宗 | Phase 3 | 山岳道观 | 紫霄道宫主地；进修《紫霄玄功》高阶、门派论剑调停 |
| `M09` | **镇江赤阳坊** | 江南三宗 | Phase 3 | 码头武馆 | 纯阳武馆与镖行；进修《纯阳金罡》高阶、护镖支线与赴金陵水路 |
| `M10` | **听松废窑** | 暗线旧址 | Phase 3 | 机关迷宫 | 墨影阁废弃工坊；机关木人战、招揽墨离、获沉船暗湾海图 |
| `M11` | **沉船暗湾** | 暗线旧址 | Phase 3 | 秘境遗迹 | 十年前漕船沉没点；夺回残缺《青莲舆图册》，揭晓沈清河线索 |
| `M12` | **秦淮画舫街** | 金陵烟雨 | Phase 4 | 繁华主城 | 第三卷集结地、暗市情报、多势力最终合纵与结局分支前置 |
| `M13` | **听雨司署** | 金陵烟雨 | Phase 4 | 敌方大营 | 潜入或强攻玄衣司地牢，营救知情人、取回最后页证词 |
| `M14` | **钟山雪台 / 翠湖雪夜** | 金陵烟雨 / 回环 | Phase 4 | 终局 Boss 战 | 依玩家路线与声望触发三条终局对决与结局动画 |

---

## 2. 分阶段落地路线（Phase 1 → Phase 4）

| 阶段 | 对应看板任务 | 场景范围 | 核心交付里程碑 |
| :--- | :--- | :--- | :--- |
| **Phase 1（当前基线 v8.1）** | 已完成 | `M01` 翠湖小筑 + 同源翠湖演武坪（12×7） | 13 个 GLB 资产、60 帧白衣侠客、四季天气昼暮、三内功斗气、木桩战棋 207/207 门禁全绿。 |
| **Phase 2（垂直切片扩展）** | `#1` `#2` `#3` `#4` `#5` | `M01` 翠湖小筑 ↔ **`M02` 翠湖西岸·青竹官道**（预留 `M03` 乘舟入口） | ① `#5` 在茶楼加入温半山 NPC 对话与任务面板，打通石拱桥西出口切图至 `M02`；② `#3` 在 `M02` 落地首个真实敌人小队（魏三 + 刀手 + 枪兵）、行动顺序条与半透明地格；③ `#4` 落地翠湖/官道环境声与战斗配乐。 |
| **Phase 3（第一/二卷内容化）** | 后续排期 | `M03` 柳渡集 → `M04`–`M11` | 实装乘舟渡湖、队友编队（3 人同场战棋）、城镇交易锻造、三宗声望与高阶武学树。 |
| **Phase 4（终局收官）** | 后续排期 | `M12`–`M14` 金陵烟雨与三结局 | 完成多分支剧情收束、终局多阶段 Boss 战、结局图鉴与全流程存档。 |

---

## 3. Phase 2 重点场景契约：衔接 `M01` 与 `M02`（直接对接 `#5` 与 `#3`）

### 3.1 从 `M01 翠湖小筑` 切出的双物理出口契约

现有实机（`architecture_builder.gd`、`collision_builder.gd`、`player_controller.gd`）天然具备一陆一水两处出口，无需推倒重做既有地形：

| 出口名称 | 落地优先级 | 现存 `M01` 锚点坐标 | 触发方式与转场 | 目的地 |
| :--- | :- | :--- | :--- | :--- |
| **石拱桥西官道出口**<br>`portal_m01_west_road` | **Phase 2 必做（`#5`）** | 跨越 `stone_arch_bridge.glb` `(-3.2, 0.0, 1.6)`，沿左岸青石道西行至原封堵墙 `BankWestCap` `(-11.39, 0.65, 1.65) ~ (-12.16, 0.65, 5.19)` | 移除或外扩原 `BankWestCap` 后 `0.8m` 放置 `Area3D`（或靠近显示 `[E] 前往青竹官道`）；复用现有 `0.40s` 上下墨幕转场。 | **`M02` 翠湖西岸·青竹官道**（东端出生点） |
| **栈桥木舟渡口**<br>`portal_m01_south_boat` | Phase 2B（先做交互提示） | 临水栈桥 `pier_edge` `(5.42, 0.72, 4.95)` 旁系泊 `wooden_boat.glb` `(3.45, 0.05, 4.15)` | 靠近栈桥西缘按 `E` 显示 `[E] 登舟赴柳渡集`；Phase 2 未开放 `M03` 前弹窗提示「湖雾未散，先往石拱桥西查看动静」。 | `M03` 柳渡集·太湖古渡（南码头） |

> **门禁兼容提示（供 `#5` 开发者注意）**：现有 `--verify-collision` 会校验 `M01` 既定路径与 `BankWestCap` 防跌落边界，建议采用「保留外侧防跌落碰撞体 + 在墙内侧 `0.6m` 挂交互/传送 `Area3D`」方案，可确保原 34 项碰撞门禁 100% 零破坏！

### 3.2 `M02 翠湖西岸·青竹官道` 详细 3D 场景契约

- **场景定位**：一条紧贴翠湖西北水岸、背靠苍翠竹崖的青石板驿道。视感与 `M01` 一脉相承，让玩家跨过石拱桥后自然踏入危机四伏的江湖官道，并在中段迎来**全作第一场真实敌人战棋战斗（`#3`）**。
- **空间尺寸与高度基准**：
  - 有效可行走走廊：`X ∈ [-16.5, +16.5]`（长 33m），路面宽 `Z ∈ [-0.8, +4.2]`（宽 5m），路面统一 `Y = 0.65`（严格对齐 `M01` 左岸地面高度，保持像素视距一致）。
  - 视景扩展范围：`X ∈ [-24, +24]`，`Z ∈ [-14, +14]`；北侧 `Z < -1.2` 为阶梯岩崖与密竹林；南侧 `Z > 4.5` 为浅滩芦苇与复用 `CuihuWater`（`Y = 0.0`），完整继承 v4 平面倒影与 v6 四季风动/雨雪/昼暮系统。

```mermaid
flowchart LR
    W["西端路障\nX=-16.5\n(通柳渡集·Phase 3)"] --- S1["西侧竹亭残碑\nX=-10.0, Z=0.4\n(奇遇/拾取点)"]
    S1 --- C["中段宽阔官道广场\nX in -4.5..+4.5, Z in -1.2..+4.2\n翻倒茶车 + 货郎老周 + #3 魏三小队"]
    C --- S2["溪涧小木栏弯道\nX=+8.5, Z=1.8\n(视线转折 · 掩映远眺)"]
    S2 --- E["东端入口/返回点\nX=+15.8, Z=1.8\n(回 M01 翠湖小筑)"]
```

- **关键坐标点位契约**：

| 点位 ID | 3D 坐标 `(X, Y, Z)` | 朝向 | 用途说明 |
| :--- | :--- | :--- | :--- |
| `spawn_from_m01` | `(14.50, 0.65, 1.80)` | 西 `(-1, 0)` | 从 `M01` 石拱桥西来时的玩家出生点 |
| `portal_to_m01` | `(16.20, 0.65, 1.80)` | 东 `(+1, 0)` | 返回翠湖小筑的传送区（尺寸 `1.4 × 2.0 × 3.8m`） |
| `npc_merchant_zhou` | `(-2.80, 0.65, 0.35)` | 东 `(+1, 0)` | 遇险茶商货郎**老周**站位（躲在倾倒茶箱后，战前求救、战后交任务道具） |
| `encounter_chijiao_lead` | `(0.60, 0.65, 1.90)` | 西/东可变 | **`#3` 首个真实敌人「铁臂猿」魏三**巡逻/对峙中心点；触发半径 `3.6m` |
| `encounter_chijiao_adds` | `(1.65, 0.65, 0.70)` / `(1.85, 0.65, 3.10)` | 西 `(-1, 0)` | 随行赤蛟刀手、赤蛟枪兵护卫站位 |
| `battle_arena_m02` | 原地切入 `BattleStage`（同源 12×7 青石官道战棋） | — | 战斗复用 `BattleStage` 12×7 逻辑（`CELL_SIZE=1.10`, `GRID_Y=0.72`），可复用现有演武坪或替换背景为竹林官道版 |
| `prop_tea_cart_wreck` | `(-1.60, 0.65, 0.90)` | — | 翻倒的茶箱与木桶堆（提供地形掩体视觉，并形成天然对话演出构图） |
| `portal_to_m03_locked` | `(-16.20, 0.65, 1.50)` | 西 `(-1, 0)` | 通往柳渡集方向；Phase 2 暂放倒伏木栏，交互提示「前路水匪封道，待整备后再行」 |

- **既有 3D GLB 资产高复用清单（13 个中直接复用 9 个）**：

| 复用资产（`demos/godot-cuihu/assets/models/`） | 在 `M02` 中的摆放用途 | 需新增轻量资产（仅 2 项可选） |
| :--- | :--- | :--- |
| `bamboo_cluster.glb` | 北侧崖坡与官道转角密竹背景（自动继承 v6 耦合风摆） | 1. **古道石碑 / 路标**（可选，用简单像素贴图低模，刻「翠湖三里 · 柳渡七里」） |
| `cliff_kit.glb` | 北侧天然山崖挡墙与碰撞边界 | 2. **破损独轮茶车**（可选，若工期紧可先用 `prop_crate.glb` + `prop_barrel.glb` 倾斜堆叠替代） |
| `shore_rock_kit.glb` / `shrub_kit.glb` | 南侧临湖岸石与路旁灌木（继承四季变色） | — |
| `willow_left.glb` / `willow_right.glb` | 东端与中段临水点景垂柳（保持与 `M01` 剪影连贯） | — |
| `prop_fence_seg.glb` | 官道南缘防落水护栏与西端临时路障 | — |
| `prop_crate.glb` / `prop_barrel.glb` | 老周被劫的茶箱与酒桶散落堆 | — |

---

## 4. 各区域 HD-2D 视觉色板、默认四季与声景卡片（对接 `#4` 音频系统）

> 以下声景设计直接作为 [`docs/PROGRESS.md`](PROGRESS.md) `#4`（音效与配乐）的音轨分类清单；音频资源需注明 CC0 / 商业授权来源并归档于 `demos/godot-cuihu/assets/audio/`。

| 板块 / 核心区域 | 低饱和 HD-2D 主色板（Hex） | 默认四季 / 天气 / 昼暮（`AtmosphereSystem`） | BGM 音乐配器与情绪（`#4`） | 环境声景 Ambient Layers（`#4`） | 标志性交互 / 战斗 SFX |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **翠湖小筑（`M01`）** | 翠碧 `#4F7B73` · 暖木 `#8B6748` · 黛瓦 `#3C464E` · 灯暖 `#D89A56` | `SUMMER` / `CLEAR` / 白昼（支持四时动态切换） | 古琴独奏 + 轻箫（72 BPM，舒缓淡泊、江南丝竹留白） | 瀑布远噪 + 湖水轻拍栈桥 + 夏蝉（冬转风雪声、雨转打叶与水面滴答） | 青石/木板脚步声、木舟吱呀、瓷杯落桌与轻啜、木桩击打声 |
| **翠湖西岸·青竹官道（`M02`）** | 苍竹 `#486858` · 湿石 `#666E6C` · 泥褐 `#7A6A58` · 绛旗 `#7D3B38` | `SUMMER` / `MISTY` / 白昼（第一章接敌微阴） | 竹笛 + 琵琶轮指轻拨（88 BPM，山雨欲来、悬疑微紧） | 密集竹叶风沙声 + 远湖水声 + 偶发鸦啼 | 拔剑清鸣、铁刀互磕、护臂格挡闷响、踢翻木箱声 |
| **柳渡集·太湖古渡（`M03`）** | 粉墙 `#D2CEC4` · 青石 `#5D656A` · 船木 `#6D523D` · 灯笼 `#B94E3A` | `SPRING` 或 `SUMMER` / `CLEAR` / 傍晚 | 琵琶 + 二胡 + 扬琴（96 BPM，市井烟火与水乡活气） | 码头桨橹声 + 集市低语人声 + 炉火打铁声 | 登舟踏板声、铜钱交易声、酒肆吆喝 |
| **芦花烟荡 / 赤蛟水寨（`M04`/`M05`）** | 芦灰 `#8F9184` · 暗水 `#2F4548` · 铁青 `#4A5961` · 篝火 `#C86D38` | `AUTUMN` / `MISTY` 或 `PRECIP` / 暮色 | 大鼓 + 唢呐低吟 + 急促琵琶（116 BPM，肃杀压迫） | 苇丛急风 + 浪打木寨 + 篝火噼啪 | 轻功踏水涟漪、长枪破风、号角预警 |
| **江南三宗（`M07`/`M08`/`M09`）** | 青莲苍绿 `#5B8280` / 紫霄黛紫 `#65607E` / 纯阳赭金 `#A47B46` | 青莲（春雨）/ 紫霄（秋雾）/ 纯阳（夏晴） | 三宗主题变奏：洞箫古琴 / 编钟云锣 / 战鼓古筝 | 山涧松涛 / 孤峰寒风道钟 / 演武喝彩声 | 晨钟暮鼓、三色内功运功嗡鸣（冰清/雷鸣/炽焰） |
| **金陵烟雨城（`M12`–`M14`）** | 鸦青 `#323840` · 朱漆 `#96342D` · 烟雨灰 `#7B858C` · 金灯 `#D49B4E` | `WINTER` / `PRECIP`（飞雪）/ 暮色 | 古筝急奏 + 箫鼓交鸣 + 弦乐铺底（124 BPM，悲壮决绝） | 寒风雪落 + 城楼更鼓 + 画舫丝竹远音 | 绣春刀出鞘、剑阵天雷轰鸣、绝式三段爆破音效 |

---

## 5. Godot 友好的数据 Schema 草案（纯文档设计）

> 本节为后续 `#3` / `#5` 工程化落地提供**数据结构约定**（建议落地路径：`demos/godot-cuihu/data/world_regions.json` 与 `demos/godot-cuihu/data/encounter_tables.json`，或直接转为 Godot 4 `Resource` 子类 `RegionData` / `EncounterData`）。**本 PR 不创建任何脚本或工程文件。**

### 5.1 区域连通与场景元数据 Schema（`world_regions.json` 草案）

```json
{
  "schema_version": 1,
  "regions": [
    {
      "region_id": "M01_cuihu_pavilion",
      "display_name": "翠湖小筑",
      "chapter_unlock": 0,
      "scene_path": "res://scenes/regions/cuihu_pavilion.tscn",
      "is_safe_zone": true,
      "default_atmosphere": {
        "season": "SUMMER",
        "weather": "CLEAR",
        "is_dusk": false
      },
      "audio_profile": {
        "bgm_id": "bgm_cuihu_guqin",
        "ambient_id": "amb_lake_waterfall",
        "footstep_surfaces": ["cobble", "wood_deck", "stone_bridge"]
      },
      "spawns": {
        "default": { "pos": [0.8, 0.72, 1.4], "facing": [1, 0] },
        "from_M02_west_road": { "pos": [-10.6, 0.65, 2.8], "facing": [1, 0] },
        "from_M03_liudu_pier": { "pos": [5.35, 0.72, 4.35], "facing": [0, -1] }
      },
      "portals": [
        {
          "portal_id": "portal_m01_west_road",
          "target_region": "M02_west_bamboo_road",
          "target_spawn": "from_M01_cuihu",
          "trigger_pos": [-11.2, 0.65, 3.1],
          "trigger_radius": 1.35,
          "interact_prompt": "前往青竹官道",
          "require_flag": ""
        },
        {
          "portal_id": "portal_m01_south_boat",
          "target_region": "M03_liudu_ferry",
          "target_spawn": "from_M01_boat",
          "trigger_pos": [4.95, 0.72, 4.55],
          "trigger_radius": 1.25,
          "interact_prompt": "登舟赴柳渡集",
          "require_flag": "ch1_westroad_cleared"
        }
      ],
      "npcs": [
        {
          "npc_id": "wen_banshan",
          "pos": [4.20, 1.40, -2.05],
          "facing": [0, 1],
          "dialogue_root": "dlg_wen_default"
        }
      ]
    },
    {
      "region_id": "M02_west_bamboo_road",
      "display_name": "翠湖西岸·青竹官道",
      "chapter_unlock": 1,
      "scene_path": "res://scenes/regions/west_bamboo_road.tscn",
      "is_safe_zone": false,
      "default_atmosphere": {
        "season": "SUMMER",
        "weather": "MISTY",
        "is_dusk": false
      },
      "audio_profile": {
        "bgm_id": "bgm_bamboo_tension",
        "ambient_id": "amb_bamboo_wind",
        "footstep_surfaces": ["cobble", "dirt_path"]
      },
      "spawns": {
        "from_M01_cuihu": { "pos": [14.5, 0.65, 1.8], "facing": [-1, 0] }
      },
      "portals": [
        {
          "portal_id": "portal_m02_to_m01",
          "target_region": "M01_cuihu_pavilion",
          "target_spawn": "from_M02_west_road",
          "trigger_pos": [16.2, 0.65, 1.8],
          "trigger_radius": 1.4,
          "interact_prompt": "返回翠湖小筑",
          "require_flag": ""
        }
      ],
      "encounters": ["enc_ch1_weisan_ambush"]
    }
  ]
}
```

### 5.2 战棋遭遇表 Schema（`encounter_tables.json` 草案，直接对接 `BattleManager` 与 `#3`）

```json
{
  "schema_version": 1,
  "encounters": [
    {
      "encounter_id": "enc_ch1_weisan_ambush",
      "display_name": "青竹官道·赤蛟截茶",
      "region_id": "M02_west_bamboo_road",
      "battle_stage_preset": "cuihu_courtyard_12x7",
      "bgm_battle_id": "bgm_battle_chijiao_pipa",
      "can_retreat": false,
      "victory_flag": "ch1_weisan_defeated",
      "hero_start_cell": [2, 3],
      "hero_start_facing": [1, 0],
      "enemies": [
        {
          "enemy_id": "chijiao_weisan",
          "name": "铁臂猿·魏三",
          "subtitle": "赤蛟外堂百户",
          "cell": [8, 3],
          "facing": [-1, 0],
          "ai_profile": "bruiser_flanker",
          "stats": { "hp": 860, "qi": 180, "atk": 122, "def": 54, "spd": 116, "move": 4, "init_atb": 520 },
          "skills": ["iron_arm_cleave", "ape_leap_slam", "iron_guard_stance"]
        },
        {
          "enemy_id": "chijiao_blade_01",
          "name": "赤蛟水匪刀手",
          "subtitle": "赤蛟帮众",
          "cell": [7, 1],
          "facing": [-1, 0],
          "ai_profile": "aggressive_melee",
          "stats": { "hp": 520, "qi": 100, "atk": 96, "def": 34, "spd": 108, "move": 4, "init_atb": 440 },
          "skills": ["bandit_slash", "bandit_sweep"]
        },
        {
          "enemy_id": "chijiao_spear_01",
          "name": "赤蛟长枪哨兵",
          "subtitle": "赤蛟帮众",
          "cell": [9, 5],
          "facing": [-1, 0],
          "ai_profile": "ranged_poker",
          "stats": { "hp": 480, "qi": 100, "atk": 102, "def": 30, "spd": 124, "move": 3, "init_atb": 600 },
          "skills": ["spear_thrust_2", "spear_pin"]
        }
      ],
      "rewards": {
        "silver": 180,
        "items": ["chijiao_secret_letter", "cuihu_healing_tea_x2"],
        "reputation_delta": { "cuihu_inn": 10, "chijiao_gang": -25 }
      }
    }
  ]
}
```

> **坐标系与 `BattleStage` 兼容性说明**：上述 `hero_start_cell` 与 `enemies[].cell` 严格落在现有 `12×7` 棋盘（`X ∈ [0, 11]`, `Y ∈ [0, 6]`）合法范围内，`init_atb`、`stats` 与现有 `BattleUnit` 字段一一对应；魏三与小队完整技能参数与 AI 决策树见 [`docs/STORY_OUTLINE.md`](STORY_OUTLINE.md) 第 4 节；配套 `WorldRouter` Autoload 与 `--verify-dialogue-world` 门禁规划见 [`docs/SYSTEMS_PLAN.md`](SYSTEMS_PLAN.md) 第 5 节。
