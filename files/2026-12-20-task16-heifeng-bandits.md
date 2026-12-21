# 任务 #16 交付报告：黑风寨劫匪精灵重绘（正式走路 / 出招动作表、专属法线与头像）

> **PR**：[#19](https://github.com/khe004/2dhd/pull/19)（分支：`gemini/heifeng-bandits-art`，Worktree：`/Users/kaihe/projects/2dhd-bandits`，基准：`origin/master` `6af2f36`）  
> **状态**：待 review（已通过 13 套无头回归门禁 614/614 与 4 张 1280×720 战棋实机验收截图审验）

---

## 1. 目标与资产来源（版权合规声明）

- 替换 `#3`（[PR #8](https://github.com/khe004/2dhd/pull/8)）中使用主角轮廓重映射配色的占位精灵与共享法线，落地 `docs/STORY_OUTLINE.md` 4.1 规定的三名正式黑风寨劫匪资产。
- **版权与来源**：全部 6 张纯 `#FF00FF` 4×4 原稿均为**本项目原创 AI 辅助手绘像素资产**（由 Coordinator 内置 `image-generator` 产出并逐张审验通过，零发光死特效、无任何第三方游戏素材），已归档于 `assets_build/11_heifeng_bandits/raw/`：
  - `enemy_heifeng_leibiao_walk_raw.jpg` / `enemy_heifeng_leibiao_combat_raw.jpg`
  - `enemy_heifeng_blade_walk_raw.jpg` / `enemy_heifeng_blade_combat_raw.jpg`
  - `enemy_heifeng_spear_walk_raw.jpg` / `enemy_heifeng_spear_combat_raw.jpg`

---

## 2. 工业清洗管线与 96 帧 QA 指标

编写 `assets_build/11_heifeng_bandits/process_bandit_sprites.py` 替代原占位脚本 `make_bandit_sheets.py`，复用 `14_npcs_luoyang_wudang/process_npc_sprites.py` 与 `08_char_actions_v5/process_action_sheets.py` 核心算法（4 边界洪水填充 + 内部闭环除品红、保暗棕描边与**护暗红头带/枪缨**去溢色、零谷底 4×4 分割、相位锁定原生网格采样 + EPX Scale2x、头部比例联合缩放、防兵刃偏移躯干重心 X 居中、二进制 Alpha `{0, 255}` 且透明像素 `RGB=(0,0,0)`、低饱和国风量化 `sat <= 0.62`）。

| 角色 | Walk 规格 / 身高 | Combat 规格 / 缩放 | 调色数 | 品红残像素 | 裁切帧 | `foot_y` | 最小边距 `[L, R, T]` (Walk / Combat) | 最大饱和度 |
| :--- | :-: | :-: | :-: | :-: | :-: | :-: | :-: | :-: |
| **铁臂煞·雷彪** (`leibiao`) | `256×384` (`64×96`) · `79px` | `512×384` (`128×96`) · `1.070` | 46 | `0 + 0` | `0` | `[92, 92]` | `[6, 5, 12]` / `[16, 15, 7]` | `0.582` |
| **黑风刀客** (`blade`) | `256×384` (`64×96`) · `73px` | `512×384` (`128×96`) · `0.864` | 46 | `0 + 0` | `0` | `[92, 92]` | `[5, 4, 18]` / `[19, 18, 22]` | `0.575` |
| **黑风长枪哨** (`spear`) | `256×384` (`64×96`) · `74px` | `512×384` (`128×96`) · `1.100` | 46 | `0 + 0` | `0` | `[92, 92]` | `[3, 3, 11]` / `[1, 3, 12]` | `0.583` |

- **专属 OpenGL 切线空间法线**（6 张 RGBA PNG，`+X 右 / +Y 上 / +Z 外`，背景 `(128, 128, 255, 0)`，Alpha 100% 对齐 Albedo）：
  - `enemy_heifeng_{leibiao,blade,spear}_{walk,combat}_normal.png`
- **256×256 古风菱形战斗头像**（3 张 RGBA PNG，复用 `portrait_swordsman.png` 精确双层铜金菱形外框，消除原木桩框木屑漏边，从相位锁定原生 1× 正面清洗图整数倍最近邻放大）：
  - `portrait_heifeng_{leibiao,blade,spear}.png`
- **全部 15 张贴图 `.import` 校验**：均已设置 `compress/mode=0`（无损）、`mipmaps/generate=false`（无 mipmap）、`detect_3d/compress_to=0`；6 张法线图额外开启 `compress/normal_map=1` 与 `process/fix_alpha_border=false`。
- **质检板**：[`assets_build/previews/heifeng_bandits_qa_board.jpg`](../assets_build/previews/heifeng_bandits_qa_board.jpg)（431 KB，含 3 人 Walk+Combat Albedo/Normal、法线重打光对照、主角参考及 3 张头像）。

---

## 3. 代码与数据最小改动

1. **[`demos/godot-cuihu/scripts/battle_unit.gd`](../demos/godot-cuihu/scripts/battle_unit.gd)**：优先加载专属 `enemy_heifeng_%s_walk_normal.png` 与 `enemy_heifeng_%s_combat_normal.png`，缺失时优雅回退至 `swordsman_normal.png` / `swordsman_combat_normal.png`。
2. **[`demos/godot-cuihu/data/encounter_tables.json`](../demos/godot-cuihu/data/encounter_tables.json)**：为 3 名劫匪补充精确的顶部行动顺序条 `portrait_region`（雷彪 `[14, 12, 36, 36]`、刀客 `[14, 18, 36, 36]`、枪哨 `[14, 17, 36, 36]`），确保发髻与下巴完整居中无裁切。
3. **[`demos/godot-cuihu/scripts/bandit_battle_verifier.gd`](../demos/godot-cuihu/scripts/bandit_battle_verifier.gd)**：新增 6 项正式资产门禁断言（`battle` 总断言由 `94` 增至 **`100`**）：
   - `bandit_formal_sheets_dimensions_256x384_512x384`
   - `bandit_dedicated_opengl_normals_loaded_and_matched`（同时验证 `sprite_mat.normal_tex` 实绑专属法线）
   - `bandit_formal_sheets_binary_alpha_and_zero_magenta`
   - `bandit_formal_sheets_foot_y_locked_92`（全 96 帧 `foot_y ∈ [91, 93]`）
   - `bandit_portraits_256_and_lossless_no_mipmap_imports`
   - `bandit_formal_sprites_non_hero_silhouette`（与主角轮廓差异远超占位阈值）
4. **[`demos/godot-cuihu/scripts/battle_manager.gd`](../demos/godot-cuihu/scripts/battle_manager.gd)** / **[`main.gd`](../demos/godot-cuihu/scripts/main.gd)**：补充 `--capture-bandit-attack=` 与 `--capture-bandit-blade=` 电影级平视验收机位。

---

## 4. 自动化门禁结果（13/13 全绿，614/614）

执行 `bash scripts/run_checks.sh`，0 `SCRIPT ERROR` / `Parse Error` / `SHADER ERROR`：

| 门禁 | 结果 |
| :--- | :--- |
| `import` | ✓ |
| `collision` | `34/34` |
| `actions` | `39/39` |
| `atmosphere` | `36/36` |
| `qi-aura` | `37/37` |
| `battle` | **`100/100`**（含 #16 新增 6 项） |
| `pixel-density` | `44/44` |
| `camera` | `24/24` |
| `audio` | `26/26` |
| `dialogue-world` | `66/66` |
| `luoyang` | `46/46` |
| `wudang` | `28/28` |
| `npc-sprites` | `77/77` |
| `meridian` | `57/57` |

---

## 5. 1280×720 战棋实机验收截图（均 < 1.6 MB）

1. **棋盘对峙全景**（`TurnOrderBar` 新头像 + 三人站位与头身比/像素密度融合）：  
   [`2026-12-20-task16-bandit-overview.png`](2026-12-20-task16-bandit-overview.png)（1.5 MB）
2. **雷彪架招与敌方状态栏头像**（256×256 铜金菱形头像 + 金色架招轮廓）：  
   [`2026-12-20-task16-bandit-aim-card.png`](2026-12-20-task16-bandit-aim-card.png)（1.4 MB）
3. **雷彪重刀 & 枪哨长枪出招电影级平视特写**（`128×96` 零裁边 + 专属 OpenGL 法线立体受光）：  
   [`2026-12-20-task16-bandit-combat-closeup.png`](2026-12-20-task16-bandit-combat-closeup.png)（835 KB）
4. **刀客弯刀劈斩 & 状态栏头像特写**：  
   [`2026-12-20-task16-bandit-blade-closeup.png`](2026-12-20-task16-bandit-blade-closeup.png)（850 KB）

全部截图已逐张人工审验：无裁刀/裁枪、无品红残边、无浮空漂移、无头身失调，像素密度与主角清风剑客及翠湖石板地格完全统一。
