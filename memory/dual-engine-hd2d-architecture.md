---
name: dual-engine-hd2d-architecture
description: "Godot 4.7 locked as primary engine post-v3 (Three.js frozen at v3 baseline); unified pixel-art PBR, shadow, and inherit-workspace rules"
type: decision
created: 2026-12-16
updated: 2026-12-17
source_session: "0c4ae59a-077e-4177-99c9-13a79afa9887"
---

v1–v3 阶段在 `demos/threejs-cuihu/`（Vite + Three.js）与 `demos/godot-cuihu/`（Godot 4.7 Forward+）并行验证了双引擎 HD-2D 方案；v3 里程碑快照（tag `v3-cuihu-hd2d`）完成后，用户已拍板**锁定 Godot 4.7（`demos/godot-cuihu/`）为后续唯一主力开发引擎**，`demos/threejs-cuihu/` 保持 v3 冻结基线不再同步迭代（除非用户显式要求）。在无 active IDE workspace 时 Worker 统一使用默认 `inherit` 工作区并避免并发改写同文件或并发 `git commit`。

**Why:** 经实机对比，Godot 4.7 Forward+（Metal）在原生物理碰撞、实时平面反射、移轴景深、Shader 管线与完整游戏架构扩展上远胜 Web 原型，聚焦单引擎可避免双端重复投入并显著提升画面与玩法打磨深度。
**How to apply:** 后续所有场景修补、碰撞导航、水体升级、NPC 与玩法扩展均只针对 `demos/godot-cuihu/`（及共享的 `assets_build/` Blender 源工程）实施；保持 Nearest 采样、OpenGL 法线与轮廓阴影契约，并沿用 [[local-toolchain-godot47]] 实机截图验收流程。
