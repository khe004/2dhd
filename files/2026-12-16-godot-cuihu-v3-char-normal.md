# 《翠湖小筑》Godot 4.7 路线 C 白衣侠客与像素法线受光集成报告

## 1. 交付概览

已完成将路线 C（`swordsman_ai_sheet.png` + `swordsman_ai_normal.png`）白衣侠客接入 [godot-cuihu](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/)，用 `QuadMesh` + 自定义空间着色器替换原 `Sprite3D`，实现 OpenGL 切线空间像素法线实时受光与 3D 轮廓投射阴影，并通过实机 Metal 4.0 渲染与参数调优。

```mermaid
flowchart LR
    A["swordsman_sheet.png (sRGB, Nearest)"] --> S["pixel_sprite_normal.gdshader"]
    B["swordsman_normal.png (Linear, Nearest)"] --> S
    S --> Q["QuadMesh 1.12x1.68m + Y-Billboard"]
    Q --> L["DirectionalLight3D + 茶楼/栈桥 OmniLight3D"]
    Q --> SH["DOUBLE_SIDED 轮廓阴影"]
```

## 2. 改动文件清单

| 文件 | 变更内容 |
| :--- | :--- |
| [swordsman_sheet.png](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/assets/textures/swordsman_sheet.png) | 从 `assets_build/exports/char_compare/swordsman_ai_sheet.png` 复制（`256×384`，`4×4`，每格 `64×96`，脚底锁 `y=92`） |
| [swordsman_normal.png](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/assets/textures/swordsman_normal.png) | 从 `assets_build/exports/char_compare/swordsman_ai_normal.png` 复制（`256×384`，OpenGL `+X/+Y/+Z`） |
| [swordsman_sheet.png.import](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/assets/textures/swordsman_sheet.png.import) / [swordsman_normal.png.import](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/assets/textures/swordsman_normal.png.import) | 无损 `compress/mode=0`、关闭 mipmap（`mipmaps/generate=false`）、禁用自动 3D 转压缩（`detect_3d/compress_to=0`），法线关闭 `fix_alpha_border` |
| [pixel_sprite_normal.gdshader](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/shaders/pixel_sprite_normal.gdshader) | 新建 `spatial` 着色器：Y 轴固定 Billboard（兼容相机与阴影 Pass）、显式 OpenGL 切线基（`TANGENT=(1,0,0)` / `BINORMAL=(0,1,0)` / `NORMAL=(0,0,1)`）、`frame_coords`/`grid_size` 同步 `filter_nearest` 采样、`ALPHA_SCISSOR_THRESHOLD=0.5`、`cull_disabled`、`NORMAL_MAP` + `NORMAL_MAP_DEPTH` |
| [player.tscn](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/scenes/player.tscn) | 将 `Sprite3D` 替换为 `SpriteMesh`（`MeshInstance3D` + `QuadMesh(1.12, 1.68)` + `ShaderMaterial`，`y=0.7875`，`cast_shadow=2`） |
| [player_controller.gd](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/scripts/player_controller.gd) | 对齐 `CELL_W=64` / `CELL_H=96` / `PIXEL_SIZE=0.0175`（74 像素角色高 `1.295m`）、`FEET_OFFSET_PX=45.0`（脚底 `y=92` 精准贴地），通过 `frame_coords` 驱动 4 向 4 帧行走 |
| [main.gd](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/scripts/main.gd) | 保留 `--capture` / `--capture-walk` / `--capture-dusk`，新增 `--capture-lantern=<path>`（暮色模式置于栈桥木灯笼旁并推近机位特写） |

## 3. 像素法线与尺度校准细节

1. **身高与脚底贴合**：实测路线 C 序列帧 16 格不透明区域为 `y=19..92`（高 `73~74px`，脚底严格对齐 `y=92`）。取 `PIXEL_SIZE = 0.0175 m/px`，角色身高 `74 × 0.0175 = 1.295 m`；`QuadMesh` 中心上移 `45 × 0.0175 = 0.7875 m`，使第 92 行像素底边（`93px`）严格落在局部 `y=0.0`。
2. **切线空间与采样**：`albedo_tex` 声明 `source_color, filter_nearest`，`normal_tex` 声明 `hint_normal, filter_nearest`（线性空间读取，不经过 sRGB 解码）；像素对齐检查确认全部 `26505` 个不透明像素均与非平面法线 1:1 对应。经昼间日光（顶部高亮）与暮色栈桥灯笼（右颊/右袖暖橙侧光）双重验证，`BINORMAL=(0,1,0)` 与 OpenGL `+Y` 朝向完全吻合，无反光或绿/紫异常。
3. **调优轮次记录**：
   - **第 1 轮**：`normal_depth=1.15`、`roughness_val=0.70`、`specular_val=0.25`。实机特写检查发现栈桥灯笼近侧右袖受近距点光影响略有过曝泛光（Bloom）。
   - **第 2 轮（定稿）**：调整为 `normal_depth=1.05`、`roughness_val=0.85`、`specular_val=0.12`，并在 `--capture-lantern` 中将侠客微调至栈桥 `(5.28, 0.72, 4.15)`。重渲染后白衣棉麻质感自然，衣褶明暗过渡清晰不过曝，背光侧保持冷蓝暗部。

## 4. 验证记录与实机截图

- **无头校验**：
  - `/opt/homebrew/bin/godot --headless --path /Users/kaihe/projects/2dhd/demos/godot-cuihu --import`：退出码 `0`，零报错。
  - `/opt/homebrew/bin/godot --headless --path /Users/kaihe/projects/2dhd/demos/godot-cuihu --quit-after 4`：退出码 `0`，零脚本/着色器报错。
- **实机 Metal 4.0（Apple M4, `1280×720`）截屏**：
  - 主视角全景：[godot-cuihu-v3-main.png](file:///Users/kaihe/projects/2dhd/files/godot-cuihu-v3-main.png)（`[CAPTURE_OK]`，岛心石板贴地无浮空，右侧/后方投射清晰轮廓阴影）
  - 拱桥行走近景：[godot-cuihu-v3-walk.png](file:///Users/kaihe/projects/2dhd/files/godot-cuihu-v3-walk.png)（`[CAPTURE_OK]`，双脚贴合拱桥弧度，头肩受正上方日光高亮）
  - 暮色灯火特写：[godot-cuihu-v3-dusk-lantern.png](file:///Users/kaihe/projects/2dhd/files/godot-cuihu-v3-dusk-lantern.png)（`[CAPTURE_OK]`，面朝栈桥灯笼一侧呈现暖橙立体受光，背光侧冷暗，脚底贴合木板）
