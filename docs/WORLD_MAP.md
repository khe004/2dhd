# 江湖武侠 HD-2D 企划：中华古典大地图、分阶段路线与场景契约（WORLD_MAP）

> **文档定位**：定义本企划 7 大地理板块、5 座公共枢纽城、12 门派山门与公共野外节点的大地图连通架构，并将工程落地拆细为 **Phase 1（原型）→ Phase 2（通用垂直切片）→ Phase 3A（1 城 + 1 门派最小闭环）→ Phase 3B（复制至 4 派）→ Phase 4（12 派全开放）**。同步给出 7 板块低饱和声景卡片（供 `#4` 参考）与通用 Godot JSON Schema 草案（纯设计文档，不改代码）。

---

## 1. 全作大地图拓扑（7 板块 · 24 核心节点）

```mermaid
flowchart TB
    subgraph ZY["一、中原腹地（枢纽 · 嵩山）"]
        C_LY["洛阳城（Phase 3A 首座枢纽城）\n武馆 / 书院 / 镖局 / 六扇门 / 暗市"]
        S_SL["少林派 · 嵩山少室（Phase 3B）"]
        S_GB["丐帮总舵 · 中原聚义坪（Phase 4）"]
        W_HF["黑风官道 · 押镖与悬赏险道"]
    end

    subgraph GZ["二、关中秦川（华山 · 终南）"]
        C_CA["长安坊（西京枢纽 · Phase 4）"]
        S_HS["华山派 · 华山青柯坪/云台峰（Phase 3B）"]
        S_QZ["全真教 · 终南山重阳宫（Phase 4）"]
    end

    subgraph JX["三、荆襄江汉（武当 · 汉水）"]
        C_XY["襄阳渡（水陆要冲 · Phase 3B）"]
        S_WD["武当派 · 武当山玉虚宫（Phase 3A 首个标杆门派）"]
        W_HS["汉水古渡 · 江湖渡口"]
    end

    subgraph JN["四、江南水乡（姑苏 · 剑府）"]
        C_GS["姑苏城（江南枢纽 · Phase 4）"]
        S_ZJ["铸剑山庄 · 会稽剑庐（Phase 4）"]
        W_SH["江南水乡驿站原型\n(demos/godot-cuihu 技术原型)"]
    end

    subgraph BS["五、巴蜀天府（峨眉 · 唐门）"]
        C_CD["成都府（西南枢纽 · Phase 3B）"]
        S_EM["峨眉派 · 峨眉金顶（Phase 4）"]
        S_TM["唐门 · 蜀中唐家堡（Phase 3B）"]
    end

    subgraph MJ["六、南岭苗疆（百草 · 万蛊）"]
        S_YW["药王谷 · 南岭百草谷（Phase 4）"]
        S_WDU["五毒教 · 苗疆万蛊寨（Phase 4）"]
        W_ZW["十万瘴林 · 险境采药"]
    end

    subgraph XYU["七、西域雪原（大雪山 · 丝路）"]
        W_SL["玉门沙驿 · 边塞客栈（Phase 4）"]
        S_CR["赤刃宗 · 西域大雪山（Phase 4）"]
    end

    S_XYG["玄鸦阁 · 各城暗桩\n(经洛阳/长安/成都暗市接入 · Phase 4)"]

    C_LY <==> S_SL
    C_LY <==> S_GB
    C_LY <==> W_HF
    W_HF <==> C_CA
    C_CA <==> S_HS
    C_CA <==> S_QZ
    C_CA <== "丝路官道" ==> W_SL
    W_SL <==> S_CR

    C_LY <==> C_XY
    C_XY <==> S_WD
    C_XY <==> W_HS
    W_HS <== "水路快船" ==> C_GS
    C_GS <==> S_ZJ
    C_GS <==> W_SH

    C_XY <==> C_CD
    C_CD <==> S_EM
    C_CD <==> S_TM
    C_CD <==> W_ZW
    W_ZW <==> S_YW
    W_ZW <==> S_WDU

    C_LY -. "夜半暗桩" .-> S_XYG
    C_CA -. "夜半暗桩" .-> S_XYG
    C_CD -. "夜半暗桩" .-> S_XYG
```

---

### 1.1 能走的大地图（看板 #67）

- 区域 `W00_world_map`：缩小的山川，人还是平常大小。全图 360×220 米，走 20 米过一天，季节跟日历走。
- 布局只写在 `data/world_map.json`（地点、路、河、山、行人、山贼）。改完跑 `assets_build/67_world_map/bake_world_map.py`，地形、道路和 `M` 键底图一起重出，图上和脚下一一对应。
- 眼下铺了洛阳、黑风官道、翠湖、襄阳渡和武当（`built` 是铺了地面的范围，`cuts` 是铺了地但不让走的地方，`narrows` 是窄道）。小镇摆在 `world_map_towns.gd`；过江的渡船见 `world_map_ferry.gd`，两岸落脚点写在 `ferry`。接一处新地方：把它的路改成 `open`，扩 `built`，在 `world_regions.json` 给 `W00_world_map` 加出生点和传送点，再把小图的大门指过来，并把地点加进 `MapPage.OPEN`。
- 小房子和树用 `MiniModels` 摆：模型缩到三成，贴图同样收小，像素和人一样粗。路的南边 3 米内不种高树，免得挡人。
- 山贼、野狼写在 `bands`：`notice` 米内看见主角就追，走着会被追上，跑得掉；打赢以后 `back_days` 天不在。

## 2. 分阶段落地路线（严控产能：先做深 1 城 + 1 门派，再横向复制）

| 阶段 | 工程定位 | 场景范围 | 验收与产能控制重点 |
| :--- | :--- | :--- | :--- |
| **Phase 1（已完成）** | 渲染、像素、镜头与战棋技术原型 | `demos/godot-cuihu/`（水乡驿站原型 + 12×7 演武场） | 已合入 `#1` 像素密度规范（`0.0175 m/px`）与 `#2` 探索跟随镜头，7 套门禁 **264/264** 全绿。 |
| **Phase 2（当前垂直切片）** | 通用核心能力验证场 | 沿用现有水乡原型 `T01` + 新增 1 张通用野外官道测试图 `T02`（黑风官道原型） | 落地战斗近景相机（`#6`）、首个通用敌方 AI + 行动顺序条 + 半透明地格（`#3`）、基础音频系统（`#4`）、通用对话/任务面板与双图切图（`#5`）。系统代码全程数据驱动，不绑定单一地图。 |
| **Phase 3A（最小门派闭环）** | **1 座枢纽城 + 1 个标杆门派** | `C01` **洛阳城**（武馆/书院/布告栏/客栈） + `S05` **武当派**（高度复用现有飞瀑、云雾、松林、青石阶与长剑主角资产） + `W01` 黑风官道 | **专注验证单门派完整循环是否好玩**：自由出身（复用单套主角动作表）→ 武馆打底 → 拜入武当 → 3 类差异日常 + 门规 → 声望 20%→100% → 《真武大典》昌盛/衰落双结局 → 出师/叛师。验证通过后再进入 Phase 3B。 |
| **Phase 3B（横向复制 3 派）** | 复制已验证闭环至高差异门派 | 依次扩展 **少林派（嵩山）**、**华山派（青柯坪/云台峰）**、**唐门（唐家堡）** 及配套节点（襄阳渡/成都府） | 复用 Phase 3A 的通用门派框架，仅增量产出各派地标套件、代表 NPC 精灵与差异化日常/剧情脚本；视产能排入第二套性别动作精灵表。 |
| **Phase 4（12 派全开放）** | 7 板块全开放江湖 | 补齐姑苏、长安及剩余 8 派（峨眉、丐帮、全真、铸剑山庄、药王谷、五毒教、赤刃宗、玄鸦阁） | 开放全图水陆驿站快传、多周目继承与可选江湖大势挂接。 |

---

## 3. Phase 2 通用双图切片契约（供 `#5` 切图与 `#3` 遭遇参考）

> **实机核准声明**：下文所列 `T02` 官道尺寸与锚点坐标均为**首版参考坐标**，`#5` 实施切图时以 `--verify-collision` 与 `--verify-camera` 实机验证结果为准。

### 3.1 原型场景 `T01` 与野外官道 `T02` 的零冲突挂接方案

- **陆路出口**：沿 `T01` 现有 `stone_arch_bridge.glb` `(-3.2, 0.0, 1.6)` 向西行至左岸青石道尽头，**保留原 `BankWestCap` 外侧防跌落碰撞体**（确保现有 34 项 `--verify-collision` 零回归），在其内侧约 `0.6m` 处（参考坐标 `(-11.0, 0.65, 3.0)`）挂接通用 `PortalArea3D`，交互按 `E` 触发 `0.40s` 墨幕转场切入 `T02`。
- **水路出口预留**：临水栈桥 `pier_edge` `(5.42, 0.72, 4.95)` 旁的系泊木舟预留为通用 `WorldRouter` 水路快传点。

### 3.2 野外官道 `T02`（黑风官道原型）空间与资产复用

- **空间参考**：可行走走廊 `X ∈ [-16.5, +16.5]`、`Z ∈ [-0.8, +4.2]`，路面基准 `Y = 0.65`（对齐 `T01` 左岸），北侧崖壁竹林、南侧临水/木栏，复用现有 `AtmosphereSystem` 四季天气与昼暮，且所有贴图遵循 `memory/hd2d-pixel-density-standard.md`（`0.0175 m/px`）。
- **既有 GLB 高复用（13 个中复用 9 个）**：`bamboo_cluster.glb`、`cliff_kit.glb`、`shore_rock_kit.glb`、`shrub_kit.glb`、`willow_left/right.glb`、`prop_fence_seg.glb`、`prop_crate.glb`、`prop_barrel.glb`（翻倒木箱木桶用于搭建遇险镖车现场）。
- **关键参考点位**：
  - 东端出生点 `spawn_east`：`(14.50, 0.65, 1.80)`，朝西 `(-1, 0)`；返回门 `portal_east`：`(16.20, 0.65, 1.80)`；
  - 遇险镖师 NPC `npc_escort_victim`：`(-2.80, 0.65, 0.35)`；
  - 敌方小队触发点 `encounter_bandit_squad`：`(0.60, 0.65, 1.90)`（触发半径约 `3.6m`，切入 15×11 棋盘迎战 `#3` 黑风寨劫匪小队）；
  - 西端 `portal_west_worldmap` 通到大地图：`(-16.20, 0.65, 1.50)`。

### 3.3 Phase 3A / 3B 标杆门派场景视觉要点

| 阶段 | 场景节点 | 复用资产基础与增量地标 | 核心交互点 |
| :-: | :--- | :--- | :--- |
| **3A** | **洛阳城（枢纽）** | 复用石板/木结构/灯笼套件 + 新增牌坊、武馆院落、布告栏与客栈门面 | 武馆教头、书院学正、威远镖局、布告栏、夜间暗市 |
| **3A** | **武当派（首派）** | 高度复用现有飞瀑、雾气、松竹、石阶与平面水体 + 新增太极白石广场、玉虚宫殿与丹炉 | 玉虚宫大殿（拜师）、丹房炼丹炉、太极演武场、悬崖静室 |
| **3B** | **少林派（嵩山）** | 复用石阶/木桩框架 + 新增山门殿宇、古松银杏与罗汉木人巷 | 藏经阁抄经台、悔过禅院、罗汉木人巷 |
| **3B** | **华山派（华山）** | 复用崖壁/栈道结构 + 新增苍龙岭石栈、青柯坪观剑碑与云台峰演武台 | 青柯坪观剑碑、云台峰擂台、山道护粮关卡 |
| **3B** | **唐门（唐家堡）** | 复用密竹与木平台 + 新增竹林机关廊、机括靶场与试毒药圃 | 暗器试射靶场、毒草药圃、机括工坊 |

---

## 4. 七大地理板块视觉色板与声景卡片（供 `#4` 音频参考）

> 下表色板为**首版参考草案**，实际渲染受 `#1` 全项目调色规范（饱和度 `≤ 0.62`、绿色 `×0.78`）约束；音频配置建议按地域板块分层管理，避免按单一原型场景硬编码。

| 地理板块 | 低饱和 HD-2D 主色板参考（Hex） | 默认四季 / 天气 / 昼暮 | BGM 配器与情绪（`#4`） | 环境声景 Ambient（`#4`） | 标志性音效 SFX |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **中原腹地（洛阳 / 嵩山）** | 夯土褐 `#8C7458` · 古瓦灰 `#4A4F54` · 朱门 `#964135` · 苍松 `#4F6652` | `AUTUMN` / `CLEAR` / 白昼 | 古琴 + 编钟 + 低沉大鼓（沉稳庄重） | 远山晨钟暮鼓、市井人声车马、松风 | 禅杖顿地、木鱼、重拳闷响 |
| **关中秦川（长安 / 华山 / 终南）** | 峭岩灰 `#666B6E` · 苍蓝 `#4D6A82` · 霜白 `#CFCFC8` · 秋叶 `#A87B46` | `AUTUMN` / `MISTY` / 白昼 | 洞箫 + 古筝（峻拔清越） | 峡谷山风、栈道木响、松针沙沙 | 快剑连鸣、剑气破空、风铃 |
| **荆襄江汉（襄阳 / 武当）** | 黛青 `#4D656C` · 云白 `#D6DCD8` · 青石 `#626A6C` · 丹木 `#7D5840` | `SUMMER` / `CLEAR` / 白昼（Kai 试玩后定，#79） | 古琴 + 轻笛 + 丝竹（清逸淡远） | 飞瀑流泉、云海山风、远鹤鸣 | 借力卸劲绵音、拂尘、丹炉微沸 |
| **江南水乡（姑苏 / 铸剑山庄）** | 翠碧 `#4F7B73` · 粉墙 `#D4D0C7` · 暖木 `#8B6748` · 灯暖 `#D89A56` | `SUMMER` / `CLEAR` / 白昼 | 琵琶 + 二胡 + 江南丝竹（温润清雅） | 湖水拍岸、夏蝉/细雨打荷、木舟吱呀、风箱 | 瓷杯落桌、炉铁锻打、划桨 |
| **巴蜀天府（成都 / 峨眉 / 唐门）** | 幽竹 `#456656` · 雾灰 `#7A8482` · 墨紫 `#4B455B` · 蜀锦红 `#984A46` | `SPRING` / `PRECIP` / 暮色 | 竹笛 + 琵琶轮指（清幽深邃） | 密竹雨声、山涧溪水、机括轻响 | 暗器破风、机关弹射、银针细鸣 |
| **南岭苗疆（药王谷 / 五毒）** | 苍绿 `#4A6F5E` · 瘴青 `#526A66` · 幽靛 `#3B455E` · 苗银 `#9CA6AE` | `SUMMER` / `MISTY` / 暮色 | 芦笙 + 骨笛 + 铃鼓（神秘奇诡） | 虫鸣蛙噪、瘴雾微风、银饰轻响 | 蛊铃、药杵捣药、软鞭抽风 |
| **西域雪原（玉门 / 赤刃宗）** | 苍沙 `#A69274` · 雪灰 `#C8CFD4` · 玄岩 `#3A3D42` · 暗血 `#6E3230` | `WINTER` / `STORM` / 暮色 | 羌笛 + 战鼓 + 低音弦乐（苍凉凛冽） | 狂风卷雪、沙砾敲窗、铁链微响 | 重刀撕裂、雪地踏步、风啸 |

---

## 5. 通用 Godot 数据 Schema 草案（纯设计文档，不改代码）

> 建议落盘路径：`demos/godot-cuihu/data/world_regions.json` 与 `encounter_tables.json`（或转为强类型 Godot 4 `Resource`）。Schema 中的善恶字段严格对齐 [`WORLDVIEW.md`](WORLDVIEW.md) 第 4.2 节的双门槛定义（`entry_min_morality` / `join_min_morality`），战斗数值均为**首版占位数值**。

### 5.1 通用区域与门派据点 Schema（`world_regions.json` 草案）

```json
{
  "schema_version": 3,
  "regions": [
    {
      "region_id": "T02_heifeng_road_proto",
      "display_name": "黑风官道（野外测试场）",
      "province": "zhongyuan",
      "region_type": "wild_road",
      "sect_id": "",
      "facilities": [],
      "is_safe_zone": false,
      "scene_path": "res://scenes/regions/heifeng_road.tscn",
      "default_atmosphere": { "season": "AUTUMN", "weather": "MISTY", "is_dusk": false },
      "audio_profile": { "bgm_id": "bgm_wild_tension", "ambient_id": "amb_bamboo_wind" },
      "spawns": {
        "from_east": { "pos": [14.5, 0.65, 1.8], "facing": [-1, 0] }
      },
      "portals": [
        {
          "portal_id": "portal_return_hub",
          "target_region": "T01_watertown_proto",
          "target_spawn": "from_west_road",
          "trigger_pos": [16.2, 0.65, 1.8],
          "trigger_radius": 1.4,
          "interact_prompt": "返回驿站"
        }
      ],
      "encounters": ["enc_bandit_heifeng_squad"]
    },
    {
      "region_id": "S05_wudang_mountain",
      "display_name": "武当山·武当派",
      "province": "jingxiang",
      "region_type": "sect_hq",
      "sect_id": "wudang",
      "facilities": ["sect_hall", "alchemy_room", "taiji_courtyard", "meditation_room"],
      "is_safe_zone": true,
      "scene_path": "res://scenes/sects/wudang_hq.tscn",
      "default_atmosphere": { "season": "SUMMER", "weather": "CLEAR", "is_dusk": false },
      "audio_profile": { "bgm_id": "bgm_jingxiang_tao", "ambient_id": "amb_waterfall_pine" },
      "world_map_pos": [0.50, 0.56],
      "morality_policy": {
        "entry_min_morality": -20,
        "join_min_morality": 10,
        "hostile_reputation_threshold": -40
      }
    },
    {
      "region_id": "S01_shaolin_mountain",
      "display_name": "嵩山·少林派",
      "province": "zhongyuan",
      "region_type": "sect_hq",
      "sect_id": "shaolin",
      "facilities": ["sect_hall", "scripture_pavilion", "wooden_dummy_alley", "penance_hall"],
      "is_safe_zone": true,
      "scene_path": "res://scenes/sects/shaolin_hq.tscn",
      "default_atmosphere": { "season": "AUTUMN", "weather": "CLEAR", "is_dusk": false },
      "audio_profile": { "bgm_id": "bgm_zhongyuan_zen", "ambient_id": "amb_mountain_bell" },
      "world_map_pos": [0.54, 0.44],
      "morality_policy": {
        "entry_min_morality": -30,
        "join_min_morality": 0,
        "hostile_reputation_threshold": -40
      }
    }
  ]
}
```

### 5.2 通用战棋遭遇表 Schema（`encounter_tables.json` 草案，供 `#3` 参考）

```json
{
  "schema_version": 3,
  "balance_note": "首版占位数值，落地后按 --verify-battle 与实机试玩调优",
  "encounters": [
    {
      "encounter_id": "enc_bandit_heifeng_squad",
      "display_name": "黑风官道·劫镖恶徒",
      "encounter_tags": ["escort_ambush", "bounty_target", "phase2_vertical_slice"],
      "battle_stage_preset": "standard_15x11",
      "bgm_battle_id": "bgm_battle_jianghu_pipa",
      "can_retreat": true,
      "hero_start_cell": [2, 3],
      "hero_start_facing": [1, 0],
      "enemies": [
        {
          "enemy_id": "heifeng_leibiao",
          "name": "铁臂煞·雷彪",
          "subtitle": "黑风寨二当家",
          "faction": "heifeng_bandits",
          "qi_vein": "jin_gang",
          "cell": [8, 3],
          "facing": [-1, 0],
          "ai_profile": "bruiser_flanker",
          "stats": { "hp": 860, "qi": 180, "atk": 122, "def": 54, "spd": 116, "move": 4, "init_atb": 520 },
          "skills": ["iron_arm_cleave", "tiger_leap_slam", "iron_guard_stance"]
        },
        {
          "enemy_id": "heifeng_blade_01",
          "name": "黑风刀客",
          "subtitle": "绿林悍匪",
          "faction": "heifeng_bandits",
          "qi_vein": "jin_gang",
          "cell": [7, 1],
          "facing": [-1, 0],
          "ai_profile": "aggressive_melee",
          "stats": { "hp": 520, "qi": 100, "atk": 96, "def": 34, "spd": 108, "move": 4, "init_atb": 440 },
          "skills": ["bandit_slash", "bandit_sweep"]
        },
        {
          "enemy_id": "heifeng_spear_01",
          "name": "黑风长枪哨",
          "subtitle": "绿林悍匪",
          "faction": "heifeng_bandits",
          "qi_vein": "jing_lei",
          "cell": [9, 5],
          "facing": [-1, 0],
          "ai_profile": "ranged_poker",
          "stats": { "hp": 480, "qi": 100, "atk": 102, "def": 30, "spd": 124, "move": 3, "init_atb": 600 },
          "skills": ["spear_thrust_2", "spear_pin"]
        }
      ],
      "rewards": {
        "martial_points": 160,
        "silver": 180,
        "morality_delta": 8,
        "reputation_delta": { "liushanmen": 10, "heifeng_bandits": -25 }
      }
    }
  ]
}
```

> **跨文档索引**：黑风寨小队的精确减伤/朝向结算公式与 4 层 AI 见 [`docs/STORY_OUTLINE.md`](STORY_OUTLINE.md) 第 4 节；`WorldRouter` Autoload 与门派验证门禁见 [`docs/SYSTEMS_PLAN.md`](SYSTEMS_PLAN.md) 第 5 节。
