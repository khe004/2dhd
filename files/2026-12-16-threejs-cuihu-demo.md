# 《翠湖小筑》HD-2D Three.js (WebGL) 原型交付报告

## 1. 交付概览

已完成基于参考图《翠湖小筑》的 **Vite + Three.js (WebGL)** HD-2D 可交互原型搭建与三轮视觉精修，所有源码位于 `/Users/kaihe/projects/2dhd/demos/threejs-cuihu/`，实机无头渲染截图位于：

- 主视角全景截图：[threejs-cuihu-main.png](file:///Users/kaihe/projects/2dhd/files/threejs-cuihu-main.png)
- 互动桥行与暮色随行截图：[threejs-cuihu-walk.png](file:///Users/kaihe/projects/2dhd/files/threejs-cuihu-walk.png)

---

## 2. 本地启动说明

```bash
cd /Users/kaihe/projects/2dhd/demos/threejs-cuihu
npm install
npm run dev
```

启动后在浏览器打开 `http://127.0.0.1:4173`；生产构建与预览可通过 `npm run build && npm run preview` 执行。

### 操控与 HUD 功能

- **人物移动**：`WASD` / 方向键操控 2D 像素白衣侠客在左岸碎石路、弧形石拱桥（随桥拱曲率平滑升降）、中心小岛、茶楼石阶与木栈桥自由行走。
- **视角控制**：鼠标左键拖拽旋转、滚轮缩放；右上角「翠湖游记」可折叠 HUD 支持 **4 组镜头预设**（画境全景 / 侠客随行 / 石桥流水 / 栈桥夜灯）、**晴昼暖阳 / 暮色灯火**切换，以及 **移轴景深 / Nearest 像素采样 / 泛光与丁达尔光束** 实时开关。

---

## 3. HD-2D 核心管线与模块拆解

| 模块 | 文件路径 | 核心实现说明 |
| --- | --- | --- |
| 程序化像素纹理与 PBR 管线 | [textures.js](file:///Users/kaihe/projects/2dhd/demos/threejs-cuihu/src/textures.js) | 程序化生成 21 组像素纹理（碎石、草地、拱桥石块、岩壁、深色木构、栈桥木板、青瓦、白墙、暖光格栅窗、「翠湖小筑」金字黑漆匾额、红灯笼、竹节、竹叶、垂柳、荷叶、粉荷与荷花苞、灌木、瀑布、水墨远山及 32×48 精细化 4×4 白衣侠客精灵表）；通过高度图 Sobel 梯度同步产出 `NormalMap` 与 `RoughnessMap`，全部注册为 `NearestFilter`（`generateMipmaps = false`），并支持 HUD 实时切换。 |
| 主体建筑《翠湖小筑》 | [teahouse.js](file:///Users/kaihe/projects/2dhd/demos/threejs-cuihu/src/teahouse.js) | 自定义曲面几何构建 **歇山顶翘角青瓦** 下檐裙坡与上层双坡顶、正脊吻兽与四坡垂脊、山花圆窗；正面四阶石梯、石柱础木廊柱、敞开双扇格栅门与透光暖黄室内（可见木桌、木凳、茶壶与茶杯）、黑底金字「翠湖小筑」门楣匾额，以及 3 盏实时 `PointLight` 摇曳红灯笼。 |
| 场景地形与水体着色器 | [world.js](file:///Users/kaihe/projects/2dhd/demos/threejs-cuihu/src/world.js) | 左岸碎石路与木篱笆、16 段弧形石拱桥与桥栏石柱、带灰石护岸的中心小岛、带木箱酒桶的临水木平台与木栈桥（末端配落地灯）、随波轻摇木舟、4 组立体荷叶/粉荷/花苞、岸土上 64 根青竹与左右双垂柳、两级阶梯瀑布与不规则山崖/水墨远山剪影、左下角近景暗绿草丛；自定义翠绿湖水 GLSL 着色器实现横向拉伸波纹、岸边水浅渐变、动态金色灯影倒映柱与瀑布水花泡沫；导出 `queryWalkableHeight(x, z)` 精确求解多段可行走曲面高度。 |
| 2D 像素侠客控制器 | [player.js](file:///Users/kaihe/projects/2dhd/demos/threejs-cuihu/src/player.js) | Y 轴柱面朝向相机 Billboard，支持上下左右 4 方向 4 帧行走动画与待机态；配置 `alphaTest = 0.48` 与同步 UV 偏移的 `MeshDepthMaterial`（`customDepthMaterial`），实现精确的 **2D 像素轮廓 3D 实时投射阴影**。 |
| 丁达尔光束与大气粒子 | [atmosphere.js](file:///Users/kaihe/projects/2dhd/demos/threejs-cuihu/src/atmosphere.js) | 天空渐变幕布、左上方斜向累加混合丁达尔光束着色器（带多条纹柔和衰减）、180 颗漂浮金色光尘/暮色萤火粒子与湖面飘动微雾。 |
| HD-2D 后处理管线 | [postprocessing.js](file:///Users/kaihe/projects/2dhd/demos/threejs-cuihu/src/postprocessing.js) | 基于 `EffectComposer` 串联 `RenderPass` -> `UnrealBloomPass`（灯笼与强光泛光）-> 自定义 12 采样黄金角圆盘散景 `TiltShiftVignettePass`（移轴上下景深虚化 + 柔和暗角）-> `OutputPass`（`ACESFilmicToneMapping` 与 sRGB 输出）。 |
| 主调度与镜头交互 | [main.js](file:///Users/kaihe/projects/2dhd/demos/threejs-cuihu/src/main.js) | 25° 低 FOV 长焦微缩相机、2048×2048 `PCFSoftShadowMap` 左上主日光、昼/暮平滑插值、OrbitControls 阻尼与预设平滑切换。 |

---

## 4. 校验与视觉迭代记录

1. **构建校验**：在 `/Users/kaihe/projects/2dhd/demos/threejs-cuihu` 执行 `npm run build`（Vite 6.4.6 + Three.js 0.172.0），0 报错打包通过。
2. **无头渲染与交互实测**（严格遵守 macOS 无头规范，使用 `~/.local/bin/chrome-headless-shell` + Playwright `1280x720`）：
   - **第 1 轮审查与迭代**：发现初版主镜头偏近导致右垂柳与左岸篱笆裁切、HUD 展开遮挡茶楼右翼、瀑布水雾片呈矩形边缘、湖面偏浅白且暗部侠客偏暗。随后拉远长焦镜头至 `(-8.6, 10.6, 23.8)`、将瀑布水雾改为径向衰减 Shader、加深翡翠湖水色调并修正匾额悬吊高度防止被屋檐遮挡、为侠客补充微弱自发光维持昼/暮可读性。
   - **第 2 轮审查与精修**：将默认 HUD 设为右上角折叠胶囊以展示完整《翠湖小筑》画境全景（点击「翠湖游记」即展开），按比例缩小瀑布像素密度并加强斜向丁达尔光束。
   - **第 3 轮定稿精修（响应协调者验收反馈）**：重写水体着色器消除竖向条纹，改为横向拉伸波纹高光与岸边浅水渐变；将左上瀑布改为两级阶梯瀑布并消除与山崖的穿插，更换为不规则层叠山崖与关闭雾效的淡青水墨远山剪影；为竹林增设岸土台地避免水中生竹；沿岛岸与桥头增设灰石护岸块，丰富前景荷叶、粉荷与花苞层次，并在镜头左下角布置近景暗绿草丛形成移轴前景框；将白衣侠客精灵升级为 32×48 精细武侠像素立绘（含发冠、刘海、长袍交领下摆、束腰玉佩与斜背长剑）。
   - **互动行走与零报错验证**：模拟真实键盘按下 `A` / `S` 控制白衣侠客从庭院 `(-0.65, 0.69, 2.35)` 走上石拱桥拱顶 `(-4.91, 1.64, 1.87)`，高度平滑贴合桥面弧度；切换「侠客随行」与「暮色灯火」并验证所有 HUD 开关，全程 `console.error` 与 `pageerror` 均为 `0`，截图完成后已终止临时预览服务并确认端口 `4173` 释放干净。
