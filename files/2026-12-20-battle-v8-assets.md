# v8 演武战斗美术资产交付报告

> 关联任务：`tasks.md` 第 1 项 ｜ 管线：路线 C / 1 工业清洗管线（`assets_build/09_battle_v8/process_battle_assets.py`）｜ 状态：**全部通过并导入 Godot 4.7**

## 1. 管线总览

```mermaid
flowchart LR
    R1["wood_dummy_raw.jpg<br/>(832x1248 纯品红幕)"] --> P["process_battle_assets.py<br/>去品红/锁相采样/EPX/锁底"]
    R2["portrait_swordsman_raw.jpg<br/>(1024x1024 水墨半身)"] --> P
    R3["portrait_dummy_raw.jpg<br/>(1024x1024 水墨半身)"] --> P
    P --> E["assets_build/exports/battle_v8/<br/>10 张 PNG + manifest JSON"]
    P --> B["files/battle-v8-assets-board.png<br/>综合质检预览板"]
    E --> G["demos/godot-cuihu/assets/textures/<br/>Godot 4.7 无损/关 mipmap 导入"]
```

## 2. 原稿归档与产物清单

### 原稿归档 (`assets_build/09_battle_v8/raw/`)
| 文件 | 源原稿 | 尺寸 |
|---|---|---|
| [wood_dummy_raw.jpg](file:///Users/kaihe/projects/2dhd/assets_build/09_battle_v8/raw/wood_dummy_raw.jpg) | `wooden_dummy_sheet_v2_1797789724277.jpg` | 832×1248 |
| [portrait_swordsman_raw.jpg](file:///Users/kaihe/projects/2dhd/assets_build/09_battle_v8/raw/portrait_swordsman_raw.jpg) | `swordsman_portrait_1797789587043.jpg` | 1024×1024 |
| [portrait_dummy_raw.jpg](file:///Users/kaihe/projects/2dhd/assets_build/09_battle_v8/raw/portrait_dummy_raw.jpg) | `wooden_training_dummy_portrait_1797789584481.jpg` | 1024×1024 |

### 导出与 Godot 4.7 同步产物（10 张 PNG，SHA256 逐字节一致）
| 资产文件 | 规格 | 大小 | 用途 / 对应招式 |
|---|---|---|---|
| [wood_dummy_sheet.png](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/assets/textures/wood_dummy_sheet.png) | 256×384 (4×4, 64×96) | 35,132 B | 练功木人桩精灵表（front/left/right/back × idle/hit_light/hit_heavy/broken） |
| [wood_dummy_normal.png](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/assets/textures/wood_dummy_normal.png) | 256×384 RGB | 52,113 B | OpenGL 切线空间法线图（`+X`右/`+Y`上/`+Z`出，背景 `128,128,255`） |
| [portrait_swordsman.png](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/assets/textures/portrait_swordsman.png) | 256×256 RGBA | 54,022 B | 白衣侠客古铜金双线菱形头像（透明外框，发髻/剑柄完整居中） |
| [portrait_dummy.png](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/assets/textures/portrait_dummy.png) | 256×256 RGBA | 53,906 B | 练功木人桩古铜金双线菱形头像（透明外框，面左对峙构图） |
| [icon_skill_1_basic.png](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/assets/textures/icon_skill_1_basic.png) | 64×64 RGBA | 6,936 B | 青锋直刺（斜刺直剑 + 冰青剑芒星闪） |
| [icon_skill_2_pierce.png](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/assets/textures/icon_skill_2_pierce.png) | 64×64 RGBA | 6,928 B | 游龙穿云（碧玉龙首盘绕穿云枪芒 + 祥云） |
| [icon_skill_3_sweep.png](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/assets/textures/icon_skill_3_sweep.png) | 64×64 RGBA | 6,445 B | 翠湖横扫（翠绿湖波新月斩 + 横剑水花） |
| [icon_skill_4_ult.png](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/assets/textures/icon_skill_4_ult.png) | 64×64 RGBA | 8,211 B | 翠湖剑阵（金玉八卦阵环 + 五柄灵剑齐发） |
| [icon_skill_5_qinggong.png](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/assets/textures/icon_skill_5_qinggong.png) | 64×64 RGBA | 7,078 B | 踏雪无痕（云履腾空 + 雪纹涟漪 + 霜雪六花） |
| [icon_skill_6_qi.png](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/assets/textures/icon_skill_6_qi.png) | 64×64 RGBA | 7,135 B | 运功聚气（金莲托举丹田金辉气旋） |

- 元数据清单：[battle_v8_assets.json](file:///Users/kaihe/projects/2dhd/assets_build/exports/battle_v8/battle_v8_assets.json)
- 处理脚本：[process_battle_assets.py](file:///Users/kaihe/projects/2dhd/assets_build/09_battle_v8/process_battle_assets.py)
- 综合质检预览板：[battle-v8-assets-board.png](file:///Users/kaihe/projects/2dhd/files/battle-v8-assets-board.png)

## 3. 木人桩 QA 核验指标

| 指标 | 结果 | 目标/门禁 | 判定 |
|---|---|---|---|
| 图集与单格尺寸 | `256×384`（4×4，单格 `64×96`） | 精确 `256×384` | PASS |
| 像素网格采样步长 | `5.20 px`（FFT + 最小梯度双确认，`832/160 = 1248/240`） | 锁相无 mixel | PASS |
| Alpha 值域 | `{0, 255}` 纯二值 | 纯二值 Alpha | PASS |
| 透明像素 RGB=0 | 全部为 `(0,0,0)` | 严禁脏 RGB | PASS |
| 真正品红残留（`min(R,B)-G > 10` / `B-G > 6`） | `0` / `0` | `0` | PASS |
| 色板数量 | `28` 色（保留木纹/绳结/暗轮廓/红靶心，无抖动） | 风格统一克制 | PASS |
| 站立高度（Col 0） | `72 px`（与 `swordsman_sheet.png` `74 px` 匹配） | `70–74 px` | PASS |
| 全 16 帧高度/宽度范围 | 高 `56–72 px` / 宽 `33–37 px` | 破损/后仰自然变化 | PASS |
| 裁边检查 | 最小左右边距 `11 px`、最小顶部边距 `21 px` | `0` 裁边 | PASS |
| 锁底 `foot_y=92` | `16 / 16` 帧精确对齐 `y_max = 92` | `16 / 16` | PASS |
| 十字底座 X 锚点偏差 | 最大误差 `0.47 px`；同向抖动 `front=0.29 / left=0.53 / right=0.73 / back=0.28 px` | 受击后仰不滑步 | PASS |
| 法线图规范 | 透明区精确 `(128,128,255)`，前景全部 `Z >= 128` | OpenGL 切线规范 | PASS |

## 4. Godot 4.7 导入校验

已执行 `/opt/homebrew/bin/godot --headless --path /Users/kaihe/projects/2dhd/demos/godot-cuihu --import`（退出码 `0`，零报错）。
全部 10 个 `.import` 已核验：
- 统一配置：`compress/mode=0`（无损）、`mipmaps/generate=false`（关闭 mipmap）、`detect_3d/compress_to=0`（禁用自动 VRAM 压缩）。
- [wood_dummy_normal.png.import](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/assets/textures/wood_dummy_normal.png.import) 额外对齐 [swordsman_normal.png.import](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/assets/textures/swordsman_normal.png.import)：`compress/normal_map=1`、`process/fix_alpha_border=false`。
- [wood_dummy_sheet.png.import](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/assets/textures/wood_dummy_sheet.png.import) 额外对齐 [swordsman_sheet.png.import](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/assets/textures/swordsman_sheet.png.import)：`process/fix_alpha_border=true`。

> **挂载建议**：木人桩与侠客一致，可直接复用 `shaders/pixel_sprite_normal.gdshader`（`hframes=4, vframes=4`, `foot_y=92`, `anchor_x=32`）；行序 `0=front, 1=left, 2=right, 3=back`，列序 `0=idle, 1=hit_light, 2=hit_heavy, 3=broken`。

## 5. 约束合规声明
- 未修改任何现有 `swordsman_*.png`。
- 未修改 `demos/godot-cuihu/scripts/`、`shaders/`、`project.json`、`memory/MEMORY.md`。
- 未执行 `git commit`。
