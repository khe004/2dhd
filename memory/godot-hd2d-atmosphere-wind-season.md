---
name: godot-hd2d-atmosphere-wind-season
description: "Godot 4.7 v6 runtime wind/season/weather shader pipeline (coupled bamboo/willow sway, indoor snow/rain exclusion box, Layer 2 particles, 36-check verify)"
type: decision
created: 2026-12-19
updated: 2026-12-19
source_session: "ab463409-a0fc-403b-b130-4b08b622ecde"
---

`demos/godot-cuihu/` 通过 `scripts/atmosphere_system.gd` 与 3 套运行时着色器（`nature_wind_season.gdshader`、`world_season_pbr.gdshader`、`weather_particle.gdshader`）在不改动原始 `.glb` 文件的前提下实现默认微风与正交的「四季(`C`) × 天气(`T`) × 昼暮(`L`)」系统，并受 `--verify-atmosphere`（36 项断言）回归门禁保护。

**Why:** 原始 Blender GLB 导出的 `StandardMaterial3D` 静止不动且无季节/积雪能力；在 `GlbLoader` 运行时自动按材质名分流升级为 `ShaderMaterial` 既保留全部 `filter_nearest` 与二值 `alpha_scissor` 像素锐利度，又零侵入原始 `.glb`。青竹竿与竹叶必须共用完全一致的 `pow(clamp(VERTEX.y/8.0,0,1),1.85)` + `NODE_POSITION_WORLD.xz` 主弯移防止大风脱竿；垂柳在 glTF 翻转 V 轴后以 `UV.y=0` 锁枝梢挂点、`UV.y=1` 飘拂末梢；茶楼室内必须共享 `x∈[1.85,6.55], z∈[-3.35,0.25], y<3.4` 防雪防湿与粒子剔除遮罩确保室内干爽。
**How to apply:** 任何新增户外植被或建筑 GLB 须遵循既有材质命名规约以便 `GlbLoader` 自动纳入风动/四季/覆雪管线；所有天气/季节飘落粒子必须置于 `WaterSystem.LAYER_MAIN_ONLY`（Layer 2）避免污染湖面反射，而植被/覆雪建筑/宫灯留于 Layer 1 实现实时倒影同步摇曳；改动氛围或水体后必须连跑 `--verify-collision`（34/34）、`--verify-actions`（39/39）与 `--verify-atmosphere`（36/36），参见 [[godot-hd2d-collision-and-water]] 与 [[dual-engine-hd2d-architecture]]。
