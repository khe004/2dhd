# 看板 #13 交付报告：武当山门场景（`S05_wudang_mountain`）

- **分支 / Worktree**：`gemini/wudang-mountain`（`/Users/kaihe/projects/2dhd-wudang`，已保留待审）
- **PR**：[#13](https://github.com/khe004/2dhd/pull/13)（已转为 Ready for Review，未自行 merge）
- **基准色板**：荆襄江汉低饱和色板（黛青 `#4D656C` · 云白 `#D6DCD8` · 青石 `#626A6C` · 丹木 `#7D5840`）
- **默认氛围**：`SPRING` / `MISTY` / 白昼（已注册玉虚宫室内/檐下防雪防湿排斥盒）

## 1. Blender 5.3 增量地标资产（`assets_build/13_wudang/`）

全部 GLB 遵循 `assets_build/RULES.md`（正面朝 Blender `-Y` / Godot `+Z`、`ground_z_min = 0.0`、无压缩 Y-Up、`Closest` 采样、`sRGB` / `Non-Color` 严格分离），并导出至 `assets_build/exports/` 与 `demos/godot-cuihu/assets/models/`：

| 资产 | 说明 | 接地 `Z_min` | QA Error |
| :--- | :--- | :-: | :-: |
| `wd_yuxu_hall.glb` | 玉虚宫双檐歇山灰瓦飞檐大殿、丹木梁柱、黑底金字「玉虚宫」匾额、暖光窗格、香炉 | `0.0` | `0` |
| `wd_taiji_plaza.glb` | 太极白石广场、阴阳太极八卦地砖拼花、4 段斜向八角石栏（四向敞开互通） | `0.0` | `0` |
| `wd_alchemy_room.glb` | 敞廊式武当丹房、铜质三足八卦炼丹炉（含炉火燃烬）、百草药架、丹瓶案几 | `0.0` | `0` |
| `wd_cliff_pavilion.glb` | 悬崖静室/云崖问道六角亭、飞檐铜宝顶、坐榻香炉、悬铃灯笼 | `0.0` | `0` |
| `wd_pine_steps.glb` | 九曲松道山门石牌坊（「武当山」匾额）、青石阶、古松、玄武太极道旗（支持拆件复用） | `0.0` | `0` |

- **预览图**：`assets_build/previews/wudang_preview.jpg`（208 KB，已完成两轮造型/松针体积与接地打磨）。

## 2. 像素密度统一与导入规范

- 运行 `assets_build/10_pixel_unify/pixel_unify.py` 统一处理新增贴图（含 `processed.json` SHA-256 记录）：
  - `wd_taiji_plaza_wd_taiji_floor_albedo.png`：`256×256 -> 512×512`（修正原 `1.72x` 至 `0.86x`）
  - `wd_pine_steps_wd_banner_albedo.png`：`64×128 -> 32×64`（修正原 `0.61x` 至 `1.22x`）
  - `wd_pine_steps_wd_pine_leaves.png`：`128×128` 调色量化（`1.00x`）
- 93 个 `wd_*.png.import` 全部关闭 mipmap（`mipmaps/generate=false`）。
- 牌匾文字 `wd_yuxu_hall_wd_plaque_yuxu_albedo.png` 与 `wd_pine_steps_wd_plaque_gate_albedo.png` 与原 `teahouse_plaque_cuihu_albedo.png` 一致加入 `EXEMPT` / `SKIP` 保持字形锐利。
- 实测武当场景 **47** 个材质：`px_bad = 0`，`lin_bad = 0`。

## 3. 场景拼装、联动与双向传送门

- **新场景脚本**：`demos/godot-cuihu/scripts/region_wudang_mountain.gd`（+.uid）
  - 五大区域自下而上贯通：九曲松道入口 → 太极广场 → 正北玉虚宫高台 / 东侧丹房 / 西侧悬崖静室。
  - 高复用现有资产：`cliff_kit.glb`、`bamboo_cluster.glb`、`shrub_kit.glb`、`shore_rock_kit.glb`、`prop_fence_seg.glb`、`waterfall.gdshader`、`water_mist.gdshader`。
  - 精准分层 3D 物理碰撞与高度采样：台基/石阶平滑行走，大殿外墙、炼丹炉、悬崖边缘严格拦截无穿模无跌落。
- **AtmosphereSystem 联动**：`register_region_materials` 支持可选 `p_shelter_min/max`（默认不影响 T02），确保武当玉虚宫防雪防湿排斥盒在切换 `WINTER/PRECIP` 后仍持续生效。
- **AudioManager 联动**：保留既有 `audio/` 资产零改动；`jingxiang` 板块按既有机理优雅回退无报错。
- **WorldRouter 与 JSON**：完善 `data/world_regions.json` 中 `S05_wudang_mountain` 的 `spawns`、`portals`、`facility_anchors`（拜师问道台/太极演武场/丹房炼丹炉/悬崖静室）；在 T01 左岸路径安全位置 `(-7.80, 0.67, 2.38)` 新增 `portal_to_wudang`（与 `BankWestCap` 及西出黑风官道传送门间距 `> 2.8m`，无碰撞冲突），支持按 `E` 双向切换 `T01 ↔ S05_wudang_mountain`。
- **渲染管线兼容**：`glb_loader.gd` 新增 `pine_leaves` 风动分类、武当牌匾/炉火自发光保留 Nearest 及 `wd_banner` 双面渲染。

## 4. 自动化门禁与实机截图

### 门禁结果（`bash scripts/run_checks.sh`：10/10 全绿，共 426 项断言）
- `verify-collision`：34/34
- `verify-actions`：39/39
- `verify-atmosphere`：36/36
- `verify-qi-aura`：37/37
- `verify-battle`：94/94
- `verify-pixel-density`：44/44
- `verify-camera`：24/24
- `verify-audio`：26/26
- `verify-dialogue-world`：66/66
- `verify-wudang`：**27/27**（覆盖切图、高度、设施锚点、冬季防雪盒、47 材质像素/Nearest、5 处碰撞边界、往返零节点与材质泄漏）

### 1280×720 实机截图（均在 `files/` 且 `< 5MB`，已逐张审图并完成 2 轮构图/遮挡修复）
1. `files/wudang_01_gate_plaza.png`（九曲松道「武当山」石牌坊入口、太极广场与远景三区同框）
2. `files/wudang_02_yuxu_hall.png`（玉虚宫正面双檐大殿、金字匾额与暖光窗格特写）
3. `files/wudang_03_alchemy_room.png`（丹房铜质三足八卦炼丹炉、燃烬炉火与药架场景）
4. `files/wudang_04_cliff_pavilion.png`（悬崖静室六角亭、飞瀑与云海远眺）

## 5. 已知待后续任务衔接
- 看板 #14（NPC 精灵）与 #15（武当门派内容）可直接对接 `world_regions.json` 中已预留的 4 处 `facility_anchors` 与 `S05_wudang_mountain` 出生点。
- `wd_*.glb` 存在仅开放边界边（`strict multi-face/wire=0`）的 QA 提示，属薄片/瓦檐常态，无几何错误或法线问题。
