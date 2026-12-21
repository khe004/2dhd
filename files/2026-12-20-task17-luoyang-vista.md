# 看板 #17 交付报告：洛阳远景细化

- **任务**：Phase 3A 看板 #17（洛阳远景细化：多样式民居铺面 / 角楼与城门楼细节 / 城外远山天际线 / 秋日天空雾色与秋柳防过曝调校）
- **分支 / Worktree**：`gemini/luoyang-vista` @ `/Users/kaihe/projects/2dhd-ly-vista`（基线 `origin/master` `6af2f36`）
- **PR**：[#17](https://github.com/khe004/2dhd/pull/17)（已转为 Ready for Review，未自行 merge）
- **协作隔离**：未触碰广场 4 栋地标坐标、可走区碰撞、南门出城口及 #19 的 3 处门口交互回调；未修改主目录任何已追踪文件；北门 / 东门保持关闭。

## 1. 新增资产清单（`assets_build/12_luoyang/`）

全部增量新增（不覆盖原有 11 个 GLB），遵守 Blender 5.3、正面朝 `-Y`、底面 `Z=0`、无压缩 Y-Up GLB、Closest 插值、sRGB/Non-Color 分离及 `0.0175 m/px` 基准：

- **新贴图脚本**：`assets_build/12_luoyang/gen_vista_textures.py`（青砖 `ly_grey_brick`、靛青布棚 `ly_shop_awning`、赭褐布棚 `ly_shop_awning_warm`、古铜暗金额枋 `ly_gold_trim`、「茶/酒/布」幌子、「洛」字旌旗、`定鼎门 / 北邙门 / 嵩阳门` 门匾，无抖动量化、严格 `0.0175 m/px`）
- **新建模脚本**：`assets_build/12_luoyang/build_vista.py`（已生成 `luoyang_vista.blend` 与预览拼图 `assets_build/previews/luoyang_vista_preview.jpg`，`238.8 KB`）
- **Blender QA**：全部 11 个新增 GLB `ok=true, pass=true, errors=0, degenerate_faces=0`

| GLB | 说明 | 三角面 | `z_min` |
| :--- | :--- | :---: | :---: |
| `ly_house_c.glb` | 青砖硬山民居（阶梯两级山墙压脊） | 466 | `0.000` |
| `ly_house_d.glb` | 二层带檐廊铺面/客舍（朱栏回廊+腰檐） | 842 | `0.000` |
| `ly_shop_a.glb` | 靛青条纹布棚茶食小铺（「茶」幌） | 386 | `0.000` |
| `ly_shop_b.glb` | 赭褐布棚酒肆/布庄（「酒」「布」双幌） | 652 | `0.000` |
| `ly_watchtower.glb` | 城墙四角角楼/敌楼（重檐攒尖+斗拱+暗金+旌旗） | 1416 | `0.000` |
| `ly_city_gate_detail.glb` | 强化版重檐歇山城门楼（拱券朱门+斗拱+旌旗） | 2108 | `0.000` |
| `ly_plaque_gate_south/north/east.glb` | 三门匾额（定鼎门 / 北邙门 / 嵩阳门） | 14 × 3 | `-0.050` |
| `ly_hills_range_a/b.glb` | 嵩山/邙山层峦主脉与中远缓坡丘陵（无贴图，嵌入地面防悬空） | 310 × 2 | `-2.200` |

## 2. 场景与环境调校

- **`demos/godot-cuihu/shaders/ly_distant_hills.gdshader`**：无贴图水墨青黛远山着色器（台阶化山脊色阶、山脚轻岚薄雾、远距空气透视，0 pixel-density 风险）。
- **`demos/godot-cuihu/scripts/atmosphere_system.gd` & `world_router.gd`**：新增可选且离开自动还原的区域级环境覆盖接口（`set_region_env_override` / `clear_region_env_override`），保证翠湖 / 黑风官道 / 武当 / 战斗场地零回归。
- **`demos/godot-cuihu/scripts/region_luoyang_city.gd`**：
  - 混排 6 种民居/铺面变体（共 50 栋，分布：`ly_house_c:14`, `ly_house_d:10`, `ly_house_b:10`, `ly_shop_a:8`, `ly_house_a:4`, `ly_shop_b:4`）；
  - 丰富南大街两侧铺面与生活小景（`z=26.2, x=±8.4` 斜向展面 + 木箱/木桶/红叶灌木，严守镜头零遮挡）；
  - 补齐 4 座角楼（`CornerTower_NW/NE/SW/SE`）+ 2 座北墙敌楼（`NorthBastion_W/E`），三座城门升级为重檐歇山并挂 `定鼎门/北邙门/嵩阳门` 门匾；
  - 四向合围 12 组远近层峦远山（`r ≈ 66..96 m`，`camera_far=180.0`）；
  - 秋日天空雾色调校（湛蓝秋空 `#476B8F` → 暖杏地平 `#D1C2A8`、侧逆低斜暖阳 `(-31°,-70°)`、淡青灰秋雾 `fog_density=0.0052`、`glow_hdr_threshold=1.32`、`glow_bloom=0.08`）；
  - 局部复制秋柳材质并压低亮度（`_dim_luoyang_willows`），修复 PR #9 审查反馈的秋柳过曝偏白问题且零污染翠湖共用材质。
- **贴图导入规范**：164 个新提取 `ly_*.png.import` 全部规范为 `compress/mode=0`、`mipmaps/generate=false`、`"vram_texture": false`（0 违规）。

## 3. 自动化门禁结果（13/13 全绿，614/614 通过）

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
| `verify-luoyang`（原 46 + #17 新增 6 断言） | ✅ | **52/52** |
| `verify-wudang` | ✅ | 28/28 |
| `verify-npc-sprites` | ✅ | 77/77 |
| `verify-meridian` | ✅ | 57/57 |
| **合计** | **✅ 13/13** | **614/614** |

> 说明：二轮美术打磨调整南街斜向商铺后，首次全套跑出 `backdrop_houses_never_block_camera blocked=24`（仅南街 2 铺面扫入镜头射线）；将该 2 铺面微调至 `z=26.2, x=±8.4` 后复跑 `verify-luoyang` 达 **52/52 全绿**（0 `SCRIPT/Parse/SHADER ERROR`）。其余 12 套在代码未变下全部已绿（`44/44 pixel-density` 等）。

## 4. 实机验收截图（1280×720，均 < 5MB）

- `files/2026-12-20-ly-vista-north-overview.png`（1.1 MB）：广场向北望北门城楼（北邙门）、北墙敌楼与城外邙山层峦全景
- `files/2026-12-20-ly-vista-south-gate.png`（1.1 MB）：广场向南望南大街布棚铺面（茶/酒/布幌子清晰可读）与定鼎门城楼、嵩山远脊全景
- `files/2026-12-20-ly-vista-corner-and-willow.png`（1.1 MB）：西北角楼、北墙敌楼、青砖硬山/二层檐廊民居与秋柳调色特写
- `files/2026-12-20-ly-vista-follow-sky.png`（1.2 MB）：主角探索跟随视角下新天空与秋雾氛围图
- `files/2026-12-20-ly-vista-overview-compare.png`（1.5 MB）：与第一版 `overview` 同机位对比图（秋柳防过曝与光影层次对比显著）
- `assets_build/previews/luoyang_vista_preview.jpg`（238.8 KB）：6 大新增建筑正面 + 3/4 视角 Blender 预览拼图

## 5. 自审与后续备注

- 全部截图均已亲自 `read_file` 审阅两轮，完成以下打磨：阶梯硬山山墙、幌子抬高防遮挡、飞檐顺滑衔接、多峰山水脊线、东西翼远山合围无空隙、侧逆低斜暖阳照亮定鼎门与北邙门、南街铺面外扩确保零挡镜头。
- Worktree `/Users/kaihe/projects/2dhd-ly-vista` 原样保留待交叉评审。
