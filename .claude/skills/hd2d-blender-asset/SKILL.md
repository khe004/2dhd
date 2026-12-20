---
name: hd2d-blender-asset
description: 用 Blender 5.3 无头脚本给 HD-2D 游戏建 3D 场景资产（建筑、桥、岩石、道具、植被）并导出 GLB、做质检和预览。要新建或修改 .blend/.glb 资产、写 bpy 建模脚本、拆件并行建模、或检查 GLB 是否合规时使用。
---

# HD-2D Blender 资产

规范全文：`docs/hd2d-playbook/02-blender-modeling.md`。辅助库：`tools/hd2d/blender/hd2d_blender.py`，质检：`tools/hd2d/blender/glb_qa.py`。

## 步骤

1. **写尺寸契约**：在 `assets_build/parts.json` 给这个资产加一项：世界位置、包围盒（引擎坐标，Y 上 +Z 朝相机）、
   和其他资产的接口尺寸（台阶落点、桥面高度、柱网）、材质槽名、三角面预算。材质名要包含引擎分流用的关键字（`leaves`、`wood`、`stone`、`roof_tile`、`*_emissive`…）。
2. **生成贴图**：Python 出像素 PNG，`<prefix>_albedo / _normal / _roughness [/ _emission].png`。尺寸按 57 px/m 估：1.12 m 平铺周期 = 64 px。
3. **建模脚本**（放 `assets_build/NN_<名字>/`）：
   ```python
   import sys, bmesh; sys.path.insert(0, "<repo>/tools/hd2d/blender")
   import hd2d_blender as hb
   hb.reset_scene()
   bm = bmesh.new(); uv = hb.ensure_uv(bm)
   hb.add_box_eng(bm, x0, x1, y0, y1, z0, z1, mat_idx=0, uv=uv, tex_px=64)   # 引擎坐标
   obj = hb.bmesh_to_object(bm, "prop_crate", [hb.pixel_pbr_material("crate_wood", tex_dir, "crate_wood")])
   hb.export_glb("assets_build/exports/prop_crate.glb")
   ```
   跑：`blender --background --factory-startup --python build_xxx.py`。复杂形状（梁、扫掠、挤出）参考 `assets_build/01_teahouse/bmesh_utils.py`。
4. **数值质检**（必须 `[GLB_QA_PASS]`）：
   ```bash
   blender --background --factory-startup --python tools/hd2d/blender/glb_qa.py -- \
       --input assets_build/exports/<asset>.glb --max-tris <预算> [--ground 0.0]
   ```
5. **视觉自查**：渲正面 + 3/4 游戏视角 + 细节特写，拼成 < 500 KB 的 JPG 放 `assets_build/previews/`，**自己打开看**，和参考图逐项比，至少改一轮。
6. **进引擎**：放进 Godot 工程，跑技能 `hd2d-pixel-art` 的密度流程和 `scripts/run_checks.sh`，碰撞按 parts.json 尺寸手写分层碰撞体，截 1280×720 实机图。

## 必守

- 正面朝 Blender `-Y`，底部贴 `Z=0`；导出 `export_yup=True, export_apply=True`，不要 Draco（`hb.export_glb` 已封装）。
- 贴图：先设 `colorspace_settings.name` 再 `foreach_set`；albedo/emission 用 sRGB，normal/roughness 用 Non-Color；节点 `interpolation="Closest"`；`img.pack()`。
- 找 BSDF 用 `n.type == "BSDF_PRINCIPLED"`；5.x 名字：`Specular IOR Level`、`Emission Color`、`surface_render_method`。
- 接地用世界空间顶点算（`hb.ground_z_min()`），别读 `obj.location.z`。
- 多个 AI 并行建模时每人只写自己的 `assets_build/NN_xxx/`，不并发 `git commit`。
