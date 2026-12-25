# 任务看板（PROGRESS）

开工、卡住、完成都要更新这张表。规则见 [`AGENTS.md`](../AGENTS.md)。
状态只用：`待认领` / `进行中` / `待 review` / `已完成` / `搁置`。负责人写 AI 或人的名字（如 `claude-1`、`codex`、`Kai`）。

当前版本：v8.1（tag `v8-cuihu-godot-battle-grid`）之后的 `master`，共 41 套门禁（见 `scripts/run_checks.sh`）。

## 进行中 / 待认领

路线按 [`docs/SYSTEMS_PLAN.md`](SYSTEMS_PLAN.md) 第 4 节和 [`docs/WORLD_MAP.md`](WORLD_MAP.md) 第 2 节：先做完 Phase 2 垂直切片，再做 **Phase 3A（洛阳城 + 武当派一派闭环）**，
3A 验证好玩之前不开 3B。2026-12-21 试玩（#31）的结论是先返工，**当前按「3A 返工」四批推进**。#9（可复用 HD-2D 工具包）已完成，见下方「已完成」。

### Phase 2：通用垂直切片（已完成）

| # | 任务 | 优先级 | 负责人 | 状态 | 分支 | 范围 | PR / 备注 |
| :- | :--- | :- | :- | :- | :- | :--- | :--- |
| 6 | 战斗默认机位拉近：演武坪战斗相机更近，角色占比与探索镜头（#2）一致 | P1 | gemini | 已完成 | `gemini/battle-camera-closer` | `battle_stage.gd` 相机/景深、`main.gd` 门禁校验、`docs/hd2d-playbook/` 同步 | [PR #11](https://github.com/khe004/2dhd/pull/11)；分段缩放默认 16.6m/32.5°/FOV31.5°/z=-1.52/DoF 0.15（12 列全入镜且第 0 行血条与飘字避开行动顺序条），8 门禁 365/365 + playbook 自测全绿，报告 `files/2026-12-20-task6-battle-camera.md` |
| 3 | 第一个真实敌人 + 回合顺序条 + 半透明地格：黑风寨劫匪小队（头目雷彪 + 刀客 + 枪哨），敌方 AI 走位与独立招式，顶部行动顺序条，地格改半透明 | P1 | claude-4 | 已完成 | `claude/bandit-enemies` | `battle_*.gd`、`battle_grid.gdshader`、新增敌人资产与 `data/encounter_tables.json` | [PR #8](https://github.com/khe004/2dhd/pull/8)，报告 `files/2026-12-20-bandit-enemies.md`；精灵为配色占位，待换正式原稿 |

### Phase 3A：洛阳城 + 武当派最小闭环（第一版已完成）

| # | 任务 | 优先级 | 负责人 | 状态 | 分支 | 范围 | PR / 备注 |
| :- | :--- | :- | :- | :- | :- | :--- | :--- |
| 12 | 洛阳城第一版：中央广场，客栈、书院、北街牌坊、武馆、布告栏、古井，碰撞、E 键交互占位对白、南门出城锚点 | P2 | claude-5 | 已完成 | `claude/luoyang-city` | `assets_build/12_luoyang/`、`scripts/region_luoyang_city.gd`、`scripts/luoyang_verify.gd`、`data/world_regions.json` | [PR #9](https://github.com/khe004/2dhd/pull/9)，报告 `files/2026-12-20-luoyang-city.md`；Kai 试玩后定为第一版；全城规划见 `docs/LUOYANG_MAP.md`，其余拆成 #17–#21；按审查意见改成 `WorldRouter` 区域 C01 在主场景加载，原 #22 一并做了 |
| 18 | 洛阳北街：牌坊以北的主街，威远镖局、六扇门衙署、布庄、药铺、铁匠铺门面，和广场连通 | P2 | gemini | 已完成 | `gemini/luoyang-north-street` | `assets_build/17_luoyang_north/`、`scripts/region_luoyang_north.gd`、`scripts/luoyang_north_verify.gd`、`region_luoyang_city.gd` 薄接入 | [PR #26](https://github.com/khe004/2dhd/pull/26)；按 `docs/LUOYANG_MAP.md`；6 件 GLB + 157 个无损无 mipmap 导入、独立门禁 `luoyang-north`，报告 `files/2026-12-21-task18-luoyang-north.md`；只做外立面 + 门口交互占位，镖局 / 六扇门内景放第二批 |
| 20 | 洛阳东市与街市生活：东大街、摊贩街、茶楼门面，行人 NPC 巡游、秋叶飘落、市井环境声 | P2 | gemini | 已完成 | `gemini/luoyang-east-market` | `assets_build/18_luoyang_east/`、`scripts/region_luoyang_east.gd`、`scripts/town_ambient.gd`、`scripts/luoyang_east_verify.gd`、`audio_manager.gd`、`region_luoyang_city.gd` | [PR #25](https://github.com/khe004/2dhd/pull/25)；独立模块化东市（清茗茶楼 + 4 差异化摊位 + 零 Z-fighting 石板路面）、7 名无名平民行人巡游礼让、Layer 2 秋叶飘落、原创 CC0 市井环境声 `ambient_luoyang_market.ogg`（97.5 KB，无缝循环），报告 `files/2026-12-21-task20-luoyang-east.md` |
| 21 | 洛阳西坊与夜间暗市：西大街、民居巷，接入昼夜光照（灯笼、格窗夜里点亮），夜间开放偏巷暗市入口 | P2 | gemini | 已完成 | `gemini/luoyang-west-quarter` | `assets_build/21_luoyang_west/`、`scripts/region_luoyang_west.gd`、`scripts/region_luoyang_city.gd`、`scripts/atmosphere_system.gd`、`scripts/luoyang_west_verify.gd` | [PR #29](https://github.com/khe004/2dhd/pull/29)；按 `docs/LUOYANG_MAP.md` 与 PR #25/#26/#28 规范实现并接入通用 `OccluderFader`（含古树）；含偏巷中段与暗市门前补光、子夜匾额与鬼灯/格窗 `EMISSION_OP_MULTIPLY` 去过曝、匾额微亮、补景屋按含屋檐包围盒去叠屋及暗市昼夜平滑过渡；独立门禁 `--verify-luoyang-west`，报告 `files/2026-12-21-fix-pr29-west.md` |
| 22 | 洛阳接入 `WorldRouter`：南门出城到黑风官道 `T02`、回城出生点 | P2 | claude-5 | 已完成 | `claude/luoyang-city` | `world_router.gd`、`data/world_regions.json` | 随 [PR #9](https://github.com/khe004/2dhd/pull/9) 完成：南门 ↔ T02 西端路碑互通；进城存档点等 #10 的存档系统再接 |
| 25 | 门派面板 UI：查看所属门派、职级、支持度档位与解锁、门忠、今日日常、门规与受罚状态、剧情进度 | P2 | claude | 已完成 | `claude/sect-arena-panel-hunt`（[PR #22](https://github.com/khe004/2dhd/pull/22)） | 新增 `scripts/sect_panel_ui.gd`，或挂进 O 键江湖行卷 | #11 遗留；气运上限提示见 #32；数据接口已在 `SectManager` 与 `SectStoryDirector` |
| 26 | 门派擂台接战棋：武当《真武大典》三日擂台从对话抉择改为真实战棋对战，三名散修的招式与 AI 数据，精灵先用占位（正式精灵见 #28），胜负回写剧情结局 | P2 | claude | 已完成 | `claude/sect-arena-panel-hunt`（[PR #22](https://github.com/khe004/2dhd/pull/22)） | `sect_story_director.gd` 擂台段、`battle_manager` 遭遇接入、新增散修精灵 | #15 遗留；已换上 #28 正式精灵；擂台数据在 `data/sect_content.json` 的 `arc.arena`，可保留借力打力立场加成 |
| 27 | 叛门追杀遭遇战：叛出师门后被追杀期间，在野外随机遭遇本门执事，战败或赎罪后解除 | P2 | claude | 已完成 | `claude/sect-arena-panel-hunt`（[PR #22](https://github.com/khe004/2dhd/pull/22)） | `world_router` 遭遇触发、`SectManager` 的 `hunted` 状态、执事敌人数据 | #15 遗留；已换上 #29 正式精灵；遗留小问题见 #32 |
| 28 | 武当擂台散修精灵：铁臂散修（`80px`）、双刀散修（`74px`）、黑袍首领（`85px`）正式战斗精灵、专属法线与双规格头像 | P2 | gemini | 已完成 | `gemini/wudang-enemy-sprites`（[PR #23](https://github.com/khe004/2dhd/pull/23)） | `assets_build/16_wudang_enemies/`、`assets/textures/*wudang_{ironarm,twinblade,blackrobe}*`、`data/wudang_enemy_sprites.json`、`battle_unit.gd`、`battle_hud.gd`、`wudang_enemy_sprites_verify.gd` | 18 张成品 + 18 `.png.import`（`0` 品红、`0` 裁边、`foot_y=92`、`sat<=0.60`、`pal=46`）；供 #26 `encounter_tables.json` 直接引用；16 套门禁 817/817 全绿（含 `wudang-enemy-sprites` 53/53），报告 `files/2026-12-21-task28-29-wudang-enemies.md` |
| 29 | 武当执法追兵精灵：武当执法弟子（`76px`）正式战斗精灵、专属法线与双规格头像 | P2 | gemini | 已完成 | `gemini/wudang-enemy-sprites`（[PR #23](https://github.com/khe004/2dhd/pull/23)） | `assets_build/16_wudang_enemies/`、`assets/textures/*wudang_enforcer*`、`data/wudang_enemy_sprites.json`、`battle_unit.gd`、`battle_hud.gd`、`wudang_enemy_sprites_verify.gd` | 6 张成品 + 6 `.png.import`（呼应 #14 宋明远家族但更干练朴素：`0` 品红、`0` 裁边、`foot_y=92`、`sat<=0.49`、`pal=46`）；供 #27 `encounter_tables.json` 直接引用；同 PR 与 #28 一并验收 |
| 30 | 武当专属战斗棋盘：真武大典擂台改在武当山上开打（玉虚宫前白石擂台、道旗、古松、云海远景），战斗棋盘改成按遭遇表的 `stage` 字段选场景；叛门追杀用新拼的荒郊野道棋盘 | P2 | claude | 已完成 | `claude/project-thread-1thmy1`（[PR #27](https://github.com/khe004/2dhd/pull/27)，接替已关闭的 PR #24） | 新增 `scripts/battle_stage_wudang.gd`、`scripts/battle_stage_wild_road.gd`、`battle_stage.gd` / `battle_manager.gd` 场景切换、`data/encounter_tables.json` 的 `stage` 字段、新增 `--verify-battle-stages` | 报告 `files/2026-12-21-task30-battle-stages.md`，`--verify-battle-stages` 45/45；顺带修翠湖棋盘冬季看不清格子；已接上 [PR #23](https://github.com/khe004/2dhd/pull/23) 的正式精灵 |
| 31 | 3A 从头到尾试玩：出身 → 洛阳 → 上武当拜师 → 日常与门规 → 真武大典 → 出师 / 叛师追杀，记录节奏、数值和卡点，据此决定武当先加厚哪里 | P1 | Kai | 已完成 | - | 试玩记录写到 `files/`，不改代码 | 记录 `files/2026-12-21-task31-playtest.md`，共 34 条；结论：流程跑通，画面、演出和内容要返工，先做下面的「3A 返工」，暂不开 Phase 3B |
| 32 | 武当遗留小问题一轮修：两名追兵分开命名、伏击时路上能看到拦路的人、门派面板气运上限提示、行动顺序条不压清虚道长头顶、冬季擂台两侧崖壁提亮 | P2 | claude | 已完成 | `claude/project-thread-lwlqg8` | `data/encounter_tables.json`、`sect_story_director.gd`、新增 `hunt_ambush_actors.gd`、`sect_panel_ui.gd`、`battle_stage_wudang.gd` 及对应门禁 | [PR #28](https://github.com/khe004/2dhd/pull/28)，报告 `files/2026-12-21-task32-wudang-polish.md`；19 套门禁 1009/1009 |
| 33 | 洛阳北街挡镜头的建筑改成淡入淡出：现在瞬间隐藏和出现，沿西侧店铺走时布庄会闪 | P2 | claude | 已完成 | `claude/project-thread-lwlqg8` | `region_luoyang_city.gd` 的镜头遮挡让位、新增 `occluder_fader.gd` | 和 #32 同在 [PR #28](https://github.com/khe004/2dhd/pull/28)，报告 `files/2026-12-21-task33-occluder-fade.md`；21 套门禁 1083/1083 |
| 34 | 偏巷壁灯悬空：院墙给镜头让位淡出时，墙上的壁灯留在半空 | P3 | claude | 已完成 | `claude/project-thread-ma2uuk` | `region_luoyang_west.gd` 壁灯挂点、`luoyang_west_verify.gd` | [PR #30](https://github.com/khe004/2dhd/pull/30)；PR #29 复审遗留（S5）；灯体改挂到院墙节点下，点光源不动 |
| 35 | 存档与读档：Esc 存档菜单（3 个手动档 + 自动存档）、启动时可接着上次玩；补存所在区域与位置、昼夜季节、任务进度、已清遭遇 | P1 | claude | 已完成 | `claude/project-thread-scogyt` | 新增 `scripts/save_manager.gd`、`scripts/save_menu_ui.gd`、`scripts/save_verify.gd`，`game_state.gd` / `dialogue_quest_manager.gd` / `world_router.gd` / `main.gd` 接入，新增 `--verify-save` | [PR #31](https://github.com/khe004/2dhd/pull/31)，报告 `files/2026-12-21-task35-save-load.md`；`--verify-save` 69/69，23 套门禁全过；供 #31 试玩用 |

### 3A 返工（当前）

来自 #31 试玩的 34 条意见，逐条记录见 [`files/2026-12-21-task31-playtest.md`](../files/2026-12-21-task31-playtest.md)，下表「意见」列是那里的编号。四批的划分和顺序 Kai 已同意（2026-12-21）；第三、四批在 2026-12-22 细拆成 #51 到 #72。
范围里写「建议」的是 Claude 的提议，不是 Kai 的决定，开工时可以再调。分工：美术（植物、路人、立绘）归 Gemini，系统和场景归 Claude。

**第一批：定方向，出图给 Kai 挑**

| # | 任务 | 意见 | 优先级 | 负责人 | 状态 | 分支 | 范围 | PR / 备注 |
| :- | :--- | :- | :- | :- | :- | :- | :--- | :--- |
| 36 | 新的默认镜头：拉远、俯一点，室内外各一档 | 8、10 | P1 | claude | 已完成 | `claude/project-thread-kpr2xy` | `main.gd` 镜头和景深、`occluder_fader.gd`、`region_wudang_mountain.gd`、`world_regions.json`、`docs/hd2d-playbook/` | Kai 选了 C 档：室外侠客约占画面高 11.5%，小室内先用 B 档，客栈改两层后再换 C 档；武当山门等挡住侠客时淡出。镜头已合并（[PR #38](https://github.com/khe004/2dhd/pull/38)），棋盘放大到 15×11 也已合并（[PR #39](https://github.com/khe004/2dhd/pull/39)），野外棋盘的水泥地同时换成草地和土路。报告 `files/2026-12-21-task36-follow-camera.md`、`files/2026-12-21-task36-battle-board.md` |
| 37 | 界面效果图：全屏水墨风的人物页、经脉页，左右上角的图标入口 | 22、23 | P1 | claude | 已完成 | - | 只出效果图，不写游戏代码 | Kai 2026-12-22 点头：方向和布局可以，图的细节另外生成。实装见 #47，出图规格见 `docs/UI_ART_SPEC.md` |
| 47 | 水墨风界面实装：主界面（左上头像和三条、右上图标栏）、人物页、经脉页；顺带收起右上角 demo 按钮和底部按键提示 | 1、22、23 | P1 | claude | 已完成 | `claude/ink-ui` | 新增 `ink_*.gd`、`menu_*.gd`、`character_page.gd`、`meridian_page.gd`、`assets/ui/`；改 `hud.gd`、`growth_panel_ui.gd`，`main.gd` 只加接线 | [PR #37](https://github.com/khe004/2dhd/pull/37)，报告 `files/2026-12-22-task47-ink-ui.md`。图是占位，换同名文件即可；心法和流派预设暂留旧面板，按 `K` 打开；`M` 留给大地图；演示按键加 `--demo-controls` 才有 |
| 50 | 战斗界面水墨风实装：六个招式按颜色区分，顶部行动顺序，左右竖幅看招式和敌人；演示按钮收起 | 22、23 | P1 | claude | 已完成 | `claude/battle-ink-ui` | `battle_hud.gd`、`battle_turn_order_bar.gd`、新增 `battle_skill_slot.gd` 等 `battle_*` 界面脚本、`assets/ui/skills/`；`battle_manager.gd` 和 `main.gd` 只改接线 | [PR #44](https://github.com/khe004/2dhd/pull/44)；效果图 Kai 2026-12-22 看过：招式给不同颜色，别的可以。报告 `files/2026-12-22-task50-battle-ink-ui.md`。敌人水墨头像还没有，先用像素头像。#38（PR #40）也改了 `battle_hud.gd`，后合的一方处理冲突 |
| 48 | 界面正式图：7 张人形剪影、图标、物品、水墨底图，替换 #47 的占位 | 22、23 | P1 | gemini | 待认领 | - | 只覆盖 `demos/godot-cuihu/assets/ui/` 下的同名文件；剪影换姿势时同步 `data/ui_meridian_layout.json` | 清单、尺寸、风格、透明底要求见 `docs/UI_ART_SPEC.md`。人体图、剪影、底图、墨环、物品、菜单和属性图标已由 #82 换上，还剩穴位珠、招式图标、按钮和墨板笔触。立绘不在这里，归 #46，规格在同一份文档第一节，PR #35 的尺寸和构图已对得上 |
| 49 | 剧情设计：串联翠湖新手村、黑风官道、洛阳支线、武当大典与跨门派长线暗线的完整叙事设计（含关键演出剧本与人物弧光） | 15、16、28、32、33、34 | P1 | gemini | 已完成 | `gemini/story-design` | `docs/STORY_DESIGN.md`、`docs/STORY_OUTLINE.md`、`AGENTS.md`、`docs/WORLDVIEW.md`、`files/2026-12-21-task49-story-design.md` | [PR #43](https://github.com/khe004/2dhd/pull/43)，Kai 2026-12-23 同意合并，上山考验先后已按地图对调；已完成 **R6 终审收尾：3 处逻辑小改（宋明远摘牌即自请卸职待罚三日守病榻、松风亭开小灶改入门必触发固定短剧情、玉虚夜谈与荒郊玄阴执事战移出第一批）+ 对齐最新武当地图与后山独立图布局（PR #62 / #83：丹房旁柴门进后山、寒潭、松岭药村路口、松风亭复用山门草亭、斋堂仅文本提及不做场景）**，洛阳暂 Hold、R3/R5 全结论零回退，待 Claude 终审确认 |
| 81 | 水墨风对话框：去掉方框，半身立绘压左下角，毛笔名字，墨条选项；平时对话和剧情演出共用一套 | 11 | P1 | claude | 已完成 | `claude/ink-dialogue` | 新增 `speech_view.gd`，改 `dialogue_quest_manager.gd`、`cutscene_ui.gd`、`cutscene_player.gd`、相关门禁 | [PR #59](https://github.com/khe004/2dhd/pull/59)，Kai 2026-12-23 看过效果图和实机截图：可以。报告 `files/2026-12-23-task81-ink-dialogue.md`。缺的立绘另行安排，先用菱形像素头像 |
| 82 | 武学、门派、任务、系统四页换成水墨风整页，顶部图标统一，处世立场挪到人物页 | Kai 2026-12-22 | P1 | claude | 已完成 | `claude/ink-menus` | 新增四个 `*_page.gd`，改 `menu_pages.gd`、`character_page.gd`、`menu_icon_bar.gd`、`assets/ui/`、`ui_meridian_layout.json`，去掉旧面板 | Kai 2026-12-23 看过效果图：可以。同时换上 Kai 挑好的七张经脉人体图。[PR #60](https://github.com/khe004/2dhd/pull/60)，报告 `files/2026-12-23-task82-ink-menus.md`；旧的 `growth_panel_ui.gd`、`sect_panel_ui.gd`、`save_menu_ui.gd` 已删 |

**第二批：打基础**

| # | 任务 | 意见 | 优先级 | 负责人 | 状态 | 分支 | 范围 | PR / 备注 |
| :- | :--- | :- | :- | :- | :- | :- | :--- | :--- |
| 38 | 清掉 demo 内容，翠湖改成新手村：右上角的天气、运功等按钮由 #47 收起；开局不带 demo 招式和五本心法，在新手村学基础心法和基础剑法 | 1、16、24 | P1 | claude | 已完成 | `claude/newbie-village` | `hud.gd`、`martial_meridian_system.gd` 的 `reset_to_starter_state()`、翠湖的对话和任务数据 | 建议：学艺后打木桩和一场简单切磋再出村，雷彪一战按新手水平重调；翠湖剑阵等留作以后的高阶武学；开局数值要统一：没加过点时 `battle_manager.gd` 的 `restart_battle()` 用固定数值（气血 1200），主界面按成长公式显示（1322），重做开局时一律套用成长数值，并同步战斗门禁 已完成开发（[PR #40](https://github.com/khe004/2dhd/pull/40)）；雷彪一队数值已按新手调低。报告 `files/2026-12-22-task38-newbie-village.md` |
| 39 | 通用演出系统，以黑风官道劫镖为样板：现在按 `E` 直接开战，没有过渡 | 15 | P1 | claude | 已完成 | `claude/heifeng-cutscene` | 新增 `cutscene_*.gd`、`data/cutscenes.json`；接 `world_router.gd`、`dialogue_quest_manager.gd`、`dialogues.json` 的劫镖一段，`main.gd` 只加接线；不改 `region_heifeng_road.gd`（#40）和雷彪数值（#38） | [PR #41](https://github.com/khe004/2dhd/pull/41)。镜头、走位、表情气泡、对白、选项都写在 `data/cutscenes.json`，写法见 `docs/CUTSCENES.md`，战前、打赢、打输各一段；以后拜师、大典、追杀共用。门禁 `--verify-cutscene`，报告 `files/2026-12-22-task39-cutscene.md` |
| 40 | 草、土、石混合地面材质，加植物贴地检查：路和平台现在像方正的水泥块，竹子浮空 | 13、14 | P1 | claude | 已完成 | `claude/project-thread-kpr2xy` | `ground_blend.gd` 和两个着色器、`region_heifeng_road.gd`、`plants_verify.gd`；翠湖、武当、翠湖棋盘只补植物脚下的地 | 第一版（草和土）随 [PR #39](https://github.com/khe004/2dhd/pull/39) 合并，野外棋盘在用。第二版加石头层，黑风官道换成草地土路和岩台，新增 `--verify-plants`。没动劫匪触发和对话。[PR #42](https://github.com/khe004/2dhd/pull/42)，报告 `files/2026-12-21-task40-heifeng-ground.md` |
| 41 | 共用植物库：树、灌木、花草各做几种 | 12、13 | P1 | gemini | 已完成 | `gemini/foliage-library` | `assets_build/41_foliage_library/`、`demos/godot-cuihu/assets/models/fol_*.glb`、`data/foliage_catalog.json`、`scripts/foliage_lib_verify.gd`、`glb_loader.gd`、`nature_wind_season.gdshader`、`main.gd`、`scripts/run_checks.sh` | [PR #34](https://github.com/khe004/2dhd/pull/34)；19 件精细 HD-2D 植物（古松 3/杉树 2/红枫 3/垂柳 2/灌木 3/野花 2/高草 2/蕨类 2）、61 张无损无 mipmap 导入、0.0175 m/px 像素密度（原生 0.83x–1.08x）、贴地契约（乔木 min_y∈[-0.072,-0.059]，灌木花草 min_y=-0.028）、扩展 `veg_type 5..8` 兼容风动与四季；已同步 master 并通过全量门禁（含 `foliage-lib` 69/69）。审查建议（枫树背光偏黑、`fol_bush_berry` 秋季整株变红）留第三批摆放观察 |
| 42 | 场景里的字统一换书法字体，并修出口牌子字糊：全部地图的匾额、招牌、出口牌子 | 2、5、6 | P2 | claude | 已完成 | `claude/project-thread-26jpqv` | 新增 `tools/hd2d/pixel/plaque_tool.py` 与字体目录、各地图匾额贴图与 `gen_*textures.py` 的匾额部分、`world_router.gd` / `region_heifeng_road.gd` / `region_wudang_mountain.gd` / `region_luoyang_interior.gd` 的标牌 | [PR #33](https://github.com/khe004/2dhd/pull/33)，报告 `files/2026-12-21-task42-scene-signs.md`，新增 `--verify-scene-signs`。Kai 补充：书院和洛阳也不要打印字体。对话框和面板字体不在范围内；武当出口只有半截柱子的造型随武当重做处理 |
| 43 | 战斗棋盘和开打地点对不上：武馆要有自己的棋盘，并查其他战斗 | 19 | P2 | claude | 待认领 | - | `data/encounter_tables.json` 的 `stage`、新增武馆棋盘、`battle_stage.gd` | 黑风官道劫镖已接到野外棋盘，随 #36 的棋盘 PR 走；还没做：武馆自己的棋盘，再查一遍其他战斗 |
| 44 | 让学识有用：按武功品阶设学识门槛，面板写明还差几级 | 21 | P2 | claude | 待认领 | - | 武功数据、`martial_meridian_system.gd`、`martial_page.gd` | 现在多数武功只要求 1 级。建议：基础 1 级，进阶 3 到 5 级，顶级 8 级以上 |
| 45 | 洛阳路人和摊主精灵：大爷大妈、商人小贩、读书人、武者，每种都有正经的走路动画 | 18、20 | P2 | gemini | 已完成 | `gemini/luoyang-citizen-sprites` | `assets_build/45_luoyang_citizens/`、精灵表/法线/头像、`npc_sprite_catalog.json`、`scripts/citizen_sprites_verify.gd`、`main.gd`、`scripts/run_checks.sh` | [PR #36](https://github.com/khe004/2dhd/pull/36)；10 套独立 4向4帧真实迈步精灵（6 路人 + 4 东市摊主，30 贴图 + 30 无损 `.import` + 160 帧 0 品红/0 裁边/`foot_y=92`/`sat<=0.604`/`pal<=46` + 位移不变迈步 + Col0 双脚着地 + Col1/3 交替迈不同脚校验全过；已按审查意见修复武者正/背面与大妈背面立正、6 角色正面交替与武者侧面直边），`--verify-citizen-sprites` 118/118、`--verify-npc-sprites` 77/77，报告 `files/2026-12-21-task45-luoyang-citizens.md`、`files/2026-12-21-fix-pr36-frames.md`；接入场景和闲话在第三批做，摆放前先补行脚武者和大妈背面立正帧（现在一只脚画成抬起） |
| 46 | 人物立绘：先做主角和武当主要人物 | 11 | P3 | gemini | 已完成 | `gemini/character-portraits` | `assets_build/46_character_portraits/`、`demos/godot-cuihu/assets/textures/portraits/`、`demos/godot-cuihu/data/character_portraits_catalog.json`、`demos/godot-cuihu/scripts/portraits_verify.gd`、`scripts/run_checks.sh` | [PR #35](https://github.com/khe004/2dhd/pull/35)（已转 Ready，尺寸与构图已与合入的 #37 对齐，`bust_hero_swordsman.png` 与 `.import` 与 master 一致）；5 套 768×1024 国风工笔水墨透明底母版（0.65–0.81 MB、0 品红、eye_y=0.280 跨人偏差 0.0000、底部柔和渐隐），`--verify-portraits` 60/60，不改现行对话框/HUD 代码，报告 `files/2026-12-21-task46-character-portraits.md`。第四批约束：正式对话框禁用 `flip_h`（避免右衽变左衽及背剑换肩），主角放右侧需另出朝左原稿 |

**第三、四批：武当做扎实，再做洛阳和大地图**

2026-12-22 拆成能单独认领的任务，按 A 到 D 的顺序推进，A 和 B 同时做。「依赖」没写的可以直接开工，写了的等前面的做完。
每张新场景都要：先出布局图给 Kai 看过再建模；高大建筑只放场景北侧，要穿过去就换场景；路边和远处不留水泥平台、不留空地；植物用 #41，地面用 #40，招牌用 `signs.json`。
凡是要生图的都归 gemini（Kai 2026-12-22 定），画面要点、尺寸、格式和路径写在 [`docs/SCENE_ART_SPEC.md`](SCENE_ART_SPEC.md)；建模、摆放和代码归 claude，图没到之前先用占位图。

**A. 武当场景**（「重做武当山场景」线程负责）

| # | 任务 | 意见 | 优先级 | 负责人 | 状态 | 依赖 | 分支 | 范围 | PR / 备注 |
| :- | :--- | :- | :- | :- | :- | :- | :- | :--- | :--- |
| 51 | 武当布局图和通用件：每张图的布局（带人物比例、行走路线、出入口），通用的石阶、石栏、崖壁 | 4、7、8、9 | P1 | claude | 已完成 | 无 | `claude/project-thread-mh4skf` | 布局图、`assets_build/` 新目录 | 三张布局图 Kai 2026-12-22 已同意，#52 到 #54 可以开工；通用件在 [PR #47](https://github.com/khe004/2dhd/pull/47) |
| 52 | 武当山门：依山而建的石阶和山门，一段向上的台阶走到头切下一张图，出口像个路口 | 4、5、7、8、12 | P1 | claude | 已完成 | 布局已定；通用件 #51；贴图 #69、#72，先用占位 | `claude/project-thread-mh4skf`（#51 合并后从同名分支另开 PR） | `region_wudang_gate.gd`、`plant_beds.gd`、`wudang_gate_verify.gd`、`assets_build/52_wudang_gate/`、`world_router.gd`、`world_regions.json` | 四周换成山体、崖壁、云海；人物附近要一直清楚，远处才虚。字体已由 #42 换好，景深已由 #36 调过，别改回去 |
| 53 | 太极广场和玉虚宫：大广场、长台阶、高台上的大殿 | 4、8、9、12 | P1 | claude | 已完成 | 布局已定；通用件 #51；贴图 #69、#72，先用占位 | `claude/project-thread-mh4skf` | 太极广场和玉虚宫场景、`world_regions.json` | [PR #51](https://github.com/khe004/2dhd/pull/51) 已合并；正式贴图由 #54 的 PR 换上。玉虚宫不能穿模；太极图附近不能有东西挡满屏幕。真武大典也在这里办，要给观礼的人留位置 |
| 54 | 武当后院：侧院、丹房、悬崖静室 | 7、9、12 | P1 | claude | 已完成 | 布局已定；通用件 #51；贴图 #69、#72，先用占位 | `claude/project-thread-mh4skf`（#53 合并后从同名分支另开 PR） | 后院各场景、`world_regions.json` | [PR #53](https://github.com/khe004/2dhd/pull/53) 已合并。采药、炼丹、静坐的交互点都在这里，交互点 id 尽量不改，要改先和 #55、#56 说一声 |
| 74 | 武当丹房室内：大丹炉、药柜药架，外观改重檐 | Kai 2026-12-22 | P1 | claude | 已完成 | #54 | `claude/project-thread-mh4skf` | `region_wudang_alchemy.gd`、`assets_build/54_wudang_alchemy/`、`wd_back.glb` 的丹房、后院镜头 | `alchemy_room` 交互点和松鹤搬进屋里，id 不变。布局 Kai 已同意 |
| 75 | 玉虚宫大殿室内：神像、供桌、殿柱、幔帐 | Kai 2026-12-22 | P1 | claude | 已完成 | #74 | 同上，另开 PR | 新区域，先不动现有流程 | Kai 已同意画面，真武像另记 #77 |
| 76 | 武当弟子房室内：放在后院厢房，床铺、衣箱、书案、剑架 | Kai 2026-12-22 | P1 | claude | 已完成 | #74 | 同上，另开 PR | 新区域，先不动现有流程 | Kai 已同意；通铺可以睡到第二天 |
| 77 | 重画大殿真武像，让人一眼认出是真武 | Kai 2026-12-22 | P2 | - | 待认领 | #75 | - | `assets_build/75_wudang_interiors/`、`wi_zhenwu_*` 贴图、大殿神坛 | Kai：现在这尊看不出是真武，先不改，算细节改进。要点：披发不束髻、不戴冠；赤脚；右手持七星剑，左手结印；脚下龟蛇要大而清楚，蛇缠龟身；深色帝袍，内露铠甲，武将气质，神情威严；两侧可加侍从。默认镜头下披发轮廓、剑和龟蛇要一眼看清，供桌和香炉别挡住龟蛇。先出 2 到 3 版放进大殿截图给 Kai 挑；Kai 发过一张参考，动手前先要图 |
| 78 | 掌教搬进玉虚宫大殿，拜师、晋升、领赏、出师在殿里办 | Kai 2026-12-22 | P1 | claude | 已完成 | #75 | `claude/project-thread-mh4skf` | `dialogues.json`、`world_regions.json`、`sect_content.json`、武当门禁 | 清虚道长和 `sect_hall` 交互点搬进 `S05_wudang_hall`，id 不变；宋明远仍在太极广场派差。室内对话时镜头平移，不让对话框挡人；殿外“问道台”路牌撤掉 |
| 79 | 武当试玩反馈：光线改成翠湖那种晴天、铺砖地面不长草不露土、弟子舞剑重画 | Kai 2026-12-22 | P1 | claude（agy 出图） | 已完成 | #78 | `claude/project-thread-mh4skf` | 武当三张图、`mountain_kit.gd`、`mountain_region.gd`、`world_regions.json`、`assets_build/70_wudang_drill/` | [PR #58](https://github.com/khe004/2dhd/pull/58)，Kai 已同意；报告 `files/2026-12-22-task79-wudang-playtest.md` |
| 80 | 武当进山门之后连成一片：山门内、太极广场、后院合成一张连续的大地图，中间不切场景 | Kai 2026-12-22 | P1 | claude | 已完成 | #79 | `claude/project-thread-mh4skf` | 武当各 `region_wudang_*.gd`、`world_router.gd`、`world_regions.json`、存档换算、武当各门禁 | [PR #61](https://github.com/khe004/2dhd/pull/61)，Kai 已同意；室内仍单独切换；报告 `files/2026-12-22-task80-wudang-one-map.md` |
| 83 | 武当后山地图：险林、寒潭、松岭连成一圈，从后院丹房旁的柴门进 | Kai 2026-12-22 | P1 | claude | 已完成 | #80、#49 | `claude/project-thread-mh4skf` | `region_wudang_wild.gd`、`wild_ground.gd`、`assets_build/83_wudang_wild/`、`assets_build/51_wudang_mountain/layout/`、`region_wudang_back.gd` 北边开门、`world_regions.json` | [PR #62](https://github.com/khe004/2dhd/pull/62)，Kai 看过截图同意；野兽、采药、战斗玩法不在这次范围。Kai 2026-12-23：狼是群居的，清山狼可以同时打好几只，所以松岭的空地留到约 19×12 米，以后做战斗时按狼群来做 |
| 84 | 武当后山战斗棋盘：险林、寒潭、松岭各一块，松岭要放得下好几只狼 | Kai 2026-12-23 | P1 | claude | 已完成 | #83、#30 | `claude/project-thread-mh4skf` | 新增 `battle_stage_houshan*.gd`、`battle_manager.gd` 登记棋盘、`encounter_tables.json`、`battle_stages_verify.gd` | [PR #63](https://github.com/khe004/2dhd/pull/63)，已合并。只做棋盘。老虎、巨蟒、狼群的造型和打法以后另开任务，现在用木桩占位。报告 `files/2026-12-23-houshan-boards.md`，Kai 已同意合并 |
| 87 | 武当后山的野兽：险林老虎、寒潭巨蟒各一只小头目，松岭狼群一次好几只；造型、动作、战斗和地图上的入口 | Kai 2026-12-23、12-24 | P1 | claude（出图 agy） | 已完成 | #83、#84 | `claude/project-thread-t2w671` | 新增 `assets_build/87_houshan_beasts/`、野兽精灵；`wild_beasts.gd`、`battle_unit.gd`、`world_router.gd`、`save_manager.gd`、`hunt_ambush_actors.gd`、`atmosphere_system.gd`、`battle_stage_houshan_pool.gd`、`encounter_tables.json`、`world_regions.json`、相关门禁 | 三种都用 C（Kai 12-24 定），整套动作已进游戏，Kai 12-24 看过实机截图说可以；[PR #66](https://github.com/khe004/2dhd/pull/66)，报告 `files/2026-12-24-houshan-beasts.md` |
| 73 | 重画主角：走路、跑、出招、运功、坐姿精灵，立绘和界面头像一起换 | Kai 2026-12-24 | P1 | claude（agy 出图） | 已完成 | 无 | `claude/project-thread-a1y7ey` | `assets_build/73_hero_redesign/`、`swordsman_*` 贴图、`bust_hero_swordsman.png`、`assets/ui/portraits/hero_face.png`、`portrait_swordsman.png` | [PR #50](https://github.com/khe004/2dhd/pull/50)，样子和台词 Kai 已同意（2026-12-24），报告 `files/2026-12-24-task73-hero-redesign.md`。以 Kai 给的男主图为准，之前三版不用。动作名、帧数、尺寸不变，#89 的武功动画可以直接用。主角的名字见 #91 |
| 69 | 武当通用件贴图：石阶石栏的石料、崖壁、岩顶苔草，三张地图共用 | 7、12 | P1 | claude（agy 出图） | 已完成 | #51（PR #47 先合，占位图在里面） | `claude/project-thread-mh4skf` | `assets_build/51_wudang_mountain/textures/`、`wd_kit_wk_*.png` | 已随 [PR #49](https://github.com/khe004/2dhd/pull/49) 合并：石料、崖壁换成 agy 原稿，另加草皮土路和 `CragFlora` 自动长草 |
| 72 | 武当地面、建筑和远景贴图：方砖、甬道、挡墙、灰墙、太极图、瓦、木、门窗、旧铜、远山、云海、草药 | 4、7、9 | P1 | claude（agy 出图） | 已完成 | 无 | `claude/project-thread-yolnul` | `assets_build/72_wudang_scene_art/`、`assets/textures/` 新文件 | 图齐了，[PR #52](https://github.com/khe004/2dhd/pull/52)，Kai 已同意（2026-12-22）：太极图保留广场现有的；瓦、墙、柱、门窗换成这批；青灰方砖用在高台和后院。`wd2_far_ridge_a` 改成 1024×384，墙砖、灰墙、木、铜改成 256×256，规格已同步。用法样例 `scripts/wudang_art_stage.gd`，看效果用 `--capture-mountain-kit=<png>,court`（或 `herbs`、`vista`） |
| 70 | 武当弟子练剑精灵，顺手补 #45 里两个路人背面踮脚 | 9、18 | P1 | claude（agy 出图） | 已完成 | 无 | `claude/project-thread-yolnul` | `assets_build/70_wudang_drill/`、`assets/textures/` 新文件 | 图齐了，[PR #52](https://github.com/khe004/2dhd/pull/52)，Kai 已同意（2026-12-22）。`npc_wudang_drill_sheet.png` 四列循环（#79 换成 `npc_wudang_sword_sheet.png`）；行脚武者和大妈背面已站平 |

**B. 武当玩法**（「补上武当的真打和日常」线程负责；四件都改门派数据，在同一条线里依次做）

| # | 任务 | 意见 | 优先级 | 负责人 | 状态 | 依赖 | 分支 | 范围 | PR / 备注 |
| :- | :--- | :- | :- | :- | :- | :- | :- | :--- | :--- |
| 55 | 武当接真打：拜师考验、日常切磋、出师大考进棋盘战斗 | 29 | P1 | claude | 已完成 | 无（#38 已合并） | `claude/wudang-battles-dailies` | `encounter_tables.json`、`sect_content.json`、`sect_story_director.gd` | [PR #46](https://github.com/khe004/2dhd/pull/46)，四件一起做，报告 `files/2026-12-22-task55-58-wudang-play.md`。建议：拜师撑过几回合就算过，出师和清虚道长打一场。用武当棋盘；同门先用现成的执法弟子精灵，清虚道长等 #59，之前先占位 |
| 56 | 日常扩充：扩到 8 到 10 种，情景多样，穿插小事件，三四天能到大典 | 32 | P1 | claude | 已完成 | 无 | `claude/wudang-battles-dailies` | `sect_content.json`、`sect_story_director.gd`、日常门禁 | [PR #46](https://github.com/khe004/2dhd/pull/46)，四件一起做，报告 `files/2026-12-22-task55-58-wudang-play.md`。不能天天一样；有切磋的日常接 #55 |
| 57 | 支持度和门忠合成「声望」：面板写明再攒多少能升、能得到什么 | 31 | P1 | claude | 已完成 | 无 | `claude/wudang-battles-dailies` | `sect_manager.gd`、`sect_panel_ui.gd`、存档换算、`docs/SYSTEMS_PLAN.md` | [PR #46](https://github.com/khe004/2dhd/pull/46)，四件一起做，报告 `files/2026-12-22-task55-58-wudang-play.md`。**Kai 已定**：改名并合成一个数。旧存档要能读 |
| 58 | 过日子的指引：日常做完提示去静室，静坐加天黑到天亮的过场 | 30 | P1 | claude | 已完成 | 无 | `claude/wudang-battles-dailies` | `sect_story_director.gd`、`hud.gd` | [PR #46](https://github.com/khe004/2dhd/pull/46)，四件一起做，报告 `files/2026-12-22-task55-58-wudang-play.md`。日期和时辰已随 #47 上了主界面，这里只补提示和过场 |
| 59 | 清虚道长战斗精灵：走路、出招，加法线和战斗头像 | 29 | P1 | claude（agy 出图） | 已完成 | 无 | `claude/project-thread-yolnul` | `assets_build/59_qingxu_combat/`、`assets/textures/` 新文件 | 图齐了，[PR #52](https://github.com/khe004/2dhd/pull/52)，Kai 已同意（2026-12-22）。出师大考（`wudang_grad_qingxu`）已换成 `wudang_qingxu` |
| 85 | 武当剧情第一批：上山行动暗考、沈青鸢登场（默认版）、改版真武大典接清虚五招出师 | 33、34、Kai 2026-12-23 | P1 | claude | 已完成 | #49（[PR #43](https://github.com/khe004/2dhd/pull/43) 的 6.3 节）、#55、#80、#86 | `claude/project-thread-ovs00s` | `sect_content.json`、`cutscenes.json`、`dialogues.json`、`encounter_tables.json` 新增两场、`sect_story_director.gd`、演出系统、武当门禁 | [PR #64](https://github.com/khe004/2dhd/pull/64)，报告 `files/2026-12-23-task85-wudang-story.md`。四季、野兽、完整红颜线、玉虚夜谈、洛阳都不在这一批 |
| 86 | 沈青鸢美术：五张半身立绘、说话、走路、出剑和扮小贩的像素小人、战斗头像 | Kai 2026-12-23 | P1 | claude（立绘 Kai 提供，精灵 agy 出图） | 已完成 | 无 | `claude/project-thread-yolnul` | `assets_build/85_shen_qingyuan/`、`assets/textures/` 新文件、`npc_sprite_catalog.json`、`wudang_enemy_sprites.json`、相关门禁 | [PR #65](https://github.com/khe004/2dhd/pull/65)，Kai 已同意。写进剧情由 #85 做，报告 `files/2026-12-23-task86-shen-qingyuan-art.md` |
| 88 | 修右侧出招大字：运功时中间空一大块，改写主修心法名，长招名不冲出墨迹 | Kai 2026-12-24 | P1 | claude | 已完成 | 无 | `claude/project-thread-jr3xfn` | `battle_hud.gd` 的 `VerticalCalligraphyBanner`、`battle_manager.gd` 运功标题、`battle_ui_verify.gd` | [PR #67](https://github.com/khe004/2dhd/pull/67)，截图 Kai 已同意（2026-12-24）。光柱颜色没跟心法走，留给武当武功的动画一起做 |
| 89 | 武当武功样板：太极剑动画（绝式大小）、运功光柱跟着主修心法变色、出招格可换；武功表定六格定位 | Kai 2026-12-24 | P1 | claude | 已完成 | 无 | `claude/project-thread-3ubywd` | `battle_manager.gd`（运功配色、出招演出）、新的 `wudang_skill_vfx.gd`、`shaders/` 新文件、`--verify-wudang-skills` | [PR #68](https://github.com/khe004/2dhd/pull/68)，动图 Kai 已同意（2026-12-24），报告 `files/2026-12-24-task89-wudang-skills.md`。自己挑武功装进六格、学法、其余武功的动画另开任务 |
| 90 | 六格装配：普攻、二式、三式、绝式、轻功、心法每格只装对应类型，在武学页面里挑；声望 80 清虚传授太极剑 | Kai 2026-12-24 | P1 | claude | 已完成 | #89 | `claude/project-thread-3ubywd` | `martial_meridian_system.gd`、`martial_meridians.json`、`battle_manager.gd`（开战换招）、`martial_page.gd` 招式页、`sect_content.json` 传功、相关门禁 | [PR #69](https://github.com/khe004/2dhd/pull/69)，界面 Kai 已同意（2026-12-25），报告 `files/2026-12-24-task90-loadout.md` |
| 91 | 主角定名石小满：五种出身都用，旧存档的默认名读进来跟着换，师姐敲门改叫名字 | Kai 2026-12-24 | P1 | claude | 已完成 | 73 | `claude/project-thread-a1y7ey` | `game_state.gd`、`save_manager.gd`、`battle_unit.gd`、`cutscene_player.gd`、`cutscenes.json` | [PR #70](https://github.com/khe004/2dhd/pull/70)，名字 Kai 选定（2026-12-24），报告 `files/2026-12-24-task91-hero-name.md`。生人仍叫“少侠”，沈青鸢送行那句“小师弟”是昵称，不改 |
| 92 | 太乙剑、流云剑、两仪剑：动画、图标、剑气叠层和太极剑引爆，跟宋明远学剑 | Kai 2026-12-24 | P1 | claude | 已完成 | #90 | `claude/project-thread-3ubywd` | `battle_manager.gd`、`wudang_skill_vfx.gd`、`sword_stroke` / `sword_flower` 着色器、`sect_story_director.gd`（传授）、`sect_content.json`、`martial_meridians.json` | [PR #71](https://github.com/khe004/2dhd/pull/71)，动画 Kai 已同意（2026-12-25），报告 `files/2026-12-25-task92-sword-arts.md` |
| 93 | 鹤云步、梯云纵、太极功、真武荡魔剑：动画、图标、传授条件，后山松岭加脚印石壁 | Kai 2026-12-24 | P1 | claude | 已完成 | #92 | `claude/project-thread-3ubywd` | `battle_manager.gd`、`wudang_skill_vfx.gd`、`zhenwu_*` / `qi_strand` / `cloud_puff` 着色器、`sect_story_director.gd`、`sect_content.json`、`martial_meridians.json`、`cutscenes.json`、`region_wudang_wild.gd`、相关门禁 | [PR #72](https://github.com/khe004/2dhd/pull/72)，动画和石壁 Kai 已同意（2026-12-25），报告 `files/2026-12-25-task93-wudang-arts.md` |
| 94 | 武当长拳、绵掌、虎爪手、太极拳、震山铁掌：空手精灵、动画、图标，绵劲和扣脉，传授条件 | Kai 2026-12-24 | P1 | claude | 已完成 | #93 | `claude/project-thread-3ubywd` | `battle_manager.gd`、`battle_unit.gd`、`wudang_skill_vfx.gd`、`palm_print` / `claw_mark` / `iron_hand` / `ground_crack` / `taiji_ink` 着色器、`swordsman_*` 空手贴图、`sect_story_director.gd`、`sect_content.json`、`martial_meridians.json`、相关门禁 | [PR #73](https://github.com/khe004/2dhd/pull/73)，五门动画 Kai 已同意（2026-12-25）；太极拳是绝式、震山铁掌是三式，报告 `files/2026-12-25-task94-wudang-palms.md` |

**C. 洛阳**（武当场景做完后开工，沿用同样的做法）

| # | 任务 | 意见 | 优先级 | 负责人 | 状态 | 依赖 | 分支 | 范围 | PR / 备注 |
| :- | :--- | :- | :- | :- | :- | :- | :- | :--- | :--- |
| 60 | 洛阳新布局图：重排街区，更新 `docs/LUOYANG_MAP.md` | 17、26、27 | P2 | claude | 待认领 | #52 到 #54 | - | `docs/LUOYANG_MAP.md`、布局图 | 能进的建筑放街道北侧、门朝屏幕，门牌醒目；朝侧面的只当街景；城里加小高低差。要 Kai 点头再建模 |
| 61 | 洛阳街市贴图：街砖、台基、铺面门窗、布棚布幌、灯笼、货品、兵器架、杂草 | 17、27 | P2 | gemini | 待认领 | 无 | - | `assets_build/61_luoyang_street_art/` | 规格第 5 节。只出图，建模摆放在 #62 到 #64 |
| 62 | 重做中央广场和南大街：客栈、书院、武馆的门面，并做好三块街区共用的货摊、推车等物件 | 17、26、27 | P2 | claude | 待认领 | #60；贴图 #61 | - | `region_luoyang_city.gd`、`assets_build/` 新目录 | 三处内景的入口和出生点要跟着改 |
| 63 | 重做北街：镖局、六扇门、布庄、药铺、铁匠铺 | 17、26、27 | P2 | claude | 待认领 | #60、#62 的共用物件；贴图 #61 | - | `region_luoyang_north.gd` | 门面位置留好，以后押镖、买卖要用 |
| 64 | 重做东市和西坊：东大街、摊贩街、茶楼、民居巷、夜里的暗市 | 17、26、27 | P2 | claude | 待认领 | #60、#62 的共用物件；贴图 #61 | - | `region_luoyang_east.gd`、`region_luoyang_west.gd` | 每个摊位留出摊主站的地方，给 #65 用；夜景照旧 |
| 65 | 路人和摊主进场，能搭话闲聊，摊主能买卖 | 18、20 | P2 | claude | 待认领 | #45；站位等 #62 到 #64 | - | `town_ambient.gd`、`dialogues.json`、各街区站位 | 路人不重样；闲话里夹一点有用的传闻。对白和买卖可以先写。#45 里两个路人背面踮脚由 #70 顺手补 |
| 66 | 客栈二楼：一二楼在同一个场景，像剖开的屋子，上楼时镜头跟着抬高 | 25 | P2 | claude | 待认领 | 贴图 #71，先用占位 | - | `region_luoyang_interior.gd`、客栈 GLB、室内镜头 | 内景独立，不用等洛阳街区。改成两层后室内镜头换成 #36 的 C 档 |
| 71 | 客栈室内贴图：地面、墙、亮窗、栏杆、床、屏风、挂轴、柜台、桌上吃食 | 25 | P2 | gemini | 待认领 | 无 | - | `assets_build/71_inn_interior_art/` | 规格第 6 节。只出图，建模在 #66 |

**D. 大地图**

| # | 任务 | 意见 | 优先级 | 负责人 | 状态 | 依赖 | 分支 | 范围 | PR / 备注 |
| :- | :--- | :- | :- | :- | :- | :- | :- | :--- | :--- |
| 67 | 点选版大地图：按 `M` 或走到出口打开，点地点前往，上线后撤掉翠湖直通武当的临时入口 | 3 | P2 | claude | 待认领 | #52（武当山门的落脚点） | - | 新增大地图页面和路线数据、`world_router.gd`、`world_regions.json`、右上角图标栏 | **Kai 已定**：最终要能走的，先做点选版，所以地点和路线数据按能走的来设计。`M` 键已由 #47 留好；底图和图标等 #68，先用占位 |
| 68 | 大地图美术：水墨山川底图、五种地点图标、当前位置、云雾遮罩、菜单图标 | 3 | P2 | gemini | 待认领 | 无 | - | `demos/godot-cuihu/assets/ui/map/`、`assets/ui/icons/menu_map.png` | 规格第 7 节。底图不写字 |

**排在后面**（开工时再编号）

| 任务 | 意见 | 负责人 | Kai 提的要求 | 建议做法和前提 |
| :--- | :- | :- | :--- | :--- |
| 大典之后的内容 | 33 | claude | 之后内容很薄。主线方向 2026-12-22 已定：各门派剧情相对独立，真主线是不一定触发的暗线，善、恶、中立各有结局 | 真传大事、结局有后果、出师有演出；剧情稿见 [PR #43](https://github.com/khe004/2dhd/pull/43)，Kai 说可以慢慢来 |
| 洛阳有事可做 | 28 | claude | 现在能做的太少 | 押镖、悬赏、武馆学招、铁匠铺和药铺、两三条支线；等 #62 到 #64 |

### 后续阶段（3A 验证通过后再拆编号）

- **Phase 3B**：NPC 五步社交与 3 人队友战棋；精力与六大生活技能、图纸打造、丹药上限；复制门派框架到少林、华山、唐门；第二套性别动作表。
- **Phase 4**：其余 8 派与 7 板块全图、时序提醒与传闻补救、武林大会、多周目继承、可选江湖大势主线。

## 已完成

| 任务 | 负责人 | 完成日期 | PR / 备注 |
| :--- | :- | :- | :--- |
| 洛阳第一批内景（#19）：武馆演武院、客栈大堂、书院讲堂 6 件 `ly_int_*.glb` 与 137 个无损导入、统一 `set_region_env_override()`、数据驱动对话与奖励及 `uses_shared_water`、书院零套利经济（代抄 12 两·每日 2 次）与逐级学识（`lv+1` 累计及满 10 级溢出 `+5` 武学点·每日 2 次）、进出门切图回门口 | gemini | 2026-12-21 | [PR #18](https://github.com/khe004/2dhd/pull/18)，报告 `files/2026-12-20-task19-luoyang-interiors.md`、R3 终稿 `files/2026-12-21-task19-luoyang-interiors-r3.md`；15 套门禁 764/764 全绿（含 `luoyang-interiors` 61/61、`battle` 102/102、`luoyang` 54/54、`sect-loop` 79/79） |
| 放宽武功命名规则：`WORLDVIEW.md` 第 2 节与 `AGENTS.md` 1.1 统一，经典武功名可用，不出现原著人物和情节 | claude | 2026-12-21 | [PR #21](https://github.com/khe004/2dhd/pull/21) |
| 武当门派内容（#15，含 #23 门派存档、#24 自废心法）：山门问道三问 + 太极桩拜师、执法弟子派差与设施日常小抉择、门规受罚与静室思过、《真武大典》丹泉查案 + 三日擂台的昌盛 / 衰落双结局、出师大考、叛师与自废心法赎罪；通用 `SectStoryDirector` 读 `data/sect_content.json` 驱动，门派状态与剧情进度写进存档槽 `system_states` | claude | 2026-12-21 | [PR #20](https://github.com/khe004/2dhd/pull/20)，报告 `files/2026-12-21-task15-wudang-sect-content.md`，`--verify-wudang-sect` 81/81；后续：擂台接战棋与散修精灵、执事追杀遭遇战、门派面板 #25 |
| 洛阳远景细化（#17）：新增 11 件远景 GLB（`ly_house_c/d`、`ly_shop_a/b`、四角角楼与敌楼、`ly_city_gate_detail`、三门匾额、重构多山脊远山 `ly_hills_range_a/b` 与像素皴擦着色器 `ly_distant_hills.gdshader`），`atmosphere_system.gd` 提供统一 `set_region_env_override()` / `clear_region_env_override()` 接口（修复 `sun_light` 暖阳覆盖顺序并支持战斗自动退让与离城恢复），317 个 `ly_*.png.import` 全无损无 mipmap | gemini | 2026-12-21 | [PR #17](https://github.com/khe004/2dhd/pull/17)，报告 `files/2026-12-20-task17-luoyang-vista.md`；rebase 至含 #19 的最新 master 后 14 门禁 703/703 全绿（含 `battle` 102/102、`luoyang` 54/54、`sect-loop` 79/79），北/东门保持关闭 |
| 黑风寨劫匪精灵重绘（#16）：替换 #3 占位为雷彪 v2 头领版（`87px` 魁梧体格、暗绛红内衫、墨黑皮甲狼毛护肩、旧铜护臂与乌黑宽背大环重铁刀）、刀客（`73px`）、枪哨（`74px`）共 96 帧正式精灵表（0 品红/0 裁边/`foot_y=92`）、6 张专属 OpenGL 法线与 3 张 `256×256` 铜金菱形像素头像，`portrait_region` 校准 `[12, 4, 40, 40]` 并新增雷彪体型断言 | gemini | 2026-12-21 | [PR #19](https://github.com/khe004/2dhd/pull/19)，报告 `files/2026-12-20-task16-heifeng-bandits.md`；14 门禁 695/695 全绿（含 `battle` 102/102、`sect-loop` 79/79），4 张 `1280×720` 实机验收图通过；刀客与枪哨配色偏近（非阻塞） |
| 通用门派框架（#11）：`SectManager` 数据驱动门派生命周期（拜师双门槛与考核、日常派发、门忠与 5 档支持度、门规受罚与逐出、昌盛/衰落、合法出师、叛师追杀与赎罪），`data/sects.json` 配武当、唐门，绑定 `/root/GameState` 与江湖年历 | claude | 2026-12-21 | [PR #16](https://github.com/khe004/2dhd/pull/16)，报告 `files/2026-12-20-task11-sect-framework.md`，`--verify-sect-loop` 79/79；待做：门派状态接入存档、删除心法接口、门派面板 |
| 角色成长底座（#10）：`/root/GameState` Autoload 单例与 JSON/Resource 存档底座、权威 `grant_rewards()` 唯一真理源（消除对话管理器副本）、5 种自由出身（附开局守卫与调试开关）、四维/善恶5档双门槛/5立场/年历、五脉内力四象环克与归元调和（1 主 3 副心法）、六脉无损洗点与 3 槽预设、督/阳/带/冲四项经脉实装战斗结算、P 键宣纸墨金面板与 `--verify-meridian`（57/57） | gemini | 2026-12-20 | [PR #14](https://github.com/khe004/2dhd/pull/14)，报告 `files/2026-12-20-task10-character-growth.md`、`files/2026-12-20-pr14-fix-and-merge.md`；rebase `1376d85` 后 13 套门禁 608/608 全绿（含 `battle` 94/94、`luoyang` 46/46、`wudang` 28/28、`npc-sprites` 77/77、`meridian` 57/57）；存档入口 UI 待后续任务接入（底座 JSON/Resource API 已就绪） |
| 洛阳与武当角色精灵（#14）：9 名正式 NPC 4x4 待机+对话精灵表、OpenGL 切线法线、64×64 古风框头像与 `npc_sprite_catalog.json`，无缝替换 `#5` 3 名占位 NPC；落实审查优化（学正暖米褐儒袍、宋明远深黛青道袍+暗金铜饰腰扣与剑格，对话框优先加载目录正式 64×64 头像并保留精灵裁切回退）、`--verify-npc-sprites`（77/77） | gemini | 2026-12-20 | [PR #15](https://github.com/khe004/2dhd/pull/15)，报告 `files/2026-12-20-task14-npc-sprites-3a.md`、`files/2026-12-20-pr15-fix-and-merge.md`；rebase `fde1cde` 后 12 套门禁 551/551 全绿（含 `luoyang` 46/46、`wudang` 28/28、`npc-sprites` 77/77） |
| 武当山门场景（#13）：九曲松道/太极广场/玉虚宫/丹房/悬崖静室，5 套 `wd_*.glb`、统一 `WorldRouter` 区域 `S05_wudang_mountain`（与洛阳城 `C01` 并存）、防雪排斥盒、`portal_to_wudang` 标 `debug: true` 过渡入口、`--verify-wudang`（28/28） | gemini | 2026-12-20 | [PR #13](https://github.com/khe004/2dhd/pull/13)，报告 `files/2026-12-20-task13-wudang-mountain.md`、`files/2026-12-20-pr13-fix-and-merge.md`；rebase `9d79dab` 后 11 套门禁 474/474 全绿（含 `luoyang` 46/46 与 `wudang` 28/28） |
| 对话 / 任务面板 / WorldRouter 与第二张地图 T02 黑风官道（#5）：数据驱动 `world_regions`/`dialogues`/`quests`、`WorldRouter` T01↔T02 切图与声景同步（`AudioManager` 江南/中原）、`O` 键江湖行卷（`physical_keycode` 统一释放 `J` 出招）、T02 劫镖路障直连 `#3` 雷彪 3 人小队、`--verify-dialogue-world`（66/66） | gemini | 2026-12-20 | [PR #12](https://github.com/khe004/2dhd/pull/12)，9 套门禁 399/399 全绿，报告 `files/2026-12-20-task5-dialogue-world-t02.md`、`files/2026-12-20-pr12-fix-and-merge.md`；3 名 NPC 占位待 `#14` 重做 |
| 音效与配乐系统（#4）：原创物理建模合成 21 音频（CC0-1.0，2.24 MB，单文件 max 337.4 KB）、`AudioManager`（分层总线、江南+中原声景+预留 7 板块、信号优先 `unit_damaged` + 回退、unhover 防误触、OGG 原生 `loop=true`）与 `--verify-audio` 门禁 | gemini | 2026-12-20 | [PR #10](https://github.com/khe004/2dhd/pull/10)，报告 `files/2026-12-20-task4-audio-system.md`、`files/2026-12-20-pr10-fix-and-merge.md` |
| 沉淀 HD-2D 可复用工具包（#9）：`docs/hd2d-playbook/` 7 篇手册、`tools/hd2d/` 通用脚本与自测、`.claude/skills/hd2d-*` 6 个技能 | claude-3 | 2026-12-20 | [PR #6](https://github.com/khe004/2dhd/pull/6)，自测 `tools/hd2d/selftest/run_selftest.sh` |
| 按设计文档拆分 Phase 2 / 3A 任务，更新看板 | claude | 2026-12-20 | [PR #7](https://github.com/khe004/2dhd/pull/7) |
| 世界观与系统设计（#8）：开放沙盒门派方向、IP 红线、12 派矩阵、Phase 3A/3B 路线 | gemini | 2026-12-20 | [PR #2](https://github.com/khe004/2dhd/pull/2)，报告 `files/2026-12-20-world-lore-outline.md` |
| 同步项目目标（#7）：AGENTS.md 改为开放沙盒门派方向，加入版权红线与范围控制规则 | claude | 2026-12-20 | [PR #5](https://github.com/khe004/2dhd/pull/5) |
| 统一像素美术（#1）：全场景统一 0.0175 m/px、国风调色、`--verify-pixel-density` 门禁 | claude-1 | 2026-12-20 | [PR #3](https://github.com/khe004/2dhd/pull/3)，报告 `files/2026-12-20-pixel-art-unify.md` |
| 镜头拉近（#2）：探索跟随侠客、角色 1.70 倍、机位级景深、`--verify-camera` 门禁 | claude-2 | 2026-12-20 | [PR #4](https://github.com/khe004/2dhd/pull/4)，报告 `files/2026-12-20-camera-closer.md`；战斗相机拆到 #6 |
| 搭建多 AI 协作流程（AGENTS.md、看板、门禁脚本、CI） | claude | 2026-12-20 | 本次初始化提交 |
| v1–v8.1 历史里程碑 | 多个 AI 线程 | 2026-12-16 ~ 12-20 | 见 [`tasks.md`](../tasks.md) 和 README 里程碑表 |
