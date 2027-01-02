class_name JianghuLessons
extends Node

## 江湖武学从哪儿学：周铁拳、裴先生、铁臂散修、书院旧稿、赵镖头。好武功不卖，打赢主人才教，越好的越难打。
## 台词在 dialogues.json，跑腿的事在 quests.json；这里只管该说哪一段、跑到哪一步、最后学到什么。
## 进度全在任务状态和旗标里，存档格式不用改

const PROVIDER := "jianghu"
const QUEST_ZHOU := "q_jh_zhou"
const QUEST_ZHAO := "q_jh_zhao"
const FLAG_JAR_LIE := "jianghu_jar_lie" # 替罗伯瞒了那半坛药酒
const FLAG_SPAR_WON := "jianghu_spar_tiebi_first_win"
const FLAG_ZHAO_WON := "jianghu_spar_zhao_first_win"
const FLAG_ARENA_WON := "wudang_arena_tiebi_first_win"
const CONDS := ["zhou_offer", "zhao_offer", "errand_zhou", "errand_zhao", "zhao_open", "light_left", "full_left"] # 另有 new:<武功>，还没学会
## 打完接着说哪一段：[找谁, 赢了, 输了]
const DUELS := {
	"jianghu_spar_zhou": ["npc_zhou", "dlg_jh_zhou_light_win", "dlg_jh_zhou_light_lose"],
	"jianghu_spar_zhou_full": ["npc_zhou", "dlg_jh_zhou_full_win", "dlg_jh_zhou_full_lose"],
	"jianghu_spar_zhao": ["npc_escort_zhao", "dlg_jh_zhao_win", "dlg_jh_zhao_lose"],
}
## 任务走到哪一步，找谁，说哪一段
const STEPS := {
	QUEST_ZHOU: {
		"ask_scholar": ["npc_luoyang_scholar", "dlg_jh_scholar_notice"],
		"bring_notice": ["npc_zhou", "dlg_jh_zhou_notice"],
		"ask_jar": ["npc_luobo", "dlg_jh_luobo_jar"],
		"report": ["npc_zhou", "dlg_jh_zhou_done"],
	},
	QUEST_ZHAO: {
		"give_wine": ["npc_zhou", "dlg_jh_zhou_wine"],
		"ask_debt": ["npc_luoyang_innkeeper", "dlg_jh_inn_debt"],
		"report": ["npc_escort_zhao", "dlg_jh_zhao_done"],
	},
}

var dq: DialogueQuestManager
var ms: MartialMeridianSystem
var gs: GameStateStore
var transition_busy: Callable = Callable() # 进出战斗的墨幕还没拉完
var _after: Array = [] # 墨幕拉完要说的：[找谁, 哪一段]


func setup(p_dq: DialogueQuestManager, p_ms: MartialMeridianSystem, p_gs: GameStateStore) -> void:
	dq = p_dq
	ms = p_ms
	gs = p_gs
	dq.register_route_provider(PROVIDER, dialogue_for)
	dq.register_indicator_provider(PROVIDER, _indicator_for)
	dq.register_action_handler(PROVIDER + ":", _on_action)


func dialogue_for(npc_id: String) -> String:
	match npc_id:
		"npc_ly_pei":
			return "dlg_ly_pei_again" if ms.is_learned("xiewan_hand") else ""
		"npc_ly_tiebi":
			if ms.is_learned("tiebi_kao"):
				return "dlg_ly_tiebi_again"
			if gs.get_flag(FLAG_SPAR_WON, false):
				return "dlg_ly_tiebi_teach"
			return "dlg_ly_tiebi_met" if gs.get_flag(FLAG_ARENA_WON, false) else ""
		"npc_escort_zhao": # 赢了没听他把话说完，书还在他那儿
			if gs.get_flag(FLAG_ZHAO_WON, false) and not ms.is_learned("art_houtu"):
				return "dlg_jh_zhao_book"
	var step := _step_with(npc_id)
	if step.is_empty():
		return ""
	if step[1] == "dlg_jh_zhou_done":
		return "dlg_jh_zhou_done_lie" if gs.get_flag(FLAG_JAR_LIE, false) else "dlg_jh_zhou_done_truth"
	return step[1]


## 哪件事正等着找这个人：[找谁, 说哪一段]，没有就是空的
func _step_with(npc_id: String) -> Array:
	for qid: String in STEPS:
		var step: Array = STEPS[qid].get(dq.get_active_step_id(qid), [])
		if not step.is_empty() and step[0] == npc_id:
			return step
	return []


func _indicator_for(npc_id: String) -> String:
	return "" if _step_with(npc_id).is_empty() else "？"


func check_cond(rest: String) -> bool:
	var fresh := DialogueQuestManager.QuestStatus.NOT_STARTED
	if rest.begins_with("new:"):
		return not ms.is_learned(rest.substr(4))
	match rest:
		"errand_zhou":
			return _errand_done(QUEST_ZHOU)
		"errand_zhao":
			return _errand_done(QUEST_ZHAO)
		"zhao_open":
			return check_cond("zhao_offer") or _errand_done(QUEST_ZHAO) and not ms.is_learned("art_houtu")
		"light_left":
			return not (ms.is_learned("dragon_pierce") and ms.is_learned("snow_qinggong"))
		"full_left":
			return not (ms.is_learned("kaibei_hand") and ms.is_learned("sword_array_ult"))
		"zhou_offer":
			return dq.get_quest_status(QUEST_ZHOU) == fresh
		"zhao_offer": # 要捎酒给周铁拳，他得已经在洛阳
			return dq.get_quest_status(QUEST_ZHAO) == fresh and dq._is_npc_present(dq.npcs_by_id["npc_zhou"])
	return false


func _errand_done(qid: String) -> bool:
	return dq.get_quest_status(qid) == DialogueQuestManager.QuestStatus.COMPLETED


func check_cond_syntax(rest: String) -> String:
	if rest.begins_with("new:"):
		return "" if ms.skills_by_id.has(rest.substr(4)) or ms.internal_arts_by_id.has(rest.substr(4)) else "没有这门武功 " + rest
	return "" if rest in CONDS else "没有这种江湖条件 " + rest


func _on_action(action: String) -> void:
	var part := action.split(":")
	match part[1]:
		"step":
			dq.advance_quest(part[2], part[3])
		"jar_lie", "jar_truth":
			gs.set_flag(FLAG_JAR_LIE, part[1] == "jar_lie")
			dq.advance_quest(QUEST_ZHOU, "ask_jar")
		"finish":
			_finish(part[2])


func _finish(qid: String) -> void:
	if dq.complete_quest(qid, false):
		dq.show_toast("武学点 +%d" % int(dq.quests_by_id[qid]["rewards"]["martial_points"]))


## 切磋完回到场景里接着说话。等墨幕拉完再开口，马上点「再来」才不会撞上没结束的转场
func on_encounter_finished(encounter_id: String, victory: bool) -> void:
	if not DUELS.has(encounter_id):
		return
	var d: Array = DUELS[encounter_id]
	_after = [d[0], d[1 if victory else 2]]
	if transition_busy.is_valid() and bool(transition_busy.call()):
		dq.player.controls_locked = true
	else:
		on_curtain_finished.call_deferred()


## 读档、开新局：上一局没说完的话不带过去
func forget() -> void:
	_after = []


func on_curtain_finished() -> void:
	if _after.is_empty():
		return
	var said := _after
	_after = []
	if not dq.open_dialogue(said[0], said[1]):
		dq.player.controls_locked = false
