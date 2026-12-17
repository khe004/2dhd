# 《翠湖小筑》Three.js v2 精品资产总装交付报告

## 1. 总装概览与架构变更

本次将第一波 Blender 5.3 导出的 13 个无压缩 Y-up GLB 精品资产与 9 张 2D 像素纹理总装至 [demos/threejs-cuihu](file:///Users/kaihe/projects/2dhd/demos/threejs-cuihu)，彻底替换初版程序化茶楼、石拱桥、栈桥、木舟、垂柳、竹林、崖壁与杂物，并与 `parts.json` 世界坐标基准对齐。

```mermaid
flowchart LR
  A["public/assets/models/*.glb (13)"] --> B["src/assets.js (GLTFLoader 并行加载)"]
  C["public/assets/textures/*.png (9)"] --> B
  B --> D["src/textures.js (NearestFilter 全局切换)"]
  B --> E["src/world.js (坐标对齐 + 灯光/Shader/可行走面)"]
  B --> F["src/player.js (256x384 精灵表 + 轮廓阴影)"]
  E --> G["src/main.js (主相机 + 晴昼/暮色插值 + 后处理)"]
  F --> G
```

### 主要改动文件

| 文件 | 用途与关键实现 |
| :--- | :--- |
| [src/assets.js](file:///Users/kaihe/projects/2dhd/demos/threejs-cuihu/src/assets.js) | 并行加载 13 个 GLB 与 5 张核心 PNG（附进度回调），统一开启 `castShadow`/`receiveShadow`、强制 `NearestFilter`（`generateMipmaps = false`）、对叶面材质强制 `alphaTest = 0.5` + `DoubleSide` |
| [src/textures.js](file:///Users/kaihe/projects/2dhd/demos/threejs-cuihu/src/textures.js) | 新增 `registerExternalTexture`，将 GLB 与外部 PNG 纹理纳入 HUD「像素邻近采样 & 微粒感」开关统一管理 |
| [src/world.js](file:///Users/kaihe/projects/2dhd/demos/threejs-cuihu/src/world.js) | 按 `parts.json` 世界坐标摆放茶楼/拱桥/栈桥/木舟/双垂柳，拆分克隆 `cliff_kit`/`shore_rock_kit`/`shrub_kit`/`bamboo_cluster` 与木箱/木桶/篱笆，挂接 `Lantern_0..3` 与 `PierLantern` 暖光 `PointLight` 及晴昼/暮色自发光联动，对齐 `queryWalkableHeight(wx, wz)` |
| [src/player.js](file:///Users/kaihe/projects/2dhd/demos/threejs-cuihu/src/player.js) | 升级为 `256x384`（`64x96`/帧、Row 0..3 = 下/左/右/上、脚底 `y=92` 锚定）白衣侠客精灵表，`alphaTest = 0.5` + `customDepthMaterial` 轮廓投影 |
| [src/main.js](file:///Users/kaihe/projects/2dhd/demos/threejs-cuihu/src/main.js) | 接入异步加载流，对齐主相机 `(-1.85, 8.35, 22.8) -> (1.8, 1.9, -0.5)`（`fov = 26.8`），微调暮色环境与方向光平衡 |
| [index.html](file:///Users/kaihe/projects/2dhd/demos/threejs-cuihu/index.html) | 新增雅致水墨风加载进度条遮罩 `#loading-overlay`，资源加载就绪后平滑淡出 |

> 注：未改动 `demos/godot-cuihu/`、`assets_build/`、`project.json` 与 `memory/MEMORY.md`，未执行任何 `git add`/`git commit`。

---

## 2. 坐标对齐与可行走曲面校验

| 资产 / 区域 | 世界坐标 / 区间 | 高度基准 (`Y`) | 验证状态 |
| :--- | :--- | :--- | :--- |
| `teahouse.glb` | `(4.2, 0.71, -1.4)` | 台基顶 `1.38`，室内 `1.40` | 已对齐（含 `Lantern_0..3` 挂灯与门匾 `'翠湖小筑'`） |
| `stone_arch_bridge.glb` | `(-3.2, 0.0, 1.6)` | `0.67 + 0.94*(1-(lx/2.60)^2)`（桥顶 `1.61`） | 实测按键走上桥顶 `[-3.319, 1.607, 1.185]` |
| `waterside_dock_pier.glb` | `(4.2, 0.0, 1.4)` | 平台 `0.75`，栈桥 `0.72` | 已对齐（含 `PierLantern` 暖光点光源） |
| `wooden_boat.glb` | `(3.45, 0.05, 4.15)` rot `-24°` | 水面 `0.0` 起伏摇曳 | 已对齐并保留水波摇曳动画 |
| `willow_left` / `willow_right` | `(-1.35, 0.68, -2.05)` / `(8.75, 0.68, -1.25)` | 岸土 `0.68` | 已对齐并保留微风摆动 |
| 荷塘与前景灌木 | `lotus_flower/bud/pad`、`bush_fg.png` | 水面 `0.025` / 左下前景岸边 | 已升级像素 PNG（`alphaTest=0.5` + `DoubleSide`） |

---

## 3. 构建与无头渲染验证（含 1 轮视觉迭代）

- **构建验证**：在 `demos/threejs-cuihu` 执行 `npm run build`（Vite v6.4.6），25 个模块编译完成，**0 报错**（耗时 `392ms`）。
- **无头浏览器实测**：使用 `~/.local/bin/chrome-headless-shell` + Playwright（`1280x720` 分辨率，Metal ANGLE WebGL，无 Chrome.app 弹跳）加载 `vite preview` 页面并实测键盘 `A` 行走上石拱桥顶、HUD 切换暮色模式及像素采样切换：
  - **Console 报错**：`0`
  - **Page/WebGL 报错**：`0`
  - **临时端口**：`4179` 验证完成后已自动释放（`lsof -i :4179` 无残留进程）
- **视觉审查与迭代调优**：
  1. 首轮截图中 `bush_fg.png` 位于视锥下方未入镜、左岸前侧竹林略稀、瀑布中部岩台 `wfLedge` 悬浮感偏重且纹理块状明显、暮色模式下石拱桥略暗。
  2. 迭代调优后：将 `bush_fg.png` 移至左下角前景岸边入镜形成 Tilt-Shift DoF 框景；去除悬浮瀑布岩台并优化双层连续水雾瀑布着色器；加密左岸竹林与右后方构图；适度提升暮色天光/主光/边缘光比例，使石拱桥与茶楼灯火在暮色下层次分明。

### 交付截图

- 晴昼主视角（`1280x720`）：[threejs-cuihu-v2-main.png](file:///Users/kaihe/projects/2dhd/files/threejs-cuihu-v2-main.png)
- 行走上石拱桥顶 + 暮色灯火模式（`1280x720`）：[threejs-cuihu-v2-walk.png](file:///Users/kaihe/projects/2dhd/files/threejs-cuihu-v2-walk.png)
