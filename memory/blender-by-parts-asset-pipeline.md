---
name: blender-by-parts-asset-pipeline
description: "Blender 5.3 parts-based HD-2D asset pipeline: uncompressed Y-up GLBs with Closest textures + binary-alpha 2D sprites shared by Godot 4.7 and Three.js"
type: decision
created: 2026-12-16
updated: 2026-12-16
source_session: "7e6af96a-da28-42e4-a2e6-37e1624435c6"
---

商业级 HD-2D 场景采用「真理源契约 + 拆分精建 + 同资产双引擎总装」流水线：由 `assets_build/parts.json` 与 `RULES.md` 锁定世界坐标、桥拱抛物线、石阶高度与材质槽名，并行通过 Blender 5.3 产出标准无压缩 Y-up `.glb`（正面朝 Blender `-Y`、贴图设 `Closest` 并 `img.pack()`、`export_draco_mesh_compression_enable=False`）与纯二值 Alpha (`0/255`) 2D 精灵表，过 `blender_qa_check.py` 数值 QA 与多视角预览审查后，直接总装进 Godot 4.7 与 Three.js。

**Why:** 代码程序化几何体存在明显积木感上限；拆分建模配合 `parts.json` 接口契约能让多路并行 Worker 零穿模、零浮空交付商业级建筑/植被/道具，而无压缩标准 GLB 与纯二值 Alpha PNG 可被 Godot 4.7 与 Three.js 原生免转换共享。
**How to apply:** 新增建筑、角色或场景区块时先扩充 `assets_build/parts.json`（坐标/预算/材质槽），按模块派发 Blender 5.3 Builder 与 2D 像素精灵任务，导入双引擎时统一保留 GLB 校准 UV 并强制 `Nearest` 采样与透明叶面双面剪裁阴影；参见 [[dual-engine-hd2d-architecture]] 与 [[local-toolchain-godot47]]。
