# v5 白衣侠客多动作精灵表与法线图工业化清洗报告（路线 1 / 路线 C）

## 管线总览

```mermaid
flowchart LR
  A["3 张 #FF00FF 原稿\n(run / combat / sit)"] --> B["四边洪泛去幕\n+ 闭合粉洞净化\n+ 1px 溢色剔除"]
  B --> C["前景谷底/连通域切分\n(保留剑气碎光)"]
  C --> D["逐格相位锁定采样\n(run 5.20 / combat 4.26 / sit 3.60)"]
  D --> E["EPX Scale2x\n+ 头身比例统一缩放\n+ 躯干/头部重心居中"]
  E --> F["色相门控锚定\nWalk 42色 + 极简专色"]
  F --> G["6 张成品 PNG + 法线图\n+ swordsman_actions.json"]
```

## 成品规格与硬指标验收（44/44 帧全过）

| 动作 | 贴图 / 法线图 | 画布 / 单格 | 网格与行序 | 色彩数（门控） | 帧高范围 | 水平安全边距 `(L, R)` | 脚底锁底 | 行内躯干 X 抖动 | 体积 (Albedo / Normal) |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **Walk 基准（保留）** | `swordsman_sheet.png` / `swordsman_normal.png` | `256×384` / `64×96` | `4×4` (前/左/右/后) | `42` | `73–74px` | 基准未改 | `y=92` | — | `44K / 61K` |
| **Run 疾跑** | `swordsman_run_sheet.png` / `swordsman_run_normal.png` | `256×384` / `64×96` | `4×4` (前/左/右/后) | `44` (`42+2` 裤灰) | `71–74px` | `≥(8, 7)px` | `16/16 y=92` | `0.51 / 0.73 / 0.43 / 1.00px` | `44K / 63K` |
| **Combat 拔剑挥斩** | `swordsman_combat_sheet.png` / `swordsman_combat_normal.png` | `512×384` / `128×96` | `4×4` (前/左/右/后) | `50` (`42+2+6` 钢剑/剑气) | `71–74px` | `≥(21, 17)px` | `16/16 y=92` | `0.46 / 0.79 / 0.58 / 1.00px` | `52K / 74K` |
| **Sit 落座饮茶** | `swordsman_sit_sheet.png` / `swordsman_sit_normal.png` | `256×288` / `64×96` | `4×3` (右/左/前) | `47` (`42+2+3` 青瓷杯) | `66–67px` | `≥(11, 10)px` | `12/12 y=92` | `0.38 / 0.78 / 0.40px` | `41K / 43K` |

## 关键工程修复与二轮审查结论

| 问题（Pass 1 视觉复核发现） | 根因 | Pass 2 修复措施 | 验收结果 |
| :--- | :--- | :--- | :--- |
| `Sit` 坐姿头宽偏大、身高 `72px` 近乎站姿 | 仅按头高缩放且坐姿原稿腿长偏长 | 结合 Walk `head_w / face_w / head_h` 联合锁定并钳制到真实坐姿比例 | `Sit` 高 `66–67px`（立姿 `90%`）、头宽 `21px`（Walk `22px`） |
| `Sit` 衣领/暗袖染上淡青绿，`Combat` 白袍高光被冷白吸色 | 专色（青瓷/剑气）参与全局最近邻量化 | 升级为**色相门控锚定**（衣袍肤发强制锁死 Walk 42 色，青瓷仅限 `g≥r+4.5` 杯体、钢剑/剑气仅限 `b≥r+6` 或冷白弧光） | `Run` `99.63%` 像素零色差；`Sit` 青瓷专色从 `466px` 收敛至纯杯体 `256px` |
| 浅棋盘格上远端钢剑尖对比略柔 | 最暗钢色 `(136,151,167)` 明度偏高 | 剑锋暗边调整为 `(112,128,148)`，法线图对剑气采用平缓发光斜率（防黑边） | 剑尖与青白弧光在明/暗背景均清晰无断像素 |
| `Combat` 外伸剑尖与脱离碎光切分风险 | 硬等分 `W/4` 紧贴 `Row0 Col3` / `Row1 Col2` 边界 | 改用全图前景谷底切分 + 连通域碎光归属 + 闭合品红洞清除 | `44/44` 帧零裁边、零品红边、零透明 RGB 脏值 |

## 统一质检项

- **Alpha / 背景**：全图严格二值 Alpha `{0, 255}`，透明区 RGB 全 `(0,0,0)`，品红残留像素 `0`。
- **法线对齐**：OpenGL 切线空间 `+X右 / +Y上 / +Z前`，背景严格 `(128,128,255)`，前景 `Z ≥ 128`，Alpha 与 Albedo 逐像素一致。
- **元数据清单**：`swordsman_actions.json`（`schema: swordsman_actions_v5`）已同步记录 `size / grid / cell_size / foot_y=92 / anchor_x / rows / fps / loop` 及逐帧 bbox 与居中统计。
- **字节校验**：`assets_build/exports/char_actions_v5/` 与 `demos/godot-cuihu/assets/textures/` 下 6 张 PNG 及 `swordsman_actions.json` SHA-256 100% 一致；原 `swordsman_sheet.png` / `swordsman_normal.png` 未改动。

## 产物路径清单

- 原稿备份：`/Users/kaihe/projects/2dhd/assets_build/08_char_actions_v5/raw/`
- 清洗脚本：`/Users/kaihe/projects/2dhd/assets_build/08_char_actions_v5/process_action_sheets.py`
- 导出成品：`/Users/kaihe/projects/2dhd/assets_build/exports/char_actions_v5/`（6 PNG + `swordsman_actions.json`）
- Godot 贴图目录：`/Users/kaihe/projects/2dhd/demos/godot-cuihu/assets/textures/`（仅新增 v5 文件，未改脚本/场景）
- 高清质检展板：`/Users/kaihe/projects/2dhd/assets_build/previews/char_v5_actions_board.jpg`（`615.2 KB`，含棋盘格、`y=92` 红底线、躯干居中绿线、四动作头身比对照、法线图与双灯重照明）

## 后续接入建议（供下游 Godot 线程）

1. 导入新 6 张 PNG 时沿用 Walk 的 `filter_nearest` / 关闭 mipmap 设置，法线图按 `Normal Map` / `hint_normal` 采样。
2. `combat` 帧宽 `128px`、`run`/`sit` 帧宽 `64px`，切换动作时保持统一像素密度（`QuadMesh` 宽度随 `cell_w / 64.0` 缩放，脚底锚定 `y=92`、水平锚定 `anchor_x = cell_w / 2`）即可实现站/跑/拔剑/落座零跳帧切换。
