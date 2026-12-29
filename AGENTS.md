# AGENTS.md：多 AI 协作规则

本仓库会有多个 AI（Claude Code、Codex、Gemini 等）和人一起开发。所有 AI 开工前先读完本文件，
再读 [`docs/PROGRESS.md`](docs/PROGRESS.md) 看当前谁在做什么。`CLAUDE.md` 只是指向本文件。

## 1. 项目目标与风格

- **玩法方向**：做一款高自由度的国风武侠**开放沙盒 RPG**。没有固定主角身世，也没有强制线性主线：
  玩家自由出身，拜入门派或做散人，在门派日常、门规、门派兴衰剧情和公共江湖（武馆、镖局、悬赏等）里成长，
  战斗是棋盘回合制。玩法参考《北大侠客行》的门派生态、《太吾绘卷》的门派兴衰与《八方旅人》的独立篇章结构；
  另设一条**隐藏真主线**（详见 `docs/STORY_DESIGN.md`），**可整局不触发**——只玩门派线与公共江湖时仍为开放沙盒，触发后按善、恶、中立走向多结局。
- **视觉标杆不变**：画面仍以《逸剑风云决》为标杆的 HD-2D：低多边形像素纹理 3D 场景 +
  2D 像素法线精灵 + 现代光影（平面倒影、移轴景深、泛光、暗角）。
- 世界观、门派、地图、剧情和系统设计以 `docs/` 下的设计文档为准（`WORLDVIEW.md`、`WORLD_MAP.md`、
  `STORY_OUTLINE.md`、`STORY_DESIGN.md`、`SYSTEMS_PLAN.md`）。`demos/godot-cuihu/` 里的"翠湖"地名、人名、招式名
  只是技术原型的占位，不是正式设定。
- 主力工程是 `demos/godot-cuihu/`（Godot 4.7.2，Forward+）。`demos/threejs-cuihu/` 冻结在 v3，
  除非人明确要求，否则不要动。
- 项目背景、操作说明、模块分工见 [`README.md`](README.md)；视觉拆解见 [`instructions.md`](instructions.md)；
  长期决策见 [`memory/MEMORY.md`](memory/MEMORY.md)。
- 可复用的 HD-2D 做法（像素规范、Blender 建模、角色精灵、镜头景深、技能演出、门禁）写在
  [`docs/hd2d-playbook/`](docs/hd2d-playbook/README.md)，通用脚本在 `tools/hd2d/`，对应技能在 `.claude/skills/hd2d-*`。
  改了这类规范级数值或管线，记得同步手册和通用脚本，并跑 `tools/hd2d/selftest/run_selftest.sh`。

### 1.1 版权边界（非商用同人项目，仓库公开）

本项目自娱自乐、不商用，致敬式命名可以接受；但仓库是公开的，**直接搬运原作内容**不行：

- **可以**：门派名、地名，以及致敬经典武侠的武功名、招式名、组织名（例如丐帮掌法用"亢龙有悔"这类招名）。
- **不可以**：照抄小说原文段落、台词；使用原作或其他游戏的美术、立绘、截图、模型、音乐、音效素材；
  直接用他作的角色人名和完整剧情桥段。
- 美术和音频只用本项目自己制作或授权明确（CC0 / 可再分发）的素材，来源写进报告。

### 1.2 范围控制（先做深一个，再复制）

- 新玩法先做**一个完整闭环**验证好玩，再扩到更多内容。门派生态先做 1 座城 + 1 个门派
  （拜师 → 日常 → 门规 → 一条门派剧情 → 出师 / 叛师），跑通后再复制到其他门派。
- 设计文档里的数值都算首版占位，以门禁和实机试玩为准；美术色值和尺寸以第 3 节像素规范为准。
- 写或改任何台词，先读 [`docs/DIALOGUE_STYLE.md`](docs/DIALOGUE_STYLE.md)：人物口气、要避开的套路、每页字数。
- 不要提前占用看板编号；规划中的任务用名字称呼，真正上看板时再编号。

## 2. 开工流程（每个任务都走一遍）

1. **认领**：先 `gh pr list --state open` 和看 `docs/PROGRESS.md`，确认没人在做。然后在自己的任务分支上
   把看板那一行的负责人改成自己（例如 `claude-1`、`codex`）、状态改成 `进行中`、填上分支名，作为第一个提交推上去，
   **马上开一个草稿 PR**（`gh pr create --draft`）。`master` 有分支保护，不能直接推，
   所以"开着的 PR 列表 + 看板"就是大家查看谁在做什么的地方。看板上没有的任务，在同一个提交里先加一行。
2. **开分支**：一个任务一个分支，命名 `<负责人>/<简短主题>`，例如 `claude-1/pixel-art-unify`。
   从最新的 `master` 切出（这一步在认领之前做）。多个 AI 在同一台机器上时，用 `git worktree add ../2dhd-<主题> -b <分支>`
   各自一个目录，**不要在同一个工作目录里同时开工**。
3. **只改自己范围内的文件**：认领时在看板写清楚"范围"（目录或文件）。需要改别人正在改的文件，
   先在看板"备注"里写一句并等对方合并后再改。
4. **提交前必须跑门禁**（见第 5 节），全部通过才能开 PR。
5. **开 PR**：按 PR 模板填写，写清楚改了什么、怎么验证、附截图（画面相关的改动必须附 1280×720 实机截图）。
6. **交叉 review**：PR 由**另一个 AI 或人**审，作者不能自己批准自己。审的人至少做到：
   本地跑一遍 `scripts/run_checks.sh`、看截图对照风格规则、读一遍 diff。意见写在 PR 评论里。
   Claude 写的 PR 由 Claude 自己调用 agy（Gemini Neon）来审，不再由 Kai 转发，做法见第 7 节。
7. **合并后**：在 `docs/PROGRESS.md` 把任务改成 `已完成`，写上 PR 链接；
   有长期价值的结论用 `proj memory` 写进 `memory/`。

## 3. 像素美术一致性规则

当前最大的问题就是场景和角色像素感不统一，新增或修改任何美术资产都要遵守：

- **统一像素密度**：角色精灵现在是 `PIXEL_SIZE = 0.0175` 米/像素（见 `player_controller.gd`、`battle_unit.gd`）。
  场景贴图、道具、敌人、特效贴图都以这个密度为基准，同一画面里不允许出现明显更细或更粗的像素颗粒。
  统一像素任务完成后，以它在 `memory/` 里写下的最终数值为准（见 `memory/hd2d-pixel-density-standard.md`）。
  新增或改动场景贴图后，先 `--dump-pixel-density` 再跑 `assets_build/10_pixel_unify/pixel_unify.py`，`--verify-pixel-density` 必须通过。
- **采样**：所有像素贴图一律 Nearest（点采样）、关闭 mipmap、无损导入，不允许线性过滤把像素糊掉。
- **场景里的字**：匾额、招牌、路牌一律用毛笔书法字，不用宋体、黑体这类打印字体。在 `assets_build/22_scene_signs/signs.json` 加一行，
  跑 `build_signs.py` 出图；路牌用 `SceneSign` 摆成实体牌子，不用悬空的 `Label3D`。
- **调色**：低饱和国风色调（青绿、黛灰、暖木、朱红点缀），新资产先对照 `files/` 里已有截图和《逸剑风云决》参考。
- **角色精灵**：沿用 `assets_build/08_char_actions_v5/` 的管线（纯 `#FF00FF` 背景原稿 → 清洗 → OpenGL 法线），
  统一挂 `shaders/pixel_sprite_normal.gdshader`，脚底锁 `foot_y=92`，同一角色不同动作按头部尺寸联合缩放。
- **特效不画死在贴图里**：发光、斗气、剑气走 Godot 实时 3D 特效（Layer 1），贴图只画角色本体。
- **3D 资产**：遵守 [`assets_build/RULES.md`](assets_build/RULES.md)（Blender 坐标、导出参数、贴图色彩空间）。

## 4. 代码约定

- GDScript：用静态类型（`var x: int`、`:=`），函数和变量 `snake_case`，类和节点 `PascalCase`，常量 `UPPER_SNAKE`。
  一个系统一个脚本，放 `demos/godot-cuihu/scripts/`；着色器放 `shaders/`。不要把新系统继续堆进 `main.gd`。
- 新加 `.gd` 文件时把 Godot 生成的 `.uid` 一起提交；不要提交 `.godot/`。
- 新功能要配回归门禁：在 `main.gd` 里加 `--verify-<系统名>`，打印 `[XXX_OK] ...` 和最后一行
  `[XXX_VERIFY_PASS] All N ... passed!`，失败时 `get_tree().quit(1)`。然后把名字加进 `scripts/run_checks.sh`
  的 `ALL_CHECKS`。
- 报告写到 `files/YYYY-MM-DD-<主题>.md`，截图放 `files/`。不要提交超过 5MB 的单个文件。
- 不要手改 `project.json` 和 `memory/MEMORY.md`，用 `proj` CLI 管理。
- 提交信息用 `类型(范围): 说明`，例如 `feat(battle): add bandit enemy AI`。

## 5. 自动化门禁

```bash
scripts/run_checks.sh                 # 全部：import + 7 套门禁（collision/actions/atmosphere/qi-aura/battle/pixel-density/camera）
scripts/run_checks.sh battle          # 只跑某一套
GODOT=/path/to/godot scripts/run_checks.sh
CHECK_JOBS=3 scripts/run_checks.sh    # 三套一起跑，只在 Linux 上生效，云端就是这样跑的
```

本机 Godot 在 `/opt/homebrew/bin/godot`。每个 PR 在 GitHub Actions 上会自动用 Godot 4.7.2 Linux 版
再跑一遍（`.github/workflows/checks.yml`），`master` 开了分支保护：只能通过 PR 合并，CI（`headless-gates`）不通过合不进去，强推和直接推送都会被拒绝。
无头模式只验逻辑，**画面效果必须另外用 `--windowed --resolution 1280x720` 实机截图确认**。

## 6. 互相了解进度

- `docs/PROGRESS.md` 是唯一的任务看板，开工、卡住、完成都要更新它。
- 卡住超过一轮对话，在看板"备注"写清楚卡在哪，方便别人接手。
- 开 PR 前先 `git fetch && git rebase origin/master`，冲突自己解决，不要覆盖别人的改动。

## 7. 用 agy 审查和生图（Kai 2026-12-22 定）

Kai 不再当搬运工：审 PR 和生图都由 Claude 在 Kai 的 Mac 上直接调用 `agy`。

**谁说了算**

- **程序、文档**：作者和 agy 都没有未解决的意见，门禁和 CI 通过，就可以合并，不用等 Kai。
- **美术**：生成的图、模型和画面改动，先把 1280×720 实机截图发给 Kai，Kai 点头才能合并。agy 的意见不能代替。
- **试玩**：做完一个阶段，更新 Kai Mac 上的游戏，请 Kai 试玩反馈。

**审查怎么做**

```bash
tools/agy/review_pr.sh 46 "旧存档从版本 1 升到 2；输掉切磋之后能不能继续"
```

1. 脚本在临时目录里检出 PR，让 agy 只读审查，报告写到 `.check-logs/agy/pr<编号>.md`，不会自动发评论。
2. 发评论之前逐条对照代码核实，写明哪些属实、哪些不成立、为什么。agy 会看错，不要原样转发。
3. 评论里注明是 agy 审的、用的模型、审的是哪个提交。
4. 作者修完后，对新提交再审一遍，直到双方都没有未解决的意见。认为 agy 看错了，就把理由写进第 2 个参数，
   让它复审时确认，作者不能自己判定不成立就合并。复审后仍谈不拢的，交给 Kai 定。
5. agy 不跑门禁，也看不了实机画面，这两样由发起审查的 Claude 另做；画面改动仍要 Kai 点头。

**注意**

- 模型用 Neon（`gemini-4-neon-high`），不要自己换别的。`agy models` 看模型，`agy usage` 看剩余额度。
- 无头模式不会弹权限询问，用到没放行的命令会直接中止，但状态仍是 `SUCCESS`。脚本会接着原对话再审，最多三次。
- 要放行命令就改 `tools/agy/settings.json`，只加只读的，并同步 `tools/agy/review_prompt.md` 最后一段。不要用 `--dangerously-skip-permissions`。

**生图怎么做**

```bash
agy -p "Generate exactly one image with your built-in image generation tool. Do not run shell commands and do not copy files. Stay in this turn until the image is finished. Image description: <描述>" \
  --model gemini-4-neon-high --new-project --print-timeout 5m --output-format json
```

- 不用放行任何权限。图是 1024×1024 的 JPG，落在 `~/.gemini/antigravity-cli/brain/<JSON 里的 conversation_id>/`，自己拷出来。
- “Stay in this turn until the image is finished” 不能省，否则它会提前返回，图过一会儿才落盘。
- 失败时状态也是 `SUCCESS`，要看有没有图片文件。偶尔报 503 没容量，重试即可。每张约 1 到 2 分钟，可以并行。
- 出来的是原稿，还要按第 3 节的像素密度和调色处理。内容要守第 1.1 节的版权边界，合并前给 Kai 看。
