# Godot 4.7《翠湖小筑》v2 精品资产总装交付报告

> 本次总装将 Blender 5.3 产出的第一波 5 组共 12 个无压缩 Y-up GLB 模型与商业级 2D 像素精灵贴图完整接入 `demos/godot-cuihu/`，彻底取代初版代码积木，并通过 Metal 4.0（Apple M4）实机渲染完成构图、灯光、接缝与景深迭代打磨。

## 1. 资产接入与场景架构

```mermaid
flowchart LR
  A["assets_build/exports/*.glb (12个)"] --> B["demos/godot-cuihu/assets/models/"]
  C["assets_build/exports/textures/*.png"] --> D["demos/godot-cuihu/assets/textures/"]
  B --> E["GlbLoader (glb_loader.gd)"]
  E --> F["ArchitectureBuilder"]
  E --> G["EnvironmentBuilder"]
  D --> G
  D --> H["PlayerController + player.tscn"]
  F --> I["Main (昼/暮光影 + 水面波纹 + 移轴景深)"]
  G --> I
  H --> I
```

### 1.1 已总装文件清单

| 类别 | 目标路径 | 说明 |
| :--- | :--- | :--- |
| 通用 GLB 加载器 | [glb_loader.gd](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/scripts/glb_loader.gd) | 统一遍历网格强制 `TEXTURE_FILTER_NEAREST`、叶面双面+`ALPHA_SCISSOR`+双面投影、拆件复位与发光材质收集 |
| 建筑总装脚本 | [architecture_builder.gd](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/scripts/architecture_builder.gd) | 实例化 `teahouse.glb`、`stone_arch_bridge.glb`、`waterside_dock_pier.glb`、`wooden_boat.glb` 及 `prop_crate/barrel/fence_seg.glb` |
| 环境总装脚本 | [environment_builder.gd](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/scripts/environment_builder.gd) | 实例化 `willow_left/right.glb`、20 丛 `bamboo_cluster.glb`、拆分 `cliff_kit.glb`/`shore_rock_kit.glb`/`shrub_kit.glb`、荷塘花苞与前景草丛 |
| 角色控制器与场景 | [player_controller.gd](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/scripts/player_controller.gd)、[player.tscn](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/scenes/player.tscn) | 适配 `256x384`（`64x96`/帧、脚底 `y=92`）白衣侠客精灵表，`pixel_size=0.014`、`offset.y=45`、`ALPHA_CUT_OPAQUE_PREPASS` |
| 主控与昼暮光影 | [main.gd](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/scripts/main.gd) | 联动 `Lantern_0..3`、`PierLantern`、室内暖光、`mat_lattice_emissive`、`mat_lantern_emissive`、`mat_plaque_cuihu` 与天空盒/水面反光 |
| 瀑布着色器 | [waterfall.gdshader](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/shaders/waterfall.gdshader) | 顶缘柔化渐变避免高曝光白框接缝，贴合 `Cliff_Gorge` 峡口倾泻 |

## 2. 坐标与材质契约对齐详情

1. **核心建筑与平台贴合**：
   - `teahouse.glb` 置于 `(4.2, 0.71, -1.4)`，其前石阶 `y=1.38 -> 0.75` 严丝合缝衔接 `waterside_dock_pier.glb`（置于 `(4.2, 0.0, 1.4)`，平台顶 `y=0.75`、木栈桥顶 `y=0.72`）。
   - `stone_arch_bridge.glb` 置于 `(-3.2, 0.0, 1.6)`，桥面高度公式 `y = 0.67 + 0.94 * (1 - ((x + 3.2)/2.6)^2)` 与 `PlayerController.sample_walkable_height` 完全一致；`IslandCobblePlaza` 与 `LeftPath` 顶面分别修正为 `0.72` 与 `0.67`。
   - `wooden_boat.glb` 置于 `(3.45, 0.05, 4.15)`、`rotation_degrees=(0, -24, 0)`，保留波浪轻摇动画。
2. **材质与光影规则**：
   - 全部 GLB `StandardMaterial3D` 强制 `TEXTURE_FILTER_NEAREST`，保留高清像素 PBR 锐度。
   - `mat_willow_leaves` / `mat_bamboo_leaves` / `mat_shrub_leaves` 强制 `CULL_DISABLED` + `TRANSPARENCY_ALPHA_SCISSOR`（阈值 `0.45`）+ `SHADOW_CASTING_SETTING_DOUBLE_SIDED`。
   - `Lantern_0..3` 与 `PierLantern` 节点精准挂接暖色 `OmniLight3D`，并与 `cuihu_water.gdshader` 水面波光反射坐标对齐。
3. **侠客精灵与荷塘升级**：
   - `swordsman_sheet.png`（`256x384`）采用 `pixel_size = 0.014`、`offset = Vector2(0, 45)`，角色身高 `1.344m`、脚底像素精确贴合 `y = 0.0`，在石路/拱桥/石阶/木平台及茶室内部地面均零浮空、零埋脚并投射完整实时阴影。
   - 荷塘新增 `lotus_bud.png` 粉荷花苞与 `lotus_flower.png`、`lotus_pad.png` 错落分布；`bush_fg.png` 前景草丛精准置于主相机近景焦外区域形成移轴微缩画框。

## 3. 验证结果与视觉打磨迭代

| 检查项 | 命令 / 工件 | 结果 |
| :--- | :--- | :--- |
| Headless 导入与退出校验 | `/opt/homebrew/bin/godot --headless --path /Users/kaihe/projects/2dhd/demos/godot-cuihu --import` & `--quit-after 4` | 退出码 `0`，零报错 |
| 全景主视角实机截图（Metal 4.0） | [godot-cuihu-v2-main.png](file:///Users/kaihe/projects/2dhd/files/godot-cuihu-v2-main.png) | `1280x720` 通过 |
| 拱桥侠客近景实机截图（Metal 4.0） | [godot-cuihu-v2-walk.png](file:///Users/kaihe/projects/2dhd/files/godot-cuihu-v2-walk.png) | `1280x720` 通过 |
| 暮色华灯实机截图（Metal 4.0） | [godot-cuihu-v2-dusk.png](file:///Users/kaihe/projects/2dhd/files/godot-cuihu-v2-dusk.png) | `1280x720` 通过 |

### 实机审查后的迭代打磨记录
- **瀑布背山与顶缘接缝修复**：首轮截图发现瀑布顶部在 `Cliff_Gorge` 峡口上方露出一小块高亮天空，遂新增 `CliffBackdropGorge` 岩壁背衬并在 `waterfall.gdshader` 中加入 `top_fade` 柔化，彻底消除白框截断感。
- **前景草丛视锥对齐**：首轮 `ForegroundFoliage` 位于视锥左下外侧，经透视反算移至 `Z=15.4`、`(X=-3.85..-2.85, Y=4.18..4.82)`，在 `main` 视图左下角呈现自然的移轴虚化前景灌木框景。
- **岛屿边缘与木平台桩柱清理**：将 `CentralIsland` 前沿收进至 `Z=2.28` 并增补 `ShoreRock` 护岸，消除木平台下方露出的矩形绿块立面，完整展现入水木桩结构。
- **暮色华灯氛围强化**：在 `main.gd` 中同步切换 `ProceduralSkyMaterial` 暮蓝天色、压低环境光至 `0.28`、提高灯笼/窗格自发光与水面金波反射系数至 `2.15`，使昼/暮对比鲜明、层次通透。
