# 任务 #16 交付报告：黑风寨劫匪精灵重绘（含雷彪 v2 头领版）

> **PR**：[#19](https://github.com/khe004/2dhd/pull/19)（分支：`gemini/heifeng-bandits-art`，Worktree：`/Users/kaihe/projects/2dhd-bandits`，基准：`origin/master` `153a111`，含 `#11` 门派框架与 `sect-loop`）  
> **状态**：待 review / 合入（已通过 14/14 套无头回归门禁 695/695 与 4 张 1280×720 战棋实机验收截图审验）

---

## 1. 目标、v2 头领版迭代与资产来源（版权合规声明）

- 替换 `#3`（[PR #8](https://github.com/khe004/2dhd/pull/8)）中使用主角轮廓重映射配色的占位精灵与共享法线，落地 `docs/STORY_OUTLINE.md` 4.1 规定的三名正式黑风寨劫匪资产。
- **v2 雷彪头领版升级**（回应 Kai 审图指示与 Claude PR #19 审查意见）：
  - **体型放大**：雷彪走路基准高度由 `79px` 提升至 **`87px`**（对比刀客 `73px`、枪哨本体 `74px`、主角 `74px` 高出约 **18–19%**，幅宽 `[44, 55]`，宽肩魁梧压迫感鲜明），`combat_scale_override` 校准为 **`0.980`**（与新 Walk 头身比例严丝合缝，高举大刀零顶裁 `T=3`、横劈零边裁 `L/R=14`）。
  - **服饰与兵器区分**：换装**暗绛红内衫 + 墨黑铆钉皮甲 + 棕褐狼毛护肩 + 醒目旧铜护臂 + 满脸络腮胡 + 乌黑宽背大环重铁刀**，与灰蓝小兵（刀客/枪哨）及素白青衣主角一眼区分。
  - **刀客/枪哨保持定稿原样未动**。
- **版权与来源**：全部 6 张纯 `#FF00FF` 4×4 原稿均为**本项目原创 AI 辅助手绘像素资产**（由 Coordinator 内置 `image-generator` 产出并逐张审验通过，零发光死特效、无任何第三方游戏素材），已归档于 `assets_build/11_heifeng_bandits/raw/`：
  - `enemy_heifeng_leibiao_walk_raw.jpg`（v2 头领版） / `enemy_heifeng_leibiao_combat_raw.jpg`（v2 头领版）
  - `enemy_heifeng_blade_walk_raw.jpg` / `enemy_heifeng_blade_combat_raw.jpg`
  - `enemy_heifeng_spear_walk_raw.jpg` / `enemy_heifeng_spear_combat_raw.jpg`

---

## 2. 工业清洗管线与 96 帧 QA 指标

`assets_build/11_heifeng_bandits/process_bandit_sprites.py` 复用 `14_npcs_luoyang_wudang/process_npc_sprites.py` 与 `08_char_actions_v5/process_action_sheets.py` 核心算法（4 边界洪水填充 + 内部闭环除品红、保暗棕描边与**护暗绛红战袍/头带/枪缨与旧铜护臂**去溢色、零谷底 4×4 分割、相位锁定原生网格采样 + EPX Scale2x、头部比例联合缩放、防兵刃偏移躯干重心 X 居中、二进制 Alpha `{0, 255}` 且透明像素 `RGB=(0,0,0)`、低饱和国风量化 `sat <= 0.62`）。

| 角色 | Walk 规格 / 身高 | Walk 宽度范围 | Combat 规格 / 缩放 | 调色数 | 品红残像素 | 裁切帧 | `foot_y` | 最小边距 `[L, R, T]` (Walk / Combat) | 最大饱和度 |
| :--- | :-: | :-: | :-: | :-: | :-: | :-: | :-: | :-: | :-: |
| **铁臂煞·雷彪** (`leibiao` v2) | `256×384` (`64×96`) · **`87px`** | `[44, 55]` | `512×384` (`128×96`) · **`0.980`** | 46 | `0 + 0` | `0` | `[92, 92]` | `[3, 2, 6]` / `[14, 14, 3]` | `0.580` |
| **黑风刀客** (`blade`) | `256×384` (`64×96`) · `73px` | `[36, 46]` | `512×384` (`128×96`) · `0.864` | 46 | `0 + 0` | `0` | `[92, 92]` | `[5, 4, 18]` / `[19, 18, 22]` | `0.575` |
| **黑风长枪哨** (`spear`) | `256×384` (`64×96`) · `74px` | `[43, 56]` | `512×384` (`128×96`) · `1.100` | 46 | `0 + 0` | `0` | `[92, 92]` | `[3, 3, 11]` / `[1, 3, 12]` | `0.583` |

- **环首孔洞与色泽校验**：雷彪 Walk 与 Combat 全 32 帧环首刀环心品红孔洞彻底挖空，0 品红/粉紫残像素；暗绛红内衫像素（Walk `9,390px` / Combat `7,674px`，中位 RGB `[97, 63, 58]`）与旧铜护臂色泽饱满完好。
- **专属 OpenGL 切线空间法线**（6 张 RGBA PNG，`+X 右 / +Y 上 / +Z 外`，背景 `(128, 128, 255, 0)`，Alpha 100% 对齐 Albedo）：
  - `enemy_heifeng_{leibiao,blade,spear}_{walk,combat}_normal.png`
- **256×256 古风菱形战斗头像**（3 张 RGBA PNG，复用 `portrait_swordsman.png` 精确双层铜金菱形外框，从相位锁定原生 1× 正面清洗图整数倍最近邻放大；雷彪 v2 清晰呈现发髻、额扣、络腮胡、暗绛红内衫、狼毛领口与背后环首刀柄）：
  - `portrait_heifeng_{leibiao,blade,spear}.png`
- **全部 15 张贴图 `.import` 校验**：均保持 `compress/mode=0`（无损）、`mipmaps/generate=false`（无 mipmap）；6 张法线图均保持 `compress/normal_map=1`。
- **质检板**：[`assets_build/previews/heifeng_bandits_board.jpg`](../assets_build/previews/heifeng_bandits_board.jpg)（438 KB，含 3 人 Walk+Combat Albedo/Normal、法线重打光对照、主角参考及 3 张头像）。

---

## 3. 代码与数据最小改动

1. **[`demos/godot-cuihu/scripts/battle_unit.gd`](../demos/godot-cuihu/scripts/battle_unit.gd)**：优先加载专属 `enemy_heifeng_%s_walk_normal.png` 与 `enemy_heifeng_%s_combat_normal.png`，缺失时优雅回退至 `swordsman_normal.png` / `swordsman_combat_normal.png`。
2. **[`demos/godot-cuihu/data/encounter_tables.json`](../demos/godot-cuihu/data/encounter_tables.json)**：随雷彪 v2 身高增高、头顶上移，将 `heifeng_leibiao` 的 `portrait_region` 由 `[14, 12, 36, 36]` 精准校准至 **`[12, 4, 40, 40]`**（刀客 `[14, 18, 36, 36]`、枪哨 `[14, 17, 36, 36]`），确保顶部行动顺序条头像居中且发髻/额扣/络腮胡完整不裁切。
3. **[`demos/godot-cuihu/scripts/bandit_battle_verifier.gd`](../demos/godot-cuihu/scripts/bandit_battle_verifier.gd)**：在 `#16` 原有 6 项正式资产断言基础上，补强 2 项雷彪 v2 头领断言（`battle` 总断言由 `100` 增至 **`102`**）：
   - `leibiao_v2_boss_height_and_width_above_mooks`（验证雷彪 `r0c0` 身高 `>=85px` 且高于刀客 `r0c0` 与枪哨 `r1c0` 本体 `>=10px`、宽于刀客 `>=6px`）
   - `leibiao_v2_portrait_region_covers_head`（验证 `portrait_region` 位于合法范围且完整覆盖发髻顶部至下颌）
4. **[`demos/godot-cuihu/scripts/battle_manager.gd`](../demos/godot-cuihu/scripts/battle_manager.gd)** / **[`main.gd`](../demos/godot-cuihu/scripts/main.gd)**：补充 `--capture-bandit-attack=` 与 `--capture-bandit-blade=` 电影级平视验收机位。

---

## 4. 自动化门禁结果（14/14 全绿，695/695）

在 rebase 到最新 `origin/master`（`153a111`）后执行 `bash scripts/run_checks.sh`，0 `SCRIPT ERROR` / `Parse Error` / `SHADER ERROR`：

| 门禁 | 结果 |
| :--- | :--- |
| `import` | ✓ |
| `collision` | `34/34` |
| `actions` | `39/39` |
| `atmosphere` | `36/36` |
| `qi-aura` | `37/37` |
| `battle` | **`102/102`**（含 #16 原 6 项 + v2 头领 2 项） |
| `pixel-density` | `44/44` |
| `camera` | `24/24` |
| `audio` | `26/26` |
| `dialogue-world` | `66/66` |
| `luoyang` | `46/46` |
| `wudang` | `28/28` |
| `npc-sprites` | `77/77` |
| `meridian` | `57/57` |
| `sect-loop` | **`79/79`** |

---

## 5. 1280×720 战棋实机验收截图（均 < 1.6 MB）

1. **棋盘对峙全景**（雷彪体型一眼大一圈、暗绛红墨黑战袍与灰蓝小兵一秒区分、`TurnOrderBar` 头像居中清晰）：  
   [`2026-12-20-task16-bandit-move.png`](2026-12-20-task16-bandit-move.png)（1.5 MB）
2. **雷彪架招与敌方状态栏头像**（`256×256` 铜金菱形头像发髻/额扣/络腮胡完整 + 金色架招描边与 `+120 气血`）：  
   [`2026-12-20-task16-bandit-aim.png`](2026-12-20-task16-bandit-aim.png)（1.4 MB）
3. **雷彪重刀高举 & 枪哨长枪出招电影级平视特写**（乌黑宽背大环重铁刀零顶裁、旧铜护臂与专属 OpenGL 法线立体受光极锐利）：  
   [`2026-12-20-task16-bandit-combat-closeup.png`](2026-12-20-task16-bandit-combat-closeup.png)（837 KB）
4. **刀客弯刀劈斩特写**（后景雷彪黑红高大剪影与前景刀客/主角形成清晰主次层级）：  
   [`2026-12-20-task16-bandit-blade-closeup.png`](2026-12-20-task16-bandit-blade-closeup.png)（851 KB）

全部 4 张实机图已逐张通过 `read_file` 人工审验：无裁刀/裁枪、无品红残边、无浮空漂移、像素密度 `0.0175 m/px` 严格统一。
