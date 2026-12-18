---
name: godot-hd2d-collision-and-water
description: "Godot 4.7 layered 3D collision contract (CharacterBody3D + 34-check verify) and Layer 1/2 Planar Reflection + Reverse-Z water pipeline"
type: decision
created: 2026-12-17
updated: 2026-12-17
source_session: "0c4ae59a-077e-4177-99c9-13a79afa9887"
---

Godot 4.7 主力工程（`demos/godot-cuihu/`）建立了两项必须持续维护的核心运行时契约：
1. **分层 3D 物理碰撞与连通门禁**：`Player` 为 `CharacterBody3D`（`CapsuleShape3D` `radius=0.24`），`scripts/collision_builder.gd` 按 `parts.json` 世界坐标生成三组 `StaticBody3D`——`Layer 1`（左岸/拱桥/广场/西侧入口/木平台/木栈桥/茶楼石台基与右侧死胡同/箱桶/落地灯/护栏）、`Layer 1|2`（青石阶两侧垂带石）、`Layer 2`（茶楼前廊栏杆/立柱/外墙/门扉/室内茶桌凳），按高度阈值 `Y>=1.06` 自动切换 `collision_mask` 并以 `--verify-collision` 34 项断言守门。
2. **双视觉层平面倒影与 Reverse-Z 水体**：`scripts/water_system.gd` 以 `Y=0` 正交右手基（`det=+1`，严禁负缩放，关 DoF）同步镜像相机渲染 `PlanarReflectionViewport`，`shaders/cuihu_water.gdshader` 用 Godot 4.7 Reverse-Z `INV_PROJECTION_MATRIX` 计算水深与深度门控折射。所有水上实景放 **Layer 1**（主+反射相机可见），所有水下基座（`Y<=0.02`）、`PondBed`、`CuihuWater`、贴水飘雾、前景遮挡叶与 `GodRays` 必须放 **Layer 2**（仅主相机可见），防止水下几何遮挡倒影或前景叶侵入反射。

**Why:** 此前纯手写矩形导致右翼穿入茶楼台基与箱桶且无可见入口，而未分层的草岸水下盒体会挡住平面镜像相机、旧版 `floor(p*12)` 则产生粗糙马赛克与假条纹。
**How to apply:** 后续向 `demos/godot-cuihu/` 新增建筑、道具、NPC 或特效时，必须同步在 `collision_builder.gd` 注册碰撞并跑通 `--verify-collision`（34/34 零穿模）；新增水面/水下/贴屏特效放 Layer 2，水上实体放 Layer 1；并遵循 [[dual-engine-hd2d-architecture]] 与 [[local-toolchain-godot47]] 完成 Metal 实机审图。
