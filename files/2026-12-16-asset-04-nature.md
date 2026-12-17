# 04_nature 植被与山崖套件交付报告（《翠湖小筑》）

## 1. 交付概览与契约核验

基于 [`parts.json`](file:///Users/kaihe/projects/2dhd/assets_build/parts.json) 与 [`RULES.md`](file:///Users/kaihe/projects/2dhd/assets_build/RULES.md)，在 Blender 5.3.0（Apple M4 Metal）下完成 `04_nature` 全部 5 组无压缩标准 GLB 资产建模与像素 PBR 打包，彻底替换原原型中的平顶垂柳、方盒/圆锥山崖与圆球灌木。

| 导出文件 | 节点名称 | 材质槽（采样/透明模式） | 三角面 | DrawCalls | 尺寸 (`X × Y × Z_m`，Y-up 转换前 Blender Z) | `Z_min` (m) | 体积 (KB) | QA 结果 |
| :--- | :--- | :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| [willow_left.glb](file:///Users/kaihe/projects/2dhd/assets_build/exports/willow_left.glb) | `Willow_Left_Trunk`, `Willow_Left_Foliage` | `mat_willow_bark` (OPAQUE), `mat_willow_leaves` (MASK, doubleSided) | 1,596 | 2 | `4.52 × 4.84 × 5.21` | -0.1497 | 110.66 | PASS (0 errors) |
| [willow_right.glb](file:///Users/kaihe/projects/2dhd/assets_build/exports/willow_right.glb) | `Willow_Right_Trunk`, `Willow_Right_Foliage` | `mat_willow_bark` (OPAQUE), `mat_willow_leaves` (MASK, doubleSided) | 1,596 | 2 | `5.02 × 5.00 × 5.63` | -0.1507 | 110.55 | PASS (0 errors) |
| [bamboo_cluster.glb](file:///Users/kaihe/projects/2dhd/assets_build/exports/bamboo_cluster.glb) | `Bamboo_Culms`, `Bamboo_Leaves` | `mat_bamboo_stalk` (OPAQUE), `mat_bamboo_leaves` (MASK, doubleSided) | 4,726 | 2 | `3.88 × 3.83 × 9.51` | 0.0000 | 186.98 | PASS (0 errors) |
| [cliff_kit.glb](file:///Users/kaihe/projects/2dhd/assets_build/exports/cliff_kit.glb) | `Cliff_Left`, `Cliff_Gorge`, `Cliff_Right` | `mat_cliff_rock` (OPAQUE), `mat_cliff_moss` (OPAQUE) | 3,510 | 6 | `26.18 × 5.68 × 9.90` | 0.0000 | 282.73 | PASS (0 errors) |
| [shrub_kit.glb](file:///Users/kaihe/projects/2dhd/assets_build/exports/shrub_kit.glb) | `Shrub_01`, `Shrub_02`, `Shrub_03` | `mat_shrub_leaves` (MASK, doubleSided) | 360 | 3 | `3.92 × 1.07 × 0.79` | 0.0000 | 20.48 | PASS (0 errors) |
| **合计** | — | 全部采样器 `magFilter=9728` (Nearest) | **11,788 / 26,000** | 15 | — | — | **711.40** | **5/5 PASS** |

## 2. 资产设计要点与视觉迭代

```
[像素纹理生成 gen_textures.py] ─▶ [Blender 5.3 建模 build_nature.py] ─▶ [GLB 导出 + QA 校验]
                                                                                │
[第二轮重导出 & 458KB 预览定版] ◀─ [修枝梢/重塑三峰崖/填灌木芯] ◀─ [首轮 Cycles Metal 自检]
```

- **左右双垂柳（`willow_left.glb` / `willow_right.glb`）**：
  - 多段扭曲沟壑树干 + 5 条抓地根盘（下探至 `Z = -0.15m` 贴合坡岸）+ 5 支错落分叉主枝与二级细枝。
  - 采用三层（冠顶弧盖、中层树裙、下垂柳丝）横向微弧凹面的 3D 柳叶丝带网格 + `128×256` 穹顶弧冠透明像素柳叶贴图（零水平平顶边），呈现自然饱满的柔和弧冠。
- **青竹丛（`bamboo_cluster.glb`）**：
  - 5 根高矮微倾各异的竹竿（竿高 `5.65m ~ 8.15m`），每节均带立体凸起竹节环，中上部生出微倾细侧枝并挂接双层弧形竹叶簇面片，保留中国水墨竹林的疏朗透光层次。
- **层次中式悬崖套件（`cliff_kit.glb`）**：
  - `Cliff_Left`、`Cliff_Gorge`、`Cliff_Right` 均采用 3 座错落互锁的多岩柱体量重构（含 `Cliff_Gorge` 中央瀑布凹槽），结合陡峭竖向节理裂隙、阶梯岩台与顶面厚青苔草坡，彻底告别方块与单锥体形态。
- **有机灌木套件（`shrub_kit.glb`）**：
  - `Shrub_01..03` 由外裙外倾叶簇、核心十字交叉立片与顶部拱盖叶片共同构成（彻底消除圆球与俯视空心环洞），采用 `alphaMode=MASK` 硬边裁切以支持 HD-2D 清晰投影。

### 首轮视觉自检与迭代改进
1. **柳树顶枝穿帮修复**：首轮预览发现双柳右上方细枝梢穿出弧冠，已内收并压低枝梢高度，使枝干完全隐入冠内、仅在树冠下方透气可见。
2. **悬崖去锥化重构**：首轮单锥体悬崖顶部尖耸且中腰苔带过窄，重构为 3 柱错落平顶岩台 + 厚实苔坡帽，更贴合参考图层次感。
3. **灌木核心补实 & 竹叶疏朗度调整**：首轮 3/4 俯视角下灌木中心出现微弱空心环，已增加核心十字立体叶片簇；竹叶簇从密集挂接调整为错节留白，提升光影穿透感。

## 3. 脚本与预览产物索引

- 像素纹理生成脚本：[gen_textures.py](file:///Users/kaihe/projects/2dhd/assets_build/04_nature/gen_textures.py)（产出 `04_nature/textures/*.png`，全部已打包进 GLB）
- Blender 5.3 建模与导出脚本：[build_nature.py](file:///Users/kaihe/projects/2dhd/assets_build/04_nature/build_nature.py)
- Cycles Metal 多视角渲染与拼图脚本：[render_preview.py](file:///Users/kaihe/projects/2dhd/assets_build/04_nature/render_preview.py)、[stitch_preview.py](file:///Users/kaihe/projects/2dhd/assets_build/04_nature/stitch_preview.py)
- 多视角渲染预览图：[04_nature_preview.jpg](file:///Users/kaihe/projects/2dhd/assets_build/previews/04_nature_preview.jpg)（458 KB）
