# 任务 #26：真武大典擂台接战棋

- 擂台不再用对话回合结算。在演武场选「登台比武」会进入真正的棋盘战斗：第一日铁臂散修，第二日双刀散修，第三日黑袍首领，每场单挑。打赢算胜；打输或撤出战斗都算这一场输了，一天只能打一场。打满三场后照旧按“擒凶且至少两胜”落定昌盛或衰落。
- 选「闭观忍让」立场的，对手气血打八折（`stance_hp_scale`），开场会多一句提示。原先“多算一招”的加成随之取消。
- 新增三个遭遇和八个敌方招式，写在 `data/encounter_tables.json`（`wudang_arena_*`、`arena_*`）。数值是首版占位。
- `BattleManager` 现在支持遭遇表里任何带 `units` 的遭遇，不再只认黑风寨；外部系统可以用 `enemy_hp_scale` 调整敌方气血。
- `BattleUnit.setup_bandit` 支持 `sprite_prefix`。三名散修暂时借用黑风寨的精灵（雷彪、刀客、枪哨），正式精灵见看板 #28，交给 Gemini 绘制。Gemini 画好后只需在遭遇数据里填上 `sprite_prefix` 和 `sprite`。
- `main.gd` 新增 `encounter_finished(encounter_id, victory)` 信号和 `request_sect_encounter()`；`SectStoryDirector` 用 `battle_requester` 开战，在 `on_encounter_finished` 里记下胜负。
- 对话回合擂台的代码保留，没有填 `encounter` 的门派仍然可以用。
- 门禁：`--verify-wudang-sect` 增至 84 项，擂台三场都实际进入战斗、确认对手身份与气血、打赢、撤出算负、立场减血；`--verify-sect-panel` 同步更新。
- 已知限制：战斗棋盘目前只有翠湖一张场景，擂台也在翠湖开打。武当专属的擂台棋盘需要另立任务。

截图：`files/2026-12-21-task26-arena-intro.png`（登台前）、`files/2026-12-21-task26-arena-battle.png`（擂台对铁臂散修）
