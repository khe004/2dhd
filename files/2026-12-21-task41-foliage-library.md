# 任务 #41 交付报告：共用 HD-2D 植物库

- **分支 / PR**：`gemini/foliage-library` / [PR #34](https://github.com/khe004/2dhd/pull/34)
- **基准**：`origin/master` (`3ca1517`)
- **范围声明**：新增共用植物库资产、目录、着色器角色扩展、独立验证门禁与展台实拍模式；**未改动任何现有地图摆放**（摆放由 #40 和第三批场景任务接入）。

## 1. 交付概览

| 维度 | 结果 |
| :--- | :--- |
| 植物 GLB 总数 | **19 件**（古松 3 / 杉树 2 / 红枫 3 / 垂柳 2 / 灌木 3 / 野花 2 / 高草 2 / 蕨类 2） |
| 像素贴图与导入 | 29 张原创源贴图（`assets_build/41_foliage_library/textures/`），63 张 `fol_*.png.import` 全部 `compress/mode=0`、`mipmaps/generate=false` |
| 像素密度 | 全部 **0.0175 m/px** 档位（`pixel_unify.py` 实测 37 组原生 0.83x–1.09x，0 张需缩放） |
| 色彩与 Alpha | 全部二值 Alpha `0/255`，国风低饱和量化 `HSV sat ≤ 0.62` |
| 贴地原点契约 | 乔木 `min_y ∈ [-0.072, -0.059]`（要求 `[-0.10, -0.01]`）；灌木花草 `min_y = -0.028`（要求 `[-0.04, 0.00]`） |
| 风动与四季兼容 | `glb_loader.gd` + `nature_wind_season.gdshader` 增量扩展 `veg_type 5..8`（松杉常绿不红、红枫、花草蕨类、树干微摆），垂柳保持 `UV.y=0` 枝梢挂点锁定 |
| 回归门禁 | **24 / 24 套全绿，1,247 / 1,247 项断言通过**（含新增 `foliage-lib` 69/69） |
| Blender QA | 19 / 19 通过 `blender_qa_check.py` |

## 2. 19 件资产目录表（实测尺寸）

数据真理源：`demos/godot-cuihu/data/foliage_catalog.json`

| GLB | 类别 | 物种 | 高度 | 冠幅半径 | 干半径 | 嵌地深度 | 三角面 | 像素密度 (`m/px`) |
| :--- | :- | :- | :- | :- | :- | :- | :- | :--- |
| `fol_pine_tall.glb` | tree | pine | 7.14m | 3.00m | 0.181m | 0.072m | 1658 | pine_bark:0.0174, pine_needles:0.0173, pine_needles_b:0.0151 |
| `fol_pine_gnarled.glb` | tree | pine | 5.27m | 3.65m | 0.197m | 0.072m | 1510 | pine_bark:0.0175, pine_needles:0.0186, pine_needles_b:0.0172 |
| `fol_pine_young.glb` | tree | pine | 3.70m | 2.02m | 0.117m | 0.069m | 1096 | pine_bark:0.0175, pine_needles:0.0154, pine_needles_b:0.0145 |
| `fol_fir_spire.glb` | tree | fir | 7.30m | 1.61m | 0.162m | 0.072m | 2906 | fir_bark:0.0178, fir_needles:0.0198 |
| `fol_fir_slender.glb` | tree | fir | 5.65m | 1.61m | 0.136m | 0.072m | 2178 | fir_bark:0.0178, fir_needles:0.0175 |
| `fol_maple_full.glb` | tree | maple | 5.58m | 3.19m | 0.168m | 0.072m | 1486 | maple_bark:0.0175, maple_leaves:0.0196 |
| `fol_maple_lean.glb` | tree | maple | 4.45m | 3.67m | 0.146m | 0.072m | 1208 | maple_bark:0.0174, maple_leaves:0.0185 |
| `fol_maple_sapling.glb` | tree | maple | 3.19m | 2.06m | 0.090m | 0.059m | 814 | maple_bark:0.0175, maple_leaves:0.0173 |
| `fol_willow_weeping.glb` | tree | willow | 5.30m | 3.30m | 0.213m | 0.072m | 1546 | willow_bark:0.0174, willow_leaves:0.0191, willow_crown:0.0183 |
| `fol_willow_bank.glb` | tree | willow | 4.24m | 3.92m | 0.179m | 0.072m | 1338 | willow_bark:0.0174, willow_leaves:0.0183, willow_crown:0.0183 |
| `fol_bush_round.glb` | bush | bush_round | 1.08m | 0.65m | 0.000m | 0.028m | 194 | shrub_bark:0.0183, shrub_leaves:0.0176 |
| `fol_bush_sprawl.glb` | bush | bush_sprawl | 0.70m | 0.90m | 0.000m | 0.028m | 202 | shrub_bark:0.0173, shrub_leaves:0.0171 |
| `fol_bush_berry.glb` | bush | bush_berry | 1.15m | 0.65m | 0.000m | 0.028m | 202 | shrub_bark:0.0183, shrub_berry_leaves:0.0180 |
| `fol_wildflower_white.glb` | flower | wildflower_white | 0.55m | 0.37m | 0.000m | 0.028m | 48 | wildflower_white:0.0171 |
| `fol_wildflower_gold.glb` | flower | wildflower_gold | 0.53m | 0.39m | 0.000m | 0.028m | 56 | wildflower_gold:0.0166 |
| `fol_tallgrass_clump.glb` | grass | tallgrass_clump | 0.80m | 0.57m | 0.000m | 0.028m | 56 | tallgrass_clump:0.0175 |
| `fol_tallgrass_reed.glb` | grass | tallgrass_reed | 1.73m | 0.45m | 0.000m | 0.028m | 72 | tallgrass_reed:0.0178 |
| `fol_fern_broad.glb` | fern | fern_broad | 0.67m | 0.97m | 0.000m | 0.028m | 132 | fern_broad:0.0176 |
| `fol_fern_small.glb` | fern | fern_small | 0.46m | 0.63m | 0.000m | 0.028m | 96 | fern_small:0.0179 |

## 3. 1280×720 展台实拍（Godot 4.7.2 Forward+/Metal）

- **全量总览（19 件双排比例对比）**：`files/foliage_lib/task41_overview.png`
- **乔木专拍（10 件古松/杉树/红枫/垂柳）**：`files/foliage_lib/task41_trees.png`
- **地被专拍（9 件灌木/野花/高草/蕨类）**：`files/foliage_lib/task41_groundcover.png`
- **18° 斜坡贴地验证（根基微沉零浮空）**：`files/foliage_lib/task41_slope.png`

## 4. 关键审图与打磨迭代

1. **贴图阶段**：将松树皮从规则砖块感改为纵向拉长的鱼鳞松皮；将杉针从实心椭圆刷重绘为张开羽状三角枝片；加密枫叶与灌木叶簇；将芦苇花穗从圆球改为随风轻斜的羽状芦花；柔化垂柳顶缘。
2. **几何阶段（首轮实拍）**：修正杉树叶卡倾角（`48°~66°` → `14°~30°` 外展，枝棍内缩消除穿出），插值中段补齐 10 层/8 层羽状枝轮；加密红枫枝梢叶簇并收紧散布半径消除悬空孤卡；下沉并圆化垂柳穹顶叶卡；修正树皮圆周 UV 系数（`0.024` → `0.0175 m/px`）。
3. **展台阶段**：隐藏全部 `CanvasLayer` 去除右上角任务栏干扰，拉开 `trees` 与 `groundcover` 机位使全部资产完整入镜。
4. **二轮精修（审图意见 #12，仅改 2 棵垂柳，其余 17 件零改动）**：重绘 `fol_willow_leaves_albedo.png` 上缘为参差弧形细叶（彻底消除齐平横边），新增柔和圆润穹顶叶簇贴图 `fol_willow_crown_albedo.png`（64×64，0.0175 m/px，二值 Alpha、`sat≤0.62`）覆盖枝肩与垂帘挂点；`fol_willow_weeping` / `fol_willow_bank` 保持 `UV.y=0` 枝梢挂点锁定与贴地契约，`pixel_unify` 仅更新 4 组柳树贴图（1.04x–1.09x，跳过 33 组），24/24 门禁 1247/1247 全绿，重拍 4 张实机图确认垂柳穹顶圆润无方边。

## 5. 接入与复现命令

```bash
# 重新生成纹理与 19 件 GLB
python3 assets_build/41_foliage_library/gen_textures.py
/opt/homebrew/bin/blender --background --factory-startup --python assets_build/41_foliage_library/build_foliage.py

# 像素统一与全量回归门禁
godot --headless --path demos/godot-cuihu -- --dump-foliage-density=/tmp/fol_density.json
python3 assets_build/10_pixel_unify/pixel_unify.py /tmp/fol_density.json
scripts/run_checks.sh

# 独立展台实拍（4 张）
godot --windowed --resolution 1280x720 --path demos/godot-cuihu -- --capture-foliage-lib=out.png,overview
```

## 6. 版权与来源

全部 29 张像素贴图、19 件 Blender GLB、目录与 GDScript 验证脚本均由本项目程序化原创生成，零外部素材。
