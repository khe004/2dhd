# 《翠湖小筑》Godot 4.7 建筑入口通道与全场景 3D 物理碰撞修复报告

## 1. 修复概览

```mermaid
flowchart LR
    A["左岸石板路<br/>Y=0.67 / Layer 1"] --> B["石拱桥弧面<br/>Y=0.67~1.61 / Layer 1"]
    B --> C["小岛石板广场<br/>Y=0.72 / Layer 1"]
    C --> D["西侧入口通道<br/>Z∈[0.68,1.76], X∈[1.14,1.32]<br/>低木踏板+门槛 Y=0.72~0.75"]
    D --> E["亲水木平台<br/>Y=0.75 / Layer 1<br/>(剔除右翼重叠台基矩形)"]
    E --> F["青石阶梯坡面<br/>X∈[3.22,5.18], Y=0.75→1.38<br/>Layer 1 ↔ Layer 2 平滑切换"]
    E --> G["木栈桥<br/>Y=0.75→0.72 / Layer 1"]
    F --> H["茶楼前廊与室内<br/>Y=1.38~1.40 / Layer 2<br/>立柱/外墙/门扉/茶桌木凳碰撞"]
```

## 2. 资产与场景改动清单

| 模块 | 修改文件 | 核心改动 |
| --- | --- | --- |
| 亲水木平台 GLB | [build_dock_pier.py](file:///Users/kaihe/projects/2dhd/assets_build/03_dock_boat/build_dock_pier.py) | 改写西侧栏杆：仅保留靠水前角短护栏 `(1.32,0.75,1.82)->(1.32,0.75,2.40)`；敞开 `Z∈[0.68,1.76]` 约 1.08m 宽入口；在 `X∈[1.14,1.32], Z∈[0.72,1.72]` 增设双阶低木踏板与红木门槛，并于北端 `Z=0.63` 增设雕花收口柱。用 Blender 5.3 重导并同步至 [waterside_dock_pier.glb](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/assets/models/waterside_dock_pier.glb)。 |
| 广场与道具动线 | [environment_builder.gd](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/scripts/environment_builder.gd) / [architecture_builder.gd](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/scripts/architecture_builder.gd) | 统一 `IslandCobblePlaza` 尺寸对齐西侧入口（无 UV 拉伸与共面闪烁）；将 `BarrelDeckL` 微调至 `(2.25, 0.75, 2.06)` 贴近前栏杆，确保西侧入口至青石阶动线宽敞顺畅。 |
| 角色碰撞体 | [player.tscn](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/scenes/player.tscn) | 根节点升级为 `CharacterBody3D`（`motion_mode=1`, `collision_layer=4`），新增 `CapsuleShape3D`（`radius=0.24`, `height=1.15`），完整保留 v3 路线 C `SpriteMesh` 与 `pixel_sprite_normal.gdshader`。 |
| 分层 3D 静态碰撞 | [collision_builder.gd](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/scripts/collision_builder.gd) | 按 `parts.json` 与 `architecture_builder.gd` 世界坐标构建 3 层 `StaticBody3D`：<br>• **Layer 1 (下层)**：茶楼石台基轮廓 `X∈[1.43,6.97], Z∈[-3.47,0.67]`（仅留中段石阶通道 `X∈[3.22,5.18]`）及台基右侧死胡同封堵 `X∈[6.95,7.65], Z∈[-0.95,0.67]`；全木箱 `CrateIsland_0/1`、`CrateDeckR_0/1/2`；酒桶 `BarrelDeckL/R`；落地灯 `PierLantern`；木平台护栏（避开西侧与栈桥入口）；拱桥南北石栏板；7 段木篱笆及岸线/栈桥防坠墙。<br>• **Shared (Layer 1\|2)**：青石阶左右垂带石护墙。<br>• **Layer 2 (上层)**：台基外沿防坠护墙、前廊寻杖栏杆与短转角栏杆、10 根立柱、茶楼四面外墙（留出正门洞 `X∈[3.50,4.90]`）、外摆双扇门扉、室内方茶桌与两张方木凳。 |
| 移动与双层切换 | [player_controller.gd](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/scripts/player_controller.gd) | 升级为 `CharacterBody3D.move_and_slide()`（`wall_min_slide_angle=0.0` 贴墙顺滑），依据 `in_teahouse_zone`（`X>=1.40, Z<=1.25, Y>=1.06`）自动切换 `collision_mask`（1 ↔ 2），彻底剔除右翼平台向 `-Z` 重叠台基的错误矩形，并实现拱桥/西侧踏板/石阶/栈桥平滑坡度采样。 |
| 回归与截屏集成 | [main.gd](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/scripts/main.gd) | 挂载 `CollisionBuilder.build(self)`，新增 `--verify-collision` 自动化物理回归模式及 `--capture-nav-main` / `--capture-nav-entry` / `--capture-nav-collision` 截屏模式。 |

## 3. 自动化门禁与实机验收结果

| 检查项 | 命令/方式 | 结果 |
| --- | --- | --- |
| Blender 5.3 GLB 数值 QA | `/opt/homebrew/bin/blender --background --factory-startup --python blender_qa_check.py -- --input .../waterside_dock_pier.glb --max-tris 20000 --pretty` | **PASS**：`7,768` 三角面（≤ 20,000），`0` 退化面、`0` ngons、`0` 严格非流形边、`errors: []` |
| Headless 物理回归 (`--verify-collision`) | `/opt/homebrew/bin/godot --headless --path demos/godot-cuihu --quit-after 4000 -- --verify-collision` | **PASS**：`[VERIFY_PASS] All 34 route & collision checks passed with zero clipping!`（20 个全连通路径点含拱桥顶 `Y=1.61`、西侧入口、石阶切换 `mask=1→2`、室内绕茶桌环行、下阶至栈桥末端 + 14 项 OBB/圆柱/墙体推撞断言全部零穿模） |
| Metal 实机 `1280x720` 截图与视觉复核 | `--windowed --resolution 1280x720` 截取并 `read_file` 逐帧检查 | **PASS**：零控制台报错，三张实机截图均无穿模、浮空与贴图闪烁：<br>• 全景图：[godot-cuihu-v4-nav-main.png](file:///Users/kaihe/projects/2dhd/files/godot-cuihu-v4-nav-main.png)<br>• 西侧入口特写：[godot-cuihu-v4-nav-entry.png](file:///Users/kaihe/projects/2dhd/files/godot-cuihu-v4-nav-entry.png)<br>• 右翼防穿模与室内视图：[godot-cuihu-v4-nav-collision.png](file:///Users/kaihe/projects/2dhd/files/godot-cuihu-v4-nav-collision.png) |
