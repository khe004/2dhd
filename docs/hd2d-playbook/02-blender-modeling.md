# 02 Blender 建模管线

翠湖 Demo 的场景（茶楼、石拱桥、岸石、栈桥小舟、竹林垂柳、崖壁）全部用 Blender 5.3 **纯脚本**无头生成，
多个 AI 并行各做一块，最后在 Godot 里一次拼装零穿模、零浮空。关键是先立"尺寸契约"，再拆件并行。

## 1. 真理源：`parts.json` 尺寸契约

开建模前先写一份 `assets_build/parts.json`，每个分区一项，写清楚：

```json
{
  "id": "01_teahouse",
  "exports": ["assets_build/exports/teahouse.glb"],
  "engine_world_placement": {"position": [4.2, 0.71, -1.4], "rotation_deg": [0, 0, 0]},
  "envelope_engine_local_m": {"x": [-3.65, 3.65], "y": [-0.3, 5.55], "z": [-2.75, 3.15]},
  "interfaces": {
    "plinth_footprint_local": "x in [-2.70, 2.70], z in [-2.00, 2.00], top y=0.67",
    "front_steps_local": "5 级石阶 y 0.67 → 0.04，和临水平台齐平"
  },
  "material_slots": ["roof_tile", "wood_dark", "plaster", "..."],
  "tri_budget": 24000
}
```

- **坐标用引擎坐标写**（Y 向上，+Z 朝主相机），世界位置、包围盒、和别的分区的接口（台阶落点、桥面高度公式、柱网）都写成数。
- **材质槽名就是契约**：引擎按材质名关键字自动分流着色器（`leaves`→风动、`wood`/`stone`→四季覆雪、`lantern_emissive`→发光），名字错了效果就丢。
- 每个 Worker 只在自己的 `assets_build/NN_xxx/` 里写脚本，导出到 `assets_build/exports/`，预览到 `assets_build/previews/`。

## 2. 坐标系铁律

- Blender 是 Z-up：资产**正面朝 Blender `-Y`**，底部贴 `Z = 0`（标注嵌地 / 吃水的部件除外）。
- 导出 `export_yup=True` 后，进 Godot / Three.js 自动变成 +Y 向上、正面朝 +Z。
- 写脚本时统一用引擎坐标，内部转换：`eng_to_blender(x, y, z) = (x, -z, y)`（`tools/hd2d/blender/hd2d_blender.py`）。

## 3. 导出参数（固定）

```python
bpy.ops.export_scene.gltf(
    filepath=path, export_format="GLB", export_yup=True, export_apply=True,
    export_materials="EXPORT", export_texcoords=True, export_normals=True,
    export_draco_mesh_compression_enable=False)   # Godot 原生读，不要 Draco
```

用 `hd2d_blender.export_glb(path)`，参数已经封装好。无压缩 GLB 在 Godot 和 Three.js 里都能直接用。

## 4. 材质与贴图

- 程序化像素贴图（Python + numpy 生成 PNG），一个材质一组 `<prefix>_albedo / _normal / _roughness [/ _emission].png`。
- **色彩空间**：albedo、emission 设 `sRGB`；normal、roughness 设 `Non-Color`。
- **写像素顺序**（Blender 5.3 真坑）：先 `img.colorspace_settings.name = ...`，再 `img.pixels.foreach_set(...)`，
  反过来会把像素清零（渲染出纯黑）。`img.pixels` 存的是**线性**值，sRGB 颜色要先转线性。用 `hd2d_blender.new_image_from_srgb()`。
- 纹理节点 `interpolation = "Closest"`；`img.pack()` 打包，让 GLB 自包含。
- 找 BSDF 用 `n.type == "BSDF_PRINCIPLED"`，不要按节点名（本地化界面名字会变）。
- 5.x 改名：`Specular` → `Specular IOR Level`，`Emission` → `Emission Color`，`blend_method` → `surface_render_method`。
- 叶片：albedo 带二值 alpha，Godot 侧用 alpha scissor + 双面阴影（`SHADOW_CASTING_SETTING_DOUBLE_SIDED`）。

## 5. 几何与 UV

- 用 bmesh 拼几何：盒子、梁、车削体（灯笼、酒坛、柱础）、扫掠体（屋脊、栏杆）、挤出多边形。
  通用的盒子和车削体在 `hd2d_blender.py`，茶楼那套完整的（梁、扫掠、挤出）在 `assets_build/01_teahouse/bmesh_utils.py` 可以照抄。
- **UV 按世界尺寸投影**：`box_uv(faces, uv, tex_px)` 让 1 贴图像素 = 0.0175 m，所有资产天然同一颗粒，进引擎不用再修。
- 出 mesh 前清理：合并重点、删退化面、`recalc_face_normals` 统一朝外；不要有重叠面（Z-fighting）。
- 中式屋顶：凹曲面"举折"+ 四角飞檐起翘 + 一条条筒瓦瓦垄（真实几何，不是贴图）——这是"像不像"的关键，值得多花面数。
- 预算参考：场景小件 ≤ 3k 三角面，大建筑 ≤ 25k，一个画面总 DrawCall 控制在 80 以内。

## 6. 双门禁自检（交付前必须做）

1. **数值 QA**：
   ```bash
   blender --background --factory-startup --python tools/hd2d/blender/glb_qa.py -- \
       --input assets_build/exports/<asset>.glb --max-tris <预算> [--ground 0.0]
   ```
   检查三角面预算、材质数、非流形边、退化面、接地（世界空间最低点，别读 `obj.location.z`）、
   贴图是否 Closest、数据贴图是否 Non-Color、**每个材质的像素密度是否在 0.7x~1.45x**。最后一行 `[GLB_QA_PASS]` 才算过。
2. **多视角渲染预览**：正面 + 3/4 主视角（模拟游戏俯视角）+ 细节特写，拼成一张 < 500 KB 的 JPG 放 `assets_build/previews/`，
   **亲自看图**和参考图逐项比对，至少打磨一轮再交付。Cycles 预览 32~48 spp 足够，中性浅灰背景 + 干净棚光。

## 7. 引擎侧接入（Godot）

- GLB 放 `assets/models/`，Godot 导入时会把打包贴图提取成 PNG，这些 PNG 是引擎实际用的贴图（会被 `pixel_unify.py` 处理）。
- `GlbLoader` 实例化后按材质名把 `StandardMaterial3D` 升级成项目着色器（风动、四季覆雪），**不改原始 GLB**，见 [06 篇](06-godot-techniques.md)。
- 碰撞不从 GLB 生成，按 `parts.json` 的接口尺寸在 `collision_builder.gd` 里手写分层碰撞体，见 06 篇。
- 新资产交付顺序：`glb_qa.py` 通过 → 进引擎 → `--dump-pixel-density` + `pixel_unify.py` → `run_checks.sh` 全绿 → 1280×720 截图。

## 8. 无头 Blender 常用

```bash
BLENDER=${BLENDER:-$(command -v blender || echo /Applications/Blender.app/Contents/MacOS/Blender)}
"$BLENDER" --background --factory-startup --python build_xxx.py      # 建模
"$BLENDER" --background scene.blend --python render_preview.py       # 预览
```

- 5.x 已经没有 `BLENDER_EEVEE_NEXT`（叫 `BLENDER_EEVEE`）、`use_auto_smooth`（用 `shade_smooth_by_angle`）、`action.fcurves`（改分槽动作）。
- Apple Silicon 上 Cycles 默认走 CPU，要在 cycles 插件偏好里把设备设成 METAL。
- 导入带骨骼的 glTF 会多一个 `glTF_not_exported/Icosphere`，统计包围盒时要排除（`glb_qa.py` 已处理）。

出处：`assets_build/RULES.md`、`assets_build/parts.json`、`assets_build/01_teahouse/{materials,bmesh_utils,config}.py`、
`memory/blender-by-parts-asset-pipeline.md`、`files/2026-12-16-asset-0*.md`。
