# 02_bridge_rocks 精建石拱桥与护岸岩块套件交付报告

## 1. 交付资产总览

依据 [`parts.json`](file:///Users/kaihe/projects/2dhd/assets_build/parts.json) 与 [`RULES.md`](file:///Users/kaihe/projects/2dhd/assets_build/RULES.md)，已完成《翠湖小筑》第二组精品 3D 资产建模、像素 PBR 贴图打包、QA 数值校验与多视角渲染审查（两轮打磨）。

| 资产名称 | 导出路径 | 三角面数 | 材质槽 / 贴图 | 局部尺寸 (m, Blender Z-Up) | 接地 `Z_min` |
| :--- | :--- | :---: | :--- | :--- | :---: |
| 单孔石拱桥 | [stone_arch_bridge.glb](file:///Users/kaihe/projects/2dhd/assets_build/exports/stone_arch_bridge.glb) | 10,012 | `mat_stone_block`、`mat_stone_dark`（64×64 Closest） | 5.340 × 1.970 × 2.553 | -0.350 m |
| 护岸岩块套件 | [shore_rock_kit.glb](file:///Users/kaihe/projects/2dhd/assets_build/exports/shore_rock_kit.glb) | 1,634 | `mat_shore_rock`（256×256 Closest 青苔像素图集） | 5 块独立块石（0.87~1.84 m） | 0.000 m |
| **合计** | — | **11,646**（预算 `<= 18,000`） | **3 套自包含 PBR（sRGB + Non-Color）** | — | 全部达标 |

---

## 2. 结构契约与核心细节

```mermaid
flowchart LR
    A["parts.json 数学契约"] --> B["桥面曲线 y_top(lx)=0.67+0.94*(1-(lx/2.60)^2)"]
    A --> C["半椭圆拱洞 |lx|<1.65"]
    B --> D["21 块微凸阶梯石板 (实测最大误差 0.0186m <= 0.02m)"]
    B --> E["双侧 6 望柱 + 弧形倒角栏板 (内净宽 1.40m)"]
    C --> F["21 块独立楔形拱券石 + 突出拱心石"]
    C --> G["双侧倒角错缝条石墙 + 深入水下 -0.35m 桥墩"]
```

### 2.1 `stone_arch_bridge.glb` 实现要点
- **桥面 walkable 曲线精度**：在 `lx ∈ [-2.60, 2.60]` 区间由 21 块微凸阶梯石板构成，实测法向顶面与 `y_top(lx)` 公式最大偏差 **0.0186 m**（严格小于 `0.020 m` 容差），保证角色过桥不浮空、不穿模。
- **中式拱券与砌筑**：沿半椭圆拱线均匀弧长分布 **21 块独立倒角楔形拱券石（voussoirs）** 与加厚突出的拱心石；双侧墙体与桥墩由错缝倒角条石块构筑，底部延伸至 `Z = -0.350 m` 没入水面以下；顶部加设弧形压顶石带。
- **望柱与石栏板**：双侧 `lz = ±0.80 m` 各布置 **6 根雕花柱头望柱**（方形基座 + 倒角柱身 + 莲瓣束腰 + 八角莲花柱头），保留 **1.40 m** 净宽通道；柱间以跟随桥面弧度的底座石枋、凹面雕花栏板及倒角寻杖扶手连接。

### 2.2 `shore_rock_kit.glb` 5 款护岸块石明细
全部采用多轮地质解理面剖切（`bisect_plane`）+ 多叶布尔并集 + 棱边 1 段倒角构造自然棱角体块，彻底消除方盒子与球体塑料感；并按 3D 法线与高度烘焙 **256×256 Closest 像素风青灰块石 + 顶部青苔过渡 PBR 图集**，各块石局部原点严格位于底面中心：

| 节点名称 | 三角面数 | 包围盒尺寸 (X × Y × Z, m) | 局部原点底面 `Z_min` | 造型特征 |
| :--- | :---: | :---: | :---: | :--- |
| `ShoreRock_01` | 318 | 1.30 × 1.04 × 0.93 | 0.0000 m | 宽厚阶梯平顶护岸岩，带顶部青苔阶台 |
| `ShoreRock_02` | 444 | 1.11 × 0.91 × 1.25 | 0.0000 m | 挺拔尖角主景石，斜切劈裂岩面 |
| `ShoreRock_03` | 354 | 1.84 × 1.12 × 1.11 | 0.0000 m | 双峰错落裂谷岩块，凹槽积苔 |
| `ShoreRock_04` | 196 | 0.88 × 0.87 × 0.87 | 0.0000 m | 紧凑方棱凿面石，适合岸线补隙 |
| `ShoreRock_05` | 322 | 1.73 × 1.53 × 0.96 | 0.0000 m | 宽大卧岸固坡石，平缓坡面过渡青苔 |

---

## 3. QA 数值校验与视觉打磨记录

1. **脚本工程目录**：
   - [tex_gen.py](file:///Users/kaihe/projects/2dhd/assets_build/02_bridge_rocks/tex_gen.py)（像素 PBR 生成、`sRGB`/`Non-Color` 顺序与 `Closest` 采样打包）
   - [build_bridge.py](file:///Users/kaihe/projects/2dhd/assets_build/02_bridge_rocks/build_bridge.py)（石拱桥生成与数学契约校验）
   - [build_rocks.py](file:///Users/kaihe/projects/2dhd/assets_build/02_bridge_rocks/build_rocks.py)（5 款解理石块与 UV 像素青苔烘焙）
   - [render_preview.py](file:///Users/kaihe/projects/2dhd/assets_build/02_bridge_rocks/render_preview.py)（Blender 5.3 Metal Cycles 多视角拼图渲染）
2. **QA 检查结果（`blender_qa_check.py --max-tris 18000`）**：
   - `stone_arch_bridge.glb`：`pass: true`，`errors: []`，`strict_non_manifold_edges: 0`，`degenerate_faces: 0`，`ngons: 0`，`ground_z_min: -0.35 m`。
   - `shore_rock_kit.glb`：`pass: true`，`errors: []`，`strict_non_manifold_edges: 0`，`degenerate_faces: 0`，`ngons: 0`，`ground_z_min: 0.0 m`。
3. **视觉审查与两轮打磨**：
   - 渲染拼图输出至 [02_bridge_rocks_preview.jpg](file:///Users/kaihe/projects/2dhd/assets_build/previews/02_bridge_rocks_preview.jpg)（**292.8 KB** `< 500 KB`）。
   - **第一轮打磨**：提亮青灰石材与岩块基础明度（修复初始版本拱券石与岩块底座偏暗问题），补齐水下桥墩错缝条石层，优化岩块相机构图避免最右侧 `ShoreRock_05` 裁切。
   - **第二轮打磨**：通过对比渲染特写与纹理原图定位并修复 `bmesh` 新增面未提前刷新法线导致 `apply_box_uv` 退化为竖向拉伸条纹的 bug（在投影前执行 `recalc_face_normals` + `normal_update`），重渲染后立面呈现清晰均匀的 `Closest` 像素颗粒。
