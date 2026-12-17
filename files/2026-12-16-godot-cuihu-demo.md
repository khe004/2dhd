# 《翠湖小筑》Godot 4.7 HD-2D 原型实现与自检报告

## 1. 交付概览

已完成基于国风武侠参考图《翠湖小筑》的 **Godot 4.7.2 (Forward Plus / Metal 4.0)** 原生 HD-2D 可交互场景原型，工程位于 `demos/godot-cuihu/`，并已完成资源导入校验、无头脚本零报错检查与实机窗口双视角渲染截图验收。

- **工程目录**：[demos/godot-cuihu/](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/project.godot)
- **实机主视角截图**：[godot-cuihu-main.png](file:///Users/kaihe/projects/2dhd/files/godot-cuihu-main.png)
- **侠客跨桥行走视角截图**：[godot-cuihu-walk.png](file:///Users/kaihe/projects/2dhd/files/godot-cuihu-walk.png)

---

## 2. 本地打开与运行方式

### 方式一：命令行直接运行（macOS Apple Silicon）
```bash
# 直接运行交互原型（1280x720 窗口）
/opt/homebrew/bin/godot --path /Users/kaihe/projects/2dhd/demos/godot-cuihu --windowed --resolution 1280x720

# 在 Godot 编辑器中打开工程查看节点与 Shader
/opt/homebrew/bin/godot --editor --path /Users/kaihe/projects/2dhd/demos/godot-cuihu
```

### 方式二：自动化截图复现命令
```bash
# 主视角渲染截图（等待 12 帧 GPU 稳定后自动保存退出）
/opt/homebrew/bin/godot --path /Users/kaihe/projects/2dhd/demos/godot-cuihu --windowed --resolution 1280x720 -- --capture=/Users/kaihe/projects/2dhd/files/godot-cuihu-main.png

# 侠客行走特写截图
/opt/homebrew/bin/godot --path /Users/kaihe/projects/2dhd/demos/godot-cuihu --windowed --resolution 1280x720 -- --capture-walk=/Users/kaihe/projects/2dhd/files/godot-cuihu-walk.png
```

### 交互操作说明
| 按键 / 操作 | 功能 |
| :--- | :--- |
| `WASD` / 方向键 | 控制白衣侠客在左岸石路、石拱桥（拱形高度贴合）、中心小岛、石阶、临水木平台、茶室前廊与木栈桥自由漫步 |
| 鼠标右键拖拽 | 在当前预设机位基础上微调相机视角偏移 |
| `1` / `2` / `3` / `4` | 切换机位：`1 全景主视角`、`2 侠客近景`、`3 拱桥溪瀑`、`4 栈桥荷塘` |
| `L` | 切换 `昼间暖阳` / `暮色华灯` 光照氛围 |
| `F` | 开关 `CameraAttributesPractical` 移轴景深（DoF） |
| `H` | 显示 / 隐藏 CanvasLayer HUD |

---

## 3. HD-2D 节点、资产与 Shader 架构拆解

```
demos/godot-cuihu/
├── project.godot                   # Godot 4.7 Forward+, default_texture_filter=0 (Nearest), MSAA 3D 2x
├── tools/
│   └── generate_textures.py        # 程序化像素资产生成器（37 张 PNG：Albedo/Normal/Roughness/Emission/精灵表）
├── assets/textures/                # 本地生成的像素贴图（木板、红木、白墙、青瓦、灰石、碎石、崖壁、牌匾、植被、侠客）
├── shaders/
│   ├── cuihu_water.gdshader        # 翠绿动态湖面：像素量化波纹、菲涅尔反射、溪流白沫、灯笼/落地灯金色倒影柱
│   ├── waterfall.gdshader          # 流动瀑布：双层条纹流动、像素采样、底部撞击白沫
│   ├── foliage_sway.gdshader       # 像素植被微风摇曳：filter_nearest + ALPHA_SCISSOR_THRESHOLD 镂空阴影
│   └── god_ray.gdshader            # 左上方斜向丁达尔光束（叠加混合、软边渐变与光丝波动）
├── scenes/
│   ├── main.tscn                   # 主场景（WorldEnvironment / SunLight / Camera3D / Player / HUD）
│   └── player.tscn                 # 白衣侠客（Sprite3D + BILLBOARD_FIXED_Y + shaded + ALPHA_CUT_OPAQUE_PREPASS）
└── scripts/
    ├── texture_loader.gd           # 统一 Nearest 采样与世界空间 Triplanar PBR 材质构建器
    ├── architecture_builder.gd     # 歇山顶茶楼、牌匾、檐下红灯笼、木平台/栈桥/木舟、弧形石拱桥
    ├── environment_builder.gd      # 翠湖水体、左岸与小岛、瀑布薄雾、竹林、双垂柳、荷塘、岩壁与水墨远山
    ├── player_controller.gd        # 4 向步态动画 + 解析高度场碰撞（支持拱桥抛物线与石阶坡度）
    ├── hud.gd                      # 墨金国风 CanvasLayer HUD
    └── main.gd                     # 机位平滑插值、昼昏切换、木舟/灯火动态与 CLI 截图控制
```

### 关键技术细节
1. **统一像素密度（Texel Density）与锐利颗粒感**：
   - 在 `project.godot` 设置 `textures/canvas_textures/default_texture_filter=0`，所有 `StandardMaterial3D` 显式开启 `TEXTURE_FILTER_NEAREST` 且建筑石木块使用 `uv1_world_triplanar = true`，保证不同尺寸柱梁/石阶/桥体表面像素颗粒一致。
   - 配套 Python 脚本 [generate_textures.py](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/tools/generate_textures.py) 生成了 `wood_plank`、`wood_red`、`roof_tile`、`stone_block`、`cobble`、`plaster`、`grass`、`cliff` 的 **Albedo + Tangent Normal + Roughness** 三通道贴图，以及 `lattice`、`lantern` 自发光贴图、宋体像素牌匾 `plaque_cuihu.png`（`翠湖小筑`）和 `128x192` 四方向 16 帧侠客精灵表 `swordsman_sheet.png`。
2. **微缩移轴 HD-2D 渲染管线**：
   - **长焦低 FOV**：`Camera3D` 采用 `fov = 26.8°`（主视角位于 `(-1.85, 8.35, 22.8)`），配合 `CameraAttributesPractical` 的近景（`near_distance = 15.0`）与远景（`far_distance = 26.5`）景深，使背景远山崖壁与前景草丛柔和虚化，中景茶楼/拱桥/侠客锐利清晰。
   - **后处理**：`WorldEnvironment` 使用 ACES Filmic (`tonemap_mode = 3`)、HDR Bloom (`glow_enabled = true`) 与轻薄距离雾 (`fog_enabled = true`)，搭配 3 道斜向丁达尔光束面片及 `GPUParticles3D` 金色光尘与瀑布水雾。
3. **2D 角色 3D 阴影与可通行高度场**：
   - `Sprite3D` 启用 `shaded = true`、`alpha_cut = ALPHA_CUT_OPAQUE_PREPASS` 与 `cast_shadow = SHADOW_CASTING_SETTING_ON`，在桥面与石板广场上投射清晰的 3D 实时像素阴影。
   - `PlayerController.sample_walkable_height()` 用解析几何精确覆盖左岸碎石路、抛物线石拱桥（拱顶高 `1.61m`）、中心小岛、5 级石阶斜坡、临水木平台、茶室前廊室内及木栈桥。

---

## 4. 视觉对比与自检记录

### 视觉迭代过程
- **第 1 轮渲染检查**：发现 3 处明显问题——(1) 主机位过近导致屋脊、左岸竹林与栈桥落地灯被裁切；(2) 石拱桥栏板俯仰角符号取反导致栏板呈锯齿状；(3) 主视角下茶楼前檐低垂略微遮挡「翠湖小筑」匾额，且白墙与水体反光偏亮。
- **第 2~3 轮打磨修复**：拉远主机位至微缩全景比例；修正 `BridgeParapet` 俯仰角符号使栏板严密贴合拱桥抛物线；抬升歇山顶檐口高度完整露出「翠湖小筑」匾额；加深 `cuihu_water.gdshader` 翠绿底色并收窄暖金灯影波纹柱；补全瀑布岩壁层次与水墨远山轮廓，使全景构图高度贴近参考图。

### 校验命令与结果（最终版运行实测）
| 检查项 | 执行命令 | 结果 |
| :--- | :--- | :--- |
| 资产导入检查 | `/opt/homebrew/bin/godot --headless --path /Users/kaihe/projects/2dhd/demos/godot-cuihu --import` | Exit 0，38 项资产全部导入完成 |
| 无头脚本与着色器检查 | `/opt/homebrew/bin/godot --headless --path /Users/kaihe/projects/2dhd/demos/godot-cuihu --quit-after 4` | Exit 0，零 SCRIPT ERROR / SHADER ERROR |
| 主视角实机截图 | `/opt/homebrew/bin/godot --path /Users/kaihe/projects/2dhd/demos/godot-cuihu --windowed --resolution 1280x720 -- --capture=/Users/kaihe/projects/2dhd/files/godot-cuihu-main.png` | Exit 0，Metal 4.0 Apple M4 输出 `[CAPTURE_OK]` |
| 侠客跨桥行走截图 | `/opt/homebrew/bin/godot --path /Users/kaihe/projects/2dhd/demos/godot-cuihu --windowed --resolution 1280x720 -- --capture-walk=/Users/kaihe/projects/2dhd/files/godot-cuihu-walk.png` | Exit 0，Metal 4.0 Apple M4 输出 `[CAPTURE_OK]` |
