# 《翠湖小筑》03_dock_boat 资产交付报告

> 负责分组：`03_dock_boat`（临水木平台、木栈桥、古风木舟与码头道具套件）
> 契约依据：[parts.json](file:///Users/kaihe/projects/2dhd/assets_build/parts.json) · [RULES.md](file:///Users/kaihe/projects/2dhd/assets_build/RULES.md)

## 1. 交付产物与 QA 统计总览

全部 5 份标准无压缩 Y-up `.glb` 均已打包 `Closest` 像素风 PBR 贴图（Albedo/Emission 为 `sRGB`，Normal/Roughness 为 `Non-Color`），通过 Blender 5.3 `blender_qa_check.py` 校验（0 errors / 0 退化面 / 0 N-gon / 0 严格非流形边）。

| 资产文件 | 三角面数 | 预估 DrawCalls | 接地 `Z_min` (引擎 `Y_min`) | 包围盒尺寸 (m) | 文件大小 | QA 结果 |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| [waterside_dock_pier.glb](file:///Users/kaihe/projects/2dhd/assets_build/exports/waterside_dock_pier.glb) | `7,552` | `7` | `-1.100 m`（木桩入水底） | `6.43 × 6.27 × 2.61` | `638.42 KB` | PASS |
| [wooden_boat.glb](file:///Users/kaihe/projects/2dhd/assets_build/exports/wooden_boat.glb) | `2,684` | `2` | `-0.100 m`（吃水龙骨） | `0.97 × 2.55 × 0.54` | `194.09 KB` | PASS |
| [prop_crate.glb](file:///Users/kaihe/projects/2dhd/assets_build/exports/prop_crate.glb) | `1,260` | `2` | `0.000 m` | `0.52 × 0.52 × 0.51` | `124.50 KB` | PASS |
| [prop_barrel.glb](file:///Users/kaihe/projects/2dhd/assets_build/exports/prop_barrel.glb) | `636` | `2` | `0.000 m` | `0.44 × 0.44 × 0.46` | `86.86 KB` | PASS |
| [prop_fence_seg.glb](file:///Users/kaihe/projects/2dhd/assets_build/exports/prop_fence_seg.glb) | `745` | `2` | `0.000 m` | `1.50 × 0.12 × 0.62` | `85.11 KB` | PASS |
| **合计（预算 ≤ 20,000）** | **`12,877`** | **`15`** | — | — | **`1,128.98 KB`** | **全部 PASS** |

多视角 Cycles Metal 渲染预览拼图：[03_dock_boat_preview.jpg](file:///Users/kaihe/projects/2dhd/assets_build/previews/03_dock_boat_preview.jpg)（`233.4 KB`）。

---

## 2. 结构设计与坐标接口契合说明

```mermaid
flowchart LR
  subgraph Dock["waterside_dock_pier.glb (世界原点 4.20, 0.0, 1.40)"]
    LW["左翼平台 X:1.25..3.05, Z:0.55..2.45, Y=0.75"]
    CA["中廊平台 X:3.05..5.35, Z:1.52..2.45 (让出茶楼石阶槽口)"]
    RW["右翼平台 X:5.35..7.65, Z:-0.90..2.45, Y=0.75"]
    PIER["木栈桥 X:4.70..6.16, Z:2.45..5.35, Y=0.72"]
    LANT["PierLantern 节点 (1.76, 0.72, 3.74) / 世界 (5.96, 0.72, 5.14)"]
    LW --- CA --- RW
    CA --- PIER --- LANT
  end
```

### 2.1 `waterside_dock_pier.glb`
- **独立倒角木板条**：左翼、中廊、右翼与木栈桥均采用独立 `0.004m` 倒角木板条拼铺，带 `±0.0025m` 错落微高度与 8 组色阶贴图带随机分配，板间保留 `1.4~1.5cm` 透缝。
- **底梁与入水苔藓木桩**：配置外围封边梁、纵横托梁及 40° 斜撑；17 根十边形倒角木桩深入水底至 `Y = -1.10m`，纵向 UV 在水线附近过渡呈现湿润深棕与水生青苔绿斑。
- **榫卯栏杆与栈桥系缆桩**：外围红木榫卯栏杆（带阶梯望柱头）准确留出世界 `X [4.68, 6.18], Z = 2.40` 的栈桥入口；栈桥两侧布置 5 根系缆矮桩（前左桩附带螺旋系缆麻绳），并避让前右角灯座。
- **精雕镂空落地灯 `PierLantern`**：独立命名节点位于局部 `(1.76, 0.72, 3.74)`（对应世界 `(5.96, 0.72, 5.14)`），包含阶梯底座、红木四框镂空窗格、双层重檐小顶及发光灯芯材质 `mat_lantern_emissive`（`Emission Strength = 2.6`）。

### 2.2 `wooden_boat.glb`
- 严格按长 `2.55m`（引擎 `Z ∈ [-1.275, 1.275]`）、最大船宽 `0.94m`（含舷缘 `0.97m`）、龙骨 `Y = -0.10m`、吃水线 `Y = 0.00m`、船艏/船艉上翘舷缘 `Y = 0.42m` 构建双曲封闭实体船壳（壁厚 `2.8cm`），底部带水线湿润深色过渡。
- 内舱含 7 道 U 形深色木肋骨、5 条防滑底板条、3 块带托块坐板、梯形贴合船艏/船艉小甲板（含系缆桩）、斜置木桨与一圈螺旋盘绕的系缆麻绳。

### 2.3 可复用道具套件（均以中心 XZ、底部 `Y = 0.0` 对齐）
- `prop_crate.glb`：`~0.50m` 木箱，含凹陷内板条、四角护条、四面斜撑木条、顶盖板缝与十字捆扎麻绳。
- `prop_barrel.glb`：`h=0.46m, r=0.22m` 鼓肚橡木桶，16 瓣弧形桶壁、凹陷桶沿与平面木纹顶盖（含木塞），配双道锻铁铆钉金属箍（`Metallic = 0.85`）。
- `prop_fence_seg.glb`：`1.50m` 乡村错落双横杠木篱笆段，含 3 根削尖防潮苔根木桩与交叉麻绳绑扎结。

---

## 3. 视觉自检与迭代打磨记录

第一轮渲染 `03_dock_boat_preview.jpg` 后通过 `read_file` 逐格核查，发现并完成以下 1 轮精修：
1. **消除栈桥灯角重叠**：原前右栈桥角系缆桩 `(6.08, 5.24)` 侵入 `PierLantern` `(5.96, 5.14)` 外框，精修后移除了该角高出桥面的木桩（保留水下桩基），使落地灯完整干净坐落于栈桥尽头。
2. **木桶顶盖平面 UV 修复**：将圆形桶盖与底面由径向极坐标 UV 改为平面 XY 投影，消除顶面同心圆纹理拉伸，呈现自然直条木纹盖。
3. **船艏/船艉小甲板梯形贴合**：将矩形块替换为顺应船壳内缘曲线的梯形封闭板，消除弯角缝隙。
4. **日光木色调与篱笆绑绳强化**：提亮木板条与木箱内板暖杉木反照率约 15%~20% 以匹配参考图暖阳质感，并将篱笆绑绳改为交叉缠绕结构。

---

## 4. 源码目录索引（均位于 `assets_build/03_dock_boat/`）

- 贴图生成脚本：[generate_textures.py](file:///Users/kaihe/projects/2dhd/assets_build/03_dock_boat/generate_textures.py)（输出 29 张像素 PBR 贴图至 `textures/`）
- 共享材质/网格库：[common_materials.py](file:///Users/kaihe/projects/2dhd/assets_build/03_dock_boat/common_materials.py)
- 平台/栈桥建模：[build_dock_pier.py](file:///Users/kaihe/projects/2dhd/assets_build/03_dock_boat/build_dock_pier.py)
- 古风木舟建模：[build_wooden_boat.py](file:///Users/kaihe/projects/2dhd/assets_build/03_dock_boat/build_wooden_boat.py)
- 三件道具建模：[build_props.py](file:///Users/kaihe/projects/2dhd/assets_build/03_dock_boat/build_props.py)
- 预览渲染脚本：[render_preview.py](file:///Users/kaihe/projects/2dhd/assets_build/03_dock_boat/render_preview.py)
