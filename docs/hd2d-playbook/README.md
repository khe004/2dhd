# HD-2D 制作手册（playbook）

这套文档把《翠湖小筑》Demo（`demos/godot-cuihu/`，v1–v8.1 + 任务 #1 像素统一、任务 #2 镜头）里验证过的做法整理成
**换个项目也能直接用**的规范、数值和工具。做下一款 HD-2D 游戏时，先读这里，再动手。

风格标杆是《逸剑风云决》式的国风武侠 HD-2D：低多边形 + 像素贴图的 3D 场景，2D 像素法线精灵角色，
现代光影（平面倒影、移轴景深、泛光、暗角、体积雾），棋盘回合制战斗。换题材时只需要换调色板和美术，管线和数值不变。

## 目录

| 篇 | 讲什么 | 对应工具 / 技能 |
| :- | :- | :- |
| [01 像素美术规范](01-pixel-art-rules.md) | 像素密度 0.0175 m/px、2 的幂缩放、Nearest 采样、调色板、豁免规则 | `tools/hd2d/pixel/pixel_unify.py`、`tools/hd2d/godot/pixel_density_audit.gd`、技能 `hd2d-pixel-art` |
| [02 Blender 建模管线](02-blender-modeling.md) | `parts.json` 尺寸契约、坐标系、拆件并行、材质与贴图、导出参数、QA | `tools/hd2d/blender/`、技能 `hd2d-blender-asset` |
| [03 角色像素精灵](03-character-sprites.md) | AI 品红原稿 → 抠图 → 统一缩放/脚底锁线 → 锁调色板 → 法线 → Godot 着色器 | `tools/hd2d/sprite/sprite_tool.py`、`tools/hd2d/godot/pixel_sprite_normal.gdshader`、技能 `hd2d-character-sprite` |
| [04 镜头、景深与后期](04-camera-and-post.md) | 探索跟随机位、景深跟焦、环境/泛光/雾、平面倒影与视觉层 | `tools/hd2d/godot/hd2d_camera_rig.gd`、`planar_reflection.gd`、技能 `hd2d-camera-post` |
| [05 战斗技能演出](05-combat-skills.md) | 技能分级切镜、闪白/顿帧/击退/震屏时序、四幕大招、特效防过曝、技能数据表 | 技能 `hd2d-combat-skill` |
| [06 Godot 实现技巧](06-godot-techniques.md) | GLB 材质按名升级、风/季节/天气着色器、分层碰撞、截图与确定性状态 | — |
| [07 质检与多 AI 协作](07-qa-and-collaboration.md) | 无头门禁模式、`run_checks.sh`、实机截图、看板 + 草稿 PR 认领 | `tools/hd2d/godot/verify_gate.gd`、技能 `hd2d-verify-gate` |

## 新项目怎么复用

1. 复制这三样到新仓库（路径保持不变，文档和技能里的相对路径才对得上）：
   ```bash
   cp -R docs/hd2d-playbook  <新仓库>/docs/
   cp -R tools/hd2d          <新仓库>/tools/
   cp -R .claude/skills/hd2d-* <新仓库>/.claude/skills/
   ```
2. 把 `tools/hd2d/godot/*.gd`、`*.gdshader` 复制进 Godot 工程（例如 `scripts/hd2d/`、`shaders/`），让 Godot 生成 `.uid` 一起提交。
3. 先定三个基准数，写进新项目的 `AGENTS.md` / `CLAUDE.md`：
   - 像素密度（默认 `0.0175` m/px，对应 64×96 的角色格子、站立身高约 70 px ≈ 1.2 m 的 Q 版比例）
   - 调色方向（国风默认：青绿、黛灰、暖木、朱红点缀，饱和度上限 0.62）
   - 探索机位（默认 22.8 m / 俯角 19° / FOV 26°，角色约占画面高 11.5%）
4. 按 [07 篇](07-qa-and-collaboration.md) 搭好 `scripts/run_checks.sh` 和 CI，第一套门禁就用像素密度审计。

Claude Code 会自动发现 `.claude/skills/` 下的技能：在新仓库里说"按 HD-2D 规范做一个木箱"、"给侠客加一套跳跃动作"、
"新技能要切镜"之类，就会按对应技能的步骤走。

## 数值速查

| 项 | 值 | 出处 |
| :- | :- | :- |
| 像素密度 | 0.0175 m/px（≈57 px/m） | 任务 #1，`memory/hd2d-pixel-density-standard.md` |
| 允许偏差 | 0.7x ~ 1.45x（只按 2 的幂缩放，最多差半档） | `pixel_density_audit.gd` |
| 角色格子 | 64×96（宽袖/跑/运功 80×96，出招 128×96），`foot_y = 92` | v5 动作包 |
| 精灵调色 | 走路表 42 色为锚，其他动作只允许少量专用强调色 | `process_action_sheets.py` |
| 场景调色 | albedo 12/20/28 色无抖动量化，饱和度 ≤ 0.62，绿 ×0.78 | `pixel_unify.py` |
| 探索机位 | 跟随，22.8 m / 俯角 19° / 正对 / 注视脚上 1.1 m / FOV 26°；小室内 13.2 m / 16.5° / FOV 28.5 | 3A 试玩返工 |
| 探索景深 | 强度 0.09，焦点前 9 m（过渡 6）、后 11 m（过渡 16）；近景仍是 0.24 | 3A 试玩返工 |
| 战棋机位 | 分段缩放：特写 10.6 m/29°/FOV 25、默认 21.25 m/32.5°/FOV 31.5（注视点 z=0.45，15×11 全入镜且避开行动顺序条和武学栏，移轴景深 0.15）、全盘 27.0 m/42°/FOV 32.0 | 任务 #6、#36，`battle_stage.gd` |
| 技能切镜 | 0.35 s 骤降到俯角 8.4~10°，相机高 2.25~2.65 m，FOV 31~33.5，景深 0.21~0.23；0.45 s 抬回 | `battle_stage.gd`、`battle_manager.gd` |
| 普攻打击 | 闪白 ~0.09 s + 顿帧 0.05 s + 击退 0.19~0.22 m + 震屏 0.10/0.18 s | `battle_manager.gd` |
| 环境 | ACES（tonemap_mode 3）曝光 0.96，Glow 0.52/0.80/bloom 0.18/阈值 0.95，雾 0.011 + 空气透视 0.65，MSAA 2x | `scenes/main.tscn`、`project.godot` |
| 阳光阴影 | 暖色 (1, 0.91, 0.72) 能量 2.05，bias 0.04 / normal bias 1.2，PSSM 4 级，最远 45 m，软阴影质量 3 | `scenes/main.tscn` |

## 来源

每篇末尾都列了出处文件。原始数值的完整推导在 `files/` 下的阶段报告里，长期决策在 `memory/` 里。
这里只放"下一个项目要遵守什么、为什么"，不重复项目历史。
