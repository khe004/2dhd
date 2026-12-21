# 看板 #14 交付报告：洛阳与武当 9 名正式 NPC 精灵与法线（Phase 3A）

- **任务**：Phase 3A 看板 #14 — 洛阳与武当角色精灵（含无缝替换 `#5` 中 3 名占位 NPC：周铁拳、清风使、赵镖头）
- **分支 / PR**：`gemini/npc-sprites-3a` / [PR #15](https://github.com/khe004/2dhd/pull/15)
- **管线**：`assets_build/14_npcs_luoyang_wudang/process_npc_sprites.py`（复刻并适配 `assets_build/08_char_actions_v5/process_action_sheets.py`）
- **门禁结果**：`bash scripts/run_checks.sh` **10 套门禁 467/467 全绿**（既有 9 套 399/399 + 新增 `--verify-npc-sprites` 68/68），0 报错

## 1. 资产来源与合规说明（AGENTS.md 1.1）

全部 9 名 NPC 资产为 **100% 本项目原创 AI 辅助手绘像素资产 + 自研工业清洗管线产物**，零第三方素材：

- 原稿（`assets_build/14_npcs_luoyang_wudang/raw/`，每张 `832×1248` RGB JPEG，均 `~640–665 KB`）：由 Coordinator 按路线 C/1 调用内置 `image-generator` 基于纯品红 `#FF00FF` 背景生成并通过初审；
- 清洗与法线推导：由 `process_npc_sprites.py` 完成 4 边界 flood-fill + 内部闭环除品红、暗棕描边保护去溢色、山谷分割、多数透明面积中值重采样（`area-median`）、低饱和国风量化、OpenGL 切线空间法线生成与 `64×64` 古风框头像裁切；
- 版权边界：全部角色、服饰、造型与命名均属本项目原创或设计文档（`docs/STORY_OUTLINE.md` 3.1 / 第 5 节）既有设定。

## 2. 9 名正式 NPC 清单与像素指标

统一规格：`sheet = 256×384`（`4×4`，单格 `64×96`，行序 `Front/Left/Right/Back`，`Col 0–1` 待机呼吸、`Col 2–3` 对话动作）；`normal = 256×384` OpenGL 切线空间法线（`+X右/+Y上/+Z外`，背景 `(128,128,255)`，严格对齐 Alpha）；`portrait = 64×64` 古风金边方框头像；统一 `PIXEL_SIZE = 0.0175 m/px`、`foot_y = 92`。

| NPC ID | 名称 | 身份 / 派系 | 替换 `#5` | 正面高 (范围) | 色数 | 饱和度 mean/max | 品红残留 | 法线长度范围 | 特别修正 |
| :--- | :--- | :--- | :-: | :-: | :-: | :-: | :-: | :-: | :--- |
| `npc_zhou` | 周铁拳 | 江湖武馆教头 | ✅ | `75px` (`72–75`) | 40 | `0.364 / 0.531` | 0 | `0.988–1.008` | — |
| `npc_envoy` | 清风使 | 门派接引人 | ✅ | `74px` (`72–74`) | 40 | `0.214 / 0.424` | 0 | `0.988–1.008` | — |
| `npc_zhao` | 赵镖头 | 威远镖局镖师 | ✅ | `75px` (`73–75`) | 40 | `0.295 / 0.455` | 0 | `0.987–1.007` | — |
| `npc_wudang_qingxu` | 清虚道长 | 武当掌教 | — | `75px` (`73–75`) | 40 | `0.181 / 0.357` | 0 | `0.988–1.006` | — |
| `npc_wudang_song` | 宋明远 | 武当执法弟子 | — | `74px` (`72–74`) | 40 | `0.257 / 0.464` | 0 | `0.987–1.007` | — |
| `npc_wudang_songhe` | 松鹤 | 武当丹房道童 | — | `67px` (`65–67`) | 40 | `0.191 / 0.447` | 0 | `0.988–1.008` | 少年道童身高 `90.5%` 成人基准 |
| `npc_wudang_disciple` | 武当外门弟子 | 外门执役 | — | `73px` (`72–73`) | 40 | `0.187 / 0.332` | 0 | `0.988–1.007` | Row 0 Col 1 改为 Col 0 自然 1px 呼吸帧（与其余 3 行垂手待机一致） |
| `npc_luoyang_scholar` | 洛阳书院学正 | 书院学正 | — | `75px` (`73–75`) | 40 | `0.181 / 0.377` | 0 | `0.987–1.007` | **必修**：Row 0 / Row 3 Col 1 改为 Col 0 自然 1px 呼吸帧，消除待机卷轴换手闪动 |
| `npc_luoyang_innkeeper` | 洛阳客栈掌柜 | 客栈掌柜 | — | `72px` (`70–72`) | 40 | `0.372 / 0.518` | 0 | `0.988–1.007` | — |

> 注：参考主角 `swordsman_sheet.png` 身高为 `74px`、`mean sat = 0.327`、`max sat = 0.607`；全部 9 名 NPC 严格满足 `max sat <= 0.62` 低饱和国风规范与 144 帧 `foot_y = 92` 精准接地。  
> 审图微调记录：首轮 EPX 点采样 + 激进边缘腐蚀导致少量鞋底/手指/剑柄描边断线；升级为「暗描边保护就地去溢色 + 多数透明面积中值重采样（`area-median`）」后，144 帧全部描边连贯锐利。

## 3. 入库与接口变更

- **无缝替换 `#5` 占位**：覆盖 `demos/godot-cuihu/assets/textures/npc_{zhou,envoy,zhao}_{sheet,normal}.png`，未修改 `data/dialogues.json` 剧情逻辑，避免与并行任务冲突；
- **新增 6 名 NPC 资产与 9 张头像**：`npc_wudang_{qingxu,song,songhe,disciple}_{sheet,normal}.png`、`npc_luoyang_{scholar,innkeeper}_{sheet,normal}.png`、`portrait_npc_*.png`（全部 27 张贴图配套无损 Nearest 无 mipmap `.import`：`compress/mode=0`、`mipmaps/generate=false`、`detect_3d/compress_to=0`、法线 `compress/normal_map=1`）；
- **统一资产目录**：`demos/godot-cuihu/data/npc_sprite_catalog.json` 注册 9 名 NPC 的 `id / dialogue_npc_id / name / title / faction / sheet / normal / portrait / height_px / foot_y / pixel_size_m`，方便 `#12 / #13 / #15` 按 ID 直接引用；
- **自动化门禁**：新增 `demos/godot-cuihu/scripts/npc_sprites_verify.gd`（含 `.uid`），并在 `main.gd` 注册 `--verify-npc-sprites` 与 3 个验收抓图模式，加入 `scripts/run_checks.sh` `ALL_CHECKS`。

## 4. 验收与实机截图（1280×720 Forward+ Metal 4.0）

- **全家福质检拼接板**：[`assets_build/previews/npc_3a_roster_board.jpg`](../assets_build/previews/npc_3a_roster_board.jpg)（`428 KB`，含 4×4 Albedo + OpenGL Normal + Relit + 2× 头像）
- **T01 翠湖实机受光近景（周铁拳 + 清风使）**：[`files/npc_3a_t01_zhou_envoy.png`](npc_3a_t01_zhou_envoy.png)（`880 KB`）
- **T02 黑风官道实机受光近景（赵镖头）**：[`files/npc_3a_t02_zhao.png`](npc_3a_t02_zhao.png)（`797 KB`）
- **翠湖演武坪 9 NPC + 主角白衣侠客同框对比**：[`files/npc_3a_cuihu_lineup_9.png`](npc_3a_cuihu_lineup_9.png)（`~1.0 MB`）

目视验收结论：全部 9 名 NPC 与主角头身比一致、像素密度 `0.0175 m/px` 契合石砖与场景贴图、松鹤身高明显自然略矮、OpenGL 法线受光立体自然、脚底接地投影清晰、无浮空/过大/过小/品红残边。

## 5. 全套门禁日志摘要

```text
✓ import
✓ verify-collision      [VERIFY_PASS] All 34 route & collision checks passed with zero clipping!
✓ verify-actions        [ACTIONS_VERIFY_PASS] All 39 action FSM checks passed!
✓ verify-atmosphere     [ATMO_VERIFY_PASS] All 36 atmosphere checks passed!
✓ verify-qi-aura        [QI_VERIFY_PASS] All 37 Qi Aura checks passed!
✓ verify-battle         [BATTLE_VERIFY_PASS] All 94 battle system checks passed!
✓ verify-pixel-density  [PIXEL_VERIFY_PASS] All 43 pixel density checks passed!
✓ verify-camera         [CAM_VERIFY_PASS] All 24 camera checks passed!
✓ verify-audio          [AUDIO_VERIFY_PASS] All 26 audio checks passed!
✓ verify-dialogue-world [DW_VERIFY_PASS] All 66 dialogue-world checks passed!
✓ verify-npc-sprites    [NPC_VERIFY_PASS] All 68 npc-sprites checks passed!
```

总计：**10 套门禁 467/467 通过，0 报错**。

## 6. 备注

- `npc_wudang_qingxu` 原稿中 Row 3（背面）Col 2/3 拂尘随对话手势在视觉左右侧互换（Col 0/1 固定右侧），属轻微艺术细节差异，不影响正面/侧面与常规待机；后续如需绝对一致可在原稿层面补修。
- `worktree /Users/kaihe/projects/2dhd-npcs` 已保留待交叉 review。
