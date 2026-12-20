# 江湖武侠 HD-2D 企划：中华古典大地图、分阶段落地路线与场景契约（WORLD_MAP）

> **文档定位**：定义本企划覆盖 **7 大中华地理板块 + 5 大公共枢纽城 + 12 经典门派山门 + 公共野外/驿道/秘境** 的完整大地图拓扑，并明确区分**「终极开放江湖蓝图」**与**「近期技术切片验证场（Phase 2 `#1`–`#5`）」**，给出区域色板/声景卡片（衔接 `#4`）及去硬编码的通用 Godot JSON Schema 草案（纯设计文档，不改工程代码）。

---

## 1. 全作大地图拓扑（7 大地理板块 · 24 核心节点）

### 1.1 中华江湖地理连通拓扑图

```mermaid
flowchart TB
    subgraph ZY["一、中原腹地（枢纽 · 嵩山）"]
        C_LY["洛阳城（总枢纽）\n武馆 / 书院 / 镖局 / 六扇门"]
        S_SL["少林派 · 嵩山少室"]
        S_GB["丐帮总舵 · 中原破庙聚义坪"]
        W_HF["黑风官道 · 押镖险道"]
    end

    subgraph GZ["二、关中秦川（华山 · 终南）"]
        C_CA["长安坊（西京枢纽）\n武馆 / 暗市 / 镖局"]
        S_HS["华山派 · 华山玉女峰"]
        S_QZ["全真教 · 终南山重阳宫"]
    end

    subgraph JX["三、荆襄江汉（武当 · 汉水）"]
        C_XY["襄阳渡（水陆要冲）\n镖局 / 布告栏"]
        S_WD["武当派 · 武当山玉虚宫"]
        W_HS["汉水古渡 · 江湖渡口"]
    end

    subgraph JN["四、江南水乡（姑苏 · 剑府）"]
        C_GS["姑苏城（江南枢纽）\n武馆 / 书院 / 丝茶市集"]
        S_ZJ["铸剑山庄 · 会稽剑庐"]
        W_SH["江南水乡茶肆原型\n(demos/godot-cuihu 技术原型地)"]
    end

    subgraph BS["五、巴蜀天府（峨眉 · 唐门）"]
        C_CD["成都府（西南枢纽）\n武馆 / 茶馆 / 暗市"]
        S_EM["峨眉派 · 峨眉金顶"]
        S_TM["唐门 · 蜀中唐家堡"]
    end

    subgraph MJ["六、南岭苗疆（百草 · 万蛊）"]
        S_YW["药王谷 · 南岭百草谷"]
        S_WDU["五毒教 · 苗疆万蛊寨"]
        W_ZW["十万瘴林 · 险境采药"]
    end

    subgraph XYU["七、西域雪原（大雪山 · 丝路）"]
        W_SL["玉门沙驿 · 边塞客栈"]
        S_XD["血刀门 · 西域大雪山"]
    end

    S_QYL["青衣楼 · 各城暗桩\n(经洛阳/长安/成都暗市接入)"]

    C_LY <==> S_SL
    C_LY <==> S_GB
    C_LY <==> W_HF
    W_HF <==> C_CA
    C_CA <==> S_HS
    C_CA <==> S_QZ
    C_CA <== "丝路官道" ==> W_SL
    W_SL <==> S_XD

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

    C_LY -. "夜半暗桩" .-> S_QYL
    C_CA -. "夜半暗桩" .-> S_QYL
    C_CD -. "夜半暗桩" .-> S_QYL
```

### 1.2 核心节点分类清单

| 板块 | 核心节点 | 节点类型 | 关键设施 / 玩法亮点 | 目标落地期 |
| :--- | :--- | :--- | :--- | :-: |
| **中原** | `C01` **洛阳城** | 公共大枢纽 | 武馆、书院、威远总镖局、六扇门、暗市、客栈（新侠核心集散地） | Phase 3 |
| **中原** | `S01` **少林派（嵩山）** | 标杆门派山门 | 山门石阶、大雄宝殿、藏经阁、罗汉木人巷、思过崖 | **Phase 3 首批** |
| **中原** | `S02` **丐帮总舵** | 门派据点 | 聚义坪、打狗阵演武场、天下情报墙 | Phase 4 |
| **中原** | `W01` **黑风官道** | 野外劫镖险道 | 押镖截道战、黑风寨劫匪巡逻、通用野外采集 | **Phase 2 / 3** |
| **关中** | `C02` **长安坊** | 公共枢纽 | 边塞商旅、铁匠行会、青衣楼暗线接引 | Phase 4 |
| **关中** | `S03` **华山派（华山）** | 标杆门派山门 | 苍龙岭栈道、剑气二宗演武台、玉女峰、思过崖壁 | **Phase 3 首批** |
| **关中** | `S04` **全真教（终南山）** | 门派山门 | 重阳宫丹房、北斗阵坛、清修藏书阁 | Phase 4 |
| **荆襄** | `C03` **襄阳渡** | 交通枢纽 | 南北水陆转运码头、镖局分号、悬赏告示牌 | Phase 3 |
| **荆襄** | `S05` **武当派（武当山）** | 标杆门派山门 | 九曲松道、玉虚宫太极广场、真武大殿、丹炉悬崖 | **Phase 3 首批** |
| **江南** | `C04` **姑苏城** | 江南枢纽 | 江南武馆、书院、水巷市集、乘舟快传码头 | Phase 3 |
| **江南** | `S06` **铸剑山庄** | 门派山门 | 铸剑炉坊、古剑池、神兵词条锻铸台 | Phase 4 |
| **江南** | `T01` **水乡茶肆测试场** | **技术原型（已有）** | 对应 `demos/godot-cuihu/`，Phase 2 暂作通用工程验证场，正式版降级为江南普通水乡驿站/茶肆 | **Phase 1（已有）** |
| **巴蜀** | `C05` **成都府** | 西南枢纽 | 蜀中茶馆、锦官布坊（制衣）、暗市与川蜀布告栏 | Phase 3 |
| **巴蜀** | `S07` **唐门（唐家堡）** | 标杆门派山门 | 竹林机关暗道、外堡演武院、内堡机括工坊、试毒药园 | **Phase 3 首批** |
| **巴蜀** | `S08` **峨眉派（峨眉山）** | 门派山门 | 金顶云海、洗象池、慈航医庐 | Phase 4 |
| **南岭苗疆** | `S09` **药王谷** / `S10` **五毒教** | 门派山门 + 瘴林 | 珍稀草药采集、本命蛊培育坛、瘴气秘境 | Phase 4 |
| **西域** | `W02` **玉门沙驿** / `S11` **血刀门** | 边塞 + 雪山门派 | 大漠风沙、雪山绝壁、血战试炼台 | Phase 4 |
| **遍城暗桩** | `S12` **青衣楼** | 隐秘据点 | 仅夜间/凭信物经暗市密门进入，高危暗杀委托 | Phase 4 |

---

## 2. 终极蓝图 vs 近期技术切片（清晰解绑，分期验证）

为避免工程上「步子太大扯断现行 207/207 门禁」，同时坚决不被「翠湖」原型束缚设计想象力，将地图建设明确拆为四个层级：

| 阶段 | 定位 | 地图范围 | 核心目标与看板对齐 |
| :--- | :--- | :--- | :--- |
| **Phase 1（已完成）** | 渲染与战棋技术原型 | `demos/godot-cuihu/`（水乡茶肆 + 12×7 演武场） | 已验证 Forward+ 平面倒影、v6 四季风动、v7 五层斗气、v8.1 电影级战棋，207/207 门禁全绿。 |
| **Phase 2（当前垂直切片）** | **通用引擎能力验证场** | 借用现有水乡原型 `T01` + 新增 1 张**通用野外官道测试图 `T02`（青竹驿道 / 黑风官道原型）** | 低成本落地 **`#1`（全项目像素规范）、`#2`（近景镜头）、`#3`（通用江湖劫匪 AI + 行动顺序条 + 半透明地格）、`#4`（国风环境与战斗音频）、`#5`（通用 NPC 对话/任务面板与双图无缝切换）**，全部写为**数据驱动的通用系统**，不写死任何翠湖专属逻辑。 |
| **Phase 3（开放门派生态切片）** | **1 座枢纽城 + 4 大标杆门派** | `C01` **洛阳城**（武馆/书院/镖局/布告栏） + **少林派、武当派、华山派、唐门**山门 + `W01` 黑风官道 | 跑通「自由开局 → 武馆基础功 → 拜入 4 派之一 → 差异化师门日常与门规 → 门派昌盛/衰落独立剧情 → 合法出师/叛师」全套开放武侠核心循环！ |
| **Phase 4（全开放古典江湖）** | **7 大板块 · 12 派全开放** | 补齐姑苏/成都/襄阳/长安及剩余 8 派（峨眉、丐帮、全真、铸剑、药王、五毒、血刀、青衣楼）与秘境 | 完整开放世界漫游、多周目继承与可选江湖大势挂接。 |

---

## 3. Phase 2 通用双图切片契约（直接对接 `#5` 切图与 `#3` 遭遇）

> 本节为 `#5`（对话 / NPC / 第二张地图）与 `#3`（第一个真实敌人）提供**低返工、高资产复用、100% 兼容既有碰撞门禁**的场景实施契约。所有传送门、NPC 与敌人配置均由外部数据驱动，未来切换到洛阳/少林/武当正式图时可直接复用同一套代码。

### 3.1 从原型场景 `T01` 切往野外官道 `T02` 的零冲突挂接方案

- **陆路出口（Phase 2 必做）**：沿现有石拱桥 `stone_arch_bridge.glb` `(-3.2, 0.0, 1.6)` 向西至左岸青石道尽头，**保留原 `BankWestCap` 外侧防跌落碰撞体（确保原有 34 项 `--verify-collision` 门禁零破坏）**，在其内侧 `0.6m`（`(-11.0, 0.65, 3.0)`）挂接通用 `PortalArea3D`，靠近按 `E` 显示 `[E] 前往野外官道`，触发 `0.40s` 墨幕切图至 `T02`。
- **水路出口（预留给大地图快传）**：临水栈桥 `pier_edge` `(5.42, 0.72, 4.95)` 旁的系泊木舟，后期直接挂接通用 `WorldRouter` 水路驿站传送面板（可直航江南姑苏或襄阳渡）。

### 3.2 通用野外官道 `T02`（黑风官道原型）3D 尺寸与资产复用

- **空间尺寸**：有效行走走廊 `X ∈ [-16.5, +16.5]`（长 33m）、`Z ∈ [-0.8, +4.2]`（宽 5m），路面统一 `Y = 0.65`，北侧崖壁竹林、南侧临水/木栏，直接继承现有 `AtmosphereSystem` 四季天气昼暮。
- **高资产复用（直接复用现有 13 个 GLB 中的 9 个）**：`bamboo_cluster.glb`、`cliff_kit.glb`、`shore_rock_kit.glb`、`shrub_kit.glb`、`willow_left/right.glb`、`prop_fence_seg.glb`、`prop_crate.glb`、`prop_barrel.glb`（用翻倒木箱木桶搭建遇险镖车/货车现场，无需等待新建模即可交付 `#5` 与 `#3`）。
- **核心锚点坐标**：
  - 东端出生点 `spawn_east`：`(14.50, 0.65, 1.80)`，面朝西 `(-1, 0)`；返回传送区 `portal_east`：`(16.20, 0.65, 1.80)`。
  - 中段通用任务 NPC（遇险镖师/货郎）`npc_escort_victim`：`(-2.80, 0.65, 0.35)`。
  - 中段通用敌方小队触发点 `encounter_bandit_squad`：`(0.60, 0.65, 1.90)`（触发半径 `3.6m`，切入 12×7 棋盘战棋迎战 `#3` 黑风寨劫匪小队）。
  - 西端大地图出入口预留 `portal_west_worldmap`：`(-16.20, 0.65, 1.50)`（Phase 3 接入大地图沙盘节点选择）。

### 3.3 Phase 3 首批 4 大标杆门派场景视觉特征规划

| 标杆门派场景 | 核心 3D 地标与可复用套件 | 场景玩法交互点 |
| :--- | :--- | :--- |
| **少林派（嵩山）** | 陡峭石阶山门、朱漆黛瓦大殿、古松银杏、罗汉堂木人巷（复用并扩展现有木桩/石阶架构） | 藏经阁抄经台、思过崖面壁点、罗汉堂演武区 |
| **武当派（武当山）** | 云雾悬崖栈道、白石太极演武广场、青砖道观与丹炉、松林飞瀑（复用现有瀑布/雾气/平面水体） | 玉虚宫早课台、炼丹房、悬崖观云悟道点 |
| **华山派（华山）** | 险峻险峰栈道、思过崖石洞壁画、剑宗/气宗分列双演武台 | 思过崖观壁石刻、剑气论剑擂台、悬索危桥 |
| **唐门（蜀中唐家堡）** | 密竹幽径、木石机关门廊（复用 `bamboo_cluster.glb` 体系）、外堡毒草圃与机括靶场 | 暗器试射靶场、试毒药园采集点、机关解密廊 |

---

## 4. 七大地理板块 HD-2D 视觉色板、默认四季与声景卡片（衔接 `#4` 音频）

> 以下声景卡片作为 [`docs/PROGRESS.md`](PROGRESS.md) **`#4`（音效与配乐）** 的通用音频架构基线，按地域板块分层管理，避免按单一小场景写死音轨。

| 地理板块 | 低饱和 HD-2D 主色板（Hex） | 默认四季 / 天气 / 昼暮 | BGM 配器与江湖意境（`#4`） | 环境声景 Ambient Layers（`#4`） | 标志性音效 SFX |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **中原腹地（洛阳 / 嵩山）** | 夯土褐 `#8C7458` · 古瓦灰 `#4A4F54` · 朱门 `#964135` · 苍松 `#4F6652` | `AUTUMN` / `CLEAR` / 白昼 | 古琴 + 编钟 + 低沉大鼓（沉稳浩大，禅意与古都气象） | 远山暮鼓晨钟、市井车马人声、松涛微风 | 禅杖顿地、木鱼梵音、拳风闷响 |
| **关中秦川（长安 / 华山 / 终南）** | 峭岩灰 `#666B6E` · 苍蓝 `#4D6A82` · 霜白 `#CFCFC8` · 秋叶 `#A87B46` | `AUTUMN` / `MISTY` / 白昼 | 洞箫 + 急促古筝（孤峭峻拔、剑气凌厉） | 峡谷劲风呼啸、松针沙沙、栈道木响 | 快剑连鸣、剑气破空、风铃清响 |
| **荆襄江汉（襄阳 / 武当）** | 黛青 `#4D656C` · 云白 `#D6DCD8` · 青石 `#626A6C` · 丹木 `#7D5840` | `SPRING` / `MISTY` / 白昼 | 拂尘丝竹 + 清越古琴 + 轻笛（空灵飘逸、道法自然） | 飞瀑流泉、云海山风、鹤鸣远音 | 太极卸劲绵音、拂尘扫风、丹炉微沸 |
| **江南水乡（姑苏 / 铸剑山庄）** | 翠碧 `#4F7B73` · 粉墙 `#D4D0C7` · 暖木 `#8B6748` · 灯暖 `#D89A56` | `SUMMER` / `CLEAR` / 白昼 | 琵琶 + 江南丝竹 + 二胡（温润烟火、水乡清雅） | 湖水拍岸、夏蝉/细雨打荷、木舟吱呀、铸剑风箱 | 瓷杯落桌、炉铁锻打、轻舟划桨 |
| **巴蜀天府（成都 / 峨眉 / 唐门）** | 幽竹 `#456656` · 雾灰 `#7A8482` · 墨紫 `#4B455B` · 蜀锦红 `#984A46` | `SPRING` / `PRECIP`（细雨）/ 暮色 | 竹笛 + 琵琶轮指 + 轻敲木鱼/机括律动（清幽诡谲并存） | 密竹雨声、山涧溪水、机括咔哒轻响 | 暗器破风、机关弹射、银针细鸣 |
| **南岭苗疆（药王谷 / 五毒）** | 苍绿 `#4A6F5E` · 瘴青 `#526A66` · 幽靛 `#3B455E` · 苗银 `#9CA6AE` | `SUMMER` / `MISTY` / 暮色 | 芦笙 + 骨笛 + 铃鼓（神秘幽深、奇诡灵动） | 虫鸣蛙噪、瘴雾风声、银饰叮当 | 蛊铃摇响、药杵捣药、软鞭抽裂 |
| **西域雪原（玉门 / 血刀门）** | 苍沙 `#A69274` · 雪灰 `#C8CFD4` · 玄岩 `#3A3D42` · 暗血 `#6E3230` | `WINTER` / `STORM`（风雪）/ 暮色 | 羌笛 + 战鼓 + 粗犷弦乐（苍凉凛冽、杀伐果决） | 狂风卷雪、沙砾敲窗、铁链撞击 | 重刀撕裂、雪地踏步、马嘶风啸 |

---

## 5. 通用 Godot 友好的数据 Schema 草案（去硬编码 · 纯文档设计）

> 建议落盘路径：`demos/godot-cuihu/data/world_regions.json` 与 `encounter_tables.json`（或对应强类型 `Resource`：`RegionData` / `EncounterData`）。**本 PR 严禁修改工程代码，仅确立接口契约。**

### 5.1 通用区域与门派据点 Schema（`world_regions.json` 草案）

```json
{
  "schema_version": 2,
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
      "region_id": "S01_shaolin_mountain",
      "display_name": "嵩山·少林派",
      "province": "zhongyuan",
      "region_type": "sect_hq",
      "sect_id": "shaolin",
      "facilities": ["sect_hall", "scripture_pavilion", "wooden_dummy_alley", "penance_cliff"],
      "is_safe_zone": true,
      "scene_path": "res://scenes/sects/shaolin_hq.tscn",
      "default_atmosphere": { "season": "AUTUMN", "weather": "CLEAR", "is_dusk": false },
      "audio_profile": { "bgm_id": "bgm_zhongyuan_zen", "ambient_id": "amb_mountain_bell" },
      "world_map_pos": [0.54, 0.44],
      "entry_policy": {
        "min_morality": -30,
        "hostile_reputation_threshold": -40
      }
    }
  ]
}
```

### 5.2 通用战棋遭遇表 Schema（`encounter_tables.json` 草案，直接服务 `#3`）

```json
{
  "schema_version": 2,
  "encounters": [
    {
      "encounter_id": "enc_bandit_heifeng_squad",
      "display_name": "黑风官道·劫镖恶徒",
      "encounter_tags": ["escort_ambush", "bounty_target", "phase2_vertical_slice"],
      "battle_stage_preset": "standard_12x7",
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
          "element": "jin_gang",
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
          "element": "jin_gang",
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
          "element": "zi_xia",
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

> **跨文档指引**：上述黑风寨劫匪小队的完整像素配色、3 招战棋技能与 4 层 AI 决策树见 [`docs/STORY_OUTLINE.md`](STORY_OUTLINE.md) 第 4 节；`WorldRouter` Autoload 与门派场景检验门禁见 [`docs/SYSTEMS_PLAN.md`](SYSTEMS_PLAN.md) 第 5 节。
