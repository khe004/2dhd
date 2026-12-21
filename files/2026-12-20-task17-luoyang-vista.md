# 看板 #17 交付报告：洛阳远景细化（含 2026-12-21 审查整改）

- **任务**：Phase 3A 看板 #17（洛阳远景细化：多样式民居铺面 / 角楼与城门楼细节 / 城外远山天际线 / 秋日天空雾色与秋柳防过曝调校）
- **分支 / Worktree**：`gemini/luoyang-vista` @ `/Users/kaihe/projects/2dhd-ly-vista`（已 rebase 至最新 `origin/master` `153a111`，含 #11 门派框架与 `sect-loop`）
- **PR**：[#17](https://github.com/khe004/2dhd/pull/17)（已按 Claude 审查意见完成全部整改，未自行 merge，未触发 Claude Review）
- **协作隔离**：未触碰广场 4 栋地标坐标、可走区碰撞、南门出城口及 #19 的 3 处门口交互回调；未修改主目录任何已追踪文件；北门 / 东门保持关闭。

## 0. 2026-12-21 Claude 审查意见逐条整改

| 编号 | 审查意见 | 整改方案与实测结果 |
| :---: | :--- | :--- |
| 🔴 #1 | `sun_color` / `sun_energy` 覆盖写在 `sun_light` 赋值之后导致未生效 | 已将 `sun_light.light_color` / `sun_light.light_energy` 写回移至 `region_env_override` 覆盖块之后（`demos/godot-cuihu/scripts/atmosphere_system.gd`）；`clear_region_env_override()` 抽离 `_restore_env_baseline_props()` 确保离城 100% 恢复默认角度、颜色与亮度。`--verify-luoyang` 新增 `vista_sun_override_applied` 实测 `e=1.420 col=(1.0, 0.85, 0.62, 1.0) rot=(-31.0, -70.0, 0.0)`，离城回翠湖恢复 `sun_e=1.65` 与原角度 `(-45.0, 40.0, 0.0)`。 |
| 🟠 #2 | 与 PR #18 的 `interior_env_override` 冲突 | 保持单一简洁的 `set_region_env_override(ov: Dictionary)` / `clear_region_env_override()` 接口，供 PR #18 rebase 后直接复用并扩展 `enclosed` / `hide_god_rays`，未引入第二套并行覆盖机制。 |
| 🟡 #3 | 北望图正中远山为光滑大三角锥，与像素建筑质感差距大 | 重构 `assets_build/12_luoyang/build_vista.py` 的 `build_hills_range`：引入斜向 4 八度脊线分形噪声（`_ridged_fbm`）、log-sum-exp 多脊软衔接山坳、非对称坡度与交错对角剖分，压低高度（远山 `z_max=14.18m` / `tris=1134`、近山 `z_max=8.18m` / `tris=880`），在 `region_luoyang_city.gd` 错开城门中轴并将近层山体缩放至 `0.84~0.90`；同步升级 `ly_distant_hills.gdshader`（无贴图，世界空间粗像素皴擦肌理 + 阴阳坡侧逆暖阳 + 脊线轻描 + 山腰横岚）。北邙门/定鼎门与四角角楼稳居天际线主角。 |
| 🟡 #4 | 区域覆盖在战斗中未退让 | `atmosphere_system.gd` 使用 `use_region_env := not region_env_override.is_empty() and not in_battle_mode`；战斗中临时调用 `_restore_env_baseline_props()` 退回标准光照与相机参数，退出战斗自动恢复区域覆盖。`--verify-luoyang` 新增 `vista_env_override_yields_in_battle` 实测 `yield=true restore=true`。 |
| 🟢 #5 | `fog_aerial_perspective` 双层三元表达式可简化 | 已去掉双层三元，改用 `var fog_ap := lerpf(0.65, 0.82, _mist_f)` 并在 `if use_region_env:` 内写 `fog_ap = float(region_env_override.get("fog_aerial_perspective", fog_ap))`。 |

## 1. 资产清单与 QA（`assets_build/12_luoyang/`）

全部增量新增（不覆盖原有 11 个 GLB），遵守 Blender 5.3、正面朝 `-Y`、底面 `Z=0`、无压缩 Y-Up GLB、Closest 插值、sRGB/Non-Color 分离及 `0.0175 m/px` 基准：

- **新贴图脚本**：`assets_build/12_luoyang/gen_vista_textures.py`
- **新建模脚本**：`assets_build/12_luoyang/build_vista.py`（已重跑并保存 `luoyang_vista.blend`）
- **重导远山 Blender QA（`blender_qa_check.py`）**：
  - `ly_hills_range_a.glb`：`ok=true, pass=true, errors=0, degenerate_faces=0, tris=1134, z_min=-2.2, z_max=14.1773, 109.88 KB`
  - `ly_hills_range_b.glb`：`ok=true, pass=true, errors=0, degenerate_faces=0, tris=880, z_min=-2.2, z_max=8.1813, 84.89 KB`
- **贴图导入规范核查**：`demos/godot-cuihu/assets/models/ly_*.png.import` 共 **317** 个全部符合 `compress/mode=0`、`mipmaps/generate=false`、`"vram_texture": false`（`bad=0`）。

| GLB | 说明 | 三角面 | `z_min` |
| :--- | :--- | :---: | :---: |
| `ly_house_c.glb` | 青砖硬山民居（阶梯两级山墙压脊） | 466 | `0.000` |
| `ly_house_d.glb` | 二层带檐廊铺面/客舍（朱栏回廊+腰檐） | 842 | `0.000` |
| `ly_shop_a.glb` | 靛青条纹布棚茶食小铺（「茶」幌） | 386 | `0.000` |
| `ly_shop_b.glb` | 赭褐布棚酒肆/布庄（「酒」「布」双幌） | 652 | `0.000` |
| `ly_watchtower.glb` | 城墙四角角楼/敌楼（重檐攒尖+斗拱+暗金+旌旗） | 1416 | `0.000` |
| `ly_city_gate_detail.glb` | 强化版重檐歇山城门楼（拱券朱门+斗拱+旌旗） | 2108 | `0.000` |
| `ly_plaque_gate_south/north/east.glb` | 三门匾额（定鼎门 / 北邙门 / 嵩阳门） | 14 × 3 | `-0.050` |
| `ly_hills_range_a.glb` | 远层多山脊层峦剪影（重构，中轴留坳） | **1134** | `-2.200` |
| `ly_hills_range_b.glb` | 中远层缓坡山麓剪影（重构，压低衬城） | **880** | `-2.200` |

## 2. 自动化门禁结果（`bash scripts/run_checks.sh`，14/14 全绿，695/695 通过）

| 门禁 | 结果 | 通过数 |
| :--- | :---: | :---: |
| `import` | ✅ | - |
| `verify-collision` | ✅ | 34/34 |
| `verify-actions` | ✅ | 39/39 |
| `verify-atmosphere` | ✅ | 36/36 |
| `verify-qi-aura` | ✅ | 37/37 |
| `verify-battle` | ✅ | 94/94 |
| `verify-pixel-density` | ✅ | 44/44 |
| `verify-camera` | ✅ | 24/24 |
| `verify-audio` | ✅ | 26/26 |
| `verify-dialogue-world` | ✅ | 66/66 |
| `verify-luoyang`（新增 `vista_sun_override_applied` / `vista_env_override_yields_in_battle` + 离城恢复断言） | ✅ | **54/54** |
| `verify-wudang` | ✅ | 28/28 |
| `verify-npc-sprites` | ✅ | 77/77 |
| `verify-meridian` | ✅ | 57/57 |
| `verify-sect-loop` | ✅ | **79/79** |
| **合计** | **✅ 14/14** | **695/695** |

全程 0 `SCRIPT ERROR` / `Parse Error` / `SHADER ERROR`。

## 3. 重抓实机验收截图（1280×720，均 < 5MB，已逐张 `read_file` 审阅）

- `files/2026-12-20-ly-vista-north-overview.png`（1.1 MB）：北望全景——光滑大三角锥彻底消除，多山脊远山分列两翼与中段山坳，北邙门与两侧角楼稳居天际线主角，暖阳（`1.42`）温润不过曝。
- `files/2026-12-20-ly-vista-follow-sky.png`（1.2 MB）：主角探索跟随视角——主天空开阔清朗，远山低伏衬托，秋柳金黄自然不刺白。
- `files/2026-12-20-ly-vista-south-gate.png`（1.1 MB）：南门视角——定鼎门轮廓完整突出于天际线，两侧低缓远山自然合围，茶/布/酒幌子与生活小景接地稳固、无穿模浮空。
- 既有 `files/2026-12-20-ly-vista-corner-and-willow.png`、`files/2026-12-20-ly-vista-overview-compare.png` 与 `assets_build/previews/luoyang_vista_preview.jpg` 保持保留。

## 4. 后续协作

- 建议先合入本 PR #17，再由 PR #18 rebase 并直接复用 `set_region_env_override(ov: Dictionary)` 接口扩展 `enclosed` / `hide_god_rays`。
- Worktree `/Users/kaihe/projects/2dhd-ly-vista` 原样保留待合入。
