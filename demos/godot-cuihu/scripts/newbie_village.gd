class_name NewbieVillage
extends Node

## 翠湖新手村（任务 #38）：新的一局从零学起，学会吐纳和剑法、打过木桩和探子才放行出村。
## 进度全在任务 q_newbie_village 里（data/quests.json），这里只负责把剧情、教学和战斗接起来：
## - 任务没接取 = 不在教学中：旧存档、门禁截图、--luoyang 直达都走这条，翠湖和以前一样
## - 对话文本在 data/dialogues.json 的 dlg_newbie_*，遭遇在 data/encounter_tables.json 的 cuihu_*

const TEACHERS := {"qi_channel": "npc_sect_envoy", "basic_thrust": "npc_master_zhou"} # 招式 -> 谁教，武学页要用
const QUEST_ID := "q_newbie_village"
const BOUNTY_ID := "q_bounty_heifeng_road"
const REGION_ID := "T01_watertown_proto"
const PROVIDER := "newbie_village"
const ENC_DUMMY := "cuihu_lesson_dummy"
const ENC_SCOUT := "cuihu_scout"
const NPC_ENVOY := "npc_sect_envoy"
const NPC_ZHOU := "npc_master_zhou"
const NPC_SCOUT := "npc_heifeng_scout"
const SCOUT_TALK_RADIUS := 1.9 # 走近自动搭话
const SCOUT_REARM_RADIUS := 2.8 # 退开这么远后再走近才会重新搭话
const SCOUT_EXIT_DISTANCE := 4.0
const SCOUT_EXIT_SEC := 1.8

## 每一步该找谁：头顶 ！ 只给这一个人
const GUIDE_BY_STEP := {
	"learn_breath": NPC_ENVOY,
	"learn_sword": NPC_ZHOU,
	"report_zhou": NPC_ZHOU,
	"stop_scout": NPC_SCOUT,
	"question_scout": NPC_SCOUT,
}
const DIALOGUES := {
	NPC_ENVOY: {
		"learn_breath": "dlg_newbie_breath",
		"learn_sword": "dlg_newbie_envoy_to_zhou",
		"stop_scout": "dlg_newbie_envoy_scout",
		"question_scout": "dlg_newbie_envoy_scout",
		"": "dlg_newbie_envoy_practice",
	},
	NPC_ZHOU: {
		"learn_breath": "dlg_newbie_zhou_early",
		"learn_sword": "dlg_newbie_zhou_teach",
		"hit_dummy": "dlg_newbie_zhou_dummy",
		"report_zhou": "dlg_newbie_zhou_report",
		"": "dlg_newbie_zhou_scout",
	},
	NPC_SCOUT: {
		"stop_scout": "dlg_newbie_scout_meet",
		"question_scout": "dlg_newbie_scout_beaten",
	},
}

var dq: DialogueQuestManager
var player: PlayerController
var world_router: WorldRouter
var martial: MartialMeridianSystem
var game_state: GameStateStore
var battle_requester: Callable # (encounter_id: String) -> bool
var is_busy: Callable # 战斗中、切场中返回 true

var _scout_armed: bool = true


func setup(p_dq: DialogueQuestManager, p_player: PlayerController, p_router: WorldRouter, p_martial: MartialMeridianSystem,
		p_gs: GameStateStore, p_battle_requester: Callable, p_is_busy: Callable) -> void:
	dq = p_dq
	player = p_player
	world_router = p_router
	martial = p_martial
	game_state = p_gs
	battle_requester = p_battle_requester
	is_busy = p_is_busy
	dq.register_route_provider(PROVIDER, _dialogue_for)
	dq.register_indicator_provider(PROVIDER, _indicator_for)
	dq.register_presence_provider(PROVIDER, _is_npc_present)
	dq.register_action_handler("newbie:", _on_action)
	dq.dialogue_closed.connect(_on_dialogue_closed)
	world_router.portal_guard = _portal_block_message


func is_active() -> bool:
	return dq.get_quest_status(QUEST_ID) == DialogueQuestManager.QuestStatus.ACTIVE


func current_step() -> String:
	return dq.get_active_step_id(QUEST_ID)


## 新的一局：接下引导任务，清风使先开口
func start_new_game() -> void:
	if not dq.accept_quest(QUEST_ID, false):
		return
	dq.open_dialogue(NPC_ENVOY, "dlg_newbie_opening")


## 跳过新手村（--luoyang 直达）：该会的基本功还是会
func grant_basics() -> void:
	_learn_breath()
	_learn_sword()


## 院里的木桩按 E：教学中由这里接管，返回 true 表示已处理
func intercept_dummy() -> bool:
	match current_step():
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
			dq.show_toast("木桩倒了。回茶楼找周铁拳。")
	elif encounter_id == ENC_SCOUT:
		_scout_armed = false # 还站在他跟前，退开再来才重新搭话
		if victory and dq.advance_quest(QUEST_ID, "stop_scout"):
			dq.open_dialogue_for_npc(NPC_SCOUT)
		elif not victory:
			dq.show_toast("你退到桥边缓过气来。探子还没走，歇好了再上。")


func _process(_delta: float) -> void:
	if dq == null or not is_active() or world_router.current_region_id != REGION_ID:
		return
	if dq.is_dialogue_open or player.controls_locked or bool(is_busy.call()):
		return
	# 读档、推进都会改变探子该不该在场
	if _is_npc_present(NPC_SCOUT) != dq.is_npc_spawned(NPC_SCOUT):
		dq.respawn_npcs()
	if not _is_npc_present(NPC_SCOUT):
		return
	var d := _distance_to_scout()
	if d > SCOUT_REARM_RADIUS:
		_scout_armed = true
	elif d <= SCOUT_TALK_RADIUS and _scout_armed:
		_scout_armed = false
		dq.open_dialogue_for_npc(NPC_SCOUT)


func _distance_to_scout() -> float:
	var p: Array = (dq.npcs_by_id[NPC_SCOUT] as Dictionary)["pos"]
	return Vector2(player.position.x - float(p[0]), player.position.z - float(p[2])).length()


# ------------------------------------------------------------------ 接到对话系统上的回调

func _dialogue_for(npc_id: String) -> String:
	if not is_active():
		return ""
	var table: Dictionary = DIALOGUES.get(npc_id, {})
	return str(table.get(current_step(), table.get("", "")))


func _indicator_for(npc_id: String) -> String:
	if not is_active():
		return ""
	return "！" if str(GUIDE_BY_STEP.get(current_step(), "")) == npc_id else DialogueQuestManager.INDICATOR_HIDDEN


func _is_npc_present(npc_id: String) -> bool:
	return npc_id == NPC_SCOUT and current_step() in ["stop_scout", "question_scout"]


func _portal_block_message(_portal: Dictionary) -> String:
	if not is_active() or world_router.current_region_id != REGION_ID:
		return ""
	if current_step() in ["stop_scout", "question_scout"]:
		return "先把桥头那个黑衣人问清楚，再上路不迟。"
	return "路上不太平。先跟清风使和周铁拳学些本事，再出村。"


func _on_action(action: String) -> void:
	match action.trim_prefix("newbie:"):
		"learn_breath":
			if current_step() == "learn_breath":
				_learn_breath()
				dq.advance_quest(QUEST_ID, "learn_breath")
				dq.show_toast("学会心法「基础吐纳诀」，招式「运功聚气」")
		"learn_sword":
			if current_step() == "learn_sword":
				_learn_sword()
				dq.advance_quest(QUEST_ID, "learn_sword")
				dq.show_toast("学会招式「基础剑法」，得到练功木剑")
		"hear_noise":
			if dq.advance_quest(QUEST_ID, "report_zhou"):
				_scout_armed = true
		"fight_scout":
			if current_step() == "stop_scout":
				battle_requester.call(ENC_SCOUT)
		"finish":
			_finish()
		"finish_and_accept":
			_finish()
			dq.accept_quest(BOUNTY_ID, false) # 不弹接取提示，留着学艺奖励那条


func _finish() -> void:
	if current_step() == "question_scout":
		dq.complete_quest(QUEST_ID)


func _learn_breath() -> void:
	martial.learn_internal_art("art_tuna_basic")
	martial.learn_skill("qi_channel")


func _learn_sword() -> void:
	martial.learn_skill("basic_thrust")
	game_state.receive_practice_sword()


## 问完话，探子往西边官道跑，跑远后移除
func _on_dialogue_closed(npc_id: String) -> void:
	if npc_id != NPC_SCOUT or is_active():
		return
	var node := dq.release_npc_node(NPC_SCOUT)
	if node == null:
		return
	var mat := (node.get_node("NPCSprite") as MeshInstance3D).material_override as ShaderMaterial
	SpriteBreath.set_amount(mat, 0.0)
	var tw := node.create_tween().set_parallel(true)
	tw.tween_property(node, "position:x", node.position.x - SCOUT_EXIT_DISTANCE, SCOUT_EXIT_SEC)
	tw.tween_method(func(t: float) -> void:
		mat.set_shader_parameter("frame_coords", Vector2(float(int(t * 8.0) % 4), 1.0)), 0.0, SCOUT_EXIT_SEC, SCOUT_EXIT_SEC)
	tw.chain().tween_callback(node.queue_free)
