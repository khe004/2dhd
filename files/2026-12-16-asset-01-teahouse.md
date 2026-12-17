# 01_teahouse 英雄主建筑（`teahouse.glb`）建模交付报告

## 1. 交付产物清单

| 类型 | 文件路径 | 规格 / 说明 |
| :--- | :--- | :--- |
| 导出 GLB 资产 | [teahouse.glb](file:///Users/kaihe/projects/2dhd/assets_build/exports/teahouse.glb) | 标准无压缩 glTF 2.0（`export_yup=True`, `export_draco_mesh_compression_enable=False`），**2.43 MB**，全贴图自包含打包 |
| 四视角渲染预览 | [01_teahouse_preview.jpg](file:///Users/kaihe/projects/2dhd/assets_build/previews/01_teahouse_preview.jpg) | Cycles Metal 40 spp + AgX 拼图（3/4 主视角、正面立面、牌匾/斗拱/宫灯/花格窗特写、飞檐翘角/筒瓦/山花特写），**339 KB** |
| 源工程与 QA 报告 | [teahouse.blend](file:///Users/kaihe/projects/2dhd/assets_build/01_teahouse/teahouse.blend) / [qa_report.json](file:///Users/kaihe/projects/2dhd/assets_build/01_teahouse/qa_report.json) | Blender 5.3.0 源文件与 `blender_qa_check.py` 数值质检 JSON |
| 模块化构建脚本 | [build_teahouse.py](file:///Users/kaihe/projects/2dhd/assets_build/01_teahouse/build_teahouse.py) 等 9 个脚本 | 位于 `assets_build/01_teahouse/`（含像素 PBR 生成、各建筑部件、预览渲染） |

## 2. 模块化建模架构

```mermaid
flowchart LR
  A["gen_textures.py<br/>9套像素 PBR/发光贴图"] --> B["materials.py<br/>Blender 5.3 Closest + Pack"]
  C["config.py<br/>统一坐标系与歇山顶曲面方程"] --> D["part_plinth_steps.py<br/>青石台基 + 5级踏跺/垂带石"]
  C --> E["part_structure_walls.py<br/>柱础立柱 + 围栏 + 3D花格窗/双扇门 + 室内茶席"]
  C --> F["part_roof_eaves.py<br/>举折歇山顶 + 3D筒瓦/瓦当 + 吻兽 + 山花圆窗 + 斗拱排椽"]
  C --> G["part_plaque_lanterns.py<br/>立体翠湖小筑牌匾 + Lantern_0..3 宫灯"]
  B --> H["build_teahouse.py<br/>合批降 DrawCall & 导出 GLB"]
  D & E & F & G --> H
  H --> I["blender_qa_check.py + render_preview.py<br/>数值 QA & 视觉双门禁"]
```

核心建筑模块亮点（彻底告别代码拼盒子）：
- **举折歇山顶与立体青瓦**：采用统一参数方程严格衔接上下坡与四坡翼面，铺设 **84 道独立 3D 弧形筒瓦瓦垄**、六角端面**瓦当**与檐口**滴水瓦**；正脊配双侧卷尾**吻兽**，四坡**戗脊**自然上扬收口并配屋脊小兽，两侧**山花**含博风板、悬鱼与圆形发光花窗。
- **檐下木构**：16 组一斗二升简化**斗拱**（柱头 + 补间铺作）承托挑檐桁，配分段贴合弧面的檐下**排椽**与老/仔角梁。
- **立面与室内空间**：10 根微收分红木立柱配三层**雕石柱础**；前廊寻杖栏杆与雀替花牙；实心墙体留真窗洞内嵌 **3D 立体木窗棂 + 内发光宣纸窗纸**；敞开双扇格栅门（外展避柱不遮窗）内显木地板、梁架吊顶、方茶桌、瓷茶壶/茶盏、木凳及木裙板置物架。
- **牌匾与宫灯**：**「翠湖小筑」**牌匾采用多层倒角木框、角饰与 6° 微倾悬匾安装，自制 `256x80` 像素金字宋体书法贴图，经主相机视线验算与实拍渲染确认**屋檐零遮挡**；4 盏带木帽、8 根 3D 弧形木肋骨、暖橘发光绸芯与垂穗的宫灯以独立命名节点 `Lantern_0..3` 精准落位于 `parts.json` 锚点。

## 3. 数值 QA 与契约对齐结果（`blender_qa_check.py`）

| 检查项 | 契约要求（`parts.json`） | 实测结果 | 结论 |
| :--- | :--- | :--- | :--- |
| QA 总体门禁 | `errors == []` | `ok: true, pass: true, errors: []` | 通过 |
| 三角面数 | `<= 38,000` | **36,592** | 通过 |
| 估算 DrawCall | 尽量低（`< 32`） | **17**（6 个 Mesh 对象，0 未使用材质槽） | 通过 |
| Engine Local X 包围盒 | `[-3.65, 3.65]` | `[-3.5748, 3.5748]` | 通过 |
| Engine Local Y 包围盒 | `[-0.30, 5.55]` | `[-0.2500, 5.5230]`（台基嵌地 `-0.25`） | 通过 |
| Engine Local Z 包围盒 | `[-2.75, 3.15]` | `[-2.6662, 2.9750]`（石阶对接 `y=0.67 -> 0.04`） | 通过 |
| 必需材质槽（9 个） | 全部命名一致且 Closest 打包 | 9/9 齐全，`magFilter=9728 (NEAREST)`，色彩空间零报错 | 通过 |
| 宫灯节点与锚点 | `Lantern_0..3` 精确坐标 | `(-2.95,2.68,1.95)`, `(-2.22,2.54,2.05)`, `(2.18,2.54,2.05)`, `(-2.95,2.68,-1.25)` | 通过 |
| 几何拓扑清洁度 | 无退化面/孤立点/严格非流形边 | `strict_non_manifold=0`, `degenerate=0`, `loose_verts=0`, `ngons=0` | 通过 |

> 注：`ground_z_min = -0.25m` 为 `parts.json` 约定的台基嵌地深度（避免岛屿坡面露底缝），属预期设计；无 Draco 压缩，可直接供 Godot 4.7 与 Three.js 加载。

## 4. 视觉审查与迭代打磨记录

1. **第 1 轮审查发现问题**：
   - 初版三角面 `53,932` 超预算，且四角戗脊外延使 `|X|` 达 `3.73m`、吻兽顶达 `5.565m` 略超包络；
   - 飞檐特写（Panel 4）发现直段排椽在凹弧翘角中段轻微穿出屋面瓦片，戗脊翘尖端部略显生硬；
   - 正面透过大门可见背墙过亮大窗，削弱茶桌茶壶层次；宫灯自发光 `3.2` 在 AgX 下偏白。
2. **第 2 轮精修与复测**：
   - 去除细窗棂/栏杆/排椽/斗拱小构件冗余倒角并优化为 25+17 路更厚重饱满的 3D 筒瓦瓦垄，三角面降至 **36,592**，三轴包络完全收敛进契约范围；
   - 排椽改双段贴合举折凹弧并下移至 `-0.145m` 望板之下，彻底消除穿模；戗脊末端重塑闭合阶梯翘尖与屋脊小兽；
   - 背墙改为温润木裙板 + 粉墙 + 木置物架（侧翼保留两扇雅致背窗），大门微开 `128°/52°`，室内瓷茶壶与茶席立体感显著增强；
   - 深化宫灯橘红绸面饱和度并调校自发光至 `2.25`，AgX 渲染呈现饱满暖橘烛光。复测 QA 与四视角拼图全部通过。
