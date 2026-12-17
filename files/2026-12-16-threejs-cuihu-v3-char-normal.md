# 《翠湖小筑》Three.js v3 路线 C 白衣侠客与像素法线受光集成报告

## 1. 集成概览与像素法线管线

本次将路线 C（AI 精绘 + 像素清洗）白衣侠客 Albedo（`256x384`、二值 Alpha、脚底 `y=92`）与 OpenGL 切线空间像素法线贴图（`256x384`、`+X右/+Y上/+Z朝相机`、中性面 `(128,128,255)`）集成至 [demos/threejs-cuihu](file:///Users/kaihe/projects/2dhd/demos/threejs-cuihu)，开启实时 PBR 像素法线受光与轮廓投影。

```mermaid
flowchart LR
  A["swordsman_sheet.png<br/>SRGBColorSpace / NearestFilter"] --> C["src/assets.js<br/>区分颜色与线性贴图"]
  B["swordsman_normal.png<br/>NoColorSpace / NearestFilter / mipmaps=false"] --> C
  C --> D["src/player.js<br/>MeshStandardMaterial + customDepthMaterial"]
  D --> E["setPose(row, col)<br/>每帧同步 repeat=(0.25,0.25) 与 offset"]
  E --> F["日光 / 茶楼灯笼 / 栈桥落地灯<br/>实时像素法线明暗与 3D 轮廓阴影"]
```

### 资产拷贝与代码变更清单

| 文件 | 变更内容与关键参数 |
| :--- | :--- |
| [swordsman_sheet.png](file:///Users/kaihe/projects/2dhd/demos/threejs-cuihu/public/assets/textures/swordsman_sheet.png) | 从 [swordsman_ai_sheet.png](file:///Users/kaihe/projects/2dhd/assets_build/exports/char_compare/swordsman_ai_sheet.png) 复制（`256x384`，`4x4` 网格，每格 `64x96`，Alpha 仅 `0/255`，全帧脚底对齐 `y=92`） |
| [swordsman_normal.png](file:///Users/kaihe/projects/2dhd/demos/threejs-cuihu/public/assets/textures/swordsman_normal.png) | 从 [swordsman_ai_normal.png](file:///Users/kaihe/projects/2dhd/assets_build/exports/char_compare/swordsman_ai_normal.png) 复制（`256x384`，OpenGL 切线空间） |
| [src/assets.js](file:///Users/kaihe/projects/2dhd/demos/threejs-cuihu/src/assets.js) | `TEXTURE_FILES` 新增 `swordsman_normal` 并纳入 `NON_COLOR_TEXTURES`，经 `registerExternalTexture(tex, false)` 严格设置为 `THREE.NoColorSpace`、`NearestFilter`、`generateMipmaps = false` |
| [src/player.js](file:///Users/kaihe/projects/2dhd/demos/threejs-cuihu/src/player.js) | 接入 `normalMap`（`normalScale=(1.35, 1.35)`、`roughness=0.74`、`alphaTest=0.5`、`DoubleSide`），自发光调降至晴昼 `0.0` / 暮色 `0.04`；`setPose` 每帧同步 `spriteTex` 与 `normalTex` 的 `offset`（`repeat=(0.25, 0.25)`）；`customDepthMaterial` 共享 `spriteTex` 并设 `DoubleSide`；按有效像素身高 `74/96` 调优平面高度至 `1.48`（脚底 `y=92` 下沿 `(96-93)/96` 零浮空贴地） |
| [src/main.js](file:///Users/kaihe/projects/2dhd/demos/threejs-cuihu/src/main.js) | 向 `createPlayer` 传入 `loadedAssets.textures.swordsman_normal` |

> 注：严格遵守工作范围，未修改 `demos/godot-cuihu/`、`assets_build/`、`project.json` 与 `memory/MEMORY.md`，未执行 `git add` / `git commit`。

---

## 2. 验证结果与调优迭代

### 构建与运行时校验
- **生产构建**：在 `demos/threejs-cuihu` 执行 `npm run build`（Vite v6.4.6），25 个模块编译完成，**0 报错**（耗时 `401ms`）。
- **无头浏览器实测**：使用 `~/.local/bin/chrome-headless-shell` + Playwright（`1280x720`，Metal ANGLE WebGL，无 `Chrome.app` 弹跳）访问 `vite preview`（端口 `4183`，测毕已释放并经 `lsof` 确认无残留）：
  - **Console / Page / WebGL 报错**：`0`
  - **贴图与材质运行时断言**：`normalMap.colorSpace === ""`（`NoColorSpace`）、`magFilter/minFilter === 1003`（`NearestFilter`）、`generateMipmaps === false`；`map.colorSpace === "srgb"`；行走测试中 `map.offset` 与 `normalMap.offset` 同步更新为 `[0.25, 0.25]`；`customDepthMaterial.map === material.map`。

### 视觉审查与迭代调优（1 轮）
1. **首轮审查发现**：
   - 首轮 `dusk-lantern` 将角色放在茶楼前廊柱旁 `(3.35, 0.35)`，视角被茶楼红木立柱部分遮挡，且廊檐灯笼位于 `Y=3.25` 高位，侧向法线明暗受光不够直观；
   - 首轮 `normalScale=(1.25, 1.25)`、`emissiveIntensity=0.05`（暮色）在强环境光下法线褶皱起伏仍有提升空间。
2. **第二轮调优与复验**：
   - 将 `normalScale` 调至 `(1.35, 1.35)`、`roughness` 微调为 `0.74`、暮色 `emissiveIntensity` 收紧至 `0.04`（晴昼保持 `0.0`），并将 `height` 维持在 `1.48`（对应原角色 ~`1.14m` 视觉身高，脚底 `3/96` 零浮空）；
   - 将 `dusk-lantern` 实测机位调整至栈桥落地灯 `PierLantern`（`Y=0.96` 齐胸暖橙侧光）旁 `(5.12, 0.72, 4.72)`，人物右侧面部、衣袖、腰带受暖橙侧光雕塑感鲜明，左侧保留暮色冷调阴影对比，且在木栈桥面上投射清晰轮廓阴影。

---

## 3. 验收截图（1280×720）

| 验收场景 | 截图文件 | 重点验证项 |
| :--- | :--- | :--- |
| 晴昼全景 | [threejs-cuihu-v3-main.png](file:///Users/kaihe/projects/2dhd/files/threejs-cuihu-v3-main.png) | 侠客比例与茶楼/石桥协调、晴昼 `emissive=0` 自然受光、地面轮廓投影与零浮空贴地 |
| 拱桥实测行走 | [threejs-cuihu-v3-walk.png](file:///Users/kaihe/projects/2dhd/files/threejs-cuihu-v3-walk.png) | 键盘 `D` 实测走上弧形石拱桥、步态帧与法线贴图 UV 同步偏移、桥面 3D 轮廓阴影 |
| 暮色灯笼近景 | [threejs-cuihu-v3-dusk-lantern.png](file:///Users/kaihe/projects/2dhd/files/threejs-cuihu-v3-dusk-lantern.png) | 暮色下靠近栈桥落地灯 `PointLight` 时暖橙侧光与像素法线立体起伏、木板地面锐利轮廓投影 |
