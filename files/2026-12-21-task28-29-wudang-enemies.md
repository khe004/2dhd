# 交付报告：看板 #28/#29 武当擂台 3 散修 + 武当执法弟子正式战斗精灵

- **日期**：2026-12-21
- **分支**：`gemini/wudang-enemy-sprites`（基于最新 `origin/master` `d5a4eae`）
- **Worktree**：`/Users/kaihe/projects/2dhd-wudang-enemies`
- **关联任务**：看板 `#28`（武当擂台散修精灵：铁臂散修 / 双刀散修 / 黑袍首领）、`#29`（武当执法追兵精灵：武当执法弟子）
- **关联待办**：`tasks.md` 第 2 项；为 Claude `#26` / `#27` 的 `encounter_tables.json` `sprite` 字段提供正式美术资产与清单

## 一、核心产出总览

| 角色 | `sprite` 键 | Walk 身高 / Combat 身高 | `portrait_region` | 调色板色数 | 最高饱和度 | 品红残像素 | `foot_y` | 最小边距 LRT (Walk / Combat) | 用途 |
| :--- | :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :--- |
| 铁臂散修 | `wudang_ironarm` | `80px` / `78px` | `[13, 11, 38, 38]` | `46` | `0.584` | `0` | `[92, 92]` | `[12,9,13]` / `[29,29,15]` | `#26` 武当擂台比武 |
| 双刀散修 | `wudang_twinblade` | `74px` / `75px` | `[14, 17, 36, 36]` | `46` | `0.600` | `0` | `[92, 92]` | `[4,5,19]` / `[19,17,18]` | `#26` 武当擂台比武 |
| 黑袍首领 | `wudang_blackrobe` | `85px` / `84px` | `[12, 6, 41, 41]` | `46` | `0.529` | `0` | `[92, 92]` | `[4,4,8]` / `[25,27,7]` | `#26` 武当擂台压轴首领 |
| 武当执法弟子 | `wudang_enforcer` | `76px` / `76px` | `[14, 15, 36, 36]` | `46` | `0.493` | `0` | `[92, 92]` | `[9,8,17]` / `[18,16,17]` | `#27` 叛师追兵 / 门规执法战 |

> 完整数据清单已写入 [`demos/godot-cuihu/data/wudang_enemy_sprites.json`](../demos/godot-cuihu/data/wudang_enemy_sprites.json)，供 `#26` / `#27` 一行引用。

## 二、资产与管线明细

1. **原稿归档（8 张）**：`assets_build/16_wudang_enemies/raw/enemy_wudang_{ironarm,twinblade,blackrobe,enforcer}_{walk,combat}_raw.jpg`
   - 由 Coordinator 调 `image-generator` 原创生成（纯 `#FF00FF` 亮品红背景 4×4 网格，Walk `832×1248` / Combat `1024×1024`，零版权/金庸元素，零画死光晕特效），经 Coordinator 与本 Worker 双重逐张 `read_file` 审图通过。
2. **加工脚本与质检产出**：
   - `assets_build/16_wudang_enemies/process_wudang_enemy_sprites.py`（复用 `#14`/`#16` 四边泛洪+内孔挖空、护暗红/护暗边去溢色、锁相位缩放、头身比例对齐、国风低饱和量化 `sat<=0.62`、`PALETTE<=48`、OpenGL 切线法线）
   - 审阅质检图发现 `wudang_ironarm` 赤膊胸肌肤色干扰头部检测导致 Combat 偏高（`90px` vs Walk `80px`），显式锁定 `combat_scale_override`（`ironarm=1.00`, `twinblade=0.91`, `enforcer=0.95`）后实现 Walk/Combat 1:1 比例一致。
   - `assets_build/16_wudang_enemies/qa_report.json`
   - `assets_build/previews/wudang_enemies_board.jpg`（含 Hero / 宋明远 / Walk / Relit 对比、256 菱形头像、64 对话头像、Margins 统计）
3. **正式贴图与导入配置（24 张 PNG + 24 `.png.import`）**：
   - 8 张动作表：`enemy_wudang_*_{walk,combat}_sheet.png`（Walk `256×384` `64×96`/格，Combat `512×384` `128×96`/格）
   - 8 张专属 OpenGL 法线：`enemy_wudang_*_{walk,combat}_normal.png`（背景 `(128,128,255,0)`，alpha 与 Albedo 100% 对齐）
   - 4 张 `256×256` 铜金菱形战棋头像：`portrait_wudang_*.png`
   - 4 张 `64×64` 古风框对话头像：`portrait_dlg_wudang_*.png`
   - 全部 24 个 `.png.import` 符合 `compress/mode=0`、`mipmaps/generate=false`；全部 8 张法线 `.png.import` 设为 `compress/normal_map=1`、`process/fix_alpha_border=false`。

## 三、代码轻量通用化（100% 向后兼容）

- `demos/godot-cuihu/scripts/battle_unit.gd`：新增静态函数 `resolve_enemy_sprite_paths(variant)`，`setup_bandit()` 优先解析 `enemy_%s_{walk,combat}_{sheet,normal}.png`，缺失时回退 `enemy_heifeng_%s_...`（法线兜底 `swordsman_{normal,combat_normal}.png`）。
- `demos/godot-cuihu/scripts/battle_hud.gd`：新增静态函数 `resolve_enemy_portrait_file(unit_kind, variant)`，`update_enemy_card()` 优先解析 `portrait_%s.png`，缺失时回退 `portrait_heifeng_%s.png`，兜底 `portrait_dummy.png`。
- `demos/godot-cuihu/scripts/wudang_enemy_sprites_verify.gd`（附 `.uid`）：新增第 16 套门禁 `--verify-wudang-enemy-sprites`（53 项断言，覆盖清单、24 贴图与 import、128 帧像素不变量、身高层次、4 新敌人 + 3 旧劫匪 + 兜底加载），并提供独立抓拍模式 `--capture-wudang-enemies=<png>,{lineup,combat,hud}`。
- `demos/godot-cuihu/scripts/main.gd` & `scripts/run_checks.sh`：接入 `--verify-wudang-enemy-sprites`（共 16 套门禁）。
- **零触碰 PR #20 / #22 活跃脚本**（未改动 `sect_story_director.gd`、`sect_manager.gd`、`sect_content.json`、`encounter_tables.json`）。

## 四、实机渲染验收（Godot 4.7.2 Forward+/Metal `1280×720`）

| 截图 | 审验要点 | 结论 |
| :--- | :--- | :---: |
| `files/2026-12-21-task28-29-lineup.png` | 12 列战棋标准俯视列阵：4 名新敌 + 主角、顶部行动顺序条 5 头像、右侧 `铁臂散修` 256 铜金菱形头像、身高层次 `黑袍首领 > 铁臂散修 > 执法弟子 > 双刀散修` | 通过 |
| `files/2026-12-21-task28-29-combat.png` | 出招近景（Combat Col 2）：重拳/双刀交错/玄阴掌推掌/拔剑平刺与 OpenGL 法线受光、`黑袍首领` 菱形头像 | 通过 |
| `files/2026-12-21-task28-29-hud.png` | 正面近景（Walk Row 0 Col 0）：面部/发冠/白眉/佩剑/乌铁护臂清晰度、右侧 `武当执法弟子` 菱形头像与宋明远家族一致性 | 通过 |

全部 3 张实机图经亲自 `read_file` 复审：零品红边、零裁边、零多余血条、零缺字、像素锐利。

## 五、全量门禁回归（`bash scripts/run_checks.sh`）

16/16 套门禁全绿，共 **817/817** 项断言通过，0 `SCRIPT ERROR` / 0 `Parse Error` / 0 `SHADER ERROR`：

| 门禁 | 结果 | 门禁 | 结果 |
| :--- | :---: | :--- | :---: |
| `import` | ✓ | `dialogue-world` | 66/66 ✓ |
| `collision` | 34/34 ✓ | `luoyang` | 54/54 ✓ |
| `actions` | 39/39 ✓ | `luoyang-interiors` | 61/61 ✓ |
| `atmosphere` | 36/36 ✓ | `wudang` | 28/28 ✓ |
| `qi-aura` | 37/37 ✓ | `npc-sprites` | 77/77 ✓ |
| `battle` | 102/102 ✓ | `meridian` | 57/57 ✓ |
| `pixel-density` | 44/44 ✓ | `sect-loop` | 79/79 ✓ |
| `camera` | 24/24 ✓ | `wudang-enemy-sprites` | **53/53 ✓** |
| `audio` | 26/26 ✓ | **合计** | **817/817 ✓** |
