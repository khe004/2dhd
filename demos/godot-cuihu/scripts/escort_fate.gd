class_name EscortFate
extends RefCounted

## 赵镖头和他的镖车后来怎么样了（看板 #125）。按年历和战果现算，读旧存档不用迁移：
## - waiting：还困在黑风官道。周铁拳养伤那天起算，过了 WARN_DAYS 捎来一回口信
## - packing：刚救下，他在原地修车。主角离开官道，或者过了一夜，他就上路了
## - home：人在洛阳威远镖局，官道上什么都不剩
## - late：LIMIT_DAYS 天还没人去救。车被拆了，他自己走回洛阳；雷彪照样占着路，悬赏照样能做

const ENCOUNTER := "enc_bandit_heifeng_squad"
const QUEST := "q_bounty_heifeng_road"
const NPC := "npc_escort_zhao"
const ROAD := "T02_heifeng_road_proto"
const CITY := "C01_luoyang_city"
const WARN_DAYS := 30
const LIMIT_DAYS := 60 # 山上闭关一回是一个月，先听到口信再过一个月才算没赶上
const FLAG_PACKING := "zhao_packing_day" # 救下他的那天；人一上路就清掉
const FLAG_CLEARED_DAY := "heifeng_cleared_day" # 官道打通的那天。没有这个旗标的旧存档算很久以前
const FLAG_WARNED := "zhao_warned"
const FLAG_MISSED := "zhao_missed"
const FLAG_TOLD_MISSED := "zhao_missed_told"
const BUREAU := {"region_id": CITY, "pos": [-10.1, 4.0, -27.9], "facing_row": 0}
const REPORT_HOME := {"report_zhao": "去洛阳威远镖局，向赵镖头复命领赏"}
const SUMMARY_MISSED := "去晚了一步：镖车被拆了，赵镖头自己走回了洛阳。雷彪还占着黑风官道，这口气得有人替他出。"
const CONDS := ["late", "missed", "waiting"]

var gs: GameStateStore
var dq: DialogueQuestManager
var router: WorldRouter
var waited: Callable # () -> int，出事到今天过了几天


func setup(p_gs: GameStateStore, p_dq: DialogueQuestManager, p_router: WorldRouter, p_waited: Callable) -> void:
	gs = p_gs
	dq = p_dq
	router = p_router
	waited = p_waited


static func day_of(c: Dictionary) -> int:
	return (int(c["year"]) * 4 + int(c["season_index"])) * GameStateStore.DAYS_PER_SEASON + int(c["day"])


func road_open() -> bool:
	return router.is_encounter_cleared(ENCOUNTER) or dq.get_quest_status(QUEST) in [DialogueQuestManager.QuestStatus.READY_TURNIN, DialogueQuestManager.QuestStatus.COMPLETED]


func phase() -> String:
	if road_open():
		return "packing" if router.current_region_id == ROAD and int(gs.get_flag(FLAG_PACKING, -1)) == day_of(gs.world_calendar) else "home"
	return "late" if missed() else "waiting"


## 有没有错过救人。打退雷彪以后也还是错过了
func missed() -> bool:
	return bool(gs.get_flag(FLAG_MISSED, false)) or not road_open() and int(waited.call()) >= LIMIT_DAYS


## 官道通了多少天
func days_open() -> int:
	return day_of(gs.world_calendar) - int(gs.get_flag(FLAG_CLEARED_DAY, -9999)) if road_open() else 0


func key() -> String:
	return "%s/%s/%s" % [phase(), missed(), int(waited.call()) >= WARN_DAYS]


func spot() -> Dictionary:
	return {} if phase() in ["waiting", "packing"] else BUREAU


func on_victory() -> void:
	# 走到这里官道已经算打通了，missed() 只认旗标；刚好这一战前到期、旗标还没来得及记的在这里补上
	if int(waited.call()) >= LIMIT_DAYS:
		gs.set_flag(FLAG_MISSED, true, false)
	gs.set_flag(FLAG_CLEARED_DAY, day_of(gs.world_calendar))
	if not missed():
		gs.set_flag(FLAG_PACKING, day_of(gs.world_calendar))


## 记下错过没错过、换任务上的字、收拾官道。NPC 站哪儿由 NewbieVillage 统一重摆
func sync() -> void:
	var now := phase()
	if now == "late" and not bool(gs.get_flag(FLAG_MISSED, false)):
		gs.set_flag(FLAG_MISSED, true, false)
	elif now == "home" and gs.has_flag(FLAG_PACKING):
		gs.global_flags.erase(FLAG_PACKING)
	dq.set_quest_text(QUEST, SUMMARY_MISSED if missed() else "", REPORT_HOME if now in ["home", "late"] else {})
	dress_region()


## 官道上的车、洛阳街上的话，按眼下的下落摆好
func dress_region() -> void:
	var now := phase()
	var region: Node = router.active_region_script_ref
	if region is RegionHeifengRoad:
		(region as RegionHeifengRoad).set_wagon("wreck" if now in ["waiting", "packing"] else ("remains" if missed() else "gone"))
	elif region is RegionLuoyangCity:
		(region as RegionLuoyangCity).points.road_open = road_open()


## 捎口信。切图、读档时不说，等画面都停当了再排队说，免得被别的提示盖掉
func announce() -> void:
	var now := phase()
	if now == "late" and not bool(gs.get_flag(FLAG_TOLD_MISSED, false)):
		gs.set_flag(FLAG_TOLD_MISSED, true, false)
		dq.queue_toast("官道上传来消息：镖车没保住，赵镖头自己走回了洛阳。雷彪还占着路。")
	elif now == "waiting" and int(waited.call()) >= WARN_DAYS and not bool(gs.get_flag(FLAG_WARNED, false)):
		gs.set_flag(FLAG_WARNED, true, false)
		dq.queue_toast("有人捎来口信：赵镖头还困在黑风官道，再不去怕是赶不上了。")


## 赵镖头回了洛阳以后说什么；还在官道上时返回空，照 dialogues.json 走
func dialogue() -> String:
	if not phase() in ["home", "late"]:
		return ""
	var id := "dlg_zhao_late" if missed() else "dlg_zhao_home"
	if dq.get_quest_status(QUEST) == DialogueQuestManager.QuestStatus.COMPLETED:
		return id + "_done"
	return id + "_turnin" if phase() == "home" else id # 路通了就能领赏，旧档里没接过悬赏也一样


## 演出条件 "escort:late" 等
func check_cond(rest: String) -> bool:
	return missed() if rest == "missed" else phase() == rest


func check_cond_syntax(rest: String) -> String:
	return "" if rest in CONDS else "镖车没有这种下落 %s" % rest
