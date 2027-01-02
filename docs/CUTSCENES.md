# 演出系统

镜头、走位、表情气泡、对白、选项、进战斗都写在 `demos/godot-cuihu/data/cutscenes.json`，不用写代码。
样板是黑风官道劫镖（看板 #39）。拜师、大典、追杀照着加数据即可。

| 文件 | 管什么 |
| :- | :- |
| `scripts/cutscene_player.gd` | 流程：触发、一步步执行、跳过、收场、数据检查 |
| `scripts/cutscene_actor.gd` | 一个角色：站位、朝向、动作、表情气泡 |
| `scripts/cutscene_fx.gd` | 会动的光影：火盆、聚气、对撞、气浪 |
| `scripts/cutscene_ui.gd` | 黑边、人物题名、闪白、黑幕、自动和跳过 |
| `scripts/speech_view.gd` | 对白和选项，和平时对话共用（#81） |
| `scripts/cutscene_verify.gd` | 门禁 `--verify-cutscene` |
| `scripts/cutscene_demo.gd` | 自动播放，截图和录像用 |

## 数据分四块

- `triggers`：玩家走进某个区域的 `x`、`z` 范围就开演 `scene`。什么时候不再触发见下面的开关，至少写一个。`pivot_x` 用来分玩家从东边还是西边来。`min_y` 限定楼上（茶楼）。
- `casts`：一组演员（`actors`）和地点（`marks`）。写了 `enemy` 的演员会一直站在地图上，玩家远远就能看见，直到开关关掉。同一张地图可以有几组。
- `after_battle`：某场遭遇打赢、打输各接哪段演出。剧情走了岔路要接另一段时，加一份 `when`：`{"cond": …, "victory": …, "defeat": …}`。
- `scenes`：一段演出的 `steps`。`on_finish` 是演完才执行的对话动作（发奖励等），跳过也会执行。

`triggers` 和 `casts` 共用一套开关：

- `encounter`：这场遭遇打赢后就关。
- `unless_flag`：有了这个旗标就关。`if_flag`：有了这个旗标才开。
- `once`（只有触发器能写）：演完一次就关。每段演出演完都会记 `cs_seen_<演出 id>`，也能拿来当上面两个旗标用。

- `cond`：条件字符串，或一串条件（全部成立才开），前面加 `!` 取反。`flag:<旗标>`、`flag:<旗标>=<值>`、`silver:50`、`morality:10`，以及门派进度 `sect:<门派>:<词>`（`trial_open`、`rested`、`arc_day`、`arena`、`clues>=2` 等，全部见 `sect_story_director.gd` 的 `COND_WORDS`；在门派里做客的散修另有 `guest`、`insider`（弟子或客人都算）、`keqing` 等，见 `sect_guest.gd` 的 `WORDS`）。`if` 步骤和选项也能写 `cond`。

从对话里开演：在 `dialogues.json` 的选项或节点上写 `"action": "cutscene:<演出 id>"`，对话关掉后就开始；这时要是开着行卷之类的面板，就等面板关掉。

演员有三种写法：`"player": true` 是主角，`"npc": "<npc_id>"` 顶替地图上的 NPC，`"enemy": "<精灵名>"` 是敌人。
还可以写 `"sheet": "<精灵表名>"`，用任意一张 `<名字>_sheet.png` 当路人。`npc` 加上 `pos` 就换个地方站。
有走路和出招图的 NPC 再写 `"moves": "<战斗精灵名>"`（如沈青鸢的 `wudang_shen`），迈步、`pose` 和 `swing` 就用那两张。
不是敌人的演员平时不在地图上，写 `"stand": true` 就和敌人一样一直站着等玩家。
反过来，敌人写 `"stand": false` 就只在戏里露面。有人一直站着的演员组，必须写 `cond`、`encounter`、`if_flag` 或 `unless_flag`，不然戏演完了人还在。

地点可以写 `[x, z]`、`marks` 里的名字、演员 id、`"home"`（演员自己的原位）、`{"mid": [甲, 乙]}`。高度自动贴地；茶楼上的戏在演员组里写 `"upper": true`。
地点、台词、说话的人都可以写成 `{"east": …, "west": …}`，按玩家来的方向取一份。

## 步骤

| `do` | 字段 | 说明 |
| :- | :- | :- |
| `say` | `who` `text` | 对白，一句最多 45 字，`{name}` 会换成主角的名字，等玩家按 `E`；玩家按 `A` 可以自动往下翻。`mood` 写 `laugh`、`stern`、`fierce`、`shock`、`hurt` 换表情（主角没有 `fierce`，沈青鸢没有后两种），立绘 `bust_<名字>_<表情>.png` 还没有时用平时那张 |
| `choice` | `options` | 每项写 `label`、`hint`、`goto`，可加 `unless_flag` 或 `cond` 隐藏，但至少留一项不带的。连按 `E` 不会误选，停手 0.4 秒后才收确认键 |
| `camera` | `target` `dist` `pitch` `yaw` `look_h` `time` | 写法同默认镜头；`track` 跟着目标走；`time` 为 0 是硬切；`dof` 可以改景深参数 |
| `move` | `who` `to` `run` `speed` `face` | `to` 可以是一串路点 |
| `face` `place` `show` `hide` | `who` `at` | 转身、直接摆过去、显示、隐藏 |
| `pose` | `who` `pose` | `idle` `guard` `windup` `slash` `recover`，`down` 脸朝下平趴在地上，头冲着面朝的那边（要有 `<精灵名>_prone_sheet.png`，用 `make_prone.py` 做；没有的人不能用），`sit` 坐下调息（只有主角） |
| `swing` `hit` | `who` | 比划一刀（`then` 是收势，默认 `guard`；`sfx` 换音效）；挨打闪白 |
| `art` | `who` `art` | 把一门武功打一遍，动作和特效同战斗，缩到长拳的体量，不算伤害，朝人面对的方向打。时间表在 `art_show.gd` 的 `SHOWS`。NPC 要在演员里写 `"arts": true`，才会用自己的掌法和剑法表 |
| `emote` | `who` `kind` | `alert` `ask` `dots` `anger` `sweat` `laugh` |
| `title` | `text` `sub` | 人物登场的毛笔题名 |
| `shake` `flash` `fade` `sfx` `wait` | | 震屏、闪白、黑幕、音效、停顿 |
| `dim` | `to` `time` | 四周压暗，0 到 0.85，写 0 亮回来；忘了写，收场也会亮回来 |
| `fire` | `id` `at` `size` `energy` `shadow` | 摆一个点着的火盆，火光照人照地；草木密的地方写 `"shadow": false`，火光不投影子，省一大截帧数；`"off": true` 熄掉 |
| `gather` | `who` `color` `time` | 掌心聚气，光照在身上；`"off": true` 收 |
| `clash` | `who`（两人）`color`（两种）`push` `time` `size` | 两股气对撞，说话时也不停；`push` 是相撞的地方，0 贴着第一个人，1 贴着第二个人，再写一次就推过去；`size` 是粗细，镜头拉远就写大一点；颜色和粗细以第一次为准，两个人的先后也别换。不写 `who` 就停 |
| `ring` | `at` `color` `size` `time` | 贴地扩开的一圈气浪 |
| `flag` `action` | `key` / `action` | 记旗标（进存档），`add` 是在原数上加；执行对话动作，动作会开战（如 `sect:arena_battle:wudang`）就加 `"battle": true`，等真进了战斗再收场 |
| `if` `goto` `label` | | `if` 可以按 `flag`、`side` 或 `cond` 判断 |
| `battle` | `encounter` `hp_scale` | 进战斗，这段演出到此为止 |
| `travel` | `scene` `region` `spawn` | 收场，换到另一张地图（不写就留在原地），黑着屏接着演下一段 |
| `hop` | `who` `to` `time` `height` | 跳过去。`to` 可以写 `[x, z, y]`，第三个数是世界坐标的高度（踩在别人肩上） |
| `item` | `id` `art` `who` / `at` | 摆一件小道具，图是 `cut_<art>.png`。`who` 是拿在谁手上，`at` 是放在哪，`x` `y` `z` 微调；同一个 `id` 再写一次并加 `time`，就从原处飞过来；`off` 收起；`flat` 平铺在地上 |
| `rope` | `who` `sag` | 两个人之间牵一根绳，`sag` 是垂多少；都不写就解开 |
| `lamp` | `to` `from` `y` `energy` `time` | 一盏灯走过去，`energy` 写 0 是走远了 |
| `prints` | `who` | 从这一步起，这个人走过的地方留下雪脚印 |
| `end` | `toast` | 收场 |

道具、绳子、灯和脚印都由 `scripts/cutscene_props.gd` 管，收场时一起清掉。
没有立绘的动物要说话，在演员里写 `"face": [x, y, 宽, 高]`，从精灵表里裁一块当头像。

步骤默认做完才走下一步，加 `"async": true` 就边做边往下走。

气的颜色：`gold` `ice` `jade` `crimson` `white`。要让光显眼，先 `dim` 到 0.7 以上；火盆在 `dim` 之前就点上。
被震倒的样子用 `pose`：`kneel` 拄剑跪地、`sprawl` 跌坐捂胸、`brace` 抬臂挡风、`cough` 跪地咳嗽，要有 `<精灵名>_hurt_sheet.png`（现在只有 `npc_wudang_disciple`，照 `assets_build/128_drama/make_hurt.py` 做）。
演员写 `"only": [演出 id]`，就只在这几段戏里露面，适合给一段戏加群众。
样板是 `wd_bout3_win`（真武大典，黑袍撒寒雾）。

## 约定

- 会影响结果的事（旗标、奖励、站位）要写成步骤或 `on_finish`，这样跳过时也会落到同样的结果。
- 走位是直线，不会自动绕路。路上有车、箱子或别的人，就用几个路点绕开。门禁会把每段劫镖演出从东西两头各走一遍，谁穿过东西就报错；新演出照着加进 `cutscene_verify.gd` 的 9b 段。
- 镜头朝正北，挨着说话的人 z 要一样，否则画面上一高一低。要么就明显一上一下对着。`wd_` 演出由门禁查。
- 对白框占画面底部约四分之一，近景把 `look_h` 压低一点，人才不会被挡住。
- 头像写 `portrait: portrait_<名字>.png`（像素头像）。`assets/textures/portraits/bust_<名字>.png` 画好后自动换成半身立绘，裁切参数在 `data/ui_busts.json`。
- 台词和情节要原创，规则见 `AGENTS.md` 1.1。写法和人物口气见 [`DIALOGUE_STYLE.md`](DIALOGUE_STYLE.md)。

## 学武功的小演出（#99）

师父教会一门武功、或者照谱子悟出一门，`SectStoryDirector` 会叫 `ArtLesson.play()` 现编一段演出：师父打一手，两人换位，主角跟一手，再报「学会了」。
点数在开演前就扣好、武功已经学会，所以按 `Esc` 跳过或者演不成都不影响结果。站位现算，会避开旁边的人。
新武功要在 `ArtShow.SHOWS` 加一行，`size` 是特效缩到战斗里的几成，`reach` 是落点离人多远。没加的照旧只弹提示。
录像用 `--demo-lesson=<npc>,<武功>`。

## 武当剧情（#85）

`wd_` 开头的演出由 `--verify-wudang-story` 从进山一路演到出师，各种选择都走一遍，并检查穿墙、踩空和撞人。
别的系统要接演出时用 `CutscenePlayer.play_story(id)`；门派切磋和擂台在 `sect_content.json` 里写 `win_scene`、`lose_scene`、`intro_scene`。

```bash
scripts/run_checks.sh wudang-story
# 每句话、每个选项各截一张；几段用 + 连着写，最后一个数是每次选第几项
godot --path demos/godot-cuihu --windowed --resolution 1280x720 -- --capture-wudang-story=/tmp/shots,wd_reveal+wd_pavilion,1
```

## 检查和出图

```bash
scripts/run_checks.sh cutscene
# 从东边走进去、选第 1 项、打赢，全程截图到 /tmp/shots；最后加 ,lose 看打输
godot --path demos/godot-cuihu --resolution 1280x720 --fixed-fps 30 -- --demo-cutscene=/tmp/shots,east,1
# 录像
godot --path demos/godot-cuihu --resolution 1280x720 --fixed-fps 30 --write-movie /tmp/out.avi -- --demo-cutscene=-,east,1
```
