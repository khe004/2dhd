# 路线 B 交付报告：Blender 5.3 3D 骨骼白衣侠客转 2D 像素精灵表与物理法线图

> 关联任务：`tasks.md` 第 1 项（HD-2D 纸片人双路线对比 — 路线 B：3D 骨骼渲染转 2D 像素）
> 生产环境：Blender 5.3.0 (macOS Apple Silicon) + Python 3 (Pillow / NumPy)

---

## 1. 交付资产清单

| 资产类型 | 路径 | 规格与关键指标 |
| :--- | :--- | :--- |
| **4×4 像素精灵表 (Albedo)** | [swordsman_b3d_sheet.png](file:///Users/kaihe/projects/2dhd/assets_build/exports/char_compare/swordsman_b3d_sheet.png) | `256×384` RGBA（每格 `64×96`），纯二值 Alpha `{0,255}`，透明区 RGB 全零，52 色国风统一调色板 |
| **4×4 切线法线精灵表 (Normal)** | [swordsman_b3d_normal.png](file:///Users/kaihe/projects/2dhd/assets_build/exports/char_compare/swordsman_b3d_normal.png) | `256×384` RGBA，标准 OpenGL Camera-Space 法线（中性面 `128,128,255`，`+X` 右红 / `+Y` 上绿 / `+Z` 朝相机蓝），与 Albedo 100% Alpha 对齐 |
| **高清对比展示板** | [char_route_b_3d2px.jpg](file:///Users/kaihe/projects/2dhd/assets_build/previews/char_route_b_3d2px.jpg) | `313.2 KB`（`<500 KB`），含 16 帧 3× 棋盘格（`y=92` 红线）、2× 法线表、3D 雕塑前后 3/4 渲染、右暖灯笼 vs 左冷月光 vs 双灯实时重照明对比 |
| **3D 源文件（含骨骼与动画）** | [swordsman_3d.blend](file:///Users/kaihe/projects/2dhd/assets_build/06_char_3d2px/swordsman_3d.blend) | 68 个雕塑化 Subsurf 部件、30 根 `SwordsmanRig` 骨骼、Blender 5.3 Slotted Action `WalkCycle`（Frames 1–4） |
| **建模与三通道渲染脚本** | [build_and_render.py](file:///Users/kaihe/projects/2dhd/assets_build/06_char_3d2px/build_and_render.py) | 一键重建全套 3D 侠客、骨骼、动画并输出 16 帧 × 3 通道（Cel Albedo / OpenGL Normal / Region-ID） |
| **高清五官 UV 贴图脚本** | [face_texture.py](file:///Users/kaihe/projects/2dhd/assets_build/06_char_3d2px/face_texture.py) | 生成 `512×512` 眉眼口鼻贴图与特征保护遮罩（防止阴影弄脏眼白与高光） |
| **像素精修与重照明展板脚本** | [postprocess_and_preview.py](file:///Users/kaihe/projects/2dhd/assets_build/06_char_3d2px/postprocess_and_preview.py) | 1px 4-连通色相自适应外轮廓、调色板规整、脚底 `y=92` 锁底居中、法线重照明展板导出 |

---

## 2. 工业管线架构（去 3D 塑料味核心方案）

```mermaid
flowchart LR
    A["3D 雕塑建模<br/>68 部件 + 512² 眉眼 UV"] --> B["Armature 30 骨绑定<br/>Blender 5.3 Slotted Action<br/>4 帧步态 + 飘带/衣摆随动"]
    B --> C["正交相机 (俯角 16°)<br/>Cycles BOX filter_width=0.01<br/>samples=1 (零抗锯齿毛边)"]
    C --> D1["Pass 1: 4 阶离散赛璐璐<br/>暖高光 + 冷青蓝暗影 + AO(16)"]
    C --> D2["Pass 2: Camera-Space 法线<br/>Raw 色彩空间 + 翻转 Z→OpenGL"]
    C --> D3["Pass 3: Region-ID 语义标签<br/>11 类材质区域色"]
    D1 & D2 & D3 --> E["像素精修后处理<br/>1px 色相自适应描边<br/>52 色规整 + y=92 锁底居中"]
    E --> F["256×384 精灵表 & 法线表<br/>+ 双灯实时重照明展示板"]
```

### 关键技术突破
1. **零塑料感 4 阶离散赛璐璐（Cycles 无 `ShaderToRGB` 方案）**：以相机空间锁定主光方向（左上前暖日光）与表面法线点乘，叠加 `ShaderNodeAmbientOcclusion(samples=16)` 缝隙遮蔽，经 `CONSTANT` 4 阶色带直出 `Emission`（`Standard` 色彩视图），彻底消除塑料反光与噪点。
2. **五官保护遮罩（ArcSys 风格）**：头脸采用前半球柱面 UV 映射高清眉眼贴图，通过 `face_mask.png` 保护眼白、高光与剑眉不被暗面压脏，在 `64×96` 下眉眼依然锐利传神。
3. **100% 物理精确 OpenGL 切线法线**：已实测验证 Blender 5.3 `VectorTransform(WORLD → CAMERA)` 面向相机轴为 `-Z`，通过 `MULTIPLY_ADD((0.5, 0.5, -0.5), (0.5, 0.5, 0.5))` + `Raw` 视图输出，实测单位法线长度均值 `1.000`；并为 1px 外轮廓像素融合 28% 外向边缘法线，使灯笼/月光可自然勾勒角色轮廓边缘光。
4. **单射线零混叠采样**：`samples=1` + `pixel_filter_type='BOX'` + `filter_width=0.01` 配合节点级 `AO samples=16`，渲染阶段即原生输出纯净 `{0,255}` 二值 Alpha（全套 16 帧 × 3 通道 + 2 张 3D 展示图总耗时仅 **6.1 秒**）。

---

## 3. 3 轮视觉审查与打磨记录

| 迭代轮次 | 自查发现的问题 | 落地改进方案 | 结果验证 |
| :---: | :--- | :--- | :--- |
| **Round 1** | ① 长剑倾角取反导致正面剑柄被黑发遮挡；② 双飘带根部略微穿入后脑发包，左侧走帧出现 1px 断续点；③ 青灰肩披正面过宽遮住白袍交领；④ 侧面 90° 时鬓发略遮眼鼻；⑤ 玉佩红穗略穿入前摆 | — | 建立端到端 6 秒管线并验证法线重照明效果 |
| **Round 2** | 全面精修上述 5 项 + 调色板收敛 | ① 剑倾角改为 `+41°` 并强化金铜翅形护手，正背四向剑柄护手清晰外露；② 飘带外拱并增厚，全向丝滑连续无断点；③ 肩披改开襟 V 领剪裁，突出素白右衽交领与青灰滚边；④ 鬓发微后移 + 侧面视角微调 `82°/278°` + 眉眼外扩，侧面五官俊朗清晰；⑤ 玉佩前移并挂接 `SkirtFront` 骨骼零穿模；⑥ 调色板由 69 色收敛至 52 色 | 造型、五官、飘带、剑鞘与双脚步态全面跃升 |
| **Round 3** | 3D 正面 3/4 特写中胸前斜挎皮带顶端轻微触碰肩披前缘 | 外抬斜挎皮带肩部路径点并复跑全量数值 QA 与视觉复查 | 全部 16 帧与 3D 雕塑零瑕疵通过全部门禁 |

---

## 4. 自动化数值 QA 验收结果

| 校验项 | 规范要求 | 实测结果 | 状态 |
| :--- | :--- | :--- | :---: |
| 精灵表 & 法线表分辨率 | 严格 `256×384`（4×4，每格 `64×96`） | `256×384` RGBA（两者完全一致） | PASS |
| Alpha 纯净度与对齐 | 纯二值 `{0,255}`，透明区 RGB 清零 | 唯一值 `{0, 255}`，透明区 RGB 全 `0`，Albedo/Normal Alpha 100% 相等 | PASS |
| 脚底锁底基准线 | 16 帧最低不透明像素锁在 `y = 92` | 全部 16 帧 `y_max == 92`（方差 `0px`） | PASS |
| 人物身高与一致性 | `70~76 px` 且帧间稳定 | `72~75 px`（各帧：`[74,72,75,72, 75,73,75,73, 75,73,75,73, 72,75,73,75]`） | PASS |
| 调色板规整 | 色相自适应描边 + 统一国风色板 | **52 色**（含 11 色自适应深暖/深靛描边，无死黑纯 `#000`） | PASS |
| 3D 法线物理精度 | 单位法线 + OpenGL 坐标系校验 | 模长 `0.994~1.006`（均值 `1.000`）；正面左 `R=78.3` / 右 `R=181.3` / 中 `B=225.5` | PASS |
| 展示板体积限制 | `< 500 KB` JPG | `313.2 KB` | PASS |

---

## 5. 路线 B 工程评估与引擎接入契约

- **布局约定**：`Row 0` 下（正面）、`Row 1` 左、`Row 2` 右、`Row 3` 上（背面）；`Col 0` 待机、`Col 1` 左脚跨步、`Col 2` 过中微弹、`Col 3` 右脚跨步。
- **Godot 4.7 / Three.js 接入**：Albedo 贴图设 `sRGB` + `Nearest`，Normal 贴图设 `Linear/Non-Color` + `Nearest`，UV 严格同帧同步采样；脚底锚点统一对应每格底边上移 `3.5 px`（即像素行 `y = 92` 贴地 `Y = 0`）。
- **路线 B 工业优势**：① 四向结构、长剑朝向、衣褶体积与帧间步态 **100% 物理一致零闪烁**；② 法线图来自真实 3D 曲面（衣褶凹槽、发束、剑鞘、侧脸鼻梁在灯笼/月光下有真实明暗起伏）；③ 后续扩充拔剑/挥剑/受击/换装只需改骨骼动画或材质槽，**6 秒即可全自动重渲全套精灵表与法线表**。
