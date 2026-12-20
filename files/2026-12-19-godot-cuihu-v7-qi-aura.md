# Godot 4.7 v7《逸剑风云决》级运功聚气与五层动态 3D 斗气演出系统交付报告

> **工程**：《翠湖小筑》HD-2D（`demos/godot-cuihu/`，Godot 4.7.2 Forward+ / Apple M4 Metal 4.0）  
> **日期**：2026-12-19  
> **状态**：**全部 4 套自动化门禁（146/146）+ 4 张 1280×720 Metal 实机审图（4 轮视觉精修）全绿通过**

---

## 1. 系统总览与架构

```mermaid
flowchart LR
    RAW["选定 4×4 品红原稿<br/>swordsman_channel_raw.jpg"] --> PROC["process_action_sheets.py<br/>320×384 (80×96) + 切线法线"]
    PROC --> GODOT["Godot 4.7 无损导入<br/>compress=0 / mipmap=false"]
    GODOT --> PC["PlayerController<br/>State.CHANNELING (7fps)<br/>K 运功 / V 换功 / 护体72%"]
    PC --> VFX["QiAuraVFX (全 Layer 1 倒影)<br/>A 贴地气旋 + B 前后气焰幕<br/>C 3D双螺旋 + D 1px轮廓光/点光<br/>E 升腾火星 + 爆发碎芒"]
    PC -- "爆发信号" --> MAIN["main.gd<br/>0.25s 轻微震屏"]
    PC -- "qi_gust_impulse" --> ATMO["AtmosphereSystem<br/>气劲风浪吹动竹柳灯笼"]
    PC -- "护体配色 + 1.18x" --> SWORD["SwordVFX 翠湖一剑<br/>三色剑气实时继承"]
    VFX --> WATER["WaterSystem PlanarReflection<br/>Layer 1 湖面实时倒映斗气"]
```

---

## 2. 交付成果清单

### 2.1 运功聚气精灵清洗与无损导入（Walk/Run/Combat/Sit 零回归）

| 指标 | 实测结果 | 验收标准 |
| --- | --- | --- |
| 图集规格（albedo / normal） | `320×384`（`4×4`，单格 `80×96`） | 宽袖、袍摆与双发带零裁边（左右边距 `14~25px`） |
| 头身比与锁底 | Walk 头部联合缩放，`h=[72, 73]px`，`head=29×21px`（Walk `31×22px`），`foot_y=92` | 扎马自然微沉、绝不拉大头、切换动作零跳帧 |
| 单行水平抖动 | Row 0~3: `0.74 / 0.40 / 0.85 / 0.50 px`（max `0.85px`） | `<= 1.0px` |
| Alpha 与色盘 | 二值 Alpha `{0, 255}`、`0` 品红溢色、`44/44` 色（Walk 42 + Slate 2） | 严格色相门控对齐、OpenGL 切线法线 |
| 回归哈希验证 | `run / combat / sit` 6 张 PNG 的 SHA-256 逐字节一致 | 零回归 |
| Godot 无损导入 | `compress/mode=0`、`mipmaps/generate=false`、法线 `compress/normal_map=1` | `--headless --import` 零报错 |

- 产出路径：
  - [process_action_sheets.py](file:///Users/kaihe/projects/2dhd/assets_build/08_char_actions_v5/process_action_sheets.py)
  - [swordsman_channel_sheet.png](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/assets/textures/swordsman_channel_sheet.png) / [swordsman_channel_normal.png](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/assets/textures/swordsman_channel_normal.png)
  - [swordsman_actions.json](file:///Users/kaihe/projects/2dhd/assets_build/exports/char_actions_v5/swordsman_actions.json)
  - [char_v5_actions_board.jpg](file:///Users/kaihe/projects/2dhd/assets_build/previews/char_v5_actions_board.jpg)

---

### 2.2 五层动态 3D 斗气演出系统（全 Layer 1 平面反射合规）

| 层级 | 载体与着色器 | 视觉与工程要点 |
| --- | --- | --- |
| **A. 贴地流体气旋 + 爆发冲击波** | [qi_ground_vortex.gdshader](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/shaders/qi_ground_vortex.gdshader) + `QiGroundGlaze` | `QuadMesh(2.55, 2.55)` 贴地 `y=+0.032m`；极坐标 3 层 Domain-Warped 火焰撕裂纹 + 微颗粒像素质感 + 底层 `blend_mix` 饱和色釉杜绝雪地过曝白斑；爆发瞬间叠加有机扭曲外扩冲击波环 |
| **B. 前后包裹气焰幕** | [qi_aura_plume.gdshader](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/shaders/qi_aura_plume.gdshader) | 背后主气焰 `QuadMesh(2.36, 2.38)`（`billboard_depth_offset=-0.14` 严密躲在角色深度之后，绝不糊脸）+ 身前腰脚低位轻薄气丝（`+0.11`，中心镂空） |
| **C. 3D 三螺旋上升真气丝带** | [qi_helix_ribbon.gdshader](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/shaders/qi_helix_ribbon.gdshader) | 程序化 `ArrayMesh` 3 条交织螺旋丝带绕体高速旋转上升 + UV 流光脉冲，面部高度段自动柔化透光，赋予 2D 侠客强 3D 纵深 |
| **D. 1px 像素轮廓辉光 + 动态点光** | [pixel_sprite_normal.gdshader](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/shaders/pixel_sprite_normal.gdshader) + `QiBodyLight` | 当前动画格边界严格钳制内 4 邻域采样探测 1px 轮廓边（零跨格串采）渲染脉动 HDR 边缘光；贴地低位 `OmniLight3D(y=0.34, z=0.44)` 照亮雪地/栈桥与袍褶法线而不洗白五官 |
| **E. 像素灵气火星 + 爆发碎芒** | [qi_aura_vfx.gd](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/scripts/qi_aura_vfx.gd) | 56 颗环形升腾像素菱形火星 + 36 颗爆发水平扩散十字碎芒（全 `WaterSystem.LAYER_ABOVE_WATER`） |

**三套经典真气功法（按 `V` 实时平滑渐变切换）**：

| 序号 | 功法名 | 配色主题 | 场景对标 |
| --- | --- | --- | --- |
| `0` | **碧海青莲** | 炽白冰核 · 冰青电蓝 · 深钴外焰 | 致敬参考图左侧蓝气雪巅运功 |
| `1` | **紫霄玄功** | 淡粉白核 · 霓虹兰紫 · 深靛电芒 | 致敬参考图右侧紫气 & 紫色翠湖一剑 |
| `2` | **纯阳金罡** | 炽白金核 · 鎏金琥珀 · 朱红焰尾 | 夏暮木栈桥运功与翠湖金焰倒影 |

---

### 2.3 状态机、全场景联动与 HUD

- [player_controller.gd](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/scripts/player_controller.gd)：新增 `State.CHANNELING`（`7.0fps`，`QuadMesh(1.40, 1.68)` 锁底 `y=92`）；按 `K` 触发运功爆发，移动（`WASD`/`Shift`）或出剑（`J`/左键）自动转入精炼护体斗气（`72%` 强度），再按 `K` 或坐下（`E`）平滑 `0.35s` 收功淡出；按 `V` 循环切换三色功法。
- [sword_vfx.gd](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/scripts/sword_vfx.gd)：护体斗气下施展「翠湖一剑」自动继承当前真气色板并强化 `1.18x` 光辉与火花密度。
- [atmosphere_system.gd](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/scripts/atmosphere_system.gd) & [main.gd](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/scripts/main.gd)：运功开启瞬间触发 `0.25s` 阻尼轻微震屏，并向氛围风场注入 `qi_gust_impulse = 1.25` 吹动周边青竹、垂柳与屋檐宫灯。
- [hud.gd](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/scripts/hud.gd)：右上双行紧凑加入 `K 运功` 与 `V 功法` 按钮（`MOUSE_FILTER_STOP` 防误触、零遮挡牌匾与屋脊），同步更新底部快捷键提示条。

---

## 3. 自动化门禁与 Metal 1280×720 实机验收

### 3.1 四套自动化门禁（146/146 全绿）

| 门禁命令 | 结果 | 覆盖重点 |
| --- | --- | --- |
| `--headless --import` | **PASS** | 无损 `.ctex` 导入、零脚本/Shader 报错 |
| `--verify-collision` | **34 / 34 PASS** | 全路线连通、上下层切换与零穿模 |
| `--verify-actions` | **39 / 39 PASS** | 疾跑、拔剑连招、慢节奏饮茶零回归 |
| `--verify-atmosphere` | **36 / 36 PASS** | 四季 × 天气 × 昼暮、植被风动与 Layer 2 粒子零回归 |
| `--verify-qi-aura` | **37 / 37 PASS** | 320×384 加载、全 7 节点 Layer 1、80×96 锁底、震屏+风浪、三色平滑切换、移动 72% 护体、紫霄 1.18x 剑气继承、0.35s 平滑收功与坐下淡出、HUD 校验 |

### 3.2 四张 1280×720 Metal 实机精修验收图（经 4 轮视觉迭代）

- **迭代精修要点**：第 1 轮暴露雪地与暮色栈桥叠加 `blend_add` + 高能量点光导致脚底白斑过曝；第 2~4 轮引入高纯度色相压缩、`QiGroundGlaze` 雪地深色底釉、低位克制点光（`0.58~0.76`）、加宽加厚背后气焰幕、有机扭曲冲击波环以及无遮挡左岸雪桥/栈桥倒影机位，最终四图视觉全部达到商业级 HD-2D 观感。

| 验收图 | 场景与功法 | 视觉验收结论 |
| --- | --- | --- |
| [godot-cuihu-v7-qi-snow-cyan.png](file:///Users/kaihe/projects/2dhd/files/godot-cuihu-v7-qi-snow-cyan.png) | 冬雪飞雪 + 碧海青莲（冰青蓝） | 蓝银雪地与石拱桥/冰瀑映衬冰青气旋与有机气浪环，双袖上扬、闭目五官清晰锐利、1px 冰蓝轮廓与升腾火星层次分明 |
| [godot-cuihu-v7-qi-snow-purple.png](file:///Users/kaihe/projects/2dhd/files/godot-cuihu-v7-qi-snow-purple.png) | 冬雪飞雪 + 紫霄玄功（霓虹紫） | 霓紫电焰气幕与贴地紫旋在雪地极具冲击力，精准复现参考图右紫气神韵且零糊脸 |
| [godot-cuihu-v7-qi-pier-dusk.png](file:///Users/kaihe/projects/2dhd/files/godot-cuihu-v7-qi-pier-dusk.png) | 夏暮木栈桥 + 纯阳金罡（鎏金焰） | 鎏金气旋、爆发像素碎芒与 3D 螺旋环绕侠客，湖面实时平面倒影清晰映出完整熊熊金焰与小舟 |
| [godot-cuihu-v7-qi-slash-purple.png](file:///Users/kaihe/projects/2dhd/files/godot-cuihu-v7-qi-slash-purple.png) | 夏暮木栈桥 + 紫霄护体 + 紫色翠湖一剑 | 72% 精炼紫气护体稳驻脚下，1.18x 紫色月牙剑气凌空斩出，荷塘湖面实时倒映绚丽紫电剑芒 |

### 3.3 复现命令

```bash
PROJ=/Users/kaihe/projects/2dhd/demos/godot-cuihu
/opt/homebrew/bin/godot --headless --path "$PROJ" -- --verify-qi-aura
/opt/homebrew/bin/godot --windowed --resolution 1280x720 --path "$PROJ" -- --capture-qi-snow-cyan=/Users/kaihe/projects/2dhd/files/godot-cuihu-v7-qi-snow-cyan.png
/opt/homebrew/bin/godot --windowed --resolution 1280x720 --path "$PROJ" -- --capture-qi-snow-purple=/Users/kaihe/projects/2dhd/files/godot-cuihu-v7-qi-snow-purple.png
/opt/homebrew/bin/godot --windowed --resolution 1280x720 --path "$PROJ" -- --capture-qi-pier-dusk=/Users/kaihe/projects/2dhd/files/godot-cuihu-v7-qi-pier-dusk.png
/opt/homebrew/bin/godot --windowed --resolution 1280x720 --path "$PROJ" -- --capture-qi-slash-purple=/Users/kaihe/projects/2dhd/files/godot-cuihu-v7-qi-slash-purple.png
```
