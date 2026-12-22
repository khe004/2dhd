# 任务 #21 交付报告：洛阳西坊与夜间暗市

- **分支**：`gemini/luoyang-west-quarter`（已 rebase 至最新 `origin/master` `fc57133`，完整合拢 #25 东市 + #26 北街 + #27 武当战斗棋盘；PR #29 HEAD：`77cb03c`）
- **独立 worktree**：`/Users/kaihe/projects/2dhd-ly-west`（已保留，未修改主目录 `/Users/kaihe/projects/2dhd` 已追踪文件，未触碰 `2dhd-ly-east` / `2dhd-ly-north` / `2dhd-merge-pr24`，未修改 `project.json` / `memory/MEMORY.md`，未合并 PR）
- **全量门禁**：`bash scripts/run_checks.sh` **22/22 通过（1,087/1,087，0 SCRIPT/Parse/SHADER ERROR）**
- **GitHub CI**：`godot-checks / headless-gates` **SUCCESS**（3m59s，[run 50935887778](https://github.com/khe004/2dhd/actions/runs/50935887778/job/157239546797)），PR [#29](https://github.com/khe004/2dhd/pull/29) **Ready & MERGEABLE（未合并）**

## 一、核心交付内容

### 1. 模块化 3D 资产与场景（`assets_build/21_luoyang_west/`）
- **贴图脚本**：`gen_west_textures.py`（严格 `0.0175 m/px`，低饱和国风色板，量化无抖动），产出 `ly_west_bluestone`、`ly_west_dark_door`、`ly_west_ghost_lantern_emissive`、`ly_west_plaque_{pawn,grocer,lane,dark}`、`ly_west_bark`、`ly_west_foliage`。
- **Blender 5.3 脚本**：`build_west_quarter.py`，导出 10 件未压缩 Y-up GLB 至 `demos/godot-cuihu/assets/models/`（含 `.blend` 源文件 `luoyang_west.blend`）：
  - `ly_west_ground.glb`（西大街与偏巷青石板地坪，无缝衔接广场 `x = -15.0`）
  - `ly_west_pawnshop.glb`（西坊老当铺「恒通当」）
  - `ly_west_grocer.glb`（西坊杂货铺「西坊杂货」）
  - `ly_west_courtyard_gate.glb`（西坊民居院门与抱鼓石）
  - `ly_west_lane_arch.glb`（偏巷石拱牌门「幽巷」）
  - `ly_west_lane_wall.glb`（偏巷青砖院墙模块）
  - `ly_west_screen_wall.glb`（西端青砖影壁）
  - `ly_west_old_tree.glb`（古树秋叶像素簇）
  - `ly_dark_market_frame.glb`（偏巷尽头暗市门框 + 「子夜」石额 + 双幽青鬼灯）
  - `ly_dark_market_door_leaf.glb`（单扇铰链厚木铁钉门扉，支持昼闭/夜半启双态平滑旋转）
- **无损导入**：`138/138` 新贴图 `.import` 强制 `compress/mode=0`、`mipmaps/generate=false`（法线 `compress/normal_map=1`），像素密度审计 `50` 行 `bad=[]`，全部 Nearest 过滤。

### 2. 无名斗笠暗市接引人精灵（`gen_dm_guide_sprite.py`）
- 产出 `npc_west_dm_guide_sheet.png` 与 `npc_west_dm_guide_normal.png`（`256×384` RGBA 4×4，每格 `64×96`，`0.0175 m/px`，`foot_y = 92`，二值 alpha，`sat_max = 0.488`，OpenGL 切线空间法线校验通过）。
- 造型为宽檐玄竹斗笠 + 遮面玄巾 + 玄青长袍 + 幽青玉带 + 青竹引路杖，完全无名且不撞脸具名 NPC。

### 3. 场景挂载、空间边界红线与零镜头遮挡
- 新建 `demos/godot-cuihu/scripts/region_luoyang_west.gd`，薄挂接入 `region_luoyang_city.gd`。
- 空间边界严格限定 `x ∈ [-48.0, -15.0], z ∈ [-36.0, 8.0]`（西大街 `x ∈ [-46.0, -15.0], z ∈ [-2.0, 3.0]`，偏巷 `x ∈ [-38.4, -35.2], z ∈ [-25.8, -1.8]`），零侵入中央广场 / 北街 / 东市。
- **前置铁律全部达标**：
  - 西大街建筑全摆街北侧面向默认跟随镜头；`BACKDROP_KEEP_OUT` 新增西大街南侧视野锥 `Rect2(-51.0, 2.5, 36.0, 20.0)` 与北侧西坊建筑占位保护。
  - 在东北/西北极远安全区（9m 网格空心格点，距既有房屋 ~6.36m）补充安全补景房屋，并为北街 `west_fill` 增加偏巷/西街避让与防叠屋守卫：**`backdrop_house_count = 51`（>= 48），`backdrop_houses_never_block_camera blocked = 0`**。
  - 偏巷与西坊建筑纳入 `sync_camera_occlusion(cam_pos, hero_pos)`（世界空间三角面精查 `0.4/0.9/1.4m` 视线，回广场 `x >= -14.8` 或 `_exit_tree()` 100% 恢复可见）。
  - 全西坊 `0.6 m × 3 高度` 可见三角面求交：**`total=603 all3=0 street=0 lane=0 interact_bad=[]`（0% 全遮挡）**。
  - 拆分广场西沿碰撞 `BoundWN`/`BoundWS` 并北移原挡街柳树 `willow_left`，实现广场 ↔ 西大街 ↔ 偏巷无缝行走与外缘封挡。

### 4. 全城昼夜光照联动与暗市双态
- 在 `atmosphere_system.gd` 新增可选 `night_*` 覆盖混入（仅当 `_dusk_f > 0` 且非室内时生效，白昼默认 `LUOYANG_ENV_OVERRIDE` 与 T01/T02/武当/内景零变化）。
- 洛阳接入秋夜深蓝天穹 `(0.06, 0.09, 0.21)`、清冷月光 `(0.62, 0.74, 0.96, energy=0.44)`、暖暗夜雾及**墨蓝远山剪影**（`DistantHillsSkyline` 同步昼夜插值，消除夜景山体发白）。
- 全城独立复制 `_local_lattice_mats` / `_local_lantern_mats`（零污染 T01 共享材质）：
  - 白昼：格窗熄灭（`0.0`），广场灯笼维持基线（`0.60`），暗市鬼灯全灭（`0.0`），门扉紧闭（`0°`），内光幕与接引人隐去。
  - 入夜（按 `L` 键 / `set_dusk(true)`）：格栅窗暖黄点亮（`1.72`，保留清晰木格栅），红橘灯笼点光升至 `4.4+微摇曳`（`emissive=2.35`，保留竹骨），暗市幽青鬼灯亮起（`3.4+微摇曳`），门扉微启 `±38°` 透幽青微光，「子夜」石额微亮，无名斗笠接引人现身。

### 5. 5 处纯古风 `[E]` 交互（<= 39 字，零开发用语）
- `west_pawnshop`（西坊老当铺）、`west_grocer`（西坊杂货铺）、`west_courtyard`（西坊民居院门）、`west_lane_arch`（偏巷石拱牌门，昼夜双文案）、`dark_market_gate`（白昼紧闭线索 / 夜间切换为「暗市接引人 · 探听传闻」轮换 3 条图纸与传闻对白）。

## 二、审图精修记录

初版 5 张实机图审阅后完成 4 项精修并复拍确认：
1. 修复暗市「子夜」牌匾面片法线在 Blender `bmesh_to_object` 后翻转朝内的问题（改为导出前强制向外，并增加 `zf = z + 0.018` 防 Z-fight）。
2. 为 `DistantHillsSkyline` 接入夜间墨蓝山水着色插值，消除夜景远山发白。
3. 回调格栅窗（`3.35→1.72`）、红灯笼（`4.45→2.35`）、幽青鬼灯（`4.5→2.55`）自发光倍数至 HDR bloom 甜点区，清晰保留木格栅与灯笼竹骨纹理。
4. 略微抬升夜间环境光（`0.30→0.36`）并拓宽街灯照明半径（`6.8→7.6m`），并切换「子夜」匾额使用专属 `emission` 贴图。

## 三、实机验收截图（1280×720）

- `files/2026-12-21-task21-west-day.png`（西大街昼跟随：「西坊杂货」与「恒通当」清晰、零遮挡）
- `files/2026-12-21-task21-west-night.png`（西大街夜灯火：暖黄木格栅窗 + 红橘竹骨灯笼 + 暖青石街面）
- `files/2026-12-21-task21-lane-day.png`（偏巷昼闭跟随：「子夜」匾额清晰、门紧闭、鬼灯灭、无接引人）
- `files/2026-12-21-task21-lane-night.png`（偏巷夜开暗市跟随：门扉微启透幽青光、鬼灯亮、无名斗笠接引人现身 + 古风对白）
- `files/2026-12-21-task21-plaza-west-night.png`（广场+西坊夜全景：墨蓝远山剪影 + 城楼灯火 + 广场西坊连片灯火 + 偏巷幽光）

## 四、全量门禁结果（22/22，1,087/1,087）

```
✓ import
✓ verify-collision             34/34
✓ verify-actions               39/39
✓ verify-atmosphere            36/36
✓ verify-qi-aura               37/37
✓ verify-battle                102/102
✓ verify-pixel-density         44/44
✓ verify-camera                24/24
✓ verify-audio                 26/26
✓ verify-dialogue-world        66/66
✓ verify-luoyang               54/54
✓ verify-luoyang-north         33/33
✓ verify-luoyang-west          22/22
✓ verify-luoyang-interiors     61/61
✓ verify-luoyang-east          33/33
✓ verify-wudang                28/28
✓ verify-npc-sprites           77/77
✓ verify-meridian              57/57
✓ verify-sect-loop             79/79
✓ verify-wudang-sect           105/105
✓ verify-wudang-enemy-sprites  53/53
✓ verify-sect-panel            32/32
✓ verify-battle-stages         45/45
```

关键指标摘录：
- `[LYW_OK] backdrop_cushion_and_zero_block houses=51 (min 48) blocked=0`
- `[LYN_OK] backdrop_clear_of_north_walkable houses=51 bad=[]`
- `[LYN_OK] north_follow_cam_zero_full_occlusion total=1466 all3=0 south=337 south_all3=0`
- `[LYE_OK] no_backdrop_in_walkable_and_count_ok houses=51 in_walk=false`
- `[LYW_OK] west_pixel_density_and_nearest rows=50 bad=[]`
- `[LYW_OK] west_imports_lossless_no_mipmap checked=138 bad=[]`
- `[LYW_OK] dm_guide_sprite_and_normal_ok size_ok=true foot_ok=true bin=true sat=0.488 nrm_ok=true`
- `[LYW_OK] west_follow_cam_zero_full_occlusion total=603 all3=0 street=0 lane=0 interact_bad=[]`
- `[LYW_OK] west_occlusion_yields_and_restores_in_plaza arch_hid=true still_hid=[]`
- `[LYW_OK] day_state_closed_and_unlit lat=0.00 plaza_l=0.60 ghost_l=0.00 ghost_m=0.00 door=-0.0`
- `[LYW_OK] night_state_lit_and_dark_market_open sky=(0.06, 0.09, 0.21, 1.0) sun=0.44 lat=1.72 plaza_l=4.66 west_l=4.15 ghost_l=3.11 door=-38.0`
- `[LYW_OK] west_dialog_ancient_and_no_jargon count=9 len_bad=[] jargon=[]`
- `[LYW_OK] west_roundtrip_zero_leak before=24 after=24 sun_ok=true`

## 五、合并状态

已与最新 `origin/master`（`fc57133`，完整合拢 #25 东市 + #26 北街 + #27 武当战斗棋盘）完成无冲突 rebase，统一北街与西坊的 `sync_camera_occlusion` / `restore_all_occluders` / `get_occluder_nodes` 接口，洛阳全四区联测 22/22（1,087/1,087）全绿，补景房屋安全垫 51 栋（>= 48）。
