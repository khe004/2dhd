# Godot 4.7 v6 全场景微风场、四季更迭与动态天气系统交付报告

- **日期**：2026-12-19
- **作用域**：`demos/godot-cuihu/`（零修改原始 `.glb` 与 `demos/threejs-cuihu/`）
- **引擎与实机环境**：Godot `4.7.2.stable.official`（Apple M4 Metal 4.0 Forward+，1280×720 实机验收）

---

## 1. 系统架构总览

```mermaid
flowchart LR
    HUD["HUD / 键盘<br/>C 四季 · T 天气 · L 昼昏"] --> ATMO["AtmosphereSystem<br/>状态机 · 平滑插值 · 单调风相"]
    ATMO --> VEG["nature_wind_season.gdshader<br/>竹/柳/灌木风动 + 四季 + 积雪"]
    ATMO --> WORLD["world_season_pbr.gdshader<br/>建筑/地形/桥/崖 + 室内防雪遮罩"]
    ATMO --> FOL["foliage_sway.gdshader<br/>荷塘 + 前景暗叶"]
    ATMO --> WATER["cuihu_water.gdshader<br/>风浪联动 + 3层雨滴涟漪环"]
    ATMO --> PHYS["宫灯单摆 LanternPivot_0..3<br/>+ 木舟波浪联动"]
    ATMO --> PFX["Layer 2 像素天气/季节粒子<br/>落英/柳絮/红枫/细雨/飞雪"]
```

---

## 2. 核心实现清单

### 2.1 新增与升级着色器

| 文件 | 作用与核心机制 |
|---|---|
| `shaders/nature_wind_season.gdshader` | 运行时升级 `bamboo_cluster`、`willow_left/right`、`shrub_kit` 全部 53 个表面（Nearest + `alpha_scissor=0.45` + 双面阴影）：<br>• **青竹林零脱节**：`mat_bamboo_stalk` 与 `mat_bamboo_leaves` 共享完全一致的 `pow(clamp(VERTEX.y/8.0,0,1),1.85)` 与 `NODE_POSITION_WORLD.xz` 行波主弯移，竹叶再叠局部高频颤动<br>• **双垂柳**：树干微晃与垂丝挂点联动；`mat_willow_leaves` 用 glTF `pow(clamp(UV.y,0,1),1.45)` 锁定枝梢挂点（`UV.y=0`）、柔韧飘拂末梢（`UV.y=1`）并带掠冠波浪与风抬效应<br>• **灌木**：根部锁地、冠部摇曳；支持四季色阶重映射（青竹保常青、秋柳金黄、秋灌红枫橙红、冬柳霜白）与像素冠顶积雪 |
| `shaders/world_season_pbr.gdshader` | 运行时升级建筑/地形/石拱桥/木栈桥/崖岩/道具等 26 个非自发光 PBR 材质（保留 `filter_nearest`、法线、粗糙/金属通道掩码及 Triplanar），保持 3 类自发光材质（`lattice`/`lantern`/`plaque`）独立发光；基于 `world_normal.y > 0.52` + 像素化世界噪点覆盖冬雪；内置 **茶楼室内防雪防湿空间遮罩**（`x∈[1.85,6.55], z∈[-3.35,0.25], y<3.4`）与水位线保护（`y>0.14`） |
| `shaders/weather_particle.gdshader` | Layer 2 像素粒子专用着色器：`align_to_fall_dir` 支持随风倾角柱面广告牌雨丝（任何机位清晰不侧扁）、sRGB 顶点色线性解码、并在片元级同步应用茶楼室内防雨防雪丢弃遮罩 |
| `shaders/foliage_sway.gdshader` | 接入统一风向/风强/风相与四季染色，区分荷叶浮荡（mode 0）、荷花/荷苞根部锁水（mode 1）、前景暗叶秋枫与冬霜（mode 2） |
| `shaders/cuihu_water.gdshader` | 接入单调 `water_phase` 与 `wind_strength`（波幅、法线碎浪、狂风白沫联动），新增 3 层错峰 Voronoi 扩散雨滴涟漪环（`rain_intensity`），并自动屏蔽桥洞/船体/栈桥下方遮挡区 |

### 2.2 总控脚本、运行时挂载与 HUD 交互

| 文件 | 变更要点 |
|---|---|
| `scripts/atmosphere_system.gd` | 新增环境总控：正交状态机（`SUMMER->AUTUMN->WINTER->SPRING` × `CLEAR->MISTY->PRECIP->STORM` × 昼/暮）、平滑插值与 CLI 即时定格、单调积分风相/水相防切换跳变、屋檐宫灯物理单摆、系泊木舟风浪联动、春夏秋暴雨远山微闪雷光、6 组 Layer 2 像素粒子 |
| `scripts/glb_loader.gd` | 运行时自动分流材质（保留自发光、植被升 `nature_wind_season`、其余升 `world_season_pbr`），提供 `upgrade_standard_to_world_season()` 供地形草地/鹅卵石复用 |
| `scripts/architecture_builder.gd` | 自动读取 `Lantern_0..3` 网格顶部 AABB 挂钩高度，包裹 `LanternPivot_0..3` 实现绕顶轴真实单摆（`PierLantern` 保持稳固） |
| `scripts/environment_builder.gd` | 地形材质升级接入 `world_season_pbr`；拆分荷塘 `LotusPads`/`LotusFlowers`/`LotusBuds` 供四季显隐（夏盛放、春嫩荷、秋残荷、冬休眠）；导出瀑布/远山/光束/光尘句柄 |
| `scripts/hud.gd` | 右上角改双行紧凑排版，第二行新增 `C 四季` 与 `T 天气` 按钮（均设 `MOUSE_FILTER_STOP` 杜绝误触左键挥剑，距屋脊留白 >40px 零遮挡），底部提示条同步补入 `C 四季` 与 `T 天气` |
| `scripts/main.gd` | 接入 `AtmosphereSystem`、快捷键 `C`/`T`、`--verify-atmosphere` 36 项自动化门禁，及 5 组 v6 定格截屏 CLI 参数 |

---

## 3. 四季 × 四天气正交矩阵

| 维度 | 档位 | 核心视听表现 |
|---|---|---|
| **四季 (`C`)** | **夏·翠荷**（默认） | 经典翠竹荷塘、粉红荷花盛放、碧玉湖水；日间金尘 / 暮色萤火（Layer 2） |
| | **秋·金枫** | 垂柳金黄、灌木与前景叶红枫暖橙、秋草金褐、**青竹保持苍翠**；残荷隐花、红枫金叶斜飘 |
| | **冬·踏雪** | 青瓦顶/拱桥/栈桥边缘/岸岩/竹柳冠覆盖像素白雪、霜柳、荷塘休眠、墨青寒潭、室内茶室零积雪干爽温暖、像素雪花飘落 |
| | **春·烟柳** | 嫩绿新柳与润泽青草、明澈碧水、嫩叶荷苞、粉色落英花瓣与白柳絮随风斜飘 |
| **天气 (`T`)** | **晴·微风**（默认，风 `1.0x`） | 启动即有自然阵风呼吸、竹柳轻摇、宫灯微摆、日间丁达尔光束 |
| | **烟·轻岚**（风 `0.65x`） | 江南浓雾（`fog_density` 提升）、贴水飘雾与瀑布水汽加厚、柔和漫射光束 |
| | **江南细雨 / 漫天飞雪**（风 `1.55x`） | 春夏秋：斜飘像素细雨丝 + 湖面多层扩散涟漪 + 屋瓦石阶湿润反光（茶楼室内干爽）+ 暖灯提前亮；冬季自动转为漫天飞雪并加深积雪 |
| | **疾风骤雨 / 鹅毛暴雪**（风 `2.65x`） | 竹林大幅弯腰呼啸且零脱叶、垂柳狂舞、宫灯明显摇摆、大波浪密雨纹 + 春夏秋偶发远山天际微闪雷光；冬季转为鹅毛暴风雪 |

---

## 4. 自动化门禁与 Metal 1280×720 实机审图验收

### 4.1 自动化门禁全绿结果

| 门禁命令 | 结果 | 关键指标 |
|---|---|---|
| `--headless --import` | **PASS** | 全部新着色器与脚本零报错编译导入 |
| `--verify-collision` | **34 / 34 PASS** | 全路径连通 + 零穿模零回归 |
| `--verify-actions` | **39 / 39 PASS** | 疾跑/饮茶/拔收剑/连击剑气/Layer 1 倒影零回归 |
| `--verify-atmosphere` | **36 / 36 PASS** | 默认风力 `1.087 > 0`、连续帧风相/宫灯/木舟动态推进、53/53 植被表面全升风动着色器、26 个世界 PBR 材质含室内遮罩、全部粒子严格 Layer 2、四季荷塘显隐与冬雪/夏雨/暴风雪正交联动全过 |

### 4.2 5 张 Metal 1280×720 实机验收图与审图精修记录

| 验收图 | 场景组合 | 实机审图核验要点 |
|---|---|---|
| `files/godot-cuihu-v6-spring-breeze.png` | 春·烟柳 + 晴·微风 + 昼 | 嫩绿垂柳与青草明澈清新，粉色落英与白柳絮清晰斜飘，湖面倒影锐利，HUD 零遮挡 |
| `files/godot-cuihu-v6-summer-rain-dusk.png` | 夏·翠荷 + 江南·细雨 + 暮 | 斜飘细雨丝纤细自然，湖面 3 层细锐雨滴涟漪环映出灯火金纹，瓦顶石阶湿润反光，茶室室内温暖干爽 |
| `files/godot-cuihu-v6-autumn-maple.png` | 秋·金枫 + 晴·微风 + 昼 | 金黄垂柳与红橙枫灌木对比苍翠青竹层次鲜明，残荷浮水，红枫与金叶像素粒子色彩饱满，金枫湖面倒影清晰 |
| `files/godot-cuihu-v6-winter-snow-dusk.png` | 冬·踏雪 + 漫天·飞雪 + 暮 | 青瓦歇山顶、拱桥、岸岩、竹柳冠清晰覆雪，茶楼室内零积雪/零飘雪（侠客门内暖光赏雪），冷暖对比与雪顶倒影鲜明 |
| `files/godot-cuihu-v6-storm-wind.png` | 夏·翠荷 + 疾风·骤雨 + 昼 | 青竹林大幅弯腰且竹叶紧贴枝梢零脱节，双垂柳大幅侧扬无塑料高光斑，4 盏宫灯明显顺风倾摆，斜密雨丝与雨涟漪表现有力 |

**审图自查精修项（已在最终图与回归验证中闭环）**：
1. 修复叶片湿润粗糙度过低导致的垂柳白斑高光（叶卡改为柔和湿润糙度 `0.62`，建筑瓦石保留湿润镜面）。
2. 收紧雨滴涟漪环高斯宽度与概率门控，由偏厚圆环精修为纤细自然的江南点点雨纹。
3. 粒子发射盒收拢至镜头安全深度并补充 sRGB→Linear 解码，消除近镜头大块粒子并还原饱满绯红枫叶与樱粉花瓣。
4. 强化歇山青瓦顶冬季坡面雪效与风暴非线性风弯曲线，显著提升冬雪屋顶与疾风弯竹的静态可读性。
