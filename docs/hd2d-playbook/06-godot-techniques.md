# 06 Godot 实现技巧

Godot 4.7（Forward+）在 v3 之后被定为唯一主力引擎：原生物理、平面反射、移轴景深、着色器管线都比 Web 原型强。
这里是翠湖 Demo 里可以直接搬走的实现套路。

## 1. 工程结构

- 一个系统一个脚本：`environment_builder`（地形水体植被）、`architecture_builder`（建筑摆放）、`glb_loader`（GLB 加载与材质升级）、
  `collision_builder`、`water_system`、`atmosphere_system`、`player_controller`、`battle_*`、`hud`……
  `main.gd` 只做装配、输入分发、门禁和截图入口，**不要把新系统继续堆进 main.gd**（2dhd 的 main.gd 已经 2000 行，是反面教材）。
- 着色器放 `shaders/`，脚本放 `scripts/`，用 `class_name` 互相引用；新 `.gd` 的 `.uid` 一起提交，不提交 `.godot/`。
- GDScript 一律静态类型（`var x: int`、`:=`）。

## 2. GLB 材质"按名升级"

Blender 导出的 `StandardMaterial3D` 是静止的，没有风动和季节。`GlbLoader` 在实例化后遍历所有 `MeshInstance3D`，
**按材质名关键字**把材质换成项目着色器，原始 GLB 一个字节不改：

| 关键字 | 升级成 | 说明 |
| :- | :- | :- |
| `bamboo_stalk` / `bamboo_leaves` / `willow_*` / `shrub_leaves` | `nature_wind_season.gdshader`（按 `veg_type` 分支） | 风动 + 四季色 + 覆雪；叶片 alpha scissor 0.45 + 双面阴影 |
| `grass`、`cliff_moss` / `roof_tile` / `stone`、`cobble` / `wood`、`dock`、`crate`… / `plaster` / `iron` / `rock` | `world_season_pbr.gdshader`（按 `role` 分支） | 四季色调 + 积雪 + 雨湿（变暗变亮滑） |
| `lattice_emissive` / `lantern_emissive` / `plaque_*` | 保留并调发光 | 昼暮切换时改能量 |

- 升级时把原材质的 albedo / normal / roughness 贴图和通道掩膜原样传进去，`filter_nearest` 不丢。
- 同一个源材质只升级一次（缓存），所有实例共享，改季节时只改一批 `ShaderMaterial` 的 uniform。
- 所以 Blender 里材质命名就是接口（见 [02 篇](02-blender-modeling.md)）。

## 3. 风、四季、天气

- **竹竿和竹叶必须用完全相同的弯曲公式**：`bend = pow(clamp(VERTEX.y / 8.0, 0, 1), 1.85)`，相位只用 `NODE_POSITION_WORLD.xz`，
  不用任何逐顶点随机。否则大风时叶子会脱离竹竿飞走。
- 垂柳：glTF 翻转了 V 轴，`UV.y = 0` 是枝梢挂点（不动），`UV.y = 1` 是末梢（飘得最多）。
- 风强 `pow(wind_strength, 1.38)` 非线性放大，阵风叠低频噪声。
- 四季 × 天气 × 昼暮 是三个正交开关（C / T / L 键），状态集中在 `AtmosphereSystem`，统一推送到所有升级过的材质。
- **室内遮罩**：茶楼室内一个世界空间盒子（x∈[1.85, 6.55]、z∈[-3.35, 0.25]、y<3.4），着色器里盒内不积雪不打湿，粒子也在盒内剔除。
  任何有室内的建筑都要这样做。
- 雨雪粒子放 Layer 2（不进倒影）。

## 4. 分层碰撞

不从 GLB 自动生成碰撞（太碎、台阶会卡），按 `parts.json` 的接口尺寸手写 `StaticBody3D`：

- 玩家 `CharacterBody3D` + 胶囊（半径 0.24）。
- 三组碰撞体：Layer 1 下层（岸、桥、广场、栈桥、箱桶、灯、护栏）、Layer 2 上层（茶楼前廊栏杆、立柱、墙、门、室内桌凳）、
  Layer 1|2 共享（石阶两侧垂带石）。
- 玩家按脚底高度切换 `collision_mask`：`y >= 1.06` 用上层，否则下层。这样走上台阶进茶楼，台阶下的护栏不会挡住楼上的人。
- 门禁 `--verify-collision`：沿预设路线走一遍，断言能到达每个区域、撞不进建筑、不会从桥上掉下去。

## 5. 截图与确定性状态

- 截图入口：`--capture-<模式>=<png 路径>`，启动后摆好场景，等固定帧数（普通 16 帧，天气 / 特效 32 帧，坐下 52 帧）
  再 `get_viewport().get_texture().get_image().save_png()` 并退出。
- 必须用 `--windowed --resolution 1280x720`，无头模式没有 GPU 帧缓冲，截出来是黑图。
- **确定性**：截图和门禁都调用 `set_deterministic_state(季节, 天气, 黄昏, 固定风相位, 固定闪电)`，关掉随机和时间驱动的动画，
  同一命令两次截图像素一致，前后对比才有意义。战斗用 `set_deterministic_hit_state()` 冻结在命中帧。
- 机位截图：`--capture-preset=<编号>:<png>`（任务 #2 加的），改相机后把所有预设各截一张。

## 6. 其他小技巧

- 无头检测：`DisplayServer.get_name() == "headless"` 时关掉反射 SubViewport 更新，门禁快很多。
- 转场墨幕：CanvasLayer 上下两条 `ColorRect` 0.4 s 合拢 → 中点切场景 → 打开。
- 战斗场地和探索共享同一个世界（同一 `WaterSystem`、`AtmosphereSystem`），只是另一块平地 + 不同相机，四季雨雪和倒影天然一致。
- 交互提示：靠近可交互物时 HUD 出提示（`[E] 演武切磋`），门禁里瞬移到旁边断言提示出现。

出处：`demos/godot-cuihu/scripts/{glb_loader,atmosphere_system,collision_builder,main}.gd`、
`shaders/{nature_wind_season,world_season_pbr,weather_particle}.gdshader`、
`memory/godot-hd2d-atmosphere-wind-season.md`、`memory/godot-hd2d-collision-and-water.md`、`memory/local-toolchain-godot47.md`。

## 草、土、石混合地面

野外不要用整块石板盒子当地面。用 `scripts/ground_blend.gd`（样板是 `battle_stage_wild_road.gd`）：

- 一整块平地，土路写成折线，每点是世界 X、世界 Z、半宽，相邻点的半宽要有变化。
- 路边先用低频噪声推出进出，再按 3 像素取整、撒 1 像素碎点，得到像素锯齿；土路靠边一线压暗，看起来草比土高。
- 矮草丛用 MultiMesh，单丛 32×16 像素，法线朝上，跟地面一起受光。棋盘内不超过 0.3 m。
- 雪只留成片残雪，土路上更少，格子才看得清。
- 有高低的野外（样板是 `region_heifeng_road.gd`）：`add_rock()` 打开石头层，`make_ledge()` 按俯视轮廓生成岩台。写一个 `ground_height()`，植物和草丛都问它要高度，不要各写各的 Y。
- 植物放完跑 `--verify-plants`：每根竹竿、树根往下找地面，离地超过 5 cm 报错。植物库里的植物按 `foliage_catalog.json` 自动登记，库以外的在 `plants_verify.gd` 的 `PLANTS` 加一行。
- 无头模式读不回 MultiMesh 的实例变换，门禁要用的位置另存到节点 meta。
