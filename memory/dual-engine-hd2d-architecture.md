---
name: dual-engine-hd2d-architecture
description: "Parallel Three.js and Godot 4.7 HD-2D prototypes for Cuihu Teahouse with unified pixel-art PBR and shadow contracts"
type: decision
created: 2026-12-16
updated: 2026-12-16
source_session: "7e6af96a-da28-42e4-a2e6-37e1624435c6"
---

项目在 `demos/threejs-cuihu/`（Vite + Three.js）与 `demos/godot-cuihu/`（Godot 4.7 Forward+）并行维护以《翠湖小筑》为蓝本的双引擎 HD-2D 对比原型，且在无 active IDE workspace 时并行 Worker 按目录隔离使用 `inherit` 工作区并避免并发 `git commit`。

**Why:** 并行对照可直观评估 WebGL 与原生引擎在像素锐度、实时光影、移轴景深与开发效率上的取舍；HD-2D 的真实质感高度依赖点采样一致、2D 角色轮廓投影与横向柔和波纹水面。
**How to apply:** 后续扩展场景或资产时统一保持 Nearest 采样与 PBR 法线/粗糙度配套、Three.js 2D 纸片配 `alphaTest + customDepthMaterial`、Godot `Sprite3D` 配 `shaded + ALPHA_CUT_OPAQUE_PREPASS`，并沿用 [[local-toolchain-godot47]] 验证流程。
