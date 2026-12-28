class_name NewbieVillage
extends Node

## 翠湖新手村（任务 #38，开场剧情 #102）：下船登记、背药箱、挨一跤、学吐纳、学剑、桥头再碰上那个黑衣人。
## 进度全在任务 q_newbie_village 里（data/quests.json），演出在 data/cutscenes.json 的 cv_*，这里把两边接起来：
## - 每一步谁站在哪、天色、镖车和小船在不在，都从进度算出来（_sync_world），读档不用另存
## - 任务没接取 = 不在教学中：旧存档、门禁截图、--luoyang 直达都走这条
## - 平时说的话在 data/dialogues.json 的 dlg_newbie_*、dlg_luobo_*，遭遇在 data/encounter_tables.json 的 cuihu_*

const TEACHERS := {"qi_channel": "npc_sect_envoy", "basic_thrust": "npc_master_zhou"} # 招式 -> 谁教，武学页要用
const QUEST_ID := "q_newbie_village"
const BOUNTY_ID := "q_bounty_heifeng_road"
const REGION_ID := "T01_watertown_proto"
const PROVIDER := "newbie_village"
const OPENING := "cv_landing"
const ENC_DUMMY := "cuihu_lesson_dummy"
const ENC_SCOUT := "cuihu_scout"
const NPC_ENVOY := "npc_sect_envoy"
const NPC_ZHOU := "npc_master_zhou"
const NPC_ZHOU_LUOYANG := "npc_zhou"
const NPC_PUPIL := "npc_ly_wuguan_pupil"
const NPC_ZHAO := "npc_escort_zhao"
const NPC_SCOUT := "npc_heifeng_scout"
const NPC_LUOBO := "npc_luobo"
const DOCK := Vector3(25.3, 0.74, 10.9) # 下船的地方，跳板口
const FLAG_ZHOU_BACK := "zhou_back_in_luoyang" # 周铁拳伤好回了洛阳武馆
const FLAG_DONE_DAY := "newbie_done_day"
const LEG_HEALS_DAYS := 10 # 没去救镖车，他养这么些天也自己回去了
const ZHOU_LEAVES_DAYS := 30 # 主角一直没去洛阳，他也不会在茶楼坐一辈子
const FOLK_LATER_DAYS := 20 # 官道通了这么久，村里人就不当新鲜事说了
const SHICHEN_LANDING := 7 # 未时
const SHICHEN_DUSK := 9 # 酉时
const SHICHEN_MORNING := 4 # 辰时

const STEPS := ["land", "carry_crates", "learn_breath", "learn_sword", "hit_dummy", "stop_scout", "question_scout"]
## 每一步该找谁：头顶 ！ 只给这一个人
const GUIDE_BY_STEP := {
	"land": NPC_LUOBO,
	"carry_crates": NPC_ZHAO,
	"learn_breath": NPC_ENVOY,
	"learn_sword": NPC_ZHOU,
	"stop_scout": NPC_SCOUT,
	"question_scout": NPC_SCOUT,
}
const DIALOGUES := {
	NPC_ENVOY: {
		"carry_crates": "dlg_newbie_envoy_seasick",
		"learn_sword": "dlg_newbie_envoy_to_zhou",
		"hit_dummy": "dlg_newbie_envoy_practice",
		"": "dlg_newbie_envoy_scout",
	},
	NPC_ZHOU: {
		"carry_crates": "dlg_newbie_zhou_yard",
		"learn_breath": "dlg_newbie_zhou_early",
		"hit_dummy": "dlg_newbie_zhou_dummy",
		"": "dlg_newbie_zhou_scout",
	},
	NPC_ZHAO: {"": "dlg_newbie_zhao_yard"},
	NPC_LUOBO: {
		"carry_crates": "dlg_newbie_luobo_carry",
		"learn_breath": "dlg_newbie_luobo_dusk",
		"": "dlg_newbie_luobo_morning",
	},
}
## 剧情里临时换的站位；没写的人在 dialogues.json 里的老地方
const YARD_ZHOU := {"pos": [-17.2, 0.67, 1.7], "facing_row": 2, "require_upper": false}
const YARD_ZHAO := {"region_id": REGION_ID, "pos": [-11.0, 0.67, 1.7], "facing_row": 1}
const BRIDGE_ZHOU := {"pos": [-6.4, 0.67, 2.7], "facing_row": 1, "require_upper": false} # 桥头打架他跟来看着
const SPOTS := {
	"stop_scout": {NPC_ZHOU: BRIDGE_ZHOU},
	"question_scout": {NPC_ZHOU: BRIDGE_ZHOU},
	"land": {NPC_ZHAO: YARD_ZHAO, NPC_ZHOU: YARD_ZHOU, NPC_ENVOY: {"hidden": true}},
	"carry_crates": {NPC_ZHAO: YARD_ZHAO, NPC_ZHOU: YARD_ZHOU, NPC_ENVOY: {"pos": [22.6, 0.67, 2.3], "facing_row": 0}},
	"learn_breath": {NPC_ZHAO: YARD_ZHAO, NPC_ZHOU: YARD_ZHOU, NPC_ENVOY: {"pos": [-7.7, 0.8, -6.1], "facing_row": 1}},
}
const BLOCKED := {
	"land": "先把名字登了，船家还等着。",
	"carry_crates": "药箱还背在身上，先送到车马场。",
	"learn_breath": "天要黑了，夜里的官道走不得。先去听水石。",
	"learn_sword": "空着手去追，追上了也是白送。先上茶楼找周铁拳。",
	"hit_dummy": "剑还没练熟。先把院里那根木桩打倒。",
	"stop_scout": "石拱桥头有人拦路，先把他打发了。",
	"question_scout": "桥头那个黑衣人还没交代清楚。",
}

var dq: DialogueQuestManager
var player: PlayerController
var world_router: WorldRouter
var martial: MartialMeridianSystem
var game_state: GameStateStore
var battle_requester: Callable # (encounter_id: String) -> bool
var escort := EscortFate.new() # 赵镖头和镖车的下落
var _zhao_spot: Dictionary = {}
var is_busy: Callable # 战斗中、切场中返回 true
var cutscene: CutscenePlayer

var _synced: String = "?"
var _zhou_at_bridge := false # 刚打完，他还在桥头；离开翠湖再回来（或读档）他就回茶楼了


func setup(p_dq: DialogueQuestManager, p_player: PlayerController, p_router: WorldRouter, p_martial: MartialMeridianSystem,
		p_gs: GameStateStore, p_battle_requester: Callable, p_is_busy: Callable) -> void:
	dq = p_dq
	player = p_player
	world_router = p_router
	martial = p_martial
	game_state = p_gs
	battle_requester = p_battle_requester
	is_busy = p_is_busy
	escort.setup(game_state, dq, world_router, _days_since_trouble)
	dq.register_route_provider(PROVIDER, _dialogue_for)
	dq.register_indicator_provider(PROVIDER, _indicator_for)
	dq.register_presence_provider(PROVIDER, _is_npc_present)
	dq.register_action_handler("newbie:", _on_action)
	world_router.portal_guard = _portal_block_message
	world_router.region_changed.connect(_on_region_changed)
	dq.respawn_npcs() # 谁在场要问过这里才算


func is_active() -> bool:
	return dq.get_quest_status(QUEST_ID) == DialogueQuestManager.QuestStatus.ACTIVE


func current_step() -> String:
	return dq.get_active_step_id(QUEST_ID)


func _bounty_done() -> bool:
	return dq.get_quest_status(BOUNTY_ID) == DialogueQuestManager.QuestStatus.COMPLETED


## 新的一局：人在跳板口，船刚靠岸
## 读完档：上一局临时的站位不带过来
func on_save_loaded() -> void:
	_zhou_at_bridge = false
	sync_world()


func start_new_game() -> void:
	if not dq.accept_quest(QUEST_ID, false):
		return
	_zhou_at_bridge = false
	_set_clock(SHICHEN_LANDING)
	player.set_pose(DOCK, 3, 0)
	sync_world()
	cutscene.play(OPENING)


## 跳过新手村（--luoyang 直达）：该会的基本功还是会
func grant_basics() -> void:
	_learn_breath()
	_learn_sword()


## 演出条件 "newbie:<步骤>"
func check_cond(rest: String) -> bool:
	return current_step() == rest


func check_cond_syntax(rest: String) -> String:
	return "" if rest in STEPS else "翠湖没有这一步 %s" % rest


## 院里的木桩按 E：教学中由这里接管，返回 true 表示已处理
func intercept_dummy() -> bool:
	match current_step():
		"":
			return false
		"land", "carry_crates":
			dq.show_toast("背着药箱呢，先送到车马场。")
			return true
		"learn_breath", "learn_sword":
			dq.show_toast("还没学过剑法，对着木桩也不知从何下手。")
			return true
		"hit_dummy":
			battle_requester.call(ENC_DUMMY)
			return true
	return false


func on_encounter_finished(encounter_id: String, victory: bool) -> void:
	if encounter_id == ENC_DUMMY and victory:
		if dq.advance_quest(QUEST_ID, "hit_dummy"):
			dq.show_toast("木桩倒了。石拱桥那头有人在吆喝，像是昨天那个黑衣人。周铁拳也跟过去了。", 5.0)
	elif encounter_id == EscortFate.ENCOUNTER and victory:
		escort.on_victory()
		_place_escort()
	elif encounter_id == ENC_SCOUT and victory:
		dq.advance_quest(QUEST_ID, "stop_scout") # 接着由 after_battle 演 cv_scout_beaten


# ------------------------------------------------------------------ 村里的人和东西跟着进度走

func _process(_delta: float) -> void:
	if dq == null or cutscene == null or cutscene.is_playing or dq.is_dialogue_open or bool(is_busy.call()):
		return
	if _world_key() != _synced:
		sync_world()
	escort.announce()


## 墨幕还合着的时候就摆好，拉开时不会看见车和人突然换样
func _on_region_changed(_region_id: String, _spawn_id: String) -> void:
	_place_escort()


## 只摆镖车和赵镖头，不记旗标：读档读到一半、演出连着切图时也会走到这里，其余的等 sync_world
func _place_escort() -> void:
	escort.dress_region()
	var spot := escort.spot()
	if not is_active() and spot != _zhao_spot:
		_zhao_spot = spot
		dq.set_npc_spot(NPC_ZHAO, spot)
		dq.respawn_npcs()


## 演出刚收场、这一帧还没画出来就重摆，跑掉的人不会在原地闪一下
func on_scene_finished(_scene_id: String) -> void:
	if world_router.current_region_id == REGION_ID and not dq.is_dialogue_open and not bool(is_busy.call()) and _world_key() != _synced:
		sync_world()


func _world_key() -> String:
	return "%s/%s/%s/%s/%s/%s/%s" % [world_router.current_region_id, dq.get_quest_status(QUEST_ID), current_step(), dq.get_quest_status(BOUNTY_ID), _zhou_is_back(), _zhou_should_leave(), escort.key()]


func sync_world() -> void:
	if _done() and not game_state.has_flag(FLAG_DONE_DAY): # 改版前就做完教学的旧档，从今天开始养
		game_state.set_flag(FLAG_DONE_DAY, _today(), false)
	if _zhou_should_leave():
		game_state.set_flag(FLAG_ZHOU_BACK, true)
	if world_router.current_region_id != REGION_ID:
		_zhou_at_bridge = false
	_synced = _world_key()
	var spots: Dictionary = {NPC_ZHOU: BRIDGE_ZHOU} if _zhou_at_bridge and _done() else SPOTS.get(current_step(), {})
	for id: String in [NPC_ZHAO, NPC_ZHOU, NPC_ENVOY]:
		dq.set_npc_spot(id, spots.get(id, escort.spot() if id == NPC_ZHAO and not is_active() else {}))
	_zhao_spot = escort.spot() if not is_active() else {}
	escort.sync()
	dq.respawn_npcs()
	_sync_props()
	world_router.refresh_atmosphere()
	if cutscene != null:
		cutscene.refresh_cast()


## 镖车赵镖头半夜赶走了；路通之后泊在渡口的小船也开走
func _sync_props() -> void:
	var step := current_step()
	player.carrying = step == "carry_crates"
	var land := world_router.main_root.get("village_land") as VillageLand
	if land != null:
		land.set_cart(dq.get_quest_status(QUEST_ID) == DialogueQuestManager.QuestStatus.NOT_STARTED and dq.get_quest_status(BOUNTY_ID) == DialogueQuestManager.QuestStatus.NOT_STARTED or step in ["land", "carry_crates", "learn_breath"])
		land.set_boats_waiting(not _bounty_done())


func _done() -> bool:
	return dq.get_quest_status(QUEST_ID) == DialogueQuestManager.QuestStatus.COMPLETED


## 周铁拳不能同时在两处：救下镖车之后（或者养够了日子），主角头一回进洛阳时他已经回武馆了
func _zhou_should_leave() -> bool:
	if not _done() or bool(game_state.get_flag(FLAG_ZHOU_BACK, false)):
		return false
	var days := _today() - int(game_state.get_flag(FLAG_DONE_DAY, _today()))
	if not world_router.current_region_id.begins_with("C01"):
		return days >= ZHOU_LEAVES_DAYS
	return _bounty_done() or days >= LEG_HEALS_DAYS


## 没做过教学的旧档、--luoyang 直达：进过洛阳就算他已经回去了，不另记旗标（新开一局逛一趟城不算有进度）
func _zhou_is_back() -> bool:
	if dq.get_quest_status(QUEST_ID) == DialogueQuestManager.QuestStatus.NOT_STARTED:
		return world_router.visited_regions.keys().any(func(r: Variant) -> bool: return str(r).begins_with("C01"))
	return bool(game_state.get_flag(FLAG_ZHOU_BACK, false))


func _today() -> int:
	return EscortFate.day_of(game_state.world_calendar)


## 镖车出事多久了：从教学做完那天算；没做过教学的从开局那天算
func _days_since_trouble() -> int:
	if is_active():
		return 0
	return _today() - int(game_state.get_flag(FLAG_DONE_DAY, _today() if _done() else EscortFate.day_of({"year": 1, "season_index": 1, "day": 1})))


## 教学那两天翠湖的天色由剧情定：学吐纳是黄昏
func region_atmosphere(region_id: String) -> Dictionary:
	if region_id != REGION_ID or not is_active():
		return {}
	return {"season": SectStoryDirector.SEASON_IDS[GameStateStore.season_of(game_state.world_calendar)], "night": current_step() == "learn_breath"}


## 把时辰拨到 to；已经过了就算第二天
func _set_clock(to: int) -> void:
	game_state.advance_shichen(posmod(to - int(game_state.world_calendar["shichen_index"]), 12))


# ------------------------------------------------------------------ 接到对话系统上的回调

func _dialogue_for(npc_id: String) -> String:
	if is_active():
		var table: Dictionary = DIALOGUES.get(npc_id, {})
		return str(table.get(current_step(), table.get("", "")))
	if npc_id == NPC_LUOBO:
		return "dlg_luobo_%s%s" % ["sail" if world_router.wudang_road_shown() else "wait", "_open" if _bounty_done() else ""]
	match npc_id:
		NPC_ZHAO:
			return escort.dialogue()
		NPC_ZHOU:
			if dq.get_quest_status(BOUNTY_ID) == DialogueQuestManager.QuestStatus.READY_TURNIN and escort.phase() == "home":
				return "dlg_zhou_turnin_home"
			if escort.phase() == "late": # 没做过教学的旧档，他还坐在茶楼
				return "dlg_zhou_late"
		NPC_ZHOU_LUOYANG:
			if escort.phase() == "late":
				return "dlg_ly_zhou_late"
		"npc_cv_liusao", "npc_cv_qin":
			if escort.days_open() >= FOLK_LATER_DAYS:
				return "dlg_%s_later" % npc_id.trim_prefix("npc_")
		"npc_cv_cook":
			if escort.road_open() and _zhou_is_back() and (escort.missed() or escort.days_open() >= FOLK_LATER_DAYS):
				return "dlg_cv_cook_later"
	return ""


func _indicator_for(npc_id: String) -> String:
	if not is_active():
		return ""
	return "！" if str(GUIDE_BY_STEP.get(current_step(), "")) == npc_id else DialogueQuestManager.INDICATOR_HIDDEN


func _is_npc_present(npc_id: String) -> bool:
	match npc_id:
		NPC_SCOUT:
			return current_step() in ["stop_scout", "question_scout"]
		NPC_ZHOU:
			return not _zhou_is_back()
		NPC_ZHOU_LUOYANG:
			return _zhou_is_back()
		NPC_PUPIL:
			return not _is_npc_present(NPC_ZHOU_LUOYANG)
	return true


func _portal_block_message(_portal: Dictionary) -> String:
	if not is_active() or world_router.current_region_id != REGION_ID:
		return ""
	return str(BLOCKED[current_step()])


func _on_action(action: String) -> void:
	var what := action.trim_prefix("newbie:")
	if what.begins_with("origin="):
		if current_step() == "land":
			game_state.apply_origin(what.trim_prefix("origin="), game_state.character_name, game_state.gender)
		return
	match what:
		"landed":
			if dq.advance_quest(QUEST_ID, "land"):
				game_state.mark_quest_progressed(QUEST_ID) # 名册上落了笔，出身就定了
				player.carrying = true
		"put_down":
			player.carrying = false
		"delivered":
			if dq.advance_quest(QUEST_ID, "carry_crates"):
				_set_clock(SHICHEN_DUSK)
				world_router.refresh_atmosphere()
		"learn_breath":
			if current_step() == "learn_breath":
				_learn_breath()
				dq.advance_quest(QUEST_ID, "learn_breath")
				_set_clock(SHICHEN_MORNING)
				_sync_props()
				world_router.refresh_atmosphere()
		"learn_sword":
			if current_step() == "learn_sword":
				_learn_sword()
				dq.advance_quest(QUEST_ID, "learn_sword")
		"finish":
			_finish()
		"finish_and_accept":
			_finish()
			dq.accept_quest(BOUNTY_ID, false) # 不弹接取提示，留着学艺奖励那条
		"sail_wudang":
			for pd: Dictionary in world_router.active_portals:
				if str(pd["portal_id"]) == "portal_to_wudang":
					world_router.interact_portal(pd)


func _finish() -> void:
	if current_step() == "question_scout":
		game_state.set_flag(FLAG_DONE_DAY, _today())
		_zhou_at_bridge = true
		dq.complete_quest(QUEST_ID)


func _learn_breath() -> void:
	martial.learn_internal_art("art_tuna_basic")
	martial.learn_skill("qi_channel")


func _learn_sword() -> void:
	martial.learn_skill("basic_thrust")
	game_state.receive_practice_sword()
