---
name: hd2d-character-sprite-normal-pipeline
description: "Route C AI pixel sprites (magenta-key + phase-locked cleanup) with OpenGL tangent normal maps integrated into Godot 4.7 and Three.js"
type: decision
created: 2026-12-16
updated: 2026-12-16
source_session: "7e6af96a-da28-42e4-a2e6-37e1624435c6"
---

角色纸片人选定路线 C（内置 `image-generator` 纯品红 `#FF00FF` 4×4 原稿 → 四边洪泛去背 + 相位锁定原生像素网格采样 + EPX + 全局 42 色量化 + 16 帧脚底锁 `y=92` + OpenGL 切线法线图 `+X右/+Y上/+Z前`）作为当前《翠湖小筑》双引擎标准；同时在 `assets_build/06_char_3d2px/swordsman_3d.blend` 保留路线 B 30 骨 3D 转 2D 管线备用于未来大规模连招/换装扩充。

**Why:** 路线 C 的画师级像素神韵与原画 1:1 契合，搭配 OpenGL 切线空间法线贴图后，在茶楼暖灯笼与栈桥落地灯下可呈现媲美商业 HD-2D 的立体侧光层次；纯品红底杜绝了绿幕误抠玉佩与溢色边；此外 Worker 线程无 `invoke_subagent` 且 shell `GEMINI_API_KEY` 返回 HTTP 402，须由 Coordinator 接力生成原稿。
**How to apply:** 新增 NPC 或角色时由 Coordinator 调 `image-generator` 产出 `#FF00FF` 4×4 原稿交 Worker 复用 `assets_build/07_char_ai_sprite/clean_and_normalize_sprite.py` 清洗；Godot 4.7 统一挂载 `shaders/pixel_sprite_normal.gdshader`（`QuadMesh` + Y-Billboard + `hint_normal, filter_nearest` + 无损关闭 mipmap）；Three.js 统一为 `normalMap` 设 `THREE.NoColorSpace` + `NearestFilter` 并与 `map` 及 `customDepthMaterial` 每帧同步 UV offset；参见 [[blender-by-parts-asset-pipeline]] 与 [[local-toolchain-godot47]]。
