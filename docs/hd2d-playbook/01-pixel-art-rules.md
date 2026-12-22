# 01 像素美术规范

HD-2D 最容易翻车的地方不是光影，而是**同一画面里像素颗粒大小不一**：角色是粗颗粒像素画，
背后的茶楼却是细腻贴图，一看就是两套东西拼起来的。翠湖 Demo 在任务 #1 前，场景贴图密度相差 40 多倍
（0.0008 ~ 0.037 m/px），统一之后画面才"像一个世界"。

## 1. 一个数统一全场：像素密度

**1 个贴图像素 = 0.0175 米**（≈57 px/m）。这个数来自角色：精灵 `PIXEL_SIZE = 0.0175`，
64×96 格子里站立身高约 70 px ≈ 1.2 m，正好是《逸剑》那种 Q 版比例。

- 角色是基准，场景、道具、植被、敌人、地格全部对齐它。
- 换项目时先定角色格子和身高，再算 `PIXEL_SIZE = 目标身高(米) / 身高像素`，其余全部跟着走。
- 引擎里所有"米/像素"计算都走同一个常量（Godot：`TextureLoader.WORLD_PIXEL_SIZE`），不要在各处写魔法数。

### 允许的偏差：0.7x ~ 1.45x

贴图只按 **2 的整数次幂**缩放（÷4、÷2、×2…），因为贴图里常有按行分区的图集（木箱上下两段、木桩青苔带），
整数倍块平均才能保证每个新像素正好对应原图一个方块、分区边界不漂移、平铺无接缝。代价是最终密度会落在目标的
0.71x ~ 1.41x，门禁放宽到 0.7x ~ 1.45x（最多差半档，屏幕上看不出来）。

### 三种贴图怎么对齐

| 类型 | 怎么对齐 | 工具 |
| :- | :- | :- |
| UV 贴图（建筑、道具、植被） | 离线重采样贴图本身 | `tools/hd2d/pixel/pixel_unify.py` |
| 三平面地形（草地、石板、崖壁） | 不动贴图，用 `uv1_scale = 1 / (贴图宽px × 0.0175)` | `TextureLoader.pixel_uv_scale(w)` |
| 新建模资产 | 建模时就按 57 px/m 出 UV | `hd2d_blender.box_uv(tex_px=…)` |

> 注意：老的 `assets_build/parts.json` 里写的 `texel_density_px_per_meter: 32` 是任务 #1 之前的值，**以 0.0175 m/px 为准**。

### 豁免

- 招牌 / 匾额**不豁免**：用 `tools/hd2d/pixel/plaque_tool.py` 按实物尺寸直接出图，见下面「场景里的字」。
- **角色、敌人精灵和 UI 图标**：它们本身就是基准，不参与场景审计（按文件名前缀排除）。
- 豁免名单在审计脚本（`EXEMPT`）和离线脚本（`--skip`）两边要保持一致。

### 场景里的字：毛笔字实体牌子

- 匾额、招牌、幌子、路牌一律用 `plaque_tool.py` 出图：随仓库的 OFL 毛笔楷书、0.0175 m/px、底色 / 半色 / 实笔三档。
  不用系统字体（宋体、黑体是打印字，系统字体也不许再分发）。工具遇到缺字会报错，不会换成别的字体。
- 一个字至少 18 px 高（约 0.32 m），四字匾牌面取 2.1 × 0.56 m 起。贴图尺寸必须等于牌面实物尺寸，否则字会被压扁。
- 地名和出口不用悬空的 `Label3D`：它半透明、不写深度，景深会按背后的远景把字虚掉。做成不透明的实体牌子。
- 匾要挂在檐口下沿附近。镜头俯看时，紧贴墙面的匾会被屋檐挡住。
- 重新导出 GLB 后，Godot 会把变过的贴图重新提取，并把 `.import` 改回 `mipmaps/generate=true`，记得改回 `false`。

## 2. 采样：一律 Nearest，关 mipmap

- Godot：材质 `texture_filter = NEAREST`；着色器采样器写 `filter_nearest`；`.import` 里 `mipmaps/generate=false`、无损压缩。
  门禁会检查着色器里不能出现 `filter_linear` 的贴图采样（倒影 / 屏幕纹理除外）。
- Blender：图像纹理节点 `interpolation = "Closest"`，导出 glTF 后变成 NEAREST 采样器。
- 叶片、栏杆镂空用 **alpha scissor（阈值 0.42~0.5）+ 二值 alpha**，不要半透明混合：半透明会排序错乱，也会让像素边发虚。
- Godot 工程设置 `textures/canvas_textures/default_texture_filter=0`（UI 像素也锐利）。

## 3. 调色：国风低饱和

场景 albedo 统一过一遍 `pixel_unify.py` 的 `grade()`：

- 黄绿（60~110°）往青绿推 10~14°，越黄推得越多；
- 绿色饱和度 ×0.78、明度 ×0.94，其他颜色饱和度 ×0.88；
- 全局饱和度上限 0.62；
- 最后按贴图大小量化到 12 / 20 / 28 色（≤32² / ≤96² / 更大），**无抖动**（抖动在 3D 里会闪）。
- 调色板只用可见像素（A ≥ 128）拟合，透明背景不占色槽。

色彩方向：青绿、黛灰、暖木、朱红点缀。新资产先对照已有截图和参考游戏实机截图，不要凭感觉加饱和。
换题材（比如西幻、赛博）时只改 `grade()` 里的色相推移和饱和上限，流程不变。

## 4. 缩放算法细节（为什么这么做）

- **缩小**用整块平均（BOX），再按原图亮度标准差把对比拉回来（最多 1.8 倍），不然木纹、石缝的暗线会被平均掉。
- **放大**用最近邻，再在新的 1×1 网格上叠一层确定性颗粒（强度 0.07），让放大后的大色块也有和角色一样细的颗粒。
- 带 alpha 的贴图用**预乘 alpha**缩放，避免透明边缘的脏色渗进来，然后 alpha 二值化。
- 法线贴图解码成向量后再缩放、再归一化，不能直接按颜色平均。
- 同名 `_albedo / _normal / _roughness / _emission` 一组一起缩放，保证像素对齐。
- 处理结果的 sha256 记进 manifest，**重复运行跳过已处理的组**（不会二次褪色、二次缩放）。

## 5. 流程（新增或修改任何美术资产后）

```bash
# 1. 导出实测密度（Godot 门禁里的 --dump-pixel-density 模式）
godot --headless --path <proj> -- --dump-pixel-density=/tmp/density.json
# 2. 离线统一（先 --dry-run 看计划）
python3 tools/hd2d/pixel/pixel_unify.py /tmp/density.json --root <proj> \
    --manifest assets_build/pixel_unify_processed.json --skip <招牌贴图名> --dry-run
python3 tools/hd2d/pixel/pixel_unify.py /tmp/density.json --root <proj> \
    --manifest assets_build/pixel_unify_processed.json --skip <招牌贴图名>
# 3. 门禁
scripts/run_checks.sh pixel-density
# 4. 1280×720 实机截图，对比改前改后
```

审计口径（`pixel_density_audit.gd`）：遍历所有 `MeshInstance3D`（包括隐藏的战斗场地），对每个三角形算
`sqrt(世界面积 / UV 像素面积)`，按**世界面积加权取中位数**，避免小零件把大面的密度带偏；跳过 UV 退化的三角形（纯色块）。

## 6. 常见坑

- GLB 重新从 Blender 导出后，Godot **不会覆盖**已经提取出来的 PNG；如果覆盖了，manifest 哈希对不上，重跑脚本即可。
- `.glb` 里打包的仍是原始贴图（源），引擎用的是提取后统一过的 PNG。所以 `glb_qa.py` 对旧 GLB 报密度不合格是正常的，新资产要在建模时就做对。
- 个别贴图缩小后整体发浅（例如木箱暗面原来采到一像素宽的木缝），用 `--value-scale <完整文件名>=0.72`（例如 `prop_crate_crate_wood_albedo.png=0.72`）单独压明度。

出处：任务 #1（PR 3）`assets_build/10_pixel_unify/pixel_unify.py`、`demos/godot-cuihu/scripts/pixel_density_audit.gd`、
`texture_loader.gd`、`memory/hd2d-pixel-density-standard.md`、`files/2026-12-20-pixel-art-unify.md`。
