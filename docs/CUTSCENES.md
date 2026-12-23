# 演出系统

镜头、走位、表情气泡、对白、选项、进战斗都写在 `demos/godot-cuihu/data/cutscenes.json`，不用写代码。
样板是黑风官道劫镖（看板 #39）。拜师、大典、追杀照着加数据即可。

| 文件 | 管什么 |
| :- | :- |
| `scripts/cutscene_player.gd` | 流程：触发、一步步执行、跳过、收场、数据检查 |
| `scripts/cutscene_actor.gd` | 一个角色：站位、朝向、动作、表情气泡 |
| `scripts/cutscene_ui.gd` | 黑边、人物题名、闪白、黑幕、自动和跳过 |
| `scripts/speech_view.gd` | 对白和选项，和平时对话共用（#80） |
| `scripts/cutscene_verify.gd` | 门禁 `--verify-cutscene` |
| `scripts/cutscene_demo.gd` | 自动播放，截图和录像用 |

## 数据分四块

- `triggers`：玩家走进某个区域的 `x`、`z` 范围就开演 `scene`。什么时候不再触发见下面的开关，至少写一个。`pivot_x` 用来分玩家从东边还是西边来。
- `casts`：一组演员（`actors`）和地点（`marks`）。写了 `enemy` 的演员会一直站在地图上，玩家远远就能看见，直到开关关掉。同一张地图可以有几组。
- `after_battle`：某场遭遇打赢、打输各接哪段演出。
- `scenes`：一段演出的 `steps`。`on_finish` 是演完才执行的对话动作（发奖励等），跳过也会执行。

`triggers` 和 `casts` 共用一套开关：

- `encounter`：这场遭遇打赢后就关。
- `unless_flag`：有了这个旗标就关。`if_flag`：有了这个旗标才开。
- `once`（只有触发器能写）：演完一次就关。每段演出演完都会记 `cs_seen_<演出 id>`，也能拿来当上面两个旗标用。

从对话里开演：在 `dialogues.json` 的选项或节点上写 `"action": "cutscene:<演出 id>"`，对话关掉后就开始；这时要是开着行卷之类的面板，就等面板关掉。

演员有三种写法：`"player": true` 是主角，`"npc": "<npc_id>"` 顶替地图上的 NPC，`"enemy": "<精灵名>"` 是敌人。

地点可以写 `[x, z]`、`marks` 里的名字、演员 id、`"home"`（演员自己的原位）、`{"mid": [甲, 乙]}`。高度自动贴地。
地点、台词、说话的人都可以写成 `{"east": …, "west": …}`，按玩家来的方向取一份。

## 步骤

| `do` | 字段 | 说明 |
| :- | :- | :- |
| `say` | `who` `text` | 对白，一句最多 45 字，等玩家按 `E`；玩家按 `A` 可以自动往下翻 |
| `choice` | `options` | 每项写 `label`、`hint`、`goto`，可加 `unless_flag` 隐藏，但至少留一项不带的。连按 `E` 不会误选，停手 0.4 秒后才收确认键 |
| `camera` | `target` `dist` `pitch` `yaw` `look_h` `time` | 写法同默认镜头；`track` 跟着目标走；`time` 为 0 是硬切；`dof` 可以改景深参数 |
| `move` | `who` `to` `run` `speed` `face` | `to` 可以是一串路点 |
| `face` `place` `show` `hide` | `who` `at` | 转身、直接摆过去、显示、隐藏 |
| `pose` | `who` `pose` | `idle` `guard` `windup` `slash` `recover` |
| `swing` `hit` | `who` | 比划一刀（`then` 是收势，默认 `guard`；`sfx` 换音效）；挨打闪白 |
| `emote` | `who` `kind` | `alert` `ask` `dots` `anger` `sweat` `laugh` |
| `title` | `text` `sub` | 人物登场的毛笔题名 |
| `shake` `flash` `fade` `sfx` `wait` | | 震屏、闪白、黑幕、音效、停顿 |
| `flag` `action` | `key` / `action` | 记旗标（进存档）；执行对话动作 |
| `if` `goto` `label` | | `if` 可以按 `flag` 或 `side` 判断 |
| `battle` | `encounter` `hp_scale` | 进战斗，这段演出到此为止 |
| `end` | `toast` | 收场 |

步骤默认做完才走下一步，加 `"async": true` 就边做边往下走。

## 约定

- 会影响结果的事（旗标、奖励、站位）要写成步骤或 `on_finish`，这样跳过时也会落到同样的结果。
- 走位是直线，不会自动绕路。路上有车、箱子或别的人，就用几个路点绕开。门禁会把每段劫镖演出从东西两头各走一遍，谁穿过东西就报错；新演出照着加进 `cutscene_verify.gd` 的 9b 段。
- 对白框占画面底部约四分之一，近景把 `look_h` 压低一点，人才不会被挡住。
- 头像写 `portrait: portrait_<名字>.png`（像素头像）。`assets/textures/portraits/bust_<名字>.png` 画好后自动换成半身立绘，裁切参数在 `data/ui_busts.json`。
- 台词和情节要原创，规则见 `AGENTS.md` 1.1。

## 检查和出图

```bash
scripts/run_checks.sh cutscene
# 从东边走进去、选第 1 项、打赢，全程截图到 /tmp/shots；最后加 ,lose 看打输
godot --path demos/godot-cuihu --resolution 1280x720 --fixed-fps 30 -- --demo-cutscene=/tmp/shots,east,1
# 录像
godot --path demos/godot-cuihu --resolution 1280x720 --fixed-fps 30 --write-movie /tmp/out.avi -- --demo-cutscene=-,east,1
```
