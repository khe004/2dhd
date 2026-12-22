# 任务 #18 交付报告：洛阳北街（威远镖局 / 六扇门 / 布庄 / 药铺 / 铁匠铺）

- **分支**：`gemini/luoyang-north-street`（基于 `origin/master` `74bdd84`）
- **Worktree**：`/Users/kaihe/projects/2dhd-ly-north`（保留待审）
- **状态**：待 review（Ready PR，全量 **17/17** 门禁 **874/874** 全绿，**0** SCRIPT / Parse / SHADER ERROR）

## 1. 交付概览与空间红线

严格遵循 `docs/LUOYANG_MAP.md` 与并行开发隔离原则，采用模块化独立目录与薄接入方案，与并行任务 #20 东市零冲突：

- **独立资产目录**：`assets_build/17_luoyang_north/`（`gen_north_textures.py`、`build_north_street.py`、`luoyang_north.blend` 与 `textures/`）
- **独立运行脚本**：`demos/godot-cuihu/scripts/region_luoyang_north.gd`（附 `.uid`）
- **独立回归门禁**：`demos/godot-cuihu/scripts/luoyang_north_verify.gd`（附 `.uid`，接入 `main.gd` 与 `scripts/run_checks.sh`）
- **薄接入**：`region_luoyang_city.gd` 仅组合挂载 `RegionLuoyangNorth`、合并可走高度与 `[E]` 交互分派、拆开 `BoundN` 留出牌坊中轴通道、加入北街 `BACKDROP_KEEP_OUT` 并补齐西南城墙内沿 5 栋外围民居（`backdrop_house_count = 46 >= 40` 无回归）
- **空间红线核验**：
  - `PLAZA_MAX.x = 15.0` 未变动
  - 北街专属区严格位于牌坊通道与 `x ∈ [-13.5, 20.5], z ∈ [-46.5, -10.0]`，未越界侵入东市（`x > 20.5`）
  - 零 backdrop 民居/树木落入北街可走区（原 `z ∈ {-16, -26, -36}` 的 6 棵行道树已让位移除）

## 2. 6 件未压缩 Y-up GLB 资产与 Blender QA

全部按 `0.0175 m/px`（≈57.14 px/m）基准制作、Closest 点采样、低饱和中原秋日色板、匾额与旗幌 1:1 UV 整贴（双面实体旗幌防背面剔除透空）。**157 个**提取贴图 `.png.import` 全部锁定 `compress/mode=0`（无损）与 `mipmaps/generate=false`（无 mipmap）。

| GLB | 建筑 / 资产 | 位置（世界坐标 / 朝向） | 三角面 | 材质数 | `z_min` | `glb_qa.py` | 核心外立面特征 |
| :--- | :--- | :--- | ---: | ---: | ---: | :---: | :--- |
| `ly_cloth_shop.glb` | 织锦布庄 | `(-5.5, 0, -14.0)` / `+90°` | 938 | 12 | `0.000` | 7/7 PASS | 彩布幌子「布」、户外晒布架（靛青/茜红/姜黄三绸）、窗前卷布柜台、山墙木构格窗、「织锦布庄」匾额 |
| `ly_escort_bureau.glb` | 威远镖局 | `(-6.0, 0, -25.0)` / `+90°` | 1,566 | 12 | `0.000` | 7/7 PASS | 高墙门楼与后堂重脊、黑漆铜钉大门、石狮一对、拴马桩一对、高耸「威远」镖旗杆、黑底金字「威远镖局」匾额 |
| `ly_liushanmen.glb` | 六扇门衙署 | `(14.0, 0, -25.0)` / `-90°` | 1,732 | 13 | `0.000` | 7/7 PASS | 重檐歇山顶、六根朱漆前檐大柱、高台三级石阶、抱鼓石鼓仪仗、落地衙灯与双「捕」旗、「六扇门」匾额 |
| `ly_apothecary.glb` | 回春药铺 | `(-5.5, 0, -40.5)` / `+90°` | 966 | 12 | `0.000` | 7/7 PASS | 青瓦药铺门面、百子柜格窗、挑臂金色药葫芦幌、「药」字布幌、山墙木构格窗、门口药罐、「回春药铺」匾额 |
| `ly_blacksmith.glb` | 百炼铁匠铺 | `(13.5, 0, -40.5)` / `-90°` | 916 | 10 | `0.000` | 7/7 PASS | 半敞口粗木打铁棚、南侧炭炉（无缝炭块 `ly_ember_emissive` 发光）、风箱、铁砧、淬火桶、兵器架、「百炼铁匠」匾额 |
| `ly_north_road.glb` | 北街青石板路面 | `(0, 0, 0)` | 240 | 2 | `-0.020` | 7/7 PASS | 主街 `y=0.012`、门槛/北门广场 `y=0.014`、两侧阶坪 `y=0.008~0.016`（高于 `ly_ground` 零 Z-fighting），门口路缘留缺口顺畅通行 |

- 全部 6 件资产：`non_manifold_edges = 0`、`degenerate_faces = 0`、`texture_issues = []`、`density_out_of_range = []`。
- 只做外立面与门口交互占位，不做内景（威远镖局/六扇门内景按规划放第二批）。

## 3. 交互点、光照与碰撞边界

- **暖光氛围**：5 铺门前共挂载 8 盏暖色灯笼 `OmniLight3D`；百炼铁匠铺南侧炉膛对齐挂载 `ForgeEmberLight`（暖橘强点光 `energy=3.8`、`range=7.4` 并带柔和呼吸闪烁，日间火光自然外溢至青石板坪；后续 #21 昼夜系统可直接接管夜亮调校）。
- **物理连通与边界**：
  - 牌坊中轴（`x ∈ [2.6, 5.4]`）彻底打通，实测从 `z=-1.8` 向北推杆可顺畅穿过牌坊至 `z=-9.60`，沿北街主轴一直走到北邙门前并被门前围挡稳停在 `z=-47.06`。
  - 5 铺门面与石狮/晒布架/旗杆均设独立 `BoxShape3D` 碰撞：织锦布庄挡停 `x=-2.56`、威远镖局 `x=-4.56`、六扇门 `x=10.41`、回春药铺 `x=-2.51`、百炼铁匠铺 `x=10.51`。
- **6 处 `[E]` 交互占位**：
  - 织锦布庄（挑选绸缎）、威远镖局（打听镖事）、六扇门衙署（查看卷宗）、回春药铺（问诊抓药）、百炼铁匠铺（打造兵刃）
  - 北邙门（城门紧闭，提示通往丐帮聚义坪、Phase 4 开放）

## 4. 实机截图验收与审图迭代（1280×720）

用 Godot 4.7.2 Forward+/Metal `--windowed --resolution 1280x720` 抓取并逐张 `read_file` 审图：

1. `files/2026-12-21-task18-north-overview.png`（`--capture-luoyang-north=...,overview`）：避开牌坊屋脊后全景北望，一览织锦布庄、威远镖局、六扇门衙署、回春药铺、百炼铁匠铺与北邙门层叠天际线，青石板路面零 Z-fighting。
2. `files/2026-12-21-task18-north-mid.png`（`...,mid`）：威远镖局与六扇门对峙近景，双侧黑底金字匾额清晰完整入框，展示 `[E] 威远镖局 · 打听镖事` 交互提示与对白弹窗。
3. `files/2026-12-21-task18-north-end.png`（`...,north`）：北段回春药铺（百子柜+药葫芦幌）与百炼铁匠铺（炭炉暖橘火光+无缝炭块）同框远眺北邙门。

**审图期间已闭环修复的 4 项细节**：
- 全景机位避开牌坊屋脊遮挡，并拉宽 `mid` 机位使双侧匾额同时完整入框；
- 匾额/旗幌字体改用粗笔划黑体（`STHeiti Medium` / `Hiragino Sans GB`）提升远距像素可读性，并将六扇门衙灯外移避免遮挡「六扇门」匾额；
- 回春药铺与织锦布庄两侧山墙补齐木构架与小格窗，消除沿街望去的空白粉墙；
- 百炼铁匠铺炭炉移至南侧敞口、匾额下移至前檐下方并重做无缝平铺炭块纹理（`emission_strength` 调至 `1.15`），确保从街南走近即可看清牌匾与暖橘炉火。

## 5. 全量回归门禁结果（17/17，874/874）

| 门禁 | 结果 |
| :--- | :--- |
| `import` | ✓ 0 error |
| `collision` | ✓ 34/34 |
| `actions` | ✓ 39/39 |
| `atmosphere` | ✓ 36/36 |
| `qi-aura` | ✓ 37/37 |
| `battle` | ✓ 102/102 |
| `pixel-density` | ✓ 44/44 |
| `camera` | ✓ 24/24 |
| `audio` | ✓ 26/26 |
| `dialogue-world` | ✓ 66/66 |
| `luoyang` | ✓ 54/54 |
| **`luoyang-north`（新增）** | **✓ 29/29**（修复重导后 9 个 `ly_carved_stone` `.png.import` 后复跑通过） |
| `luoyang-interiors` | ✓ 61/61 |
| `wudang` | ✓ 28/28 |
| `npc-sprites` | ✓ 77/77 |
| `meridian` | ✓ 57/57 |
| `sect-loop` | ✓ 79/79 |
| `wudang-sect` | ✓ 81/81 |

- **合计**：**17/17 门禁全绿，874/874 断言通过，0 SCRIPT / Parse / SHADER ERROR**。
- `luoyang-north` 关键指标：`north_mats=52`、`city_atmo=145`、`checked=157 bad=[]`、`houses=46 bad=[]`、`leave_city_zero_north_residue before=23 after=23`。

## 6. 变更文件清单

- 修改：`demos/godot-cuihu/scripts/region_luoyang_city.gd`、`demos/godot-cuihu/scripts/main.gd`、`scripts/run_checks.sh`、`docs/PROGRESS.md`
- 新增：
  - `assets_build/17_luoyang_north/{gen_north_textures.py,build_north_street.py,luoyang_north.blend,textures/}`
  - `demos/godot-cuihu/assets/models/ly_{cloth_shop,escort_bureau,liushanmen,apothecary,blacksmith,north_road}.glb`（及配套 `.glb.import`、157 张贴图与 `.png.import`）
  - `demos/godot-cuihu/scripts/region_luoyang_north.gd(.uid)`、`demos/godot-cuihu/scripts/luoyang_north_verify.gd(.uid)`
  - `files/2026-12-21-task18-north-{overview,mid,end}.png`、`files/2026-12-21-task18-luoyang-north.md`
