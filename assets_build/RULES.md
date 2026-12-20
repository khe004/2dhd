# 《翠湖小筑》Blender 5.3 拆分建模统一规范（RULES.md）

所有参与 `2dhd` 拆分建模的 Builder Worker 必须严格遵守本规范与 [`parts.json`](./parts.json)。

## 1. 真理源与边界
- **`parts.json` 是唯一尺寸真理源**：局部原点、坐标范围、桥面弧度公式、石阶起止高度、导出文件名与材质槽命名必须严格一致。
- **严禁越界修改**：每个 Worker 只允许在自己分配的 `assets_build/NN_xxx/` 目录内编写脚本与临时文件，最终导出物写到 `assets_build/exports/`，渲染预览写到 `assets_build/previews/`，交付报告写到 `files/YYYY-MM-DD-<slug>.md`。**严禁执行 `git add` / `git commit`**（避免并行 Worker 触发 `.git/index.lock` 冲突）。
- **坐标系铁律**：
  - Blender 内建 Z-Up，请把每个资产的**正面朝向 `-Y`**（即面向主相机的立面朝向 Blender `-Y`），底部贴齐 `Z = 0`（标注嵌地/吃水的部件除外）。
  - 导出调用 `bpy.ops.export_scene.gltf(filepath=..., export_format='GLB', export_yup=True, export_apply=True, export_materials='EXPORT', export_texcoords=True, export_normals=True, export_draco_mesh_compression_enable=False)`，导出后在 Godot 4.7 / Three.js 中自然变为 `+Y` 向上、正面朝 `+Z`！

## 2. Blender 5.3 (Apple Silicon Metal) 运行与 API 避坑
- 二进制固定使用：`/opt/homebrew/bin/blender --background --factory-startup --python <script.py>`。
- **Blender 5.3 材质贴图颜色空间铁律**：写入像素数据时务必先设置 `img.colorspace_settings.name = 'sRGB'`（BaseColor/Emission）或 `'Non-Color'`（Normal/Roughness），并设置纹理节点 `tex_node.interpolation = 'Closest'` 以保留 HD-2D 锐利像素颗粒；法线贴图通过 `ShaderNodeNormalMap` 连入 `Principled BSDF.Normal`。
- **纹理打包**：使用 `img.pack()` 将生成的像素 PNG 打包进 `.blend` 与 `.glb`，确保 `.glb` 独立自包含、导入 Godot 4.7 与 Three.js 无丢图。
- **材质复用**：可读取 `/Users/kaihe/projects/2dhd/demos/godot-cuihu/assets/textures/` 下已有像素 PBR 贴图作为基础参考，也可在本资产目录内生成更精致的高对比像素贴图并打包。
- **几何规范**：所有对象导出前 Apply Scale/Rotation（或 `export_apply=True`），法线朝外统一重算（`bmesh.ops.recalc_face_normals`），清理孤立顶点/退化面，杜绝 Z-fighting 重叠面。

## 3. 强制双门禁自检（缺一不可）
每个 3D 建模 Worker 在汇报 `@coordinator` 前必须完成：
1. **数值 QA 检查**：运行已安装的质检脚本验证所有导出的 `.glb`：
   ```bash
   /opt/homebrew/bin/blender --background --factory-startup \
     --python /Users/kaihe/.gemini/config/skills/blender-3d-pipeline/scripts/blender_qa_check.py -- \
     --input /Users/kaihe/projects/2dhd/assets_build/exports/<asset>.glb \
     --max-tris <budget_from_parts_json> --pretty
   ```
   确保三角面不超标、无严重非流形/退化面、接地 `Z_min` 符合 `parts.json` 接口要求。
2. **多视角渲染视觉自查**：用 Blender 5.3（Cycles CPU/Metal 32-48 spp 或 EEVEE，干净摄影棚光 + 中性浅灰背景）渲染每个资产的 **正面 + 3/4 主视角（模拟《翠湖小筑》俯视角度）+ 细节特写** 拼图预览，转为 `< 500 KB` JPG 保存到 `assets_build/previews/<section>_preview.jpg`，**亲自 `read_file` 查看预览图并与参考图逐项对比**，至少进行 1 轮几何/比例/材质打磨后再交付！

## 4. 像素密度统一（任务 #1 之后）
- Godot 实际使用的是 `demos/godot-cuihu/assets/models/` 下从 `.glb` 提取出来的 PNG，这些 PNG 已经被
  `assets_build/10_pixel_unify/pixel_unify.py` 统一到 0.0175 m/px 并调过色；`.glb` 里打包的仍是原始贴图（源）。
- 重新导出 `.glb` 后 Godot 不会覆盖已存在的 PNG。若删掉或覆盖了 PNG，处理记录 `processed.json` 的哈希会对不上，
  重跑 `--dump-pixel-density` + `pixel_unify.py` 即可，已处理过的贴图会被跳过，不会二次调色。
- 新资产交付前必须让 `scripts/run_checks.sh pixel-density` 通过。
