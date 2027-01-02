class_name SectStoryDirector
extends Node

## 门派内容驱动（任务 #15）：读 data/sect_content.json，把 SectManager 的门派规则落成可玩的内容。
## - 师姐（senior）：拜师暗考的收尾和试剑；上山路上的暗考是演出，写在 cutscenes.json，过关后告诉这里
## - 掌门：拜师入门、晋升、叛出师门、出师大考（三问 + 和掌门过招）
## - 执法弟子：派发今日差事、门派大事登册、叛徒追杀与赎罪
## - 丹房道童：大典期间的线索、昌盛后的丹方福利
## - 门派大事：登册 → 次日开场（选打法）→ 一个上午连打三场 → 当堂对质 → 昌盛或衰落。群像和对白走演出
## - 设施（丹房 / 演武场 / 静室）：日常小抉择、擂台、静坐过日
## 不写死任何一个门派：门派 id、NPC、设施、文本、题目都来自数据。对话通过 DialogueQuestManager 的扩展点
## 动态生成，每页同样受 45 字校验。剧情进度通过 GameState 存档挂载点写进存档（任务 #23）。

signal story_event(sect_id: String, event_id: String, data: Dictionary)
## 主界面左上角「眼下该做什么」那一行（任务 #58）；不在门派地界时是空串
signal day_guide_changed(text: String)
## 剧情进度变了，NPC 已经换好位置；地图上的站台演员跟着换
signal world_moved()

const SEASON_IDS := ["SPRING", "SUMMER", "AUTUMN", "WINTER"]
const CONTENT_PATH := "res://data/sect_content.json"
const SUPPORTED_SCHEMA := 1
const PROVIDER := "sect_story"
const ACTION_PREFIX := "sect:"
const SAVE_KEY_SECT := "sect"
const SAVE_KEY_STORY := "sect_story"
const MAX_PAGE := 45
const RUNTIME_KEEP := 12
## 剧情存档里日子的写法：2 按旬过（任务 #101），3 起按月过（任务 #109）
const STORY_CLOCK := 3
const DAILY_SHICHEN := 2 # 做完一件差事过去几个时辰（不会跨到第二天）
const KNOWLEDGE_TOP := 10
const READ := "@read" # 静室里不闭关，读一个月的经
const MORNING_SHICHEN := 4 # 静坐一日醒来是辰时
const PRACTICE_FLAG := "wudang_practice_direct" # 自己去找师姐陪练，不是清早被叫起来的，过场少几句话

const ARC_NONE := 0
const ARC_PREP := 1 # 登了册，等第二天开场
const ARC_ARENA := 2
const ARC_DONE := 3
const ARC_VERDICT := 4 # 擂台打完，等当堂对质
const ARC_DAYS: Array[int] = [ARC_PREP, ARC_ARENA, ARC_VERDICT] # 大典那几日，一夜一夜过
const ARC_REV := 2 # 门派大事改版前的旧存档没有这个数，打到一半的从登册重新接上

var content: Dictionary = {} # sect_id -> 内容数据
var content_order: Array[String] = []
var npc_roles: Dictionary = {} # npc_id -> {"sect_id", "role"}
var story: Dictionary = {} # sect_id -> 剧情进度（写进存档）

var sect_manager: SectManager = null
var dq: DialogueQuestManager = null
var game_state: Object = null
var router: WorldRouter = null
var martial: Object = null

var _quiz: Dictionary = {} # 正在进行的问答 / 擂台（不存档，对话关掉就作废）
## 擂台真打（任务 #26）：main 注入的开战回调 (encounter_id, hp_scale) -> bool；没注入时擂台走对话回合
var battle_requester: Callable = Callable()
## 接一段演出：main 注入 (演出 id) -> bool，没接上（门禁、没配演出）就用对话说完
var scene_player: Callable = Callable()
var scene_exists: Callable = Callable()
## 学会一门武功后演师徒各打一手：main 注入 (npc, 武功, 提示, 演完) -> bool
var lesson_player: Callable = Callable()
var lesson_ready: Callable = Callable() # 现在能不能演：门禁关着自动开演时照旧只用文字
var _folk_turn: Dictionary = {} # 山上的闲人 -> 搭过几次话
var _lesson_show: Dictionary = {} # 师父的话说完就开演
var story_busy: Callable = Callable() # 正在演出、战斗或切图，这时不动地图上的人
var conditions: StoryConditions = null
var _world_dirty := true
var _queued_fight: Callable = Callable() # 上一场的墨幕还没拉完就要再打：等拉完
var hero_hp_left: float = 100.0 # 上一仗打完剩几成气血，main 在退出战斗前写
var _pending_arena: Dictionary = {} # {"sid", "bout", "encounter"}：已经开打、等战斗结果的擂台
## 门派里的切磋（任务 #55）：拜师试剑、日常切磋、出师大考，已经开打、等结果的那一场
var transition_busy: Callable = Callable() # 进出战斗的墨幕还没拉完
var _guide_bound := false
var _pending_talk: Dictionary = {} # 等退场墨幕拉完再说的战后对话
var _pending_duel: Dictionary = {} # {"kind": trial / daily / grad, "sid", "encounter", "npc", ...}
## 静坐过日的过场（任务 #58）：main 注入 (标题 Callable, 天黑时执行的 Callable)；没注入就直接过日
var day_curtain: Callable = Callable()
var _importing: bool = false # 门派读进来了、剧情还是旧的：这时候算经脉点会算错
var _day_guide: String = ""
## 叛门追杀（任务 #27）
var hunt_roll_override: float = -1.0 # 门禁用：>=0 时代替随机数
var _hunt_ambush_sid: String = "" # 伏击对话开着：关掉对话（除非已赎罪）就开打
var _pending_hunt: Dictionary = {} # {"sid", "encounter"}：已经开打、等战斗结果的追杀
var _queued_ambush_sid: String = "" # 掷中了伏击，等切图墨幕结束、玩家能动之后再拦路
var _ambush_actors: HuntAmbushActors = null # 站在路上拦人的追兵（任务 #32）
var field: SectFieldDuty = null # 巡山、打水这些要真走一趟的差事（任务 #101）
var month_events: SectMonthEvents = null # 每月一桩的同门小事（任务 #101、#109）
var side: SectSideStory = null # 师姐师兄的支线（任务 #108）
var guest: SectGuest = null # 散修在山上做客（看板 #151）
var _rt_counter: int = 0
var _rt_ids: Array[String] = []
var _speaker_override: String = ""
var _speaker_portraits: Dictionary = {} # 擂台对手 / 执法弟子这类内容里的说话人 → 对话头像文件


# ------------------------------------------------------------------ 数据

func _init() -> void:
	field = SectFieldDuty.new()
	field.setup(self)
	add_child(field)
	month_events = SectMonthEvents.new(self)
	side = SectSideStory.new(self)
	guest = SectGuest.new(self)


func load_content(path: String = CONTENT_PATH) -> bool:
	if not FileAccess.file_exists(path):
		push_error("SectStoryDirector: missing " + path)
		return false
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (raw is Dictionary):
		push_error("SectStoryDirector: invalid json " + path)
		return false
	return load_content_dict(raw as Dictionary)


func load_content_dict(root: Dictionary) -> bool:
	content.clear()
	_speaker_portraits.clear()
	content_order.clear()
	npc_roles.clear()
	if int(root.get("schema_version", 0)) != SUPPORTED_SCHEMA:
		return false
	var sects: Variant = root.get("sects", {})
	if not (sects is Dictionary):
		return false
	for sid in (sects as Dictionary).keys():
		var c: Variant = sects[sid]
		if not (c is Dictionary):
			continue
		content[str(sid)] = c
		content_order.append(str(sid))
		var roles: Dictionary = (c as Dictionary).get("roles", {})
		for role in roles.keys():
			npc_roles[str(roles[role])] = {"sect_id": str(sid), "role": str(role)}
		var hunt: Dictionary = (c as Dictionary).get("hunt", {})
		if str(hunt.get("portrait", "")) != "":
			_speaker_portraits[str(hunt.get("speaker", ""))] = str(hunt["portrait"])
		var arc_c: Dictionary = (c as Dictionary).get("arc", {})
		for bout in (arc_c.get("arena", {}) as Dictionary).get("bouts", []):
			if bout is Dictionary and str(bout.get("portrait", "")) != "":
				_speaker_portraits[str(bout.get("foe", ""))] = str(bout["portrait"])
	reset_story()
	return true


func reset_story() -> void:
	story.clear()
	for sid in content_order:
		story[sid] = _new_story()
	_clear_runtime()


## 不存档的运行时暂存：问答 / 擂台回合、已开打待结算的擂台与追杀、开着的伏击对话。读档或重置时一并清掉，
## 免得旧战斗的结果写进新读入的存档
func _clear_runtime() -> void:
	_folk_turn.clear()
	if not _pending_talk.is_empty():
		_pending_talk.clear() # 读了档或重置了，这番话就不说了
		_release_controls()
	_queued_fight = Callable()
	side.clear_runtime()
	guest.snow = false
	_world_dirty = true
	_quiz.clear()
	_lesson_show = {}
	_pending_arena.clear()
	_pending_duel.clear()
	_pending_hunt.clear()
	_hunt_ambush_sid = ""
	_queued_ambush_sid = ""
	_clear_ambush_actors()


func _new_story() -> Dictionary:
	return {
		"trial_questions_passed": false, # 上山暗考已过：只差试剑
		"arc_rev": ARC_REV,
		"arc_stage": ARC_NONE,
		"arc_day": 0, # 登册那天；大典了结以后是了结那天
		"arc_stance": "",
		"clues": [],
		"poisoner_caught": false,
		"contract_taken": false,
		"arena_bout": 0,
		"arena_wins": 0,
		"arena_hp": 100.0, # 三场连着打：下一场开打时剩几成气血
		"arena_half": false, # 分两段打的对手，前一段打完了
		"arena_edge": false, # 听了破绽，下一个对手开场先吃亏
		"grad_retry_day": 0,
		"grad_questions_passed": false, # 出师三问已过：下次直接和掌门过招
		"gifts_claimed": [], # 领过的声望赏赐档位
		"chests": [], # 打开过的箱子
		"insight": "", # 出师后真武像前那一夜悟出了什么：sword / fist / none，空着是还没去坐
		"beaten": [], # 在门里打赢过的遭遇，有的武功要先打赢才教
		"daily_seen": {}, # daily_id -> 做过几回，决定下回换哪个情景
		"daily_picks": {}, # "差事:情景" -> [办得怎样, 哪天]，后头的情景会接着往下说
		"followups_seen": [], # 见过的后续情景，同样写成 "差事:情景"
		"asked": [], # 教武功的人提过要求的武功：理几回药材、陪一次早课，之后随时能去找他办
		"chore_ok_day": {}, # daily_id -> 最近一次帮成了、计过数的那天（同一个月再办派差不多算）
		"chore_day": {}, # daily_id -> 最近一次为学武功去帮忙的那天（一月一回）
		"daily_failed": {}, # daily_id -> 失手那天（这个月不能再做）
		"field": {}, # 手上那件要实地走的差事办到哪了（SectFieldDuty）
		"events_seen": [], # 见过的同门小事
		"month_event_day": -1, # 最近一次了结同门小事的日子，一月一桩
		"side": {}, # 支线走到第几步（SectSideStory）
		"guest": SectGuest.new_state(), # 没拜师、在山上做客（SectGuest）
		"free_pill_day": -1,
		"hunt_last_day": -1, # 追杀伏击最近一次的日子（一天最多一次）
		"hunt_wins": 0, # 打退追兵的次数，够数执法堂就不追了
	}


## 数据校验：门派、NPC、日常、设施、题目都要对得上，所有文本单页不超过 45 字
func validate_data() -> Array[String]:
	var errs: Array[String] = []
	if content.is_empty():
		errs.append("sect_content.json has no sects")
	for sid in content_order:
		var c: Dictionary = content[sid]
		var pre := "sect_content.%s" % sid
		if sect_manager != null and sect_manager.get_sect(sid) == null:
			errs.append("%s: sect not defined in sects.json" % pre)
			continue
		var roles: Dictionary = c.get("roles", {})
		for role in ["gatekeeper", "master", "enforcer", "steward"]:
			var npc := str(roles.get(role, ""))
			if npc == "":
				errs.append("%s: missing role %s" % [pre, role])
			elif dq != null and not dq.npcs_by_id.has(npc):
				errs.append("%s: role %s npc %s not in dialogues.json" % [pre, role, npc])
			elif dq != null and not (c.get("region_ids", []) as Array).has(str((dq.npcs_by_id[npc] as Dictionary).get("region_id", ""))):
				errs.append("%s: npc %s not placed in regions %s" % [pre, npc, str(c.get("region_ids", []))])
		var anchors: Array[String] = []
		if router != null:
			# 一个门派可以分几张地图，设施落在哪一张都算
			if (c.get("region_ids", []) as Array).is_empty():
				errs.append("%s: no region_ids" % pre)
			for rid in c.get("region_ids", []):
				if not router.regions_by_id.has(str(rid)):
					errs.append("%s: unknown region %s" % [pre, str(rid)])
				for fa in (router.regions_by_id.get(str(rid), {}) as Dictionary).get("facility_anchors", []):
					anchors.append(str((fa as Dictionary).get("facility_id", "")))
		var rest_cfg: Dictionary = c.get("rest", {})
		if rest_cfg.has("read") or rest_cfg.has("seclude"):
			var read_cfg: Dictionary = rest_cfg.get("read", {"label": "-", "line": "-", "study": 1})
			if str(rest_cfg.get("free_ask", "")) == "" or str(read_cfg.get("label", "")) == "" or str(read_cfg.get("line", "")) == "" or int(read_cfg.get("study", 0)) <= 0:
				errs.append("%s: rest 缺 free_ask，或 read 缺 label、line、study" % pre)
		var used_facilities: Array[String] = [str((c.get("rest", {}) as Dictionary).get("facility", ""))]
		used_facilities.append_array(((c.get("rest", {}) as Dictionary).get("beds", {}) as Dictionary).keys())
		for k in (c.get("facilities", {}) as Dictionary).keys():
			used_facilities.append(str(k))
		var s := sect_manager.get_sect(sid) if sect_manager != null else null
		var dailies: Dictionary = c.get("dailies", {})
		if s != null:
			for dd in s.dailies:
				if not dailies.has(dd.daily_id):
					errs.append("%s: daily %s from sects.json has no content" % [pre, dd.daily_id])
		for did in dailies.keys():
			var dc: Dictionary = dailies[did]
			if s != null and s.get_daily(str(did)) == null:
				errs.append("%s: daily %s unknown in sects.json" % [pre, did])
			var fac := str(dc.get("facility", ""))
			if fac == "" and str(dc.get("npc", "")) == "":
				errs.append("%s: daily %s needs facility or npc" % [pre, did])
			if fac != "":
				used_facilities.append(fac)
			var host := str(dc.get("npc", ""))
			if host != "" and str(roles.get(host, "")) == "":
				errs.append("%s: daily %s unknown npc role %s" % [pre, did, host])
			errs.append_array(_validate_daily_scenes("%s: daily %s" % [pre, did], dc.get("scenes", [])))
			if dc.has("followups"):
				errs.append_array(_validate_daily_scenes("%s: daily %s followup" % [pre, did], dc["followups"]))
				errs.append_array(_validate_followups("%s: daily %s" % [pre, did], sid, dc["followups"]))
			errs.append_array(field.validate(sid, str(did), "%s: daily %s" % [pre, did]))
		errs.append_array(_validate_duel(pre + ".trial", (c.get("trial", {}) as Dictionary).get("battle", {})))
		errs.append_array(_validate_story_refs(c, pre))
		errs.append_array(_validate_duel(pre + ".graduation", (c.get("graduation", {}) as Dictionary).get("battle", {})))
		for gift in c.get("renown_gifts", []):
			var gd: Dictionary = gift
			if str(roles.get(str(gd.get("npc", "")), "")) == "" or int(gd.get("at", 0)) <= 0:
				errs.append("%s: bad renown gift %s" % [pre, str(gd)])
		for l: Dictionary in c.get("lessons", []):
			var art := str(l.get("learn", ""))
			var beat := str(l.get("beat", ""))
			if str(roles.get(str(l.get("npc", "")), "")) == "" or int(l.get("at", 0)) <= 0 or int(l.get("cost", -1)) < 0 or art == "" or str(l.get("line", "")) == "" or (martial != null and not martial.skills_by_id.has(art) and not martial.internal_arts_by_id.has(art)):
				errs.append("%s: bad lesson %s" % [pre, str(l)])
			if beat != "" and ((EnemyAI.get_encounter(beat).get("units", []) as Array).is_empty() or str(l.get("beat_line", "")) == ""):
				errs.append("%s: lesson %s needs a real encounter and beat_line" % [pre, art])
			if bool(l.get("quiet", false)) and not l.has("cond"):
				errs.append("%s: quiet lesson %s needs a cond" % [pre, art])
			if l.has("cond") and (str(l.get("cond_line", "")) == "" or conditions != null and conditions.check_syntax(l["cond"]) != ""):
				errs.append("%s: lesson %s needs a valid cond and cond_line" % [pre, art])
			if l.has("chore"):
				var chore: Array = l["chore"]
				var cdaily: Dictionary = (c.get("dailies", {}) as Dictionary).get(str(chore[0]), {})
				if chore.size() != 2 or int(chore[1]) <= 0 or str(l.get("chore_line", "")) == "" or str(l.get("chore_done_line", "")) == "" or str(l.get("chore_label", "")) == "" or str(cdaily.get("npc", "")) != str(l["npc"]):
					errs.append("%s: lesson %s needs [daily, times] hosted by its teacher, chore_label, chore_line and chore_done_line" % [pre, art])
				for sc: Dictionary in cdaily.get("scenes", []):
					if (sc.get("options", []) as Array).any(func(o: Dictionary) -> bool: return str(o["grade"]) in ["battle", "deed"]):
						errs.append("%s: lesson %s chore scenes cannot fight or break rules" % [pre, art])
			if l.has("practice") and (str((l["practice"] as Dictionary).get("label", "")) == "" or str((l["practice"] as Dictionary).get("scene", "")) == "" or not l.has("cond")):
				errs.append("%s: lesson %s practice needs label, scene and a cond" % [pre, art])
			if (l.has("beat") and str(l.get("beat_hint", "")) == "") or (l.has("cond") and not bool(l.get("quiet", false)) and str(l.get("cond_hint", "")) == ""):
				errs.append("%s: lesson %s needs a short hint for the greyed option" % [pre, art])
			if l.has("need"):
				var need: Array = l["need"]
				if need.size() != 2 or str(l.get("need_line", "")) == "" or (martial != null and not martial.skills_by_id.has(str(need[0])) and not martial.internal_arts_by_id.has(str(need[0]))):
					errs.append("%s: lesson %s needs [art, rank] and need_line" % [pre, art])
		errs.append_array(_validate_finds(c, pre))
		errs.append_array(month_events.validate(sid, pre))
		errs.append_array(side.validate(sid, pre))
		var hunt_c: Dictionary = c.get("hunt", {})
		if not hunt_c.is_empty():
			var hunt_enc := str(hunt_c.get("encounter", ""))
			if (EnemyAI.get_encounter(hunt_enc).get("units", []) as Array).is_empty():
				errs.append("%s: hunt unknown encounter %s" % [pre, hunt_enc])
			var chance := float(hunt_c.get("chance", -1.0))
			if chance <= 0.0 or chance > 1.0:
				errs.append("%s: hunt chance must be in (0, 1]" % pre)
			if int(hunt_c.get("give_up_after", 0)) < 1:
				errs.append("%s: hunt give_up_after must be >= 1" % pre)
			var pct := int(hunt_c.get("lose_silver_pct", -1))
			if pct < 0 or pct > 100:
				errs.append("%s: hunt lose_silver_pct must be 0-100" % pre)
		var arena: Dictionary = (c.get("arc", {}) as Dictionary).get("arena", {})
		used_facilities.append(str(arena.get("facility", "")))
		used_facilities.append_array((c.get("chests", {}) as Dictionary).keys())
		if not anchors.is_empty():
			for f in used_facilities:
				if f != "" and not anchors.has(f):
					errs.append("%s: facility %s not in region facility_anchors" % [pre, f])
		errs.append_array(_validate_quiz(pre + ".graduation", c.get("graduation", {})))
		var bouts: Array = arena.get("bouts", [])
		if bouts.size() != int(arena.get("days", 0)):
			errs.append("%s: arena days %d != bouts %d" % [pre, int(arena.get("days", 0)), bouts.size()])
		if int(arena.get("wins_needed", 0)) > bouts.size():
			errs.append("%s: arena wins_needed exceeds bouts" % pre)
		for bi in range(bouts.size()):
			var bout_enc := str((bouts[bi] as Dictionary).get("encounter", ""))
			if bout_enc != "":
				if (EnemyAI.get_encounter(bout_enc).get("units", []) as Array).is_empty():
					errs.append("%s: arena bout %d unknown encounter %s" % [pre, bi, bout_enc])
			elif ((bouts[bi] as Dictionary).get("rounds", []) as Array).is_empty():
				errs.append("%s: arena bout %d has neither encounter nor rounds" % [pre, bi])
			for r in (bouts[bi] as Dictionary).get("rounds", []):
				var rd: Dictionary = r
				var opts: Array = rd.get("options", [])
				var ans := int(rd.get("answer", -1))
				if ans < 0 or ans >= opts.size():
					errs.append("%s: arena bout %d answer out of range" % [pre, bi])
		var verdicts: Array = (c.get("arc", {}) as Dictionary).get("verdicts", [])
		if not verdicts.any(func(v: Dictionary) -> bool: return bool(v.get("caught", false))):
			errs.append("%s: no verdict catches the culprit" % pre)
		if martial != null and martial.has_method("get_internal_art_vein"):
			var art := str((c.get("atonement", {}) as Dictionary).get("forfeit_art_id", ""))
			if art != "" and s != null and str(martial.call("get_internal_art_vein", art)) != s.vein:
				errs.append("%s: forfeit art %s is not %s vein" % [pre, art, s.vein])
		for npc: String in c.get("folk", {}):
			var lines: Array = c["folk"][npc]
			if dq != null and not dq.npcs_by_id.has(npc):
				errs.append("%s: folk %s not in dialogues.json" % [pre, npc])
			for season in range(4):
				if not lines.any(func(l: Dictionary) -> bool: return int(l.get("season", -1)) == season):
					errs.append("%s: folk %s has nothing to say in season %d" % [pre, npc, season])
			for l: Dictionary in lines:
				var bad := conditions.check_syntax(l["cond"]) if l.has("cond") and conditions != null else ""
				if bad != "":
					errs.append("%s: folk %s %s" % [pre, npc, bad])
		_walk_text(c, pre, errs)
	errs.append_array(guest.validate())
	return errs


## 不经人教的武功：打赢悟的、箱子里翻的、剧情里送的、出师后领悟的，引用都要对得上
func _validate_finds(c: Dictionary, pre: String) -> Array[String]:
	var errs: Array[String] = []
	var known := func(art: String) -> bool: return martial == null or martial.skills_by_id.has(art) or martial.internal_arts_by_id.has(art)
	var arts: Array = []
	for enc: String in c.get("win_arts", {}):
		var w: Dictionary = c["win_arts"][enc]
		arts.append(w.get("art", ""))
		if (EnemyAI.get_encounter(enc).get("units", []) as Array).is_empty() or str(w.get("line", "")) == "":
			errs.append("%s: win_arts %s needs a real encounter and line" % [pre, enc])
		if w.has("scene") and scene_exists.is_valid() and not bool(scene_exists.call(str(w["scene"]))):
			errs.append("%s: win_arts %s unknown scene" % [pre, enc])
	for fid: String in c.get("chests", {}):
		var ch: Dictionary = c["chests"][fid]
		for key in ["label", "prompt", "guard", "guard_line", "locked_line", "item", "line", "node"]:
			if str(ch.get(key, "")) == "":
				errs.append("%s: chest %s needs %s" % [pre, fid, key])
	for item: String in c.get("manuals", {}):
		var m: Dictionary = c["manuals"][item]
		arts.append(m.get("art", ""))
		if (m.get("need", []) as Array).size() != 2 or str(m.get("wait_line", "")) == "" or str(m.get("line", "")) == "":
			errs.append("%s: manual %s needs [art, rank], wait_line and line" % [pre, item])
		else:
			arts.append(m["need"][0])
	for key in ["signed_art", "resolved_art"]:
		if (c.get("arc", {}) as Dictionary).has(key):
			arts.append(c["arc"][key])
	var v: Dictionary = c.get("vigil", {})
	for side: String in ["sword", "fist"]:
		if not v.is_empty():
			arts.append(v.get(side, ""))
			arts.append_array((v.get("roots", {}) as Dictionary).get(side, []))
	for art in arts:
		if not known.call(str(art)):
			errs.append("%s: unknown art %s" % [pre, str(art)])
	return errs


## 剧情里引用的条件、演出、NPC 站位都要对得上
func _validate_story_refs(c: Dictionary, pre: String) -> Array[String]:
	var errs: Array[String] = []
	var trial: Dictionary = c.get("trial", {})
	if (trial.get("steps", []) as Array).is_empty():
		errs.append("%s: trial has no steps" % pre)
	var arc: Dictionary = c.get("arc", {})
	var scenes: Array = [trial.get("battle", {}), (c.get("graduation", {}) as Dictionary).get("battle", {})] + ((arc.get("arena", {}) as Dictionary).get("bouts", []) as Array)
	scenes.append_array([arc, c.get("vigil", {})])
	for bout: Dictionary in (arc.get("arena", {}) as Dictionary).get("bouts", []):
		if bout.has("second"):
			scenes.append(bout["second"])
			if (EnemyAI.get_encounter(str(bout["second"].get("encounter", ""))).get("units", []) as Array).is_empty():
				errs.append("%s: arena second half unknown encounter %s" % [pre, str(bout["second"])])
	for d: Dictionary in scenes:
		for key in ["intro_scene", "win_scene", "lose_scene", "signed_scene", "scene"]:
			if d.has(key) and scene_exists.is_valid() and not bool(scene_exists.call(str(d[key]))):
				errs.append("%s: unknown scene %s" % [pre, str(d[key])])
	for spot: Dictionary in c.get("npc_spots", []):
		if dq != null and not dq.npcs_by_id.has(str(spot.get("npc", ""))):
			errs.append("%s: npc_spots unknown npc %s" % [pre, str(spot.get("npc", ""))])
		if not bool(spot.get("hidden", false)) and not (c.get("region_ids", []) as Array).has(str(spot.get("region_id", ""))):
			errs.append("%s: npc_spots bad region %s" % [pre, str(spot)])
	for d: Dictionary in (trial.get("steps", []) as Array) + (c.get("npc_spots", []) as Array) + (c.get("senior_talk", []) as Array):
		var err := conditions.check_syntax(d["cond"]) if d.has("cond") and conditions != null else ""
		if err != "":
			errs.append("%s: %s" % [pre, err])
	return errs


## 每件差事的情景：都要有做得最好的选法（或一场切磋），切磋要写清输赢各算什么
func _validate_daily_scenes(pre: String, scenes: Array) -> Array[String]:
	var errs: Array[String] = []
	if scenes.is_empty():
		errs.append("%s has no scenes" % pre)
	for i in range(scenes.size()):
		var has_best := false
		for o in (scenes[i] as Dictionary).get("options", []):
			var od: Dictionary = o
			var g := str(od.get("grade", ""))
			has_best = has_best or g == "best" or g == "battle"
			match g:
				"best", "ok", "fail":
					pass
				"deed":
					if str(od.get("deed", "")) == "":
						errs.append("%s scene %d deed option without deed tag" % [pre, i])
				"battle":
					errs.append_array(_validate_duel("%s scene %d" % [pre, i], od))
					for k in ["win", "lose"]:
						if not ["best", "ok", "fail"].has(str(od.get(k, ""))):
							errs.append("%s scene %d battle needs %s grade" % [pre, i, k])
				_:
					errs.append("%s scene %d bad grade %s" % [pre, i, g])
		if not has_best:
			errs.append("%s scene %d has no best option" % [pre, i])
	return errs


## 后续情景要接得上：前一段真有这个编号，也真有这种收场
func _validate_followups(pre: String, sid: String, followups: Array) -> Array[String]:
	var errs: Array[String] = []
	var ids: Array[String] = []
	for f: Dictionary in followups:
		var from := str((f.get("follows", [""]) as Array)[0]).split(":")
		var src: Array = (((content[sid]["dailies"] as Dictionary).get(from[0], {}) as Dictionary).get("scenes", []) as Array).filter(func(x: Dictionary) -> bool: return from.size() == 2 and str(x.get("id", "")) == from[1])
		if str(f.get("id", "")) == "" or ids.has(str(f["id"])):
			errs.append("%s followup needs its own id" % pre)
		ids.append(str(f.get("id", "")))
		if src.is_empty() or not (src[0]["options"] as Array).any(func(op: Dictionary) -> bool: return [op.get("grade"), op.get("win"), op.get("lose")].has(f["follows"][1])):
			errs.append("%s followup %s can never happen" % [pre, str(f.get("id", ""))])
	return errs


func _validate_duel(pre: String, b: Dictionary) -> Array[String]:
	var enc := str(b.get("encounter", ""))
	if b.is_empty() or not (EnemyAI.get_encounter(enc).get("units", []) as Array).is_empty():
		return []
	return ["%s unknown encounter %s" % [pre, enc]]


func _validate_quiz(pre: String, q: Dictionary) -> Array[String]:
	var errs: Array[String] = []
	var qs: Array = q.get("questions", [])
	if qs.is_empty():
		errs.append("%s: no questions" % pre)
	var best := 0
	for qq in qs:
		var top := 0
		var opts: Array = (qq as Dictionary).get("options", [])
		if opts.size() < 2:
			errs.append("%s: question needs >= 2 options" % pre)
		for o in opts:
			top = maxi(top, int((o as Dictionary).get("score", 0)))
		best += top
	if int(q.get("pass_score", 0)) > best:
		errs.append("%s: pass_score %d unreachable (max %d)" % [pre, int(q.get("pass_score", 0)), best])
	return errs


func _walk_text(x: Variant, path: String, errs: Array[String]) -> void:
	if x is Dictionary:
		for k in (x as Dictionary).keys():
			if not str(k).begins_with("_"):
				_walk_text(x[k], path + "." + str(k), errs)
	elif x is Array:
		for i in range((x as Array).size()):
			_walk_text(x[i], "%s[%d]" % [path, i], errs)
	elif x is String:
		# %s / %d 占位按 4 个字估算
		var est := (x as String).replace("%s", "四个字符").replace("%d", "12")
		if est.length() > MAX_PAGE:
			errs.append("%s exceeds %d chars (%d): %s" % [path, MAX_PAGE, est.length(), x])


# ------------------------------------------------------------------ 绑定

func bind(p_sect_manager: SectManager, p_dq: DialogueQuestManager, p_game_state: Object, p_router: WorldRouter, p_martial: Object = null) -> void:
	sect_manager = p_sect_manager
	dq = p_dq
	game_state = p_game_state
	router = p_router
	martial = p_martial
	if dq != null:
		dq.register_route_provider(PROVIDER, provide_dialogue)
		dq.register_indicator_provider(PROVIDER, provide_indicator)
		dq.register_action_handler(ACTION_PREFIX, handle_action)
		dq.register_action_handler(SectGuest.PREFIX, guest.handle)
		dq.side_task_provider = side_tasks
		if not dq.dialogue_closed.is_connected(_on_dialogue_closed):
			dq.dialogue_closed.connect(_on_dialogue_closed)
	if router != null:
		router.facility_prompt_provider = facility_prompt
		router.extra_points_provider = field.points_in
		router.atmosphere_provider = region_atmosphere
		if not router.region_point_triggered.is_connected(_on_region_point):
			router.region_point_triggered.connect(_on_region_point)
		if not router.region_changed.is_connected(_on_region_changed):
			router.region_changed.connect(_on_region_changed)
		if not router.transition_finished.is_connected(_on_transition_finished):
			router.transition_finished.connect(_on_transition_finished)
	if sect_manager != null:
		if not sect_manager.rule_violated.is_connected(_on_rule_violated):
			sect_manager.rule_violated.connect(_on_rule_violated)
		if not sect_manager.rank_changed.is_connected(_on_rank_changed):
			sect_manager.rank_changed.connect(_on_rank_changed)
	if not _guide_bound and sect_manager != null and game_state != null:
		_guide_bound = true
		for sig in SectPage.SECT_SIGNAL_ARGS.keys():
			sect_manager.connect(str(sig), refresh_day_guide.unbind(int(SectPage.SECT_SIGNAL_ARGS[sig])))
			sect_manager.connect(str(sig), mark_world_dirty.unbind(int(SectPage.SECT_SIGNAL_ARGS[sig])))
		if game_state.has_signal("calendar_advanced"):
			game_state.connect("calendar_advanced", _on_calendar_advanced.unbind(1))
		if game_state.has_signal("state_changed"):
			game_state.connect("state_changed", mark_world_dirty)
		if game_state.has_signal("flag_changed"):
			game_state.connect("flag_changed", _on_flag_changed.unbind(2))
		if router != null:
			router.region_changing.connect(func(_from: String, _to: String) -> void:
				side.on_region_changing()
				_apply_npc_spots()
			)
	if martial != null and not martial.growth_changed.is_connected(_on_growth_changed):
		martial.growth_changed.connect(_on_growth_changed)
	if game_state != null and game_state.has_method("register_save_provider"):
		game_state.call("register_save_provider", SAVE_KEY_SECT, _export_sect_manager, _import_sect_manager)
		game_state.call("register_save_provider", SAVE_KEY_STORY, export_state, import_state)


## 读档时各系统是一个个恢复的，等全恢复完再看
func _on_growth_changed() -> void:
	_check_manuals.call_deferred()


func _today() -> int:
	return sect_manager.current_day if sect_manager != null else 0


## 这一天是不是在眼下这个月里
func _this_month(day: int) -> bool:
	return sect_manager != null and sect_manager.in_this_month(day)


func _on_calendar_advanced() -> void:
	refresh_day_guide()
	if dq != null: # 换了月，领差事、同门找人的「！」要重新算
		dq.refresh_npc_indicators()


## 眼下整个江湖是什么季节：看年历。大典那两日总在下雪，来晚了也是春雪未化；了结当天雪还在，歇过一夜才停
func world_season() -> int:
	for sid: String in content_order:
		if sect_manager == null or not sect_manager.is_member(sid):
			continue
		var st := get_story(sid)
		var stage := int(st["arc_stage"])
		if stage in ARC_DAYS or stage == ARC_DONE and int(st["arc_day"]) >= 0 and _today() <= int(st["arc_day"]):
			return 3
	return GameStateStore.season_of(_game_get("world_calendar", {}))


## 室外的图都跟着年历换季，同一天走到哪里都是同一个季节；夜里巡山时山上天是黑的。屋里不管
func region_atmosphere(region_id: String) -> Dictionary:
	if (_game_get("world_calendar", {}) as Dictionary).is_empty() or str(router.get_region_data(region_id).get("region_type", "")) == "interior_room":
		return {}
	var sid := _sect_for_region(region_id)
	if sid == "":
		return {"season": SEASON_IDS[world_season()], "night": false}
	if side.night and guest.snow: # 封山那一夜，什么时候演都在下雪
		return {"season": "WINTER", "night": true}
	if side.rain: # 拖到入冬以后才演，这一夜也还是秋雨
		return {"season": "AUTUMN", "night": true, "weather": "STORM"}
	return {"season": SEASON_IDS[world_season()], "night": field.is_night(sid) or side.night}


func _line(sid: String, key: String) -> String:
	return str(((content.get(sid, {}) as Dictionary).get("lines", {}) as Dictionary).get(key, key))


func _toast(msg: String) -> void:
	if dq != null and msg != "":
		dq.show_toast(msg)


## 收获、升重这类不急着看的，排在前一条后面
func _queue_toast(msg: String) -> void:
	if dq != null:
		dq.queue_toast(msg)


func _emit(sid: String, ev: String, data: Dictionary = {}) -> void:
	mark_world_dirty()
	story_event.emit(sid, ev, data)
	refresh_day_guide()
	if dq != null:
		dq.refresh_npc_indicators()


func get_story(sid: String) -> Dictionary:
	return story.get(sid, {})


## 过了山门考核、还没去拜师
func _awaiting_join(sid: String) -> bool:
	return _status(sid) == SectManager.STATUS_NONE and bool(sect_manager.get_state(sid).get("trial_passed", false))


func _is_foe(sid: String) -> bool:
	return _status(sid) in [SectManager.STATUS_BETRAYED, SectManager.STATUS_EXPELLED]


func _status(sid: String) -> String:
	return str(sect_manager.get_state(sid).get("status", SectManager.STATUS_NONE))


func _npc_of(sid: String, role: String) -> String:
	return str(((content.get(sid, {}) as Dictionary).get("roles", {}) as Dictionary).get(role, ""))


func _game_get(key: String, default_val: Variant) -> Variant:
	if game_state == null:
		return default_val
	var v: Variant = game_state.get(key)
	return default_val if v == null else v


# ------------------------------------------------------------------ 剧情条件和 NPC 站位

func mark_world_dirty() -> void:
	_world_dirty = true


func _process(delta: float) -> void:
	if dq == null or dq.is_dialogue_open or story_busy.is_valid() and bool(story_busy.call()):
		side.stay()
		return
	if _queued_fight.is_valid():
		var fight := _queued_fight
		_queued_fight = Callable()
		fight.call()
		return
	if lesson_ready.is_valid() and bool(lesson_ready.call()): # 截图、录像自己摆天色，不管
		side.watch(delta)
	if _world_dirty:
		sync_world()


## 马上按剧情进度摆好地图上的人。平时由 _process 等演出、战斗、切图都停了再做
func sync_world() -> void:
	_world_dirty = false
	if _apply_npc_spots():
		dq.respawn_npcs()
	_refresh_chests()
	world_moved.emit()


## 按剧情进度给 NPC 换地方：第一条成立的站位算数，都不成立就回 dialogues.json 写的原位。返回当前地图上的人有没有变
func _apply_npc_spots() -> bool:
	if dq == null or router == null:
		return false
	var here := router.current_region_id
	var changed := false
	for sid in content_order:
		var placed: Dictionary = {}
		for spot: Dictionary in content[sid].get("npc_spots", []):
			var npc := str(spot["npc"])
			if not placed.has(npc):
				placed[npc] = {}
			if (placed[npc] as Dictionary).is_empty() and conditions != null and conditions.test(spot["cond"]):
				placed[npc] = spot
		for npc: String in placed:
			var before := dq.npc_region(npc)
			if dq.set_npc_spot(npc, placed[npc]) and (before == here or dq.npc_region(npc) == here):
				changed = true
	return changed


## 条件 "sect:<门派>:<说法>"（见 StoryConditions）。带数的写 "clues>=2"、"wins>=2"、"bout=1"
func check_cond(rest: String) -> bool:
	var sid := rest.get_slice(":", 0)
	if not content.has(sid) or sect_manager == null:
		return false
	var what := rest.substr(sid.length() + 1)
	var st := get_story(sid)
	var sst := sect_manager.get_state(sid)
	var stage := int(st.get("arc_stage", ARC_NONE)) if sect_manager.is_member(sid) else -1
	var newcomer: bool = _status(sid) == SectManager.STATUS_NONE and sect_manager.active_sect_id() == "" and sect_manager.can_enter(sid)["ok"]
	var passed := bool(sst.get("trial_passed", false))
	var applying := newcomer and not guest.is_guest(sid) and not guest.has_master() # 想拜师、也还能拜师的
	for op in [">=", "="]:
		if what.contains(op):
			var n: int = {"clues": (st["clues"] as Array).size(), "wins": int(st["arena_wins"]), "bout": int(st["arena_bout"]), "month": GameStateStore.month_of(_game_get("world_calendar", {}))}.get(what.get_slice(op, 0), -1)
			var want := int(what.get_slice(op, 1))
			return n >= want if op == ">=" else n == want
	if what.begins_with("side_done_"):
		return side.is_done(sid, what.trim_prefix("side_done_"))
	if what.begins_with("side_"): # 支线开了头
		return side.is_started(sid, what.trim_prefix("side_"))
	if what.begins_with("clue_"): # 某一处线索查过没有
		return (st["clues"] as Array).has(what.trim_prefix("clue_"))
	if what in SectGuest.WORDS:
		return guest.check_word(sid, what)
	match what:
		"trial_open": # 还没过暗考
			return applying and not passed and not bool(st["trial_questions_passed"])
		"trial_duel": # 只差试剑
			return applying and not passed and bool(st["trial_questions_passed"])
		"trial_passed": # 等着去拜师
			return applying and passed
		"visitor":
			return newcomer
		"member":
			return sect_manager.is_member(sid)
		"graduated":
			return _status(sid) == SectManager.STATUS_GRADUATED
		"disciple": # 在籍或已经出师
			return _status(sid) in [SectManager.STATUS_MEMBER, SectManager.STATUS_GRADUATED]
		"foe":
			return _status(sid) in [SectManager.STATUS_BETRAYED, SectManager.STATUS_EXPELLED]
		"rested": # 入门后至少过了一夜
			return sect_manager.is_member(sid) and int(sst.get("joined_day", 0)) < _today() and not sect_manager.is_confined(sid)
		"arc_day": # 登册之后的第二天
			return stage == ARC_PREP and int(st["arc_day"]) < _today() and not sect_manager.is_confined(sid)
		"arena":
			return stage == ARC_ARENA
		"verdict":
			return stage == ARC_VERDICT
		"arc_signed": # 登过册，或者早已出师
			return stage > ARC_NONE or _status(sid) == SectManager.STATUS_GRADUATED
		"arc_done":
			return stage == ARC_DONE or _status(sid) == SectManager.STATUS_GRADUATED
		"insighted": # 出师后在真武像前坐过一夜
			return _status(sid) == SectManager.STATUS_GRADUATED and str(st["insight"]) != ""
		"insight_sword", "insight_fist":
			return str(st["insight"]) == what.trim_prefix("insight_")
		"dadian":
			return stage == ARC_ARENA or stage == ARC_VERDICT
		"bribed": # 收过黑钱：再收一次会被逐出师门
			return bool(st["contract_taken"])
		"prosper":
			return sect_manager.get_fortune(sid) == SectManager.FORTUNE_PROSPER
	return false


const COND_WORDS := ["trial_open", "trial_duel", "trial_passed", "visitor", "member", "graduated", "disciple", "foe", "rested", "arc_day", "arena", "verdict", "dadian", "bribed", "prosper", "arc_signed", "arc_done", "insighted", "insight_sword", "insight_fist"]

## 门禁用：条件写得对不对，对就返回空串
func check_cond_syntax(rest: String) -> String:
	var what := rest.get_slice(":", 1)
	var known := content.has(rest.get_slice(":", 0)) and (what in COND_WORDS or what in SectGuest.WORDS or RegEx.create_from_string("^((clues|wins|bout|month)(>=|=)\\d+|(clue|side|side_done)_[a-z_]+)$").search(what) != null)
	if known and what.begins_with("side_") and side._story(rest.get_slice(":", 0), what.trim_prefix("side_").trim_prefix("done_")).is_empty():
		return "没有这条支线 sect:" + rest
	return "" if known else "认不出条件 sect:" + rest


## 开战要等上一场的墨幕拉完
func _fight_when_ready(fight: Callable) -> void:
	if transition_busy.is_valid() and bool(transition_busy.call()):
		_queued_fight = fight
	else:
		fight.call_deferred()


func _play_scene(cfg: Dictionary, key: String) -> bool:
	return str(cfg.get(key, "")) != "" and scene_player.is_valid() and bool(scene_player.call(str(cfg[key])))


# ------------------------------------------------------------------ 运行时对话

## 生成一段对话：pages 依次显示，最后一页挂 choices；tail_action 不为空时最后一页按继续会执行这个动作
func _make_dialogue(npc_id: String, pages: Array, choices: Array = [], tail_action: String = "") -> String:
	_rt_counter += 1
	var did := "rt_sect_%d" % _rt_counter
	var nodes: Dictionary = {}
	var clean: Array[String] = []
	for p in pages:
		for chunk in _split_page(str(p)):
			clean.append(chunk)
	if clean.is_empty():
		clean.append("……")
	for i in range(clean.size()):
		var node := {"text": clean[i]}
		if i < clean.size() - 1:
			node["next"] = "n%d" % (i + 1)
		else:
			if not choices.is_empty():
				node["choices"] = choices
			elif tail_action != "":
				node["action"] = tail_action
			node["next"] = ""
		nodes["n%d" % i] = node
	var speaker := _speaker_override if _speaker_override != "" else npc_id
	if dq != null and _speaker_portraits.has(speaker):
		dq.npc_portrait_by_id[speaker] = _speaker_portraits[speaker]
	var d := {"speaker_id": speaker, "start_node": "n0", "nodes": nodes}
	if dq != null:
		var errs := dq.register_runtime_dialogue(did, d)
		if not errs.is_empty():
			return ""
		_rt_ids.append(did)
		while _rt_ids.size() > RUNTIME_KEEP:
			var old: String = _rt_ids.pop_front()
			if old != dq.active_dialogue_id:
				dq.dialogues_by_id.erase(old)
				dq.runtime_dialogue_ids.erase(old)
	return did


## 动态拼出来的长句按标点切页，保证每页不超过 45 字
func _split_page(text: String) -> Array[String]:
	var out: Array[String] = []
	var rest := text
	while rest.length() > MAX_PAGE:
		var cut := -1
		for i in range(MAX_PAGE - 1, 10, -1):
			if "，。、；！？：".contains(rest[i]):
				cut = i + 1
				break
		if cut < 0:
			cut = MAX_PAGE
		out.append(rest.substr(0, cut))
		rest = rest.substr(cut)
	if rest != "":
		out.append(rest)
	return out


func _choice(label: String, action: String = "") -> Dictionary:
	var c := {"label": label, "next": ""}
	if action != "":
		c["action"] = action
	return c


func _farewell() -> Dictionary:
	return _choice("告辞")


func _redirect(npc_id: String, pages: Array, choices: Array = [], tail_action: String = "") -> void:
	var did := _make_dialogue(npc_id, pages, choices, tail_action)
	if did != "" and dq != null:
		dq.redirect_dialogue(did)


func _on_dialogue_closed(_npc_id: String) -> void:
	if _hunt_ambush_sid != "":
		var hsid := _hunt_ambush_sid
		_hunt_ambush_sid = ""
		if bool(sect_manager.get_state(hsid).get("hunted", false)):
			_start_ambush_battle.call_deferred(hsid)
		else:
			_clear_ambush_actors() # 当场赎罪，放行
	elif _pending_hunt.is_empty():
		_clear_ambush_actors() # 战后的话说完，人就走了
	_forfeit_open_quiz()
	_quiz.clear()
	_speaker_override = ""
	if not _lesson_show.is_empty():
		_fight_when_ready(_play_lesson.bind(_lesson_show))
		_lesson_show = {}


func _can_show_lesson(art: String) -> bool:
	return ArtShow.has_show(art) and lesson_player.is_valid() and lesson_ready.is_valid() and bool(lesson_ready.call())


## 学武功的小演出（任务 #99）：演不成就照旧弹提示。演完还有能学的，师父接着问
func _play_lesson(show: Dictionary) -> void:
	var npc := str(show["npc"])
	var after := func() -> void:
		# 这会儿玩家可能已经在打架、看别的演出、开着菜单，或者走到别的地图了
		if dq == null or not dq.is_npc_spawned(npc) or story_busy.is_valid() and bool(story_busy.call()) or dq.player != null and dq.player.controls_locked:
			return
		if dq.is_dialogue_open:
			return
		var sid := str(show["sid"])
		var role := str((npc_roles.get(npc, {}) as Dictionary).get("role", ""))
		if guest.is_guest(sid):
			var ask := guest.ask_more(sid, role)
			if not ask.is_empty():
				dq.open_dialogue(npc, _make_dialogue(npc, ask[0], ask[1]))
			return
		var pages: Array = _lesson_review(sid, str(show["art"]))
		var more := _can_learn_any(sid, role)
		if more:
			pages.append(_lesson_open_line(sid, role))
		if not pages.is_empty():
			dq.open_dialogue(npc, _make_dialogue(npc, pages, _lesson_choices(sid, role) if more else []))
	if not bool(lesson_player.call(npc, str(show["art"]), str(show["gain"]), func() -> void: after.call_deferred())):
		_queue_toast(str(show["gain"]))
		after.call()


## 跟着打完一遍，教的人评价一句
func _lesson_review(sid: String, art: String) -> Array:
	var l := _lesson_of(sid, art)
	return [str(l["review"])] if l.has("review") else []


## 各人有各人的口气
func _lesson_open_line(sid: String, role: String) -> String:
	var own := "lesson_open_" + role
	return _line(sid, own if (content[sid]["lines"] as Dictionary).has(own) else "lesson_open")


## 考核 / 擂台答到一半关掉对话：已经作答过就按失败结算（计冷却、计场次），堵住 Esc 重来
func _forfeit_open_quiz() -> void:
	if _quiz.is_empty():
		return
	var sid := str(_quiz.get("sid", ""))
	if not content.has(sid):
		return
	match str(_quiz.get("kind", "")):
		"grad":
			if int(_quiz.get("idx", 0)) > 0:
				_quiz.clear()
				finish_graduation_exam(sid, -1)
		"arena":
			var answers: Array = (_quiz.get("answers", []) as Array).duplicate()
			if not answers.is_empty():
				_quiz.clear()
				fight_bout(sid, answers)


# ------------------------------------------------------------------ NPC 路由

func provide_dialogue(npc_id: String) -> String:
	if sect_manager == null:
		return ""
	_speaker_override = ""
	if not npc_roles.has(npc_id):
		return _folk_dialogue(npc_id)
	var info: Dictionary = npc_roles[npc_id]
	var sid := str(info["sect_id"])
	if guest.is_guest(sid):
		return guest.dialogue(sid, npc_id, str(info["role"]))
	match str(info["role"]):
		"gatekeeper":
			return _gatekeeper_dialogue(sid, npc_id)
		"master":
			return _master_dialogue(sid, npc_id)
		"enforcer":
			return _enforcer_dialogue(sid, npc_id)
		"steward":
			return _steward_dialogue(sid, npc_id)
		"senior":
			return _senior_dialogue(sid, npc_id)
	return ""


## 山上没有差事的闲人：先说眼下的大事，再说时令，再说自己。每搭一次话换一句，说完一轮从头来
func _folk_dialogue(npc_id: String) -> String:
	for sid: String in content_order:
		var lines: Array = (content[sid].get("folk", {}) as Dictionary).get(npc_id, [])
		if lines.is_empty():
			continue
		var fit := _folk_lines(sid, lines)
		var turn := int(_folk_turn.get(npc_id, 0))
		_folk_turn[npc_id] = turn + 1
		return _make_dialogue(npc_id, (fit[turn % fit.size()] as Dictionary)["pages"])
	return ""


func _folk_lines(sid: String, lines: Array) -> Array:
	var season := GameStateStore.season_of(_game_get("world_calendar", {"season_index": 1}))
	if sect_manager.is_member(sid) and int(get_story(sid)["arc_stage"]) in ARC_DAYS: # 大典那几日山上总在下雪
		season = 3
	var story_lines := lines.filter(func(l: Dictionary) -> bool: return l.has("cond") and conditions != null and conditions.test(l["cond"]))
	var season_lines := lines.filter(func(l: Dictionary) -> bool: return int(l.get("season", -1)) == season)
	return story_lines + season_lines + lines.filter(func(l: Dictionary) -> bool: return not l.has("cond") and not l.has("season"))


func provide_indicator(npc_id: String) -> String:
	if sect_manager == null or not npc_roles.has(npc_id):
		return ""
	var info: Dictionary = npc_roles[npc_id]
	var sid := str(info["sect_id"])
	if guest.is_guest(sid):
		return guest.indicator(sid, str(info["role"]))
	var st := get_story(sid)
	var status := _status(sid)
	# 大典线索没查齐，问号压过平日的叹号
	if str(info["role"]) == "steward" and _has_open_clues(sid):
		return "？"
	if not _claimable_gifts(sid, str(info["role"])).is_empty():
		return "！"
	if _chore_choices(sid, str(info["role"])).any(func(c: Dictionary) -> bool: return not bool(c.get("disabled", false))):
		return "！"
	if not month_events.current(sid, str(info["role"])).is_empty() or not side.choices(sid, str(info["role"])).is_empty():
		return "！"
	if sect_manager.is_member(sid) and not sect_manager.is_confined(sid):
		for did in _undone_dailies(sid):
			if _daily_npc_role(sid, did) == str(info["role"]) and field.can_talk(sid, did):
				return "？" if field.cfg(sid, did).size() > 0 and not field.state(sid).is_empty() else "！"
	match str(info["role"]):
		"senior":
			if check_cond(sid + ":trial_duel"):
				return "！"
		"master":
			if status == SectManager.STATUS_NONE and bool(sect_manager.get_state(sid).get("trial_passed", false)):
				return "！"
			if status == SectManager.STATUS_GRADUATED and str(get_story(sid)["insight"]) == "" and content[sid].has("vigil"):
				return "！" # 出了师，还欠着祖师像前那一夜
			if sect_manager.is_member(sid) and (sect_manager.check_graduation(sid)["ok"] and int(st.get("grad_retry_day", 0)) <= _today() or sect_manager.get_promotion_target(sid) != ""):
				return "！"
		"enforcer":
			if status == SectManager.STATUS_BETRAYED and bool(sect_manager.get_state(sid).get("hunted", false)):
				return "！"
			if sect_manager.is_member(sid) and not sect_manager.is_confined(sid) and not _arc_running(sid):
				if can_sign_up(sid):
					return "！"
				if not _this_month(int(sect_manager.get_state(sid).get("dispatch_day", -1))):
					return "！" # 这个月的差事还没领
	return ""


## 在籍弟子和门里人说话：派在他那里的差事、可领的赏赐排在最前面
func _member_dialogue(sid: String, npc: String, role: String, pages: Array, extra: Array = []) -> String:
	var choices: Array = _daily_choices(sid, role)
	var small := month_events.current(sid, role)
	if not small.is_empty():
		choices.push_front(_choice(str(small["label"]), "sect:event_open:" + sid))
	choices = side.choices(sid, role) + choices
	for g in _claimable_gifts(sid, role):
		choices.append(_choice(str((g as Dictionary).get("label", "")), "sect:gift:%s:%d" % [sid, int((g as Dictionary).get("at", 0))]))
	if not _open_lessons(sid, role).is_empty():
		choices.append(_choice(_line(sid, "lesson_ask"), "sect:lessons:" + sid))
	choices.append_array(_chore_choices(sid, role))
	choices.append_array(extra)
	if choices.is_empty():
		return _make_dialogue(npc, pages)
	choices.append(_farewell())
	return _make_dialogue(npc, pages, choices)


func _daily_choices(sid: String, role: String) -> Array:
	var out: Array = []
	if not sect_manager.is_member(sid) or sect_manager.is_confined(sid):
		return out
	for did in _undone_dailies(sid):
		if _daily_npc_role(sid, did) == role:
			out.append(_choice(field.label(sid, did), "sect:daily_open:%s:%s" % [sid, did]))
	return out


func _gatekeeper_dialogue(sid: String, npc: String) -> String:
	var status := _status(sid)
	var sst := sect_manager.get_state(sid)
	if status == SectManager.STATUS_MEMBER:
		return _member_dialogue(sid, npc, "gatekeeper", [_line(sid, "gate_arc" if _arc_running(sid) else "gate_member")])
	if status == SectManager.STATUS_GRADUATED:
		return _member_dialogue(sid, npc, "gatekeeper", [_line(sid, "gate_graduated")])
	if status == SectManager.STATUS_BETRAYED:
		return _make_dialogue(npc, [_line(sid, "gate_betrayed")])
	if status == SectManager.STATUS_EXPELLED:
		return _make_dialogue(npc, [_line(sid, "gate_expelled")])
	if not sect_manager.can_enter(sid)["ok"]:
		return _make_dialogue(npc, [_line(sid, "gate_refuse_entry")])
	var other := sect_manager.active_sect_id()
	if other != "" and other != sid:
		return _make_dialogue(npc, [_line(sid, "gate_other_sect")])
	if guest.has_master():
		return _make_dialogue(npc, [str(guest.cfg(sid).get("has_master_line", _line(sid, "gate_other_sect")))], guest.offer(sid))
	if bool(sst.get("trial_passed", false)):
		return _make_dialogue(npc, [_line(sid, "gate_trial_passed")])
	return _make_dialogue(npc, [_line(sid, "gate_greet"), str(_trial_step(sid).get("gate_line", ""))], guest.offer(sid))


## 上山暗考走到哪一步了：第一条成立的算数，给守山弟子的话和今日指引用
func _trial_step(sid: String) -> Dictionary:
	for step: Dictionary in (content[sid].get("trial", {}) as Dictionary).get("steps", []):
		if conditions != null and conditions.test(step["cond"]):
			return step
	return {}


## 师姐的话全在内容数据里：第一条成立的那组
func _senior_dialogue(sid: String, npc: String) -> String:
	for talk: Dictionary in content[sid].get("senior_talk", []):
		if conditions != null and conditions.test(talk["cond"]):
			var choices: Array = []
			for c: Dictionary in talk.get("choices", []):
				choices.append(_choice(str(c["label"]), str(c.get("action", ""))))
			if choices.is_empty(): # 话里已经有选项的是剧情，不插进去
				choices.append_array(side.choices(sid, "senior"))
				var small := month_events.current(sid, "senior")
				if not small.is_empty():
					choices.append(_choice(str(small["label"]), "sect:event_open:" + sid))
				if not _open_lessons(sid, "senior").is_empty():
					choices.append(_choice(_line(sid, "lesson_ask"), "sect:lessons:" + sid))
					choices.append_array(_chore_choices(sid, "senior"))
				if not choices.is_empty():
					choices.append(_farewell())
			return _make_dialogue(npc, talk["pages"], choices)
	return ""


func _master_dialogue(sid: String, npc: String) -> String:
	var status := _status(sid)
	if status == SectManager.STATUS_GRADUATED:
		var vigil: Dictionary = content[sid].get("vigil", {})
		var ask: Array = [] if vigil.is_empty() or str(get_story(sid)["insight"]) != "" else [_choice(str(vigil["ask"]), "cutscene:" + str(vigil["scene"]))]
		return _member_dialogue(sid, npc, "master", [str(vigil["offer_line"]) if not ask.is_empty() else _line(sid, "master_graduated")], ask)
	if status == SectManager.STATUS_BETRAYED or status == SectManager.STATUS_EXPELLED:
		return _make_dialogue(npc, [_line(sid, "master_betrayed")])
	if status == SectManager.STATUS_MEMBER:
		sect_manager.try_promote(sid)
		var grad: Dictionary = content[sid].get("graduation", {})
		return _member_dialogue(sid, npc, "master", [_line(sid, "master_member")], [
			_choice(str(grad.get("offer_label", "请求出师")), "sect:grad_start:" + sid),
		])
	if bool(sect_manager.get_state(sid).get("trial_passed", false)):
		return _make_dialogue(npc, [_line(sid, "master_passed")], [
			_choice("弟子前来拜师", "sect:join:" + sid),
			_farewell(),
		])
	return _make_dialogue(npc, [_line(sid, "master_visitor")])


func _enforcer_dialogue(sid: String, npc: String) -> String:
	var status := _status(sid)
	var sst := sect_manager.get_state(sid)
	if status == SectManager.STATUS_BETRAYED and bool(sst.get("hunted", false)):
		return _make_dialogue(npc, [_line(sid, "enforcer_hunt")], _atonement_choices(sid))
	if status == SectManager.STATUS_GRADUATED:
		return _member_dialogue(sid, npc, "enforcer", [_line(sid, "enforcer_graduated")])
	if not sect_manager.is_member(sid):
		return _make_dialogue(npc, [_line(sid, "enforcer_foe" if _is_foe(sid) else ("enforcer_passed" if _awaiting_join(sid) else "enforcer_visitor"))])
	if sect_manager.is_confined(sid):
		return _make_dialogue(npc, [_line(sid, "enforcer_confined")])
	if _arc_running(sid):
		return _make_dialogue(npc, [str((content[sid].get("arc", {}) as Dictionary).get("enforcer_away_line", ""))])
	var today := sect_manager.dispatch_dailies(sid)
	var parts: Array[String] = []
	var choices: Array = []
	var sd := sect_manager.get_sect(sid)
	var undone := _undone_dailies(sid)
	for did in today:
		if undone.has(did):
			var here := _daily_npc_role(sid, did) == "enforcer" # 差事就在他手上，不能叫人去找他自己
			parts.append("%s，%s。" % [sd.get_daily(did).label, _line(sid, "duty_with_me") if here else "去" + daily_place(sid, did)])
	var pages: Array = []
	if parts.is_empty():
		pages.append(_line(sid, "enforcer_no_dailies"))
	else:
		pages.append(_line(sid, "enforcer_member"))
		for p in parts:
			pages.append(p)
	var arc: Dictionary = content[sid].get("arc", {})
	var stage := int(get_story(sid).get("arc_stage", ARC_NONE))
	if stage == ARC_NONE:
		if can_sign_up(sid):
			choices.append(_choice(str(arc.get("offer_label", "门派大事")), "sect:arc_start:" + sid))
		elif not bool(sst.get("arc_resolved", false)):
			var gate := sect_manager.can_trigger_arc(sid)
			pages.append(str(arc.get("almost_line" if gate["ok"] else ("early_line" if gate["reason"] == "too_soon" else "locked_line"), "")))
	elif stage == ARC_PREP:
		pages.append(str(arc.get("in_progress_line", "")))
	return _member_dialogue(sid, npc, "enforcer", pages, choices)


func _steward_dialogue(sid: String, npc: String) -> String:
	var graduated := _status(sid) == SectManager.STATUS_GRADUATED
	if not sect_manager.is_member(sid) and not graduated:
		return _make_dialogue(npc, [_line(sid, "steward_foe" if _is_foe(sid) else ("steward_passed" if _awaiting_join(sid) else "steward_visitor"))])
	var pages: Array = [_line(sid, "steward_graduated" if graduated else "steward_member")]
	var choices: Array = []
	var stw: Dictionary = content[sid].get("steward", {})
	if sect_manager.is_suspended(sid, str(stw.get("privilege", ""))):
		pages.append(_line(sid, "steward_suspended"))
	var arc: Dictionary = content[sid].get("arc", {})
	if _has_open_clues(sid):
		var inv: Dictionary = arc.get("investigation", {})
		choices.append(_choice(str(inv.get("offer_label", "查案")), "sect:inv_menu:" + sid))
	if _can_claim_free_pill(sid):
		choices.append(_choice(str((stw.get("prosper_gift", {}) as Dictionary).get("label", "领取")), "sect:free_pill:" + sid))
	return _member_dialogue(sid, npc, "steward", pages, choices)


## 登册的门槛：声望、身份够了，铺垫的那段剧情也演过了
func can_sign_up(sid: String) -> bool:
	var need: Variant = (content[sid].get("arc", {}) as Dictionary).get("cond", [])
	return int(get_story(sid).get("arc_stage", ARC_NONE)) == ARC_NONE and sect_manager.can_trigger_arc(sid)["ok"] and (conditions == null or conditions.test(need))


## 擂台开打到对质落定这几天：执法师兄不在，差事也停了
func _arc_running(sid: String) -> bool:
	return sect_manager.is_member(sid) and int(get_story(sid).get("arc_stage", ARC_NONE)) in [ARC_ARENA, ARC_VERDICT]


func _has_open_clues(sid: String) -> bool:
	var all: Array = ((content[sid].get("arc", {}) as Dictionary).get("investigation", {}) as Dictionary).get("clues", [])
	return _arc_running(sid) and (get_story(sid).get("clues", []) as Array).size() < all.size()


func _can_claim_free_pill(sid: String) -> bool:
	if sect_manager.get_sect(sid).arc_prosper_flags.is_empty() or sect_manager.get_fortune(sid) != SectManager.FORTUNE_PROSPER:
		return false
	var stw: Dictionary = content[sid].get("steward", {})
	if (stw.get("prosper_gift", {}) as Dictionary).is_empty():
		return false
	if not sect_manager.is_privilege_available(sid, str(stw.get("privilege", ""))):
		return false
	return not _this_month(int(get_story(sid).get("free_pill_day", -1)))


# ------------------------------------------------------------------ 设施

func facility_prompt(region_id: String, facility_id: String, default_label: String) -> String:
	var sid := _sect_for_region(region_id)
	if sid == "":
		return default_label
	var c: Dictionary = content[sid]
	var rest: Dictionary = c.get("rest", {})
	if facility_id == str(rest.get("facility", "")):
		return str(rest.get("confined_prompt" if sect_manager.is_confined(sid) else ("prompt" if _rest_days(sid) > 1 else "prompt_night"), default_label))
	if (rest.get("beds", {}) as Dictionary).has(facility_id):
		return str(_rest_cfg(sid, facility_id).get("prompt_night", default_label))
	if (c.get("chests", {}) as Dictionary).has(facility_id):
		return _chest_prompt(sid, facility_id)
	var fac_labels: Dictionary = c.get("facilities", {})
	if not fac_labels.has(facility_id):
		return ""
	var label := str(fac_labels[facility_id])
	if not sect_manager.is_member(sid):
		return label
	var arena: Dictionary = (c.get("arc", {}) as Dictionary).get("arena", {})
	if int(get_story(sid).get("arc_stage", 0)) == ARC_ARENA and facility_id == str(arena.get("facility", "")):
		return "%s · %s" % [label, str(arena.get("offer_label", "上擂台"))]
	for did in _undone_dailies(sid):
		if str(((c.get("dailies", {}) as Dictionary).get(did, {}) as Dictionary).get("facility", "")) == facility_id:
			return "%s · %s" % [label, sect_manager.get_sect(sid).get_daily(did).label]
	return label


func _sect_for_region(region_id: String) -> String:
	for sid in content_order:
		if ((content[sid] as Dictionary).get("region_ids", []) as Array).has(region_id):
			return sid
	return ""


func _on_region_point(region_id: String, facility_id: String) -> void:
	interact_facility(region_id, facility_id)


## 设施交互：静坐过月 / 日常小抉择 / 擂台。返回打开了对话或做了事
func interact_facility(region_id: String, facility_id: String) -> bool:
	var sid := _sect_for_region(region_id)
	if sid == "" or sect_manager == null:
		return false
	if facility_id.begins_with(SectFieldDuty.ID_PREFIX):
		return field.interact(region_id, facility_id)
	var c: Dictionary = content[sid]
	var rest: Dictionary = c.get("rest", {})
	if facility_id == str(rest.get("facility", "")):
		return rest_one_day(sid)
	if (rest.get("beds", {}) as Dictionary).has(facility_id):
		# 床铺给自家弟子和做客的人睡；思过的人得去静室面壁
		if not _is_disciple(sid) and not guest.is_guest(sid):
			_toast(_line(sid, "facility_locked"))
			return true
		if sect_manager.is_confined(sid):
			_toast(str(_rest_cfg(sid, facility_id).get("confined_refuse", _line(sid, "facility_confined"))))
			return true
		return rest_one_day(sid, false, facility_id)
	if (c.get("chests", {}) as Dictionary).has(facility_id):
		return _open_chest(sid, facility_id)
	var fac_labels: Dictionary = c.get("facilities", {})
	if not fac_labels.has(facility_id):
		return false
	var label := str(fac_labels[facility_id])
	if not sect_manager.is_member(sid):
		_toast(_line(sid, "facility_locked"))
		return true
	if sect_manager.is_confined(sid):
		_toast(_line(sid, "facility_confined"))
		return true
	var arena: Dictionary = (c.get("arc", {}) as Dictionary).get("arena", {})
	if int(get_story(sid).get("arc_stage", 0)) == ARC_ARENA and facility_id == str(arena.get("facility", "")):
		var now := _current_bout(sid)
		if bool(get_story(sid)["arena_half"]) and _play_scene(now.get("second", {}), "scene") or _play_scene(now, "intro_scene"):
			return true
		return _open_facility_dialogue(label, _arena_begin_pages(sid))
	if _arc_running(sid):
		_toast(str((c.get("arc", {}) as Dictionary).get("chores_line", "")))
		return true
	var dailies: Dictionary = c.get("dailies", {})
	if not _this_month(int(sect_manager.get_state(sid).get("dispatch_day", -1))): # 差事只在派差的人那里领，走到地方不会自己冒出来
		_toast(_line(sid, "facility_unclaimed"))
		return true
	var undone := _undone_dailies(sid)
	var said := ""
	for did in sect_manager.get_state(sid).get("dailies_today", []):
		if str((dailies.get(did, {}) as Dictionary).get("facility", "")) != facility_id:
			continue
		if undone.has(did):
			_speaker_override = label
			var did_dlg := _daily_dialogue("", sid, did)
			_speaker_override = ""
			return dq != null and did_dlg != "" and dq.open_dialogue("", did_dlg)
		if _daily_failed_today(sid, did):
			said = _grade_line(sid, "fail")
		elif (sect_manager.get_state(sid)["dailies_done"] as Array).has(did):
			said = _line(sid, "facility_done")
		else: # 没挑它：要么已经办够了，要么最后一件正走着
			said = _line(sid, "field_busy") if _dailies_left(sid) > 0 else _reason_text(sid, "month_full")
	_toast(said if said != "" else _line(sid, "facility_idle"))
	return true


func _open_facility_dialogue(label: String, spec: Dictionary) -> bool:
	if dq == null or spec.is_empty():
		return false
	_speaker_override = str(spec.get("speaker", label))
	var did := _make_dialogue("", spec.get("pages", []), spec.get("choices", []), str(spec.get("tail", "")))
	_speaker_override = ""
	return did != "" and dq.open_dialogue("", did)


## 过夜的文案：静室是默认，床铺在 rest.beds 里只写不一样的几句
func _rest_cfg(sid: String, bed: String = "") -> Dictionary:
	var rest: Dictionary = content[sid].get("rest", {})
	return ((rest.get("beds", {}) as Dictionary).get(bed, {}) as Dictionary).merged(rest)


## 歇一回过几天：床铺永远是一夜；静室坐到下个月初一。刚入门头一晚、大典那几日，还有不在门里的人，静室也只过一夜
func _rest_days(sid: String, bed: String = "") -> int:
	if bed != "":
		return 1
	var to_next := sect_manager.month_start() - _today()
	if sect_manager.is_confined(sid) or _status(sid) == SectManager.STATUS_GRADUATED or guest.is_guest(sid):
		return to_next
	if not sect_manager.is_member(sid) or int(sect_manager.get_state(sid).get("joined_day", 0)) == _today() or int(get_story(sid)["arc_stage"]) in ARC_DAYS:
		return 1
	return to_next


## 闭关：这个月一件差事都没办，就能关起门来参悟一门武功，出关时升一重（只在静室，头一晚和大典那几日不行）
func _can_seclude(sid: String, bed: String = "") -> bool:
	return _month_is_free(sid, bed) and content[sid].get("rest", {}).has("seclude") and not _seclude_arts(sid).is_empty()


## 读经：和闭关一样要腾出一整个月，两样只能挑一样。学识到顶了就不用读了
func _can_read(sid: String, bed: String = "") -> bool:
	return _month_is_free(sid, bed) and content[sid].get("rest", {}).has("read") and int(_game_get("knowledge_level", 1)) < KNOWLEDGE_TOP


func _month_is_free(sid: String, bed: String) -> bool:
	if bed != "" or not _is_disciple(sid) or sect_manager.is_confined(sid):
		return false
	if _status(sid) == SectManager.STATUS_MEMBER and (int(sect_manager.get_state(sid)["joined_day"]) == _today() or int(get_story(sid)["arc_stage"]) in ARC_DAYS or _worked_this_month(sid) or _failed_this_month(sid)):
		return false
	return true


func _failed_this_month(sid: String) -> bool:
	return (get_story(sid)["daily_failed"] as Dictionary).values().any(func(d: Variant) -> bool: return _this_month(int(d)))


## 闭关能参悟的武功：学会了、还没到顶的。关起门来最多悟到 seclude.max_rank 重，再往上要靠历练
func _seclude_arts(sid: String) -> Array[String]:
	var out: Array[String] = []
	if martial == null or not martial.has_method("raise_rank"):
		return out
	var top := int((content[sid]["rest"]["seclude"] as Dictionary)["max_rank"])
	for art: String in (martial.learned_internal_ranks as Dictionary).keys() + (martial.learned_skill_ranks as Dictionary).keys():
		if martial.can_raise(art) and _art_rank(art) < top:
			out.append(art)
	return out


## 挑哪一门闭关，一页几门，多了翻页
func _seclude_menu(sid: String, page: int) -> bool:
	const PER_PAGE := 5
	var arts := _seclude_arts(sid)
	var cfg: Dictionary = content[sid]["rest"]["seclude"]
	if not _can_seclude(sid) or arts.is_empty():
		return false
	var choices: Array = []
	var from := posmod(page * PER_PAGE, ceili(arts.size() / float(PER_PAGE)) * PER_PAGE)
	for art in arts.slice(from, from + PER_PAGE):
		choices.append(_choice("%s（%s重升%s重）" % [martial.display_name_of(art), _num(_art_rank(art)), _num(_art_rank(art) + 1)], "sect:seclude_go:%s:%s" % [sid, art]))
	if arts.size() > PER_PAGE:
		choices.append(_choice(str(cfg["more_label"]), "sect:seclude:%s:%d" % [sid, page + 1]))
	choices.append(_choice(str(cfg["back_label"])))
	return _open_facility_dialogue(str(content[sid]["rest"]["label"]), {"pages": [str(cfg["pick"])], "choices": choices})


static func _num(n: int) -> String:
	return ["零", "一", "二", "三", "四", "五", "六", "七", "八", "九", "十"][clampi(n, 0, 10)]


## 在静室静坐（bed 不空时是睡床铺）：气力回满（思过期间也在静室过日子）。
## 差事会跟着过去的先问一句；这个月还没办差的，可以改成闭关参悟 art 这门武功，art 是 READ 就是读一个月的经
func rest_one_day(sid: String, confirmed: bool = false, bed: String = "", art: String = "") -> bool:
	if game_state == null:
		return false
	var rest := _rest_cfg(sid, bed)
	var span := _rest_days(sid, bed)
	if not confirmed and not sect_manager.is_confined(sid):
		var left := _dailies_left(sid)
		var lost := left > 0 and not _this_month(_today() + span)
		var seclude := _can_seclude(sid, bed)
		var read := _can_read(sid, bed)
		if lost or seclude or read:
			var choices: Array = [_choice(str(rest["rest_label" if span > 1 else "rest_label_night"]), "sect:rest:%s:%s" % [sid, bed])]
			if seclude:
				choices.append(_choice(str(rest["seclude"]["label"]), "sect:seclude:%s:0" % sid))
			if read:
				choices.append(_choice(str(rest["read"]["label"]), "sect:read:%s" % sid))
			choices.append(_choice(str(rest["stay_label" if lost else "leave_label"])))
			return _open_facility_dialogue(str(rest["label"]), {"pages": [str(rest["undone_line"]) % left if lost else str(rest["free_ask"])], "choices": choices})
	if art != "" and not (_can_read(sid, bed) if art == READ else _can_seclude(sid, bed) and _seclude_arts(sid).has(art)):
		return false
	if guest.on_rest(sid) or side.on_rest(sid, bed, art): # 夜里有事，演完再睡
		return true
	if day_curtain.is_valid():
		day_curtain.call(_pass_night.bind(sid, bed, span, art), span)
	else:
		_pass_night(sid, bed, span, art)
	return true


## 过到若干天后的辰时
func _pass_night(sid: String, bed: String = "", days: int = 1, art: String = "") -> void:
	var rest := _rest_cfg(sid, bed)
	var line := str(rest["line" if days > 1 else "line_night"])
	if sect_manager.is_confined(sid):
		line = str(rest["confined_line"])
	elif art != "":
		line = str(rest["read" if art == READ else "seclude"]["line"])
	# 这个月办过差事，静坐时把手上的功夫理一遍；什么都没干，光坐着不长进
	var mp := int(rest.get("martial_points", 0)) if bed == "" and not _this_month(_today() + days) and art == "" and _worked_this_month(sid) else 0
	_to_morning_after(days)
	if game_state.has_method("modify_stamina"):
		game_state.call("modify_stamina", int(_game_get("max_stamina", 100)))
	_toast(line)
	if art == READ and game_state.has_method("advance_knowledge_progressive"):
		var knew := int(_game_get("knowledge_level", 1))
		game_state.call("advance_knowledge_progressive", GameStateStore.STUDY_KEY, int(rest["read"]["study"]))
		_queue_toast(_study_text(knew))
	var had: int = martial.get_total_meridian_points_earned() if art not in ["", READ] else 0
	if art not in ["", READ] and martial.raise_rank(art):
		var got: int = martial.get_total_meridian_points_earned() - had
		_queue_toast("「%s」升到第%s重%s" % [martial.display_name_of(art), _num(_art_rank(art)), "，经脉点 +%d" % got if got > 0 else ""])
	if mp > 0 and game_state.has_method("add_martial_points"):
		game_state.call("add_martial_points", mp)
		_queue_toast(_gain_text(0, 0, mp))
	_emit(sid, "rested", {"day": _today(), "art": art})


func _worked_this_month(sid: String) -> bool:
	var sst := sect_manager.get_state(sid)
	return guest.worked(sid) or sect_manager.is_member(sid) and _this_month(int(sst.get("dispatch_day", -1))) and not (sst.get("dailies_done", []) as Array).is_empty()


func _to_morning_after(days: int) -> void:
	if game_state == null:
		return
	for sid: String in story: # 夜里的差事睡过去就断了，差事还在，得重新领命
		if field.is_night(sid):
			get_story(sid)["field"] = {}
	if game_state.has_method("advance_shichen"):
		var cal: Dictionary = _game_get("world_calendar", {})
		game_state.call("advance_shichen", 12 * days - int(cal.get("shichen_index", MORNING_SHICHEN)) + MORNING_SHICHEN)
	elif game_state.has_method("advance_day"):
		game_state.call("advance_day", days)
	else:
		sect_manager.advance_day(days)


# ------------------------------------------------------------------ 今日指引（任务 #58）

## 眼下该做什么，一句话。只在门派自己的地界上说
func day_hint(region_id: String) -> String:
	var sid := _sect_for_region(region_id)
	if sid == "" or sect_manager == null:
		return ""
	var g: Dictionary = content[sid].get("guide", {})
	var st := get_story(sid)
	var sst := sect_manager.get_state(sid)
	match _status(sid):
		SectManager.STATUS_NONE:
			if not sect_manager.can_enter(sid)["ok"] or sect_manager.active_sect_id() != "":
				return ""
			if guest.is_guest(sid):
				return guest.hint(sid)
			if guest.has_master():
				return ""
			if bool(sst.get("trial_passed", false)):
				return str(g.get("join", ""))
			return str(_trial_step(sid).get("guide", ""))
		SectManager.STATUS_MEMBER:
			pass
		_:
			return ""
	if sect_manager.is_confined(sid):
		return str(g.get("confined", "%s")) % SectManager.months_text(int(sst.get("confined_until", 0)) - _today())
	var stage := int(st.get("arc_stage", ARC_NONE))
	if check_cond(sid + ":arc_day"):
		return str(g.get("arc_day", ""))
	if stage == ARC_VERDICT:
		return str(g.get("verdict", ""))
	if stage == ARC_ARENA:
		return str(g.get("arena", ""))
	if not _this_month(int(sst.get("dispatch_day", -1))):
		return str(g.get("claim", ""))
	if not field.state(sid).is_empty():
		return field.hint(sid)
	var undone := _undone_dailies(sid)
	if not undone.is_empty():
		var left := _dailies_left(sid)
		var total := mini(sect_manager.get_sect(sid).daily_slots_per_month, (sst.get("dailies_today", []) as Array).size())
		if undone.size() > left:
			return "差事 %d/%d，任挑：%s" % [total - left, total, "、".join(undone.map(func(id: String) -> String: return sect_manager.get_sect(sid).get_daily(id).label))]
		return "差事 %d/%d：%s，去%s" % [total - left, total, sect_manager.get_sect(sid).get_daily(undone[0]).label, daily_place(sid, undone[0])]
	if can_sign_up(sid):
		return str(g.get("arc", ""))
	for role in ["gatekeeper", "master", "enforcer", "steward"]:
		if not _claimable_gifts(sid, role).is_empty():
			return str(g.get("gift", "%s")) % str((content[sid].get("role_places", {}) as Dictionary).get(role, ""))
	if sect_manager.check_graduation(sid)["ok"] and int(st.get("grad_retry_day", 0)) <= _today():
		return str(g.get("graduate", ""))
	if sect_manager.check_graduation(sid)["reason"] == "art_too_low":
		return str(g.get("grad_art", ""))
	var small := month_events.current(sid)
	if not small.is_empty():
		return str(g.get("month_event", "%s")) % str((content[sid].get("role_places", {}) as Dictionary).get(str(small["npc"]), ""))
	return str(g.get("rest" if _rest_days(sid) > 1 else "rest_night", ""))


func _on_flag_changed() -> void:
	refresh_day_guide()
	if dq != null: # 陪师姐练完早课，头顶的 ！ 要跟着收
		dq.refresh_npc_indicators()


func refresh_day_guide() -> void:
	if sect_manager != null:
		field.sync()
		if not _importing:
			_sync_meridian_gifts()
	var text := day_hint(router.current_region_id) if router != null else ""
	if text != _day_guide:
		_day_guide = text
		day_guide_changed.emit(text)
	if dq != null:
		dq.refresh_tracker()


## 门派大事送的经脉点：升内门、办完大典、观摩过祖师像
func _sync_meridian_gifts() -> void:
	if martial == null or not martial.has_method("sync_story_points"):
		return
	var pts: Dictionary = (martial as MartialMeridianSystem).rules["story_points"]
	var total := 0
	for sid in content_order:
		if _status(sid) == SectManager.STATUS_NONE:
			total += guest.meridian_gifts(sid, pts)
			continue
		total += int(pts["inner"]) * int(sect_manager._rank_at_least(sid, "inner"))
		total += int(pts["arc"]) * int(sect_manager.get_state(sid)["arc_resolved"])
		total += int(pts["insight"]) * int(str(get_story(sid)["insight"]) != "")
	martial.call("sync_story_points", total)


## 这件差事在哪办：设施名，或者找谁
func daily_place(sid: String, did: String) -> String:
	var c: Dictionary = content.get(sid, {}) # 还没做内容的门派返回空
	var dc: Dictionary = (c.get("dailies", {}) as Dictionary).get(did, {})
	var fac := str(dc.get("facility", ""))
	if fac != "":
		return str((c.get("facilities", {}) as Dictionary).get(fac, fac))
	return str((c.get("role_places", {}) as Dictionary).get(str(dc.get("npc", "")), ""))


# ------------------------------------------------------------------ 声望赏赐（任务 #57）

## 声望到档、还没领、没被门规停用的赏赐
func _claimable_gifts(sid: String, role: String) -> Array:
	var out: Array = []
	var status := _status(sid)
	if status != SectManager.STATUS_MEMBER and status != SectManager.STATUS_GRADUATED:
		return out
	for g in content[sid].get("renown_gifts", []):
		var gd: Dictionary = g
		var at := int(gd.get("at", 0))
		if str(gd.get("npc", "")) != role:
			continue
		if (get_story(sid).get("gifts_claimed", []) as Array).has(at) or sect_manager.get_renown(sid) < at:
			continue
		var priv := str(gd.get("privilege", ""))
		if priv == "" or sect_manager.is_privilege_available(sid, priv):
			out.append(gd)
	return out


## 声望够了、还没学会的武功；还差条件的也列出来，灰着写明差什么
func _open_lessons(sid: String, role: String) -> Array:
	var status := _status(sid)
	if martial == null or sect_manager.is_confined(sid) or (status != SectManager.STATUS_MEMBER and status != SectManager.STATUS_GRADUATED):
		return []
	return (content[sid].get("lessons", []) as Array).filter(func(l: Dictionary) -> bool:
		# quiet：条件没到不列出来，免得还没演到就露了底
		if bool(l.get("quiet", false)) and (conditions == null or not conditions.test(l["cond"])):
			return false
		return str(l["npc"]) == role and sect_manager.get_renown(sid) >= int(l["at"]) and not martial.is_learned(str(l["learn"])))


func _lesson_choices(sid: String, role: String) -> Array:
	var out: Array = []
	for l: Dictionary in _open_lessons(sid, role):
		var price := "%d 武学点" % int(l["cost"]) if int(l["cost"]) > 0 else "不用武学点"
		var c := _choice("%s（%s）" % [martial.display_name_of(str(l["learn"])), price], "sect:learn:%s:%s" % [sid, l["learn"]])
		var block := _lesson_block(sid, l)
		if not block.is_empty():
			c.merge({"disabled": true, "hint": block["hint"]})
		out.append(c)
		if _can_call_match(sid, l):
			out.append(_choice(str(l["beat_ask"]), "sect:match:%s:%s" % [sid, l["learn"]]))
	out.append_array(_chore_choices(sid, role, true))
	out.append(_farewell())
	return out


## 要先打赢才教的，可以当场请人来比，不用等差事派到
func _can_call_match(sid: String, l: Dictionary) -> bool:
	return l.has("beat_ask") and sect_manager.is_member(sid) and not _arc_running(sid) and not (get_story(sid)["beaten"] as Array).has(str(l["beat"]))


func _can_learn_any(sid: String, role: String) -> bool:
	return _open_lessons(sid, role).any(func(l: Dictionary) -> bool: return _lesson_block(sid, l).is_empty())


## 这门武功眼下还差什么：hint 写在灰掉的选项上，line 是师父嘴里的话，ask 为真是他开口要人帮忙。不差就返回空字典
func _lesson_block(sid: String, l: Dictionary) -> Dictionary:
	var graduated := _status(sid) == SectManager.STATUS_GRADUATED
	# 出师的人接不到门里的切磋和差事了，不再要他先打赢、先帮忙
	if l.has("beat") and not graduated and not (get_story(sid)["beaten"] as Array).has(str(l["beat"])):
		return {"hint": str(l["beat_hint"]), "line": str(l["beat_line"])}
	if l.has("chore") and not graduated and _chore_count(sid, l) < int(l["chore"][1]):
		return {"hint": "先" + _chore_text(sid, l), "line": str(l["chore_line"]), "ask": true}
	# grad_free：条件是在籍时才有的剧情，出师的人不用再满足
	if l.has("cond") and not (bool(l.get("grad_free", false)) and graduated) and (conditions == null or not conditions.test(l["cond"])):
		return {"hint": str(l.get("cond_hint", "")), "line": str(l["cond_line"]), "ask": l.has("practice")}
	if l.has("need") and _art_rank(str(l["need"][0])) < int(l["need"][1]):
		return {"hint": "%s要练到第 %d 重" % [martial.display_name_of(str(l["need"][0])), int(l["need"][1])], "line": str(l["need_line"])}
	var have := int(_game_get("martial_points", 0))
	if game_state == null or have < int(l["cost"]):
		return {"hint": "武学点还差 %d" % (int(l["cost"]) - have), "line": _line(sid, "lesson_poor")}
	return {}


# ------------------------------------------------------------------ 学武功前要帮的忙（任务 #97）

func _chore_count(sid: String, l: Dictionary) -> int:
	return mini(int((get_story(sid)["daily_seen"] as Dictionary).get(str(l["chore"][0]), 0)), int(l["chore"][1]))


## 「理药材 1/3」
func _chore_text(sid: String, l: Dictionary) -> String:
	return "%s %d/%d" % [str(l["chore_label"]), _chore_count(sid, l), int(l["chore"][1])]


## 这个月已经帮过一回：专门去的，或者正好派到、办过了的差事
func _chore_done_today(sid: String, did: String) -> bool:
	var sst := sect_manager.get_state(sid)
	var dispatched := _this_month(int(sst.get("dispatch_day", -1))) and (sst.get("dailies_done", []) as Array).has(did)
	return _this_month(int((get_story(sid)["chore_day"] as Dictionary).get(did, -1))) or dispatched or _daily_failed_today(sid, did)


func _is_asked(sid: String, l: Dictionary) -> bool:
	return (get_story(sid)["asked"] as Array).has(str(l["learn"]))


## 听过要求、忙还没帮完的武功
func _open_chores(sid: String) -> Array:
	var out: Array = []
	if not sect_manager.is_member(sid) or _arc_running(sid):
		return out
	for role: String in content[sid].get("roles", {}):
		for l: Dictionary in _open_lessons(sid, role):
			if _is_asked(sid, l) and bool(_lesson_block(sid, l).get("ask", false)):
				out.append(l)
	return out


## 直接去帮忙的选项。同一件事今天正好派了差，主对话里已经有那一项，只在学武功的菜单里（in_menu）再列
func _chore_choices(sid: String, role: String, in_menu: bool = false) -> Array:
	var out: Array = []
	for l: Dictionary in _open_chores(sid):
		if str(l["npc"]) != role:
			continue
		if not l.has("chore"):
			out.append(_choice(str(l["practice"]["label"]), "sect:practice:%s:%s" % [sid, l["learn"]]))
			continue
		var did := str(l["chore"][0])
		if _undone_dailies(sid).has(did):
			if in_menu:
				out.append(_choice(_chore_text(sid, l), "sect:daily_open:%s:%s" % [sid, did]))
			continue
		var c := _choice(_chore_text(sid, l), "sect:chore:%s:%s" % [sid, l["learn"]])
		if _chore_done_today(sid, did):
			c.merge({"disabled": true, "hint": "这个月帮过了，下月再来"})
		out.append(c)
	return out


func _lesson_of(sid: String, art: String) -> Dictionary:
	for l: Dictionary in content[sid].get("lessons", []):
		if str(l["learn"]) == art:
			return l
	return {}


## 右上角任务下面的小事：帮忙做到第几回、去哪做；做够了就提醒回去学
func side_tasks() -> Array:
	var out: Array = []
	if sect_manager == null or martial == null:
		return out
	for sid: String in content_order:
		var places: Dictionary = content[sid].get("role_places", {})
		for l: Dictionary in _open_chores(sid):
			var place := str(places.get(str(l["npc"]), ""))
			if not l.has("chore"):
				out.append({"title": str(l["practice"]["label"]) + " 0/1", "step": "去" + place})
			elif _chore_done_today(sid, str(l["chore"][0])):
				out.append({"title": _chore_text(sid, l), "step": "这个月帮过了，下月再去" + place})
			else:
				out.append({"title": _chore_text(sid, l), "step": "一月一回，去" + place})
		if not sect_manager.is_member(sid) or _arc_running(sid):
			continue
		out.append_array(side.tasks(sid))
		for role: String in content[sid].get("roles", {}):
			for l: Dictionary in _open_lessons(sid, role):
				if _is_asked(sid, l) and _lesson_block(sid, l).is_empty():
					out.append({"title": "学" + martial.display_name_of(str(l["learn"])), "step": "忙帮完了，去" + str(places.get(role, ""))})
	return out


## 为学武功去帮一回忙：情景和差事共用，不算当日差事，也没有赏钱
func resolve_chore(sid: String, art: String, option_idx: int) -> Dictionary:
	var l := _lesson_of(sid, art)
	if not _open_chores(sid).has(l) or not l.has("chore"):
		return {"ok": false, "pages": []}
	var did := str(l["chore"][0])
	var opts: Array = daily_scene(sid, did).get("options", [])
	if _chore_done_today(sid, did) or option_idx < 0 or option_idx >= opts.size():
		return {"ok": false, "pages": []}
	var pages: Array = [str((opts[option_idx] as Dictionary).get("line", ""))]
	var good := str((opts[option_idx] as Dictionary).get("grade", "")) != "fail"
	_note_scene(sid, did, str((opts[option_idx] as Dictionary).get("grade", "")))
	_after_daily(sid, did, good)
	(get_story(sid)["chore_day"] as Dictionary)[did] = _today()
	if good:
		(get_story(sid)["chore_ok_day"] as Dictionary)[did] = _today()
	var done := _chore_count(sid, l) >= int(l["chore"][1])
	if done:
		pages.append(str(l["chore_done_line"]))
	_emit(sid, "chore_done", {"art": art, "done": done})
	return {"ok": true, "done": done, "pages": pages, "gain": ("" if good else "这回没帮上忙 · ") + _chore_text(sid, l)}


## 打开学武功的菜单时，师父先开口说缺什么：要人帮忙的记下来，往后任务栏里有它。
## 有别的能学就不念叨打擂、攒点数这些
func _ask_for_help(sid: String, role: String) -> Array:
	var out: Array = []
	var asked: Array = get_story(sid)["asked"]
	for l: Dictionary in _open_lessons(sid, role):
		var block := _lesson_block(sid, l)
		if bool(block.get("ask", false)):
			out.append(str(block["line"]))
			if not _is_asked(sid, l) and sect_manager.is_member(sid):
				asked.append(str(l["learn"]))
				_emit(sid, "help_asked", {"art": l["learn"]})
		elif not block.is_empty() and out.is_empty() and not _can_learn_any(sid, role):
			out.append(str(block["line"]))
	return out


func _art_rank(art: String) -> int:
	return maxi(martial.get_skill_rank(art), martial.get_internal_rank(art))


## 花武学点跟门里人学一门武功
func take_lesson(sid: String, role: String, art: String) -> Dictionary:
	for l: Dictionary in _open_lessons(sid, role):
		if str(l["learn"]) != art:
			continue
		var block := _lesson_block(sid, l)
		if not block.is_empty():
			return {"ok": false, "pages": [str(block["line"])]}
		if not martial.learn(art): # 没学成就不扣点
			return {"ok": false, "pages": []}
		game_state.call("spend_martial_points", int(l["cost"]))
		_emit(sid, "lesson_learned", {"art": art})
		return {"ok": true, "pages": [str(l["line"])], "gain": _learned_text(art)}
	return {"ok": false, "pages": []}


# ------------------------------------------------------------------ 不经人教的武功（任务 #95）

func _is_disciple(sid: String) -> bool:
	return _status(sid) in [SectManager.STATUS_MEMBER, SectManager.STATUS_GRADUATED]


func _learned_text(art: String) -> String:
	return "学会了「%s」，可以在武学页面装上。%s" % [martial.display_name_of(art), "剑法要佩剑才能用。" if martial.is_sword_missing(art) else ""]


## 剧情里直接学会一门。已经会了、或者不是门里人就返回 false
func _grant_art(sid: String, art: String) -> bool:
	var visiting := guest.can_grant(sid, art)
	if art == "" or martial == null or not _is_disciple(sid) and not visiting or martial.is_learned(art) or not martial.learn(art):
		return false
	if visiting:
		guest.note_art(sid, art)
	_emit(sid, "lesson_learned", {"art": art})
	return true


## 打赢了从中悟出来的武功，返回新学会的那一条配置
func _learn_from_win(sid: String, encounter: String) -> Dictionary:
	var w: Dictionary = (content[sid].get("win_arts", {}) as Dictionary).get(encounter, {})
	return w if not w.is_empty() and _grant_art(sid, str(w["art"])) else {}


## 打赢后山的野兽：门里人可能悟出武功；出师的人接不到差事，靠这个还能涨声望。返回接没接着演
func _on_beast_beaten(encounter: String) -> bool:
	for sid: String in content_order:
		var gain := int((content[sid].get("graduate_renown", {}) as Dictionary).get(encounter, 0))
		if gain > 0 and _status(sid) == SectManager.STATUS_GRADUATED and sect_manager.grant_renown(sid, gain, "beast:" + encounter) > 0.0:
			_emit(sid, "renown_gained", {"encounter": encounter})
			_queue_toast("%s声望涨了" % sect_manager.get_sect(sid).display_name)
		var w := _learn_from_win(sid, encounter)
		if w.is_empty():
			continue
		if not _play_scene(w, "scene"):
			_open_after_battle(sid, "", [str(w["line"])], [], str(w.get("speaker", "")), _learned_text(str(w["art"])))
		return true
	return false


func _chest_prompt(sid: String, fid: String) -> String:
	return "" if (get_story(sid)["chests"] as Array).has(fid) else str(content[sid]["chests"][fid]["prompt"])


## 箱子：守着的野兽还在就近不了身；里头是一本武功谱，读不读得懂看 manuals
func _open_chest(sid: String, fid: String) -> bool:
	var ch: Dictionary = content[sid]["chests"][fid]
	var st := get_story(sid)
	if (st["chests"] as Array).has(fid):
		return false
	if not _is_disciple(sid) and not guest.is_guest(sid):
		_toast(str(ch["locked_line"]))
		return true
	for ed in router.active_encounters if router != null else []:
		if str(ed.get("encounter_id", "")) == str(ch["guard"]) and router.is_encounter_present(ed):
			_toast(str(ch["guard_line"]))
			return true
	(st["chests"] as Array).append(fid)
	var item := str(ch["item"])
	if game_state != null and game_state.has_method("add_item"):
		game_state.call("add_item", item)
	_refresh_chests()
	_emit(sid, "chest_opened", {"id": fid})
	var pages: Array = [str(ch["line"]), "得到「%s」。" % item]
	var m: Dictionary = (content[sid].get("manuals", {}) as Dictionary).get(item, {})
	if not m.is_empty() and not martial.is_learned(str(m["art"])):
		if not _read_manual(sid, item):
			pages.append(str(m["wait_line"]))
		elif _can_show_lesson(str(m["art"])): # 没有师父，自己照着谱打一遍
			pages.append(str(m["line"]))
			_lesson_show = {"npc": "", "sid": sid, "art": str(m["art"]), "gain": _learned_text(str(m["art"]))}
		else:
			pages.append_array([str(m["line"]), _learned_text(str(m["art"]))])
	if guest.is_guest(sid):
		_queue_toast(str(guest.cfg(sid)["manual"]["keep_toast"]))
	return _open_facility_dialogue(str(ch["label"]), {"pages": pages})


func _read_manual(sid: String, item: String) -> bool:
	var m: Dictionary = content[sid]["manuals"][item]
	return _art_rank(str(m["need"][0])) >= int(m["need"][1]) and _grant_art(sid, str(m["art"]))


## 武功练上去以后，背包里原先读不懂的谱子可能就懂了
func _check_manuals() -> void:
	if martial == null or game_state == null:
		return
	for sid: String in content_order:
		for item: String in content[sid].get("manuals", {}):
			if (_game_get("inventory_items", []) as Array).has(item) and _read_manual(sid, item):
				_queue_toast("%s学会了「%s」" % [str(content[sid]["manuals"][item]["line"]), martial.display_name_of(str(content[sid]["manuals"][item]["art"]))])


## 开过的箱子换成敞着盖的样子
func _refresh_chests() -> void:
	if router == null or not is_instance_valid(router.active_region_node):
		return
	var sid := _sect_for_region(router.current_region_id)
	if sid == "":
		return
	for fid: String in content[sid].get("chests", {}):
		var opened := (get_story(sid)["chests"] as Array).has(fid)
		var base := str(content[sid]["chests"][fid]["node"])
		for row: Array in [[base, not opened], [base + "_Open", opened]]:
			var n := router.active_region_node.find_child(str(row[0]), true, false) as Node3D
			if n != null:
				n.visible = bool(row[1])


## 平日练剑多还是练拳掌内功多：各门超出第一重的重数加起来比，一样多算剑
func insight_side(sid: String) -> String:
	var roots: Dictionary = content[sid]["vigil"]["roots"]
	var sum := {"sword": 0, "fist": 0}
	for side: String in sum:
		for art: String in roots[side]:
			sum[side] += maxi(0, _art_rank(art) - 1)
	return "fist" if int(sum["fist"]) > int(sum["sword"]) else "sword"


## 出师后在祖师像前独坐一夜，悟出一门。已经会了就悟另一门，都会就只是静坐；每人只有一次
func keep_vigil(sid: String) -> String:
	var st := get_story(sid)
	if _status(sid) != SectManager.STATUS_GRADUATED or str(st["insight"]) != "" or (content[sid].get("vigil", {}) as Dictionary).is_empty():
		return ""
	var side := insight_side(sid)
	if martial.is_learned(str(content[sid]["vigil"][side])):
		side = "fist" if side == "sword" else "sword"
	st["insight"] = side if _grant_art(sid, str(content[sid]["vigil"][side])) else "none"
	_to_morning_after(1)
	_emit(sid, "vigil_kept", {"insight": st["insight"]})
	return str(st["insight"])


func claim_gift(sid: String, role: String, at: int) -> Dictionary:
	for g in _claimable_gifts(sid, role):
		var gd: Dictionary = g
		if int(gd.get("at", 0)) == at:
			(get_story(sid)["gifts_claimed"] as Array).append(at)
			var mp := int(gd.get("martial_points", 0))
			var silver := int(gd.get("silver", 0))
			if game_state != null and game_state.has_method("grant_rewards"):
				game_state.call("grant_rewards", mp, silver, 0, "sect_gift:%s:%d" % [sid, at])
			_emit(sid, "gift_claimed", {"at": at})
			return {"ok": true, "pages": [str(gd.get("line", ""))], "gain": _gain_text(0, silver, mp)}
	return {"ok": false, "pages": []}


## 得了多少声望银两由界面提示弹出来，不让人在台词里报数
func _gain_text(renown: int, silver: int, mp: int) -> String:
	var parts: Array[String] = []
	if renown != 0:
		parts.append("声望 %+d" % renown)
	if silver > 0:
		parts.append("银两 +%d" % silver)
	if mp > 0:
		parts.append("武学点 +%d" % mp)
	return " · ".join(parts)


## 读过书之后学识怎么样了：升了说升到几，没升说还差几次。读到顶了就不提
func _study_text(knew: int) -> String:
	var level := int(_game_get("knowledge_level", 1))
	if level > knew:
		return "学识升到 %d" % level
	if level >= KNOWLEDGE_TOP or game_state == null or not game_state.has_method("get_progressive_count"):
		return ""
	return "学识进度 %d/%d" % [game_state.call("get_progressive_count", GameStateStore.STUDY_KEY), level + 1]


# ------------------------------------------------------------------ 日常

## 这个月还能挑的差事。摆出来的比要办的多，办够了数（办砸也算办过）剩下的就不用管；
## 手上正走着一件、又只剩一件的份额，别的先收起来，免得挤掉它
func _undone_dailies(sid: String) -> Array[String]:
	var open := _open_dailies(sid)
	var left := _dailies_left(sid)
	if left <= 0:
		return []
	var busy := str((get_story(sid).get("field", {}) as Dictionary).get("did", ""))
	if left == 1 and open.has(busy):
		open.assign([busy])
	return open


## 这个月还要办几件
func _dailies_left(sid: String) -> int:
	var sst := sect_manager.get_state(sid)
	var today: Array = sst.get("dailies_today", [])
	return mini(sect_manager.get_sect(sid).daily_slots_per_month, today.size()) - (today.size() - _open_dailies(sid).size())


func _open_dailies(sid: String) -> Array[String]:
	var out: Array[String] = []
	if not sect_manager.is_member(sid) or sect_manager.is_confined(sid) or _arc_running(sid):
		return out
	var sst := sect_manager.get_state(sid)
	if not _this_month(int(sst.get("dispatch_day", -1))):
		return out
	for did in sst.get("dailies_today", []):
		if not (sst.get("dailies_done", []) as Array).has(did) and not _daily_failed_today(sid, str(did)):
			out.append(str(did))
	return out


func _daily_npc_role(sid: String, did: String) -> String:
	return str(((content[sid].get("dailies", {}) as Dictionary).get(did, {}) as Dictionary).get("npc", ""))


func _daily_failed_today(sid: String, did: String) -> bool:
	return _this_month(int((get_story(sid).get("daily_failed", {}) as Dictionary).get(did, -1)))


## 这一回轮到哪个情景。以前办差留下的后续先来（隔月才接上，每段只演一回）；
## 平常的每做一回换下一个，全见过才会重来，起点跟着 scene_seed（入门那天）走
func daily_scene(sid: String, did: String) -> Dictionary:
	var scenes: Array = ((content.get(sid, {}).get("dailies", {}) as Dictionary).get(did, {}) as Dictionary).get("scenes", [])
	if scenes.is_empty():
		return {}
	var st := get_story(sid)
	var told: Array = st.get("followups_seen", [])
	for f: Dictionary in _followups(sid, did):
		var key := did + ":" + str(f["id"])
		var pick: Array = (st.get("daily_picks", {}) as Dictionary).get(str(f["follows"][0]), [])
		if not told.has(key) and pick.size() == 2 and str(pick[0]) == str(f["follows"][1]) and not _this_month(int(pick[1])):
			return f
	var seen := int((st.get("daily_seen", {}) as Dictionary).get(did, 0)) - told.filter(func(k: String) -> bool: return k.begins_with(did + ":")).size()
	return scenes[posmod(seen + int(sect_manager.get_state(sid).get("scene_seed", 0)), scenes.size())]


func _followups(sid: String, did: String) -> Array:
	return (((content.get(sid, {}) as Dictionary).get("dailies", {}) as Dictionary).get(did, {}) as Dictionary).get("followups", [])


## 办完（或办砸）一件：记下这一段是怎么收的场，后面的情景照着接。要赶在换下一个情景之前记
func _note_scene(sid: String, did: String, grade: String) -> void:
	var scene := daily_scene(sid, did)
	var key := did + ":" + str(scene.get("id", ""))
	if scene.has("id"):
		get_story(sid)["daily_picks"][key] = [grade, _today()]
	if scene.has("follows"):
		(get_story(sid)["followups_seen"] as Array).append(key)


func _daily_dialogue(npc: String, sid: String, did: String, pick: String = "") -> String:
	if not field.cfg(sid, did).is_empty():
		return field.dialogue(npc, sid, did)
	var scene := daily_scene(sid, did)
	var choices: Array = []
	var opts: Array = scene.get("options", [])
	for i in range(opts.size()):
		choices.append(_choice(str((opts[i] as Dictionary).get("label", "")), "sect:%s:%d" % [pick if pick != "" else "daily_pick:%s:%s" % [sid, did], i]))
	return _make_dialogue(npc, [str(scene.get("prompt", ""))], choices)


func _grade_line(sid: String, grade: String) -> String:
	return str(((content[sid].get("daily_grades", {}) as Dictionary).get(grade, {}) as Dictionary).get("line", ""))


## 日常情景结算：best 额外加声望，ok 照常完成，fail 这个月不能再做，deed 触发门规；
## battle 不在这里结算，返回要打的遭遇，打完再由 _finish_daily 按输赢算
func resolve_daily_choice(sid: String, did: String, option_idx: int) -> Dictionary:
	var opts: Array = daily_scene(sid, did).get("options", [])
	if option_idx < 0 or option_idx >= opts.size():
		return {"ok": false, "reason": "bad_option"}
	if _daily_failed_today(sid, did):
		return {"ok": false, "reason": "failed_today"}
	var opt: Dictionary = opts[option_idx]
	var grade := str(opt.get("grade", "ok"))
	if grade == "battle":
		if not battle_requester.is_valid():
			return _finish_daily(sid, did, "ok")
		return {"ok": true, "battle": str(opt.get("encounter", "")), "daily_id": did, "option": opt, "lines": []}
	if grade == "deed":
		_note_scene(sid, did, "deed")
		_mark_daily_failed(sid, did)
		var res := {"ok": true, "grade": grade, "daily_id": did, "completed": false, "lines": []}
		if str(opt.get("line", "")) != "":
			(res["lines"] as Array).append(str(opt["line"]))
		res["deed_results"] = sect_manager.report_deed(str(opt.get("deed", "")))
		_emit(sid, "daily_deed", res)
		return res
	return _finish_daily(sid, did, grade, str(opt.get("line", "")))


func _mark_daily_failed(sid: String, did: String) -> void:
	(get_story(sid)["daily_failed"] as Dictionary)[did] = _today()
	_after_daily(sid, did, false)


## 一件差事了结（成或败）：下回换情景，时辰往后走（留在当天）
## good 为假是办砸了：学武功要帮的忙不算数，别的差事只管换下一个情景。
## 这个月已经专门帮过一回，再办同一件派差也不多算
func _after_daily(sid: String, did: String, good: bool = true) -> void:
	var st := get_story(sid)
	var is_chore: bool = (content[sid].get("lessons", []) as Array).any(func(l: Dictionary) -> bool: return l.has("chore") and str(l["chore"][0]) == did)
	if not is_chore or (good and not _this_month(int((st["chore_ok_day"] as Dictionary).get(did, -1)))):
		st["daily_seen"][did] = int((st["daily_seen"] as Dictionary).get(did, 0)) + 1
	if game_state != null and game_state.has_method("advance_shichen"):
		var cur := int((_game_get("world_calendar", {}) as Dictionary).get("shichen_index", 0))
		game_state.call("advance_shichen", clampi(11 - cur, 0, DAILY_SHICHEN))


func _finish_daily(sid: String, did: String, grade: String, line: String = "") -> Dictionary:
	var res := {"ok": true, "grade": grade, "daily_id": did, "completed": false, "lines": []}
	var lines: Array = res["lines"]
	var helps := _open_chores(sid).filter(func(l: Dictionary) -> bool: return l.has("chore") and str(l["chore"][0]) == did)
	if grade == "fail":
		_note_scene(sid, did, "fail")
		_mark_daily_failed(sid, did)
		res["gain"] = " · ".join(helps.map(func(l: Dictionary) -> String: return _chore_text(sid, l)))
		lines.append(line if line != "" else _grade_line(sid, "fail"))
		if line != "":
			lines.append(_grade_line(sid, "fail"))
		_emit(sid, "daily_fail", res)
	else:
		var before := sect_manager.get_renown(sid)
		var knew := int(_game_get("knowledge_level", 1))
		var done := sect_manager.complete_daily(sid, did)
		if not bool(done.get("ok", false)):
			return {"ok": false, "reason": str(done.get("reason", ""))}
		_note_scene(sid, did, grade)
		var bonus := int(((content[sid].get("daily_grades", {}) as Dictionary).get(grade, {}) as Dictionary).get("bonus_renown", 0))
		if bonus > 0:
			sect_manager.grant_renown(sid, bonus, "daily_best:" + did)
		lines.append(line if line != "" else _grade_line(sid, grade))
		var rew: Dictionary = done.get("rewards", {})
		var gain := _gain_text(sect_manager.get_renown(sid) - before, int(rew.get("silver", 0)), int(rew.get("martial_points", 0)))
		var learned := _study_text(knew) if int(rew.get("study", 0)) > 0 else ""
		if learned != "":
			gain += (" · " if gain != "" else "") + learned
		res["completed"] = true
		res["rewards"] = rew
		_after_daily(sid, did)
		for l: Dictionary in helps:
			gain += " · " + _chore_text(sid, l)
		res["gain"] = gain
		sect_manager.try_promote(sid)
		_emit(sid, "daily_done", res)
	if _undone_dailies(sid).is_empty() and sect_manager.is_member(sid):
		lines.append(_line(sid, "dailies_all_done"))
	return res


# ------------------------------------------------------------------ 门派切磋（任务 #55）

func _duel_cfg(sid: String, kind: String) -> Dictionary:
	return (content[sid].get("trial" if kind == "trial" else "graduation", {}) as Dictionary).get("battle", {})


## 开一场切磋。extra 里带上结算要用的东西（日常的 id 和选项）
func start_duel(kind: String, sid: String, encounter: String, npc: String, extra: Dictionary = {}) -> bool:
	if encounter == "" or not battle_requester.is_valid():
		return false
	var duel := {"kind": kind, "sid": sid, "encounter": encounter, "npc": npc}
	duel.merge(extra)
	_pending_duel = duel
	var cfg := _duel_cfg(sid, kind) if kind in ["trial", "grad"] else {}
	var hard := conditions != null and cfg.has("hard_cond") and conditions.test(cfg["hard_cond"])
	if not bool(battle_requester.call(encounter, float(cfg.get("hard_hp_scale", 1.0)) if hard else 1.0)):
		_pending_duel.clear()
		return false
	_emit(sid, "duel_started", {"kind": kind, "encounter": encounter})
	return true


func _finish_duel(won: bool) -> void:
	var d := _pending_duel.duplicate(true)
	_pending_duel.clear()
	var sid := str(d["sid"])
	var npc := str(d["npc"])
	var beaten: Array = get_story(sid)["beaten"]
	if won and not beaten.has(str(d["encounter"])):
		beaten.append(str(d["encounter"]))
	var insight := _learn_from_win(sid, str(d["encounter"])) if won else {}
	match str(d["kind"]):
		"guest":
			guest.finish_duel(sid, npc, str(d["encounter"]), won)
		"trial":
			var tr := finish_trial_duel(sid, won)
			if _play_scene(_duel_cfg(sid, "trial"), "win_scene" if bool(tr["ok"]) else "lose_scene"):
				return
			var again: Array = [] if won else [_choice(str(_duel_cfg(sid, "trial").get("again_label", "")), "sect:trial_duel:" + sid), _choice("改日再来")]
			_open_after_battle(sid, npc, [str(tr["line"])], again)
		"grad":
			var gr := finish_graduation_duel(sid, won)
			if not bool(gr["ok"]) or not _play_scene(_duel_cfg(sid, "grad"), "win_scene"):
				_open_after_battle(sid, npc, [str(gr["line"])])
		"daily":
			var opt: Dictionary = d.get("option", {})
			var res := _finish_daily(sid, str(d["daily_id"]), str(opt.get("win" if won else "lose", "ok")), str(opt.get("win_line" if won else "lose_line", "")))
			var pages: Array = res.get("lines", [])
			var gain := str(res.get("gain", ""))
			if not bool(res.get("ok", false)):
				pages = ["差事没办成：" + _reason_text(sid, str(res.get("reason", "")))]
			if not insight.is_empty():
				pages = pages + [str(insight["line"])]
				gain = " · ".join([gain, _learned_text(str(insight["art"]))].filter(func(t: String) -> bool: return t != ""))
			_open_after_battle(sid, npc, pages, [], str(d.get("speaker", "")), gain)
		"match":
			var ml := _lesson_of(sid, str(d["art"]))
			if won:
				var said: Array = [str(insight["line"])] if not insight.is_empty() else []
				_open_after_battle(sid, npc, said + _lesson_review(sid, str(d["art"])), [], "", _learned_text(str(insight["art"])) if not insight.is_empty() else "")
			else:
				_open_after_battle(sid, npc, [str(ml["beat_lose_line"])], [_choice(str(ml["beat_again"]), "sect:match:%s:%s" % [sid, d["art"]]), _choice("改日再来")])
		"field":
			_open_after_battle(sid, "", field.settle_fight(sid, d["option"], won), [], str(d["speaker"]), field.progress_text(sid))


## 打完回到场景里接着说话。等退场的墨幕拉完再开口，不然马上点「再来一回」会撞上还没结束的转场
func _open_after_battle(_sid: String, npc: String, pages: Array, choices: Array = [], speaker: String = "", gain: String = "") -> void:
	if dq == null:
		return
	if not transition_busy.is_valid() or not bool(transition_busy.call()):
		_say_after_battle.call_deferred(npc, pages, choices, speaker, gain)
		return
	_pending_talk = {"npc": npc, "pages": pages, "choices": choices, "speaker": speaker, "gain": gain}
	dq.player.controls_locked = true


## 进出战斗的墨幕拉完的那一刻（battle_manager.curtain_finished），当场开口，中间不留能按键的空档
func on_curtain_finished() -> void:
	if _queued_fight.is_valid(): # 演出还占着台，_process 轮不到
		var fight := _queued_fight
		_queued_fight = Callable()
		fight.call_deferred()
		return
	if _pending_talk.is_empty():
		return
	var t := _pending_talk
	_pending_talk = {}
	if not _say_after_battle(str(t["npc"]), t["pages"], t["choices"], str(t["speaker"]), str(t["gain"])):
		_release_controls()


func _release_controls() -> void:
	if dq != null and dq.player != null and not dq.is_dialogue_open and (router == null or not router.is_transition_busy()):
		dq.player.controls_locked = false


func _say_after_battle(npc: String, pages: Array, choices: Array, speaker: String, gain: String = "") -> bool:
	_queue_toast(gain)
	if npc == "":
		return _open_facility_dialogue(speaker, {"pages": pages, "choices": choices})
	var did := _make_dialogue(npc, pages, choices)
	return did != "" and dq.open_dialogue(npc, did)


# ------------------------------------------------------------------ 拜师考核、出师三问

func _start_quiz(kind: String, sid: String, npc: String) -> void:
	_quiz = {"kind": kind, "sid": sid, "npc": npc, "idx": 0, "score": 0}
	_redirect_quiz_question()


func _quiz_data() -> Dictionary:
	var sid := str(_quiz.get("sid", ""))
	match str(_quiz.get("kind", "")):
		"grad":
			return content[sid].get("graduation", {})
	return {}


func _redirect_quiz_question() -> void:
	var q: Dictionary = (_quiz_data().get("questions", []) as Array)[int(_quiz["idx"])]
	var choices: Array = []
	var opts: Array = q.get("options", [])
	for i in range(opts.size()):
		choices.append(_choice(str((opts[i] as Dictionary).get("label", "")), "sect:quiz:%d" % i))
	var pages: Array = []
	if int(_quiz["idx"]) == 0:
		pages.append(str(_quiz_data().get("intro", "")))
	pages.append(str(q.get("text", "")))
	_redirect(str(_quiz["npc"]), pages, choices)


func _on_quiz_answer(opt_idx: int) -> void:
	if _quiz.is_empty():
		return
	var qs: Array = _quiz_data().get("questions", [])
	var opts: Array = (qs[int(_quiz["idx"])] as Dictionary).get("options", [])
	if opt_idx >= 0 and opt_idx < opts.size():
		var o: Dictionary = opts[opt_idx]
		_quiz["score"] = int(_quiz["score"]) + int(o.get("score", 0))
	_quiz["idx"] = int(_quiz["idx"]) + 1
	if int(_quiz["idx"]) < qs.size():
		_redirect_quiz_question()
		return
	var sid := str(_quiz["sid"])
	var npc := str(_quiz["npc"])
	var kind := str(_quiz["kind"])
	var score := int(_quiz["score"])
	_quiz.clear()
	if kind == "grad":
		var g := finish_graduation_exam(sid, score)
		if bool(g.get("duel", false)):
			_redirect_duel_offer(sid, npc, "grad")
		else:
			_redirect(npc, [str(g["line"])])


func _redirect_duel_offer(sid: String, npc: String, kind: String) -> void:
	var b := _duel_cfg(sid, kind)
	_redirect(npc, b.get("offer", []), [
		_choice(str(b.get("label", "")), "sect:%s_duel:%s" % [kind, sid]),
		_choice("改日再来"),
	])


## 上山暗考过了：只差试剑
func pass_trial_steps(sid: String) -> bool:
	if not check_cond(sid + ":trial_open"):
		return false
	get_story(sid)["trial_questions_passed"] = true
	_emit(sid, "trial_steps_passed", {})
	return true


## 试剑结果：赢了或撑够回合就过关，输了随时可以再来
func finish_trial_duel(sid: String, won: bool) -> Dictionary:
	var b := _duel_cfg(sid, "trial")
	if not won:
		_emit(sid, "trial_duel_lost", {})
		return {"ok": false, "line": str(b.get("lose_line", ""))}
	if not sect_manager.pass_trial(sid):
		return {"ok": false, "line": _line(sid, "gate_refuse_entry")}
	_emit(sid, "trial_passed", {})
	return {"ok": true, "line": str(b.get("win_line", ""))}


func _join_reason_text(sid: String, reasons: Array) -> String:
	var map: Dictionary = content[sid].get("join_reason_lines", {})
	var parts: Array[String] = []
	for r in reasons:
		parts.append(str(map.get(str(r), str(r))))
	return "、".join(parts) + "。"


func try_join(sid: String) -> Dictionary:
	var res := sect_manager.join_sect(sid)
	if bool(res.get("ok", false)):
		guest.on_joined(sid)
		_emit(sid, "joined", {})
		var pages: Array[String] = [_line(sid, "master_join_ok")]
		var art_id := str(content[sid].get("join_art_id", ""))
		if art_id != "" and martial != null and martial.learn_internal_art(art_id):
			pages.append(_line(sid, "master_teach_art"))
		return {"ok": true, "pages": pages}
	var gain := ""
	if (res.get("reasons", []) as Array).has("join_morality"):
		gain = "拜师要善恶 %d 以上，现在 %d" % [sect_manager.get_sect(sid).join_min_morality, int(_game_get("morality", 0))]
	return {"ok": false, "pages": [_line(sid, "master_join_fail"), _join_reason_text(sid, res.get("reasons", []))], "gain": gain}


# ------------------------------------------------------------------ 门派剧情

## 登册：次日早上开场
func start_arc(sid: String) -> Dictionary:
	var st := get_story(sid)
	if int(st.get("arc_stage", ARC_NONE)) != ARC_NONE:
		return {"ok": false, "reason": "already_started"}
	if not sect_manager.start_arc(sid):
		return {"ok": false, "reason": "arc_locked"}
	st["arc_stage"] = ARC_PREP
	st["arc_day"] = _today()
	_grant_art(sid, str((content[sid].get("arc", {}) as Dictionary).get("signed_art", "")))
	_emit(sid, "arc_started", {})
	return {"ok": true, "line": str((content[sid].get("arc", {}) as Dictionary).get("signed_line", ""))}


## 开场选好打法，擂台开打
func open_arena(sid: String, stance_id: String) -> Dictionary:
	var st := get_story(sid)
	if int(st.get("arc_stage", ARC_NONE)) != ARC_PREP:
		return {"ok": false, "reason": "not_signed_up"}
	if not ((content[sid].get("arc", {}) as Dictionary).get("stances", []) as Array).any(func(s: Dictionary) -> bool: return str(s.get("id", "")) == stance_id):
		return {"ok": false, "reason": "unknown_stance"}
	st["arc_stage"] = ARC_ARENA
	st["arc_stance"] = stance_id
	_emit(sid, "arena_opened", {"stance": stance_id})
	return {"ok": true}


func find_clue(sid: String, clue_id: String) -> Dictionary:
	var st := get_story(sid)
	if not _arc_running(sid):
		return {"ok": false, "reason": "not_investigating"}
	var inv: Dictionary = (content[sid].get("arc", {}) as Dictionary).get("investigation", {})
	for cl in inv.get("clues", []):
		var cd: Dictionary = cl
		if str(cd.get("id", "")) == clue_id:
			if not (st["clues"] as Array).has(clue_id):
				(st["clues"] as Array).append(clue_id)
			_emit(sid, "clue_found", {"clue": clue_id})
			return {"ok": true, "line": str(cd.get("text", ""))}
	return {"ok": false, "reason": "unknown_clue"}


## 当堂对质怎么了结：抓没抓到真凶、收没收黑钱，接着落定门派气运
func resolve_verdict(sid: String, verdict_id: String) -> Dictionary:
	var st := get_story(sid)
	if not sect_manager.is_member(sid) or int(st.get("arc_stage", 0)) != ARC_VERDICT:
		return {"ok": false, "reason": "not_in_verdict"}
	for v: Dictionary in (content[sid].get("arc", {}) as Dictionary).get("verdicts", []):
		if str(v.get("id", "")) != verdict_id:
			continue
		st["poisoner_caught"] = bool(v.get("caught", false))
		if str(v.get("deed", "")) != "":
			st["contract_taken"] = true
			sect_manager.report_deed(str(v["deed"]))
		if game_state != null and game_state.has_method("grant_rewards"):
			game_state.call("grant_rewards", 0, int(v.get("silver", 0)), 0, "sect_verdict:" + sid, str(v.get("item", "")))
		if int(v.get("renown", 0)) > 0:
			sect_manager.grant_renown(sid, int(v["renown"]), "verdict:" + verdict_id)
		_emit(sid, "verdict", {"id": verdict_id})
		return _resolve_arc(sid)
	return {"ok": false, "reason": "unknown_verdict"}


func _arena_cfg(sid: String) -> Dictionary:
	return (content.get(sid, {}).get("arc", {}) as Dictionary).get("arena", {})


## 擂台一个上午连打三场，中间不隔夜
func can_fight_today(sid: String) -> bool:
	var st := get_story(sid)
	return sect_manager.is_member(sid) and int(st.get("arc_stage", 0)) == ARC_ARENA and not _current_bout(sid).is_empty()


func _current_bout(sid: String) -> Dictionary:
	var bouts: Array = _arena_cfg(sid).get("bouts", [])
	var bi := int(get_story(sid).get("arena_bout", 0))
	return bouts[bi] if bi < bouts.size() else {}


## 这一场现在该打哪个遭遇：分两段的对手，前一段打完就换后一段
func _bout_encounter(sid: String) -> String:
	var bout := _current_bout(sid)
	return str((bout.get("second", {}) as Dictionary).get("encounter", "")) if bool(get_story(sid)["arena_half"]) else str(bout.get("encounter", ""))


## 正要开打的是擂台，就带着上一场剩下的气血上去；别的仗都是满的
func arena_start_hp() -> float:
	return 100.0 if _pending_arena.is_empty() else float(get_story(str(_pending_arena["sid"]))["arena_hp"])


## 歇一口气：剩多少先记下，再回一部分，最少也有个底
func _catch_breath(sid: String, left: float, recover: float) -> void:
	var arena := _arena_cfg(sid)
	get_story(sid)["arena_hp"] = clampf(left + recover, float(arena.get("floor_pct", 100.0)), 100.0)


## 两场之间二选一：喝师姐的药多回些血，或者听她讲下一个对手的破绽
func arena_rest(sid: String, how: String) -> bool:
	if not can_fight_today(sid):
		return false
	if how == "medicine":
		_catch_breath(sid, float(get_story(sid)["arena_hp"]), float(_arena_cfg(sid).get("medicine_pct", 0.0)))
	elif how == "advice":
		get_story(sid)["arena_edge"] = true
	else:
		return false
	return true


func _arena_uses_battle(bout: Dictionary) -> bool:
	return str(bout.get("encounter", "")) != "" and battle_requester.is_valid()


## 擂台真打：开战。闭观忍让的立场让对手气血打折（stance_hp_scale）
func start_arena_battle(sid: String) -> Dictionary:
	if not can_fight_today(sid):
		return {"ok": false, "reason": "cannot_fight_today"}
	var bouts: Array = _arena_cfg(sid).get("bouts", [])
	var bi := int(get_story(sid).get("arena_bout", 0))
	if bi >= bouts.size():
		return {"ok": false, "reason": "no_more_bouts"}
	var enc := _bout_encounter(sid)
	if enc == "" or not battle_requester.is_valid():
		return {"ok": false, "reason": "no_battle"}
	var scale := float(_arena_cfg(sid).get("stance_hp_scale", 1.0)) if _stance_bonus(sid) == "arena" else 1.0
	if bool(get_story(sid)["arena_edge"]):
		scale *= float(_arena_cfg(sid).get("advice_hp_scale", 1.0))
	_pending_arena = {"sid": sid, "bout": bi, "encounter": enc}
	if not bool(battle_requester.call(enc, scale)):
		_pending_arena.clear()
		return {"ok": false, "reason": "battle_refused"}
	_emit(sid, "arena_battle_started", {"bout": bi, "encounter": enc, "hp_scale": scale})
	return {"ok": true, "encounter": enc, "hp_scale": scale}


## 战斗结束回调（main.encounter_finished）：打赢算胜，打输或撤出都算这一场输了
func on_encounter_finished(encounter_id: String, victory: bool) -> void:
	var hp_left := hero_hp_left
	if not _pending_hunt.is_empty() and str(_pending_hunt.get("encounter", "")) == encounter_id:
		var hsid := str(_pending_hunt["sid"])
		_pending_hunt.clear()
		var hr := record_hunt_result(hsid, victory)
		if not bool(hr.get("ok", false)):
			_clear_ambush_actors()
			return
		_open_facility_dialogue.call_deferred(str(_hunt_cfg(hsid).get("speaker", "")), {"pages": [str(hr.get("line", ""))]})
		return
	if not _pending_duel.is_empty() and str(_pending_duel.get("encounter", "")) == encounter_id:
		_finish_duel(victory)
		return
	if victory and _on_beast_beaten(encounter_id):
		return
	if _pending_arena.is_empty() or str(_pending_arena.get("encounter", "")) != encounter_id:
		return
	var sid := str(_pending_arena["sid"])
	var bi := int(_pending_arena["bout"])
	_pending_arena.clear()
	if int(get_story(sid).get("arena_bout", 0)) != bi:
		return
	var bout := _current_bout(sid)
	var st := get_story(sid)
	var second: Dictionary = bout.get("second", {})
	if victory and not second.is_empty() and not bool(st["arena_half"]):
		st["arena_half"] = true
		_catch_breath(sid, hp_left, float(second.get("recover_pct", 0.0)))
		if not _play_scene(second, "scene"):
			_fight_when_ready(start_arena_battle.bind(sid))
		return
	var res := record_bout(sid, victory)
	if not bool(res.get("ok", false)):
		return
	_catch_breath(sid, hp_left if victory else 0.0, float(_arena_cfg(sid).get("recover_pct", 0.0)))
	if not _play_scene(bout, "win_scene" if victory else "lose_scene"):
		_open_facility_dialogue.call_deferred(str(bout.get("foe", "")), {"pages": [str(res.get("line", ""))]})


## 记一场擂台的胜负（对话回合和真打共用），打完最后一场就等当堂对质
func record_bout(sid: String, won: bool, hits: int = -1) -> Dictionary:
	if not can_fight_today(sid):
		return {"ok": false, "reason": "cannot_fight_today"}
	var st := get_story(sid)
	var arena := _arena_cfg(sid)
	var bouts: Array = arena.get("bouts", [])
	var bi := int(st.get("arena_bout", 0))
	if bi >= bouts.size():
		return {"ok": false, "reason": "no_more_bouts"}
	st["arena_bout"] = bi + 1
	st["arena_half"] = false
	st["arena_edge"] = false
	if won:
		st["arena_wins"] = int(st.get("arena_wins", 0)) + 1
		if _stance_bonus(sid) == "renown":
			sect_manager.grant_renown(sid, int(arena.get("stance_renown", 0)), "arena_win")
	var res := {"ok": true, "won": won, "hits": hits, "bout": bi, "line": str(arena.get("bout_win" if won else "bout_lose", ""))}
	if int(st["arena_bout"]) >= bouts.size():
		st["arc_stage"] = ARC_VERDICT
	_emit(sid, "bout_fought", res)
	return res


## 一场擂台的对话回合结算（answers 为每回合选的选项序号）。闭观忍让的立场在擂台上多算一招
func fight_bout(sid: String, answers: Array) -> Dictionary:
	if not can_fight_today(sid):
		return {"ok": false, "reason": "cannot_fight_today"}
	var st := get_story(sid)
	var arena := _arena_cfg(sid)
	var bouts: Array = arena.get("bouts", [])
	var bi := int(st.get("arena_bout", 0))
	if bi >= bouts.size():
		return {"ok": false, "reason": "no_more_bouts"}
	var rounds: Array = (bouts[bi] as Dictionary).get("rounds", [])
	var hits := 0
	for i in range(mini(answers.size(), rounds.size())):
		if int(answers[i]) == int((rounds[i] as Dictionary).get("answer", -1)):
			hits += 1
	var score := hits + (1 if _stance_bonus(sid) == "arena" else 0)
	return record_bout(sid, score >= int(arena.get("round_pass", 2)), hits)


func _stance_bonus(sid: String) -> String:
	var sid_stance := str(get_story(sid).get("arc_stance", ""))
	for s in (content[sid].get("arc", {}) as Dictionary).get("stances", []):
		if str((s as Dictionary).get("id", "")) == sid_stance:
			return str((s as Dictionary).get("bonus", ""))
	return ""


func _resolve_arc(sid: String) -> Dictionary:
	var st := get_story(sid)
	var arc: Dictionary = content[sid].get("arc", {})
	var prosper := bool(st.get("poisoner_caught", false)) and int(st.get("arena_wins", 0)) >= int(_arena_cfg(sid).get("wins_needed", 2))
	var outcome := SectManager.FORTUNE_PROSPER if prosper else SectManager.FORTUNE_DECLINE
	var ok := sect_manager.resolve_arc(sid, outcome)
	if ok:
		st["arc_stage"] = ARC_DONE
		st["arc_day"] = _today() # 从这里起记的是了结那天
		_grant_art(sid, str(arc.get("resolved_art", "")))
	var rew: Dictionary = arc.get("prosper_rewards" if prosper else "decline_rewards", {})
	if ok and game_state != null and game_state.has_method("grant_rewards"):
		game_state.call("grant_rewards", int(rew.get("martial_points", 0)), int(rew.get("silver", 0)), 0, "sect_arc:" + sid, str(rew.get("item", "")))
	var res := {"ok": ok, "outcome": outcome, "line": str(arc.get("prosper_line" if prosper else "decline_line", ""))}
	_emit(sid, "arc_resolved", res)
	return res


func _arena_begin_pages(sid: String) -> Dictionary:
	if not can_fight_today(sid):
		return {"pages": []}
	var bouts: Array = _arena_cfg(sid).get("bouts", [])
	var bi := int(get_story(sid).get("arena_bout", 0))
	if bi >= bouts.size():
		return {}
	var bout: Dictionary = bouts[bi]
	if _arena_uses_battle(bout):
		var arena := _arena_cfg(sid)
		var intro: Array = [str(bout.get("intro", ""))]
		if _stance_bonus(sid) == "arena" and str(arena.get("stance_hp_line", "")) != "":
			intro.append(str(arena["stance_hp_line"]))
		return {"speaker": str(bout.get("foe", "")), "pages": intro, "choices": [
			_choice(str(arena.get("battle_label", "登台比武")), "sect:arena_battle:" + sid),
			_choice(str(arena.get("later_label", "改日再来"))),
		]}
	_quiz = {"kind": "arena", "sid": sid, "npc": "", "bout": bi, "round": 0, "answers": []}
	return {"pages": [str(bout.get("intro", ""))], "tail": "sect:arena_round:" + sid}


func _redirect_arena_round(sid: String) -> void:
	var bout: Dictionary = (_arena_cfg(sid).get("bouts", []) as Array)[int(_quiz["bout"])]
	var rd: Dictionary = (bout.get("rounds", []) as Array)[int(_quiz["round"])]
	var choices: Array = []
	var opts: Array = rd.get("options", [])
	for i in range(opts.size()):
		choices.append(_choice(str(opts[i]), "sect:arena_pick:%s:%d" % [sid, i]))
	var prev := _speaker_override
	_speaker_override = str(bout.get("foe", ""))
	_redirect("", [str(rd.get("text", ""))], choices)
	_speaker_override = prev


# ------------------------------------------------------------------ 叛门追杀（任务 #27）

func _hunt_cfg(sid: String) -> Dictionary:
	return content.get(sid, {}).get("hunt", {})


func _region_is_wild(region_id: String) -> bool:
	if router == null or not router.regions_by_id.has(region_id):
		return false
	var r: Dictionary = router.regions_by_id[region_id]
	return not bool(r.get("is_safe_zone", true)) and str(r.get("sect_id", "")) == ""


## 进入野外区域时掷一次：被追杀的门派按 chance 派执法弟子伏击，一天最多一次。返回伏击的门派 id
func roll_hunt(region_id: String) -> String:
	if sect_manager == null or not _region_is_wild(region_id):
		return ""
	for sid in content_order:
		var h := _hunt_cfg(sid)
		if h.is_empty() or not bool(sect_manager.get_state(sid).get("hunted", false)):
			continue
		var st := get_story(sid)
		if int(st.get("hunt_last_day", -1)) == _today():
			continue
		var roll := hunt_roll_override if hunt_roll_override >= 0.0 else randf()
		if roll < float(h.get("chance", 0.0)):
			return sid
	return ""


## 进区域时掷骰；墨幕还没散就先记下，等切图结束（墨幕会在结束时放开操作）再弹出，免得对话开着人还能走
func _on_region_changed(region_id: String, _spawn_id: String) -> void:
	_clear_ambush_actors()
	_hunt_ambush_sid = ""
	_queued_fight = Callable()
	if not _lesson_show.is_empty(): # 话没说完就换了地方，不演了，学会了还是要说一声
		_queue_toast(str(_lesson_show["gain"]))
		_lesson_show = {}
	_queued_ambush_sid = roll_hunt(region_id)
	_refresh_chests()
	refresh_day_guide()


func _on_transition_finished(region_id: String) -> void:
	var sid := _queued_ambush_sid
	_queued_ambush_sid = ""
	if sid == "" or not _region_is_wild(region_id) or not bool(sect_manager.get_state(sid).get("hunted", false)):
		return
	open_hunt_ambush.call_deferred(sid)


## 伏击对话：应战，或当场赎罪。不选就关掉对话也会开打（跑不掉）
func open_hunt_ambush(sid: String) -> bool:
	if dq == null or dq.is_dialogue_open:
		return false
	var h := _hunt_cfg(sid)
	var choices: Array = [_choice(str(h.get("fight_label", "应战")))]
	var atone_opts := _atonement_choices(sid)
	atone_opts.pop_back() # 去掉“离开”：伏击时跑不掉
	choices.append_array(atone_opts)
	var ok := _open_facility_dialogue(str(h.get("speaker", "")), {"pages": [str(h.get("ambush_line", ""))], "choices": choices})
	if ok:
		_hunt_ambush_sid = sid
		get_story(sid)["hunt_last_day"] = _today() # 真拦下了才算今天这一次
		_show_ambush_actors(str(h.get("encounter", "")))
		_emit(sid, "hunt_ambush", {"region": router.current_region_id if router != null else ""})
	return ok


func _start_ambush_battle(sid: String) -> void:
	# 对话可能是换区域时被关掉的：人已经不在野外就不打了
	var in_wild := router == null or _region_is_wild(router.current_region_id)
	if not in_wild or not start_hunt_battle(sid):
		_clear_ambush_actors()


## 挂在探索 NPC 的根节点下，开战时跟着探索场景一起隐藏、战后一起回来
func _show_ambush_actors(encounter_id: String) -> void:
	if dq == null or dq.player == null or dq.npcs_root == null:
		return
	if _ambush_actors == null:
		_ambush_actors = HuntAmbushActors.new()
		_ambush_actors.name = "HuntAmbushActors"
		dq.npcs_root.add_child(_ambush_actors)
	_ambush_actors.block_road(encounter_id, dq.player.position, dq.player.facing_row)


func _clear_ambush_actors() -> void:
	if _ambush_actors != null:
		_ambush_actors.clear()


func start_hunt_battle(sid: String) -> bool:
	var enc := str(_hunt_cfg(sid).get("encounter", ""))
	if enc == "" or not battle_requester.is_valid() or not bool(sect_manager.get_state(sid).get("hunted", false)):
		return false
	_pending_hunt = {"sid": sid, "encounter": enc}
	if not bool(battle_requester.call(enc, 1.0)):
		_pending_hunt.clear()
		return false
	_emit(sid, "hunt_battle_started", {"encounter": enc})
	return true


## 追杀战结算：打退追兵累计够数，执法堂就不追了；打输罚没一成银两（按配置的百分比）
func record_hunt_result(sid: String, victory: bool) -> Dictionary:
	if sect_manager == null or not bool(sect_manager.get_state(sid).get("hunted", false)):
		return {"ok": false, "reason": "not_hunted", "line": ""}
	var h := _hunt_cfg(sid)
	var st := get_story(sid)
	if victory:
		st["hunt_wins"] = int(st.get("hunt_wins", 0)) + 1
		if int(st["hunt_wins"]) >= int(h.get("give_up_after", 2)):
			sect_manager.end_hunt(sid, "gave_up")
			_emit(sid, "hunt_called_off", {})
			return {"ok": true, "won": true, "called_off": true, "line": str(h.get("give_up_line", ""))}
		_emit(sid, "hunt_repelled", {"wins": int(st["hunt_wins"])})
		return {"ok": true, "won": true, "called_off": false, "line": str(h.get("win_line", ""))}
	var silver := maxi(0, int(_game_get("silver", 0)))
	var lost := silver * int(h.get("lose_silver_pct", 0)) / 100
	if lost > 0 and game_state != null and game_state.has_method("spend_silver"):
		game_state.call("spend_silver", lost)
	_emit(sid, "hunt_lost", {"silver_lost": lost})
	return {"ok": true, "won": false, "called_off": false, "silver_lost": lost, "line": str(h.get("lose_line", "")) % lost}


# ------------------------------------------------------------------ 出师 / 叛师 / 赎罪

## 出师三问：答得好就和掌门过招（没配切磋时直接出师），答不好进冷却
func finish_graduation_exam(sid: String, score: int) -> Dictionary:
	var grad: Dictionary = content[sid].get("graduation", {})
	if score < int(grad.get("pass_score", 0)):
		get_story(sid)["grad_retry_day"] = sect_manager.month_start()
		_emit(sid, "graduation_failed", {"score": score})
		return {"ok": false, "line": str(grad.get("fail_line", ""))}
	get_story(sid)["grad_questions_passed"] = true
	if str(_duel_cfg(sid, "grad").get("encounter", "")) != "" and battle_requester.is_valid():
		_emit(sid, "graduation_questions_passed", {"score": score})
		return {"ok": true, "duel": true, "line": ""}
	return finish_graduation_duel(sid, true)


## 和掌门过招的结果：赢了出师；输了下个月再来，三问不用重答
func finish_graduation_duel(sid: String, won: bool) -> Dictionary:
	var grad: Dictionary = content[sid].get("graduation", {})
	var b := _duel_cfg(sid, "grad")
	if won:
		var res := sect_manager.graduate(sid, true)
		if not bool(res.get("ok", false)):
			return {"ok": false, "line": str(grad.get("not_ready_line", ""))}
		var rew: Dictionary = grad.get("rewards", {})
		if game_state != null and game_state.has_method("grant_rewards"):
			game_state.call("grant_rewards", int(rew.get("martial_points", 0)), int(rew.get("silver", 0)), 0, "sect_graduation:" + sid, str(rew.get("item", "")))
		for item in rew.get("extra_items", []):
			if game_state != null and game_state.has_method("add_item"):
				game_state.call("add_item", str(item))
		_emit(sid, "graduated", {})
		return {"ok": true, "line": str(grad.get("pass_line", ""))}
	get_story(sid)["grad_retry_day"] = sect_manager.month_start()
	_emit(sid, "graduation_failed", {})
	return {"ok": false, "line": str(b.get("lose_line", ""))}


func graduation_block_pages(sid: String) -> Array:
	var grad: Dictionary = content[sid].get("graduation", {})
	var chk := sect_manager.check_graduation(sid)
	if not bool(chk.get("ok", false)):
		var reasons: Dictionary = grad.get("not_ready_reasons", {})
		return [str(grad.get("not_ready_line", "")), str(reasons.get(str(chk.get("reason", "")), str(chk.get("reason", "")))) + "。"]
	if int(get_story(sid).get("grad_retry_day", 0)) > _today():
		return [str(grad.get("retry_wait_line", ""))]
	return []


func _atonement_choices(sid: String) -> Array:
	var out: Array = []
	var atone_c: Dictionary = content[sid].get("atonement", {})
	var s := sect_manager.get_sect(sid)
	for a in s.atonements:
		var ad: Dictionary = a
		var mid := str(ad.get("id", ""))
		if bool(ad.get("requires_forfeit_art", false)):
			var art := str(atone_c.get("forfeit_art_id", ""))
			if art != "" and martial != null and martial.has_method("get_internal_rank") and int(martial.call("get_internal_rank", art)) > 0:
				out.append(_choice(str(atone_c.get("forfeit_label", "自废心法")), "sect:atone:%s:%s" % [sid, mid]))
		elif int(ad.get("silver", 0)) > 0:
			out.append(_choice(str(atone_c.get("pay_label", "缴纳赎罪银 %d 两")) % int(ad.get("silver", 0)), "sect:atone:%s:%s" % [sid, mid]))
	out.append(_choice(str(atone_c.get("leave_label", "离开"))))
	return out


func atone(sid: String, method_id: String) -> Dictionary:
	var art := ""
	var s := sect_manager.get_sect(sid)
	for a in s.atonements:
		if str((a as Dictionary).get("id", "")) == method_id and bool((a as Dictionary).get("requires_forfeit_art", false)):
			art = str((content[sid].get("atonement", {}) as Dictionary).get("forfeit_art_id", ""))
	var res := sect_manager.atone(sid, method_id, art)
	if bool(res.get("ok", false)):
		_emit(sid, "atoned", {"method": method_id})
		return {"ok": true, "line": _line(sid, "enforcer_atone_ok")}
	return {"ok": false, "line": _line(sid, "enforcer_atone_fail") + _reason_text(sid, str(res.get("reason", "")))}


## 内部错误码转成玩家看得懂的话（sect_content.json 的 reason_lines，未配置时给一句通用说法）
func _reason_text(sid: String, reason: String) -> String:
	var map: Dictionary = content[sid].get("reason_lines", {})
	if map.has(reason):
		return str(map[reason])
	var head := reason.get_slice(":", 0)
	if map.has(head):
		return str(map[head])
	return str(map.get("_default", "时机未到。"))


# ------------------------------------------------------------------ 动作分发

func handle_action(action_str: String) -> void:
	var parts := action_str.substr(ACTION_PREFIX.length()).split(":")
	if parts.is_empty():
		return
	var verb := parts[0]
	var sid := parts[1] if parts.size() > 1 else ""
	var npc := dq.active_dialogue_npc_id if dq != null else ""
	if npc == "" and dq != null:
		# 设施 / 擂台对话没有 NPC：后续页沿用当前说话人（设施名或对手名）
		_speaker_override = str((dq.dialogues_by_id.get(dq.active_dialogue_id, {}) as Dictionary).get("speaker_id", ""))
	_dispatch_action(verb, sid, parts, npc)
	_speaker_override = ""


func _dispatch_action(verb: String, sid: String, parts: PackedStringArray, npc: String) -> void:
	if verb == "quiz":
		_on_quiz_answer(int(sid))
		return
	if sid != "" and not content.has(sid):
		return
	match verb:
		"trial_steps":
			pass_trial_steps(sid)
		"stance": # 剧情里的取舍影响处世立场
			if game_state != null and parts.size() > 3:
				game_state.call("shift_stance_affinity", parts[2], int(parts[3]))
		"greet_master":
			dq.open_dialogue_for_npc.call_deferred(_npc_of(sid, "master"))
		"trial_duel", "grad_duel":
			# 等这段对话关掉再开战，免得对话框和战斗切场叠在一起
			var kind := verb.get_slice("_", 0)
			var story_key := "trial_questions_passed" if kind == "trial" else "grad_questions_passed"
			if bool(get_story(sid).get(story_key, false)):
				var host := npc if npc != "" else _npc_of(sid, str((content[sid].get("trial", {}) as Dictionary).get("giver", "")))
				_fight_when_ready(start_duel.bind(kind, sid, str(_duel_cfg(sid, kind).get("encounter", "")), host))
		"rest":
			rest_one_day.call_deferred(sid, true, parts[2] if parts.size() > 2 else "")
		"seclude":
			_seclude_menu.call_deferred(sid, int(parts[2]) if parts.size() > 2 else 0)
		"read":
			rest_one_day.call_deferred(sid, true, "", READ)
		"seclude_go":
			rest_one_day.call_deferred(sid, true, "", parts[2] if parts.size() > 2 else "")
		"field_start":
			if field.start(sid, parts[2] if parts.size() > 2 else ""):
				_toast(field.hint(sid))
		"field_pick":
			var fp := field.pick(sid, int(parts[2]) if parts.size() > 2 else -1)
			if str(fp.get("battle", "")) != "":
				_fight_when_ready(start_duel.bind("field", sid, str(fp["battle"]), "", {"option": fp["option"], "speaker": fp["speaker"]}))
			elif bool(fp["ok"]):
				_speaker_override = str(fp["speaker"])
				_redirect("", fp["lines"])
				_speaker_override = ""
				_queue_toast(field.progress_text(sid))
		"field_report":
			var rep := field.report(sid, parts[2] if parts.size() > 2 else "")
			if bool(rep.get("ok", false)):
				_redirect(npc, rep["lines"])
				_queue_toast(str(rep.get("gain", "")))
			elif rep.has("reason"):
				_toast(_reason_text(sid, str(rep["reason"])))
		"side_play": # 等对话关了再开演
			if parts.size() > 2:
				_fight_when_ready(side.play_step.bind(sid, parts[2]))
		"side_errand", "side_say":
			if parts.size() > 3:
				var er := side.errand(sid, parts[2], parts[3])
				if verb == "side_errand" and not er.is_empty():
					_redirect(npc, er["pages"], side.errand_choices(sid, parts[2], er))
				elif not er.is_empty() and parts.size() > 4:
					_redirect(npc, side.say(sid, parts[2], parts[3], int(parts[4])))
		"side_aside":
			if parts.size() > 3:
				var said := side.aside(sid, parts[2], parts[3])
				if not said.is_empty():
					_redirect(npc, said)
		"side_done":
			side.finish_step(sid, parts[2] if parts.size() > 2 else "")
		"side_dawn":
			side.end_night()
		"side_tail": # 演到这里交给玩家自己跟
			side.begin_tail(sid, parts[2] if parts.size() > 2 else "")
		"side_rest":
			side.resume_rest.call_deferred()
		"event_open":
			var small := month_events.current(sid, str((npc_roles.get(npc, {}) as Dictionary).get("role", "")))
			if month_events.can_play(small): # 等对话关了再开演；演不成就照旧说几句
				_fight_when_ready(func() -> void:
					if not month_events.play(sid, small):
						_say_after_battle(npc, small["pages"], month_events.choices(sid, small), "", ""))
			elif not small.is_empty():
				_redirect(npc, small["pages"], month_events.choices(sid, small))
		"event_done": # 小事的演出里选完了
			var did := month_events.pick(sid, int(parts[2]) if parts.size() > 2 else -1)
			if bool(did["ok"]):
				_queue_toast(str(did["gain"]))
		"event_pick":
			var told := month_events.pick(sid, int(parts[2]) if parts.size() > 2 else -1)
			if bool(told["ok"]):
				_redirect(npc, [str(told["line"])])
				_queue_toast(str(told["gain"]))
		"gift":
			var gift := claim_gift(sid, str((npc_roles.get(npc, {}) as Dictionary).get("role", "")), int(parts[2]) if parts.size() > 2 else 0)
			_redirect(npc, gift["pages"])
			_queue_toast(str(gift.get("gain", "")))
		"lessons", "learn":
			var role := str((npc_roles.get(npc, {}) as Dictionary).get("role", ""))
			var pages: Array = [_lesson_open_line(sid, role)]
			if verb == "learn":
				var got := take_lesson(sid, role, parts[2] if parts.size() > 2 else "")
				if bool(got["ok"]) and _can_show_lesson(parts[2]):
					_redirect(npc, got["pages"])
					_lesson_show = {"npc": npc, "sid": sid, "art": parts[2], "gain": str(got.get("gain", ""))}
					return
				# 还有能学的才接着问，不然说完就散，不绕回只剩「告辞」的菜单
				_redirect(npc, (got["pages"] as Array) + (_lesson_review(sid, parts[2]) if bool(got["ok"]) else []), _lesson_choices(sid, role) if bool(got["ok"]) and _can_learn_any(sid, role) else [])
				_queue_toast(str(got.get("gain", "")))
				return
			pages.append_array(_ask_for_help(sid, role))
			_redirect(npc, pages, _lesson_choices(sid, role))
		"chore":
			var cl := _lesson_of(sid, parts[2] if parts.size() > 2 else "")
			if cl.has("chore"):
				dq.redirect_dialogue(_daily_dialogue(npc, sid, str(cl["chore"][0]), "chore_pick:%s:%s" % [sid, cl["learn"]]))
		"chore_pick":
			if parts.size() > 3:
				var helped := resolve_chore(sid, parts[2], int(parts[3]))
				var teacher := str((npc_roles.get(npc, {}) as Dictionary).get("role", ""))
				_redirect(npc, helped["pages"], _lesson_choices(sid, teacher) if bool(helped.get("done", false)) and _can_learn_any(sid, teacher) else [])
				_queue_toast(str(helped.get("gain", "")))
		"match":
			var ml := _lesson_of(sid, parts[2] if parts.size() > 2 else "")
			if _can_call_match(sid, ml):
				_fight_when_ready(start_duel.bind("match", sid, str(ml["beat"]), npc, {"art": ml["learn"]}))
		"practice": # 不等第二天清早，当场去陪练
			var pl := _lesson_of(sid, parts[2] if parts.size() > 2 else "")
			if pl.has("practice") and _open_chores(sid).has(pl):
				_fight_when_ready(func() -> void:
					game_state.call("set_flag", PRACTICE_FLAG, true)
					if not _play_scene(pl["practice"], "scene"): # 没演成就当没说过，明早照常来叫
						game_state.call("set_flag", PRACTICE_FLAG, false))
		"join":
			var joined := try_join(sid)
			_redirect(npc, joined["pages"])
			_queue_toast(str(joined.get("gain", "")))
		"grad_start":
			var block := graduation_block_pages(sid)
			if block.is_empty() and bool(get_story(sid).get("grad_questions_passed", false)):
				_redirect_duel_offer(sid, npc, "grad")
			elif block.is_empty():
				_start_quiz("grad", sid, npc)
			else:
				_redirect(npc, block)
		"daily_open":
			var did := _daily_dialogue(npc, sid, parts[2] if parts.size() > 2 else "")
			if did != "" and dq != null:
				dq.redirect_dialogue(did)
		"daily_pick":
			if parts.size() > 3:
				var res := resolve_daily_choice(sid, parts[2], int(parts[3]))
				if str(res.get("battle", "")) != "":
					start_duel.call_deferred("daily", sid, str(res["battle"]), npc, {"daily_id": parts[2], "option": res["option"], "speaker": _speaker_override})
					return
				var pages: Array = res.get("lines", [])
				if pages.is_empty() and not bool(res.get("ok", false)):
					pages = ["差事没办成：" + _reason_text(sid, str(res.get("reason", "")))]
				if not pages.is_empty():
					_redirect(npc, pages)
					_queue_toast(str(res.get("gain", "")))
		"arc_start":
			var arc: Dictionary = content[sid].get("arc", {})
			_redirect(npc, arc.get("hook", []), [
				_choice(str(arc.get("sign_label", "登册")), "sect:arc_sign:" + sid),
				_choice(str(arc.get("later_label", "再想想"))),
			])
		"arc_sign":
			var r := start_arc(sid)
			if bool(r.get("ok", false)):
				_redirect(npc, [str(r["line"])], [], "sect:arc_teach:" + sid)
		"arc_teach": # 登完册，掌教叫去大殿传一套备战的拳；武功登册时已经学会，这里只演
			var arc_c: Dictionary = content[sid].get("arc", {})
			_fight_when_ready(func() -> void:
				if not _play_scene(arc_c, "signed_scene"):
					_toast(str(arc_c.get("signed_toast", ""))))
		"vigil":
			keep_vigil(sid)
		"arc_stance":
			open_arena(sid, parts[2] if parts.size() > 2 else "")
		"verdict":
			resolve_verdict(sid, parts[2] if parts.size() > 2 else "")
		"inv_menu":
			_redirect_investigation(sid, npc)
		"clue":
			var cr := find_clue(sid, parts[2] if parts.size() > 2 else "")
			if bool(cr.get("ok", false)):
				_redirect(npc, [str(cr["line"])], [], "sect:inv_menu:" + sid if _has_open_clues(sid) else "")
		"arena_battle":
			# 等这段对话关掉再开战，免得对话框和战斗切场叠在一起
			_fight_when_ready(start_arena_battle.bind(sid))
		"arena_rest":
			arena_rest(sid, parts[2] if parts.size() > 2 else "")
		"arena_clue": # 两场之间切到丹房查的那一处，台词由演出说
			find_clue(sid, parts[2] if parts.size() > 2 else "")
		"arena_round":
			if not _quiz.is_empty() and str(_quiz.get("kind", "")) == "arena":
				_redirect_arena_round(sid)
		"arena_pick":
			_on_arena_pick(sid, int(parts[2]) if parts.size() > 2 else -1)
		"free_pill":
			if _can_claim_free_pill(sid):
				get_story(sid)["free_pill_day"] = _today()
				if game_state != null and game_state.has_method("add_item"):
					game_state.call("add_item", str(((content[sid].get("steward", {}) as Dictionary).get("prosper_gift", {}) as Dictionary).get("item", "")))
				_redirect(npc, [_line(sid, "steward_free_pill")])
		"atone":
			_redirect(npc, [str(atone(sid, parts[2] if parts.size() > 2 else "")["line"])])


func _redirect_investigation(sid: String, npc: String) -> void:
	var inv: Dictionary = (content[sid].get("arc", {}) as Dictionary).get("investigation", {})
	var found: Array = get_story(sid).get("clues", [])
	var choices: Array = []
	for cl in inv.get("clues", []):
		var cd: Dictionary = cl
		if not found.has(str(cd.get("id", ""))):
			choices.append(_choice(str(cd.get("label", "")), "sect:clue:%s:%s" % [sid, str(cd.get("id", ""))]))
	choices.append(_choice("回头再查"))
	_redirect(npc, [str(inv.get("intro", "")) if found.is_empty() else "已查到 %d 条线索。还要再看哪里？" % found.size()], choices)


func _on_arena_pick(sid: String, opt: int) -> void:
	if _quiz.is_empty() or str(_quiz.get("kind", "")) != "arena":
		return
	var arena := _arena_cfg(sid)
	var bout: Dictionary = (arena.get("bouts", []) as Array)[int(_quiz["bout"])]
	var rounds: Array = bout.get("rounds", [])
	var rd: Dictionary = rounds[int(_quiz["round"])]
	(_quiz["answers"] as Array).append(opt)
	var hit := opt == int(rd.get("answer", -1))
	var fb := str(arena.get("round_hit" if hit else "round_miss", ""))
	_quiz["round"] = int(_quiz["round"]) + 1
	_speaker_override = str(bout.get("foe", ""))
	if int(_quiz["round"]) < rounds.size():
		_redirect("", [fb], [], "sect:arena_round:" + sid)
		_speaker_override = ""
		return
	var answers: Array = (_quiz["answers"] as Array).duplicate()
	_quiz.clear()
	var res := fight_bout(sid, answers)
	_redirect("", [fb, str(res.get("line", ""))])
	_speaker_override = ""


# ------------------------------------------------------------------ 门规 / 晋升提示

func _on_rule_violated(sid: String, rule_id: String, res: Dictionary) -> void:
	if not content.has(sid):
		return
	var r := sect_manager.get_sect(sid).get_rule(rule_id)
	var label := r.label if r != null else rule_id
	var msg := _line(sid, "deed_punished") % label
	match str(res.get("outcome", "")):
		"expelled":
			msg = _line(sid, "deed_expelled")
		"betrayed":
			msg = _line(sid, "deed_betrayed")
		_:
			if res.has("confine_place"):
				var days := int(sect_manager.get_state(sid).get("confined_until", 0)) - _today()
				msg += _line(sid, "deed_confined") % [str(res["confine_place"]), SectManager.months_text(days)]
	_toast(msg)
	_emit(sid, "rule_violated", res)


func _on_rank_changed(sid: String, rank_id: String) -> void:
	if not content.has(sid) or not sect_manager.is_member(sid):
		return
	var s := sect_manager.get_sect(sid)
	if s.rank_index(rank_id) <= 0:
		return
	var label := rank_id
	for rk in s.ranks:
		if str((rk as Dictionary).get("id", "")) == rank_id:
			label = str((rk as Dictionary).get("label", rank_id))
	_toast(_line(sid, "master_promote") % label)
	_emit(sid, "promoted", {"rank": rank_id})


# ------------------------------------------------------------------ 存档（任务 #23）

func _export_sect_manager() -> Dictionary:
	return sect_manager.export_state() if sect_manager != null else {}


func _import_sect_manager(d: Dictionary) -> void:
	if sect_manager == null:
		return
	_importing = true
	if d.is_empty() or not sect_manager.import_state(d):
		sect_manager.reset_states()
	sect_manager.sync_day_to_calendar()
	# 指引等紧跟着的剧情导入（import_state）再刷新：这会儿剧情还是旧的


func export_state() -> Dictionary:
	return {"schema_version": SUPPORTED_SCHEMA, "clock": STORY_CLOCK, "story": story.duplicate(true)}


## 读档：结构不对就整体回到初始；字段逐个转型、钳制到合法范围，未知门派丢弃
func import_state(d: Dictionary) -> bool:
	_importing = false
	var fresh: Dictionary = {}
	for sid in content_order:
		fresh[sid] = _new_story()
	var raw: Variant = d.get("story", null)
	if SectManager.to_int(d.get("schema_version", 0)) != SUPPORTED_SCHEMA or not (raw is Dictionary):
		story = fresh
		_clear_runtime()
		if dq != null:
			dq.refresh_npc_indicators()
		refresh_day_guide()
		return false
	for sid in (raw as Dictionary).keys():
		if not fresh.has(str(sid)) or not (raw[sid] is Dictionary):
			continue
		var r: Dictionary = raw[sid]
		var st: Dictionary = fresh[str(sid)]
		st["trial_questions_passed"] = SectManager.to_bool(r.get("trial_questions_passed", false))
		st["grad_questions_passed"] = SectManager.to_bool(r.get("grad_questions_passed", false))
		var gifts: Array = []
		if r.get("gifts_claimed") is Array:
			for gv in r["gifts_claimed"]:
				var at := SectManager.to_int(gv, 0)
				if at > 0 and not gifts.has(at):
					gifts.append(at)
		st["gifts_claimed"] = gifts
		var beaten: Array = []
		if r.get("beaten") is Array:
			for ev in r["beaten"]:
				if ev is String and not beaten.has(ev):
					beaten.append(ev)
		st["beaten"] = beaten
		var chests: Array = []
		if r.get("chests") is Array:
			for fid in r["chests"]:
				if (content[str(sid)].get("chests", {}) as Dictionary).has(str(fid)) and not chests.has(str(fid)):
					chests.append(str(fid))
		st["chests"] = chests
		st["insight"] = str(r.get("insight", "")) if str(r.get("insight", "")) in ["sword", "fist", "none"] else ""
		var seen: Dictionary = {}
		if r.get("daily_seen") is Dictionary:
			for k in (r["daily_seen"] as Dictionary).keys():
				seen[str(k)] = maxi(0, SectManager.to_int(r["daily_seen"][k], 0))
		st["daily_seen"] = seen
		var asked: Array = []
		if r.get("asked") is Array:
			for art in r["asked"]:
				if art is String and not asked.has(art) and not _lesson_of(str(sid), art).is_empty():
					asked.append(art)
		st["asked"] = asked
		var picks := {}
		if r.get("daily_picks") is Dictionary:
			for k: Variant in r["daily_picks"]:
				var v: Variant = r["daily_picks"][k]
				if v is Array and (v as Array).size() == 2 and v[0] is String:
					picks[str(k)] = [str(v[0]), SectManager.to_int(v[1], -1)]
		st["daily_picks"] = picks
		var told: Array = []
		if r.get("followups_seen") is Array:
			for k: Variant in r["followups_seen"]:
				if k is String and not told.has(k):
					told.append(k)
		st["followups_seen"] = told
		for key: String in ["chore_day", "chore_ok_day"]:
			var days: Dictionary = {}
			if r.get(key) is Dictionary:
				for k in (r[key] as Dictionary).keys():
					days[str(k)] = SectManager.to_int(r[key][k], -1)
			st[key] = days
		st["arc_stage"] = clampi(SectManager.to_int(r.get("arc_stage", 0), 0), ARC_NONE, ARC_VERDICT)
		st["arc_day"] = SectManager.to_int(r.get("arc_day", 0), 0)
		st["arc_stance"] = str(r.get("arc_stance", ""))
		var inv: Dictionary = (content[str(sid)].get("arc", {}) as Dictionary).get("investigation", {})
		var valid_clues: Array[String] = []
		for cl in inv.get("clues", []):
			valid_clues.append(str((cl as Dictionary).get("id", "")))
		var clues: Array = []
		if r.get("clues") is Array:
			for c in r["clues"]:
				if valid_clues.has(str(c)) and not clues.has(str(c)):
					clues.append(str(c))
		st["clues"] = clues
		st["poisoner_caught"] = SectManager.to_bool(r.get("poisoner_caught", false))
		st["contract_taken"] = SectManager.to_bool(r.get("contract_taken", false))
		var bouts := (_arena_cfg(str(sid)).get("bouts", []) as Array).size()
		st["arena_bout"] = clampi(SectManager.to_int(r.get("arena_bout", 0), 0), 0, bouts)
		st["arena_wins"] = clampi(SectManager.to_int(r.get("arena_wins", 0), 0), 0, int(st["arena_bout"]))
		var hp: Variant = r.get("arena_hp", 100.0)
		st["arena_hp"] = clampf(float(hp), 1.0, 100.0) if hp is float or hp is int else 100.0
		st["arena_half"] = SectManager.to_bool(r.get("arena_half", false)) and int(st["arc_stage"]) == ARC_ARENA and int(st["arena_bout"]) < bouts and ((_arena_cfg(str(sid))["bouts"] as Array)[int(st["arena_bout"])] as Dictionary).has("second")
		st["arena_edge"] = SectManager.to_bool(r.get("arena_edge", false))
		st["grad_retry_day"] = SectManager.to_int(r.get("grad_retry_day", 0), 0)
		st["free_pill_day"] = SectManager.to_int(r.get("free_pill_day", -1), -1)
		st["hunt_last_day"] = SectManager.to_int(r.get("hunt_last_day", -1), -1)
		st["hunt_wins"] = maxi(0, SectManager.to_int(r.get("hunt_wins", 0), 0))
		var failed: Dictionary = {}
		if r.get("daily_failed") is Dictionary:
			for k in (r["daily_failed"] as Dictionary).keys():
				failed[str(k)] = SectManager.to_int(r["daily_failed"][k], -1)
		st["daily_failed"] = failed
		st["month_event_day"] = SectManager.to_int(r.get("month_event_day", r.get("xun_event_day", -1)), -1)
		var seen_ev: Variant = r.get("events_seen", r.get("xun_seen")) # 按旬过时叫 xun_seen
		st["events_seen"] = (seen_ev as Array).filter(func(x: Variant) -> bool: return x is String) if seen_ev is Array else []
		st["field"] = field.import_state(str(sid), r.get("field"))
		st["side"] = side.import_state(str(sid), r.get("side"))
		st["guest"] = guest.import_state(str(sid), r.get("guest"))
		var clock := SectManager.to_int(d.get("clock", 1), 1)
		if clock < STORY_CLOCK:
			_upgrade_clock(st, SectManager.DAYS_PER_XUN if clock == 2 else 1)
		if SectManager.to_int(r.get("arc_rev", 0), 0) < ARC_REV and int(st["arc_stage"]) in [ARC_PREP, ARC_ARENA]:
			# 改版前查案、打擂到一半：从登册之后的开场重新来（写的是新年历的日子，放在换算之后）
			st.merge({"arc_stage": ARC_PREP, "arc_stance": "", "clues": [], "poisoner_caught": false, "arena_bout": 0, "arena_wins": 0, "arena_hp": 100.0, "arena_half": false, "arena_edge": false, "arc_day": _today()}, true)
	story = fresh
	_clear_runtime()
	refresh_day_guide()
	if dq != null:
		dq.refresh_npc_indicators()
	return true


## 换历法以前的存档（turn 天算一回）：按月算的把一回当一个月，按天算的（登册、打擂、伏击）隔几天还是几天
func _upgrade_clock(st: Dictionary, turn: int) -> void:
	if sect_manager == null:
		return
	for key: String in ["free_pill_day", "grad_retry_day", "month_event_day"]:
		st[key] = sect_manager.upgrade_day(int(st[key]), turn)
	for key: String in ["chore_day", "chore_ok_day", "daily_failed"]:
		for did: String in st[key]:
			st[key][did] = sect_manager.upgrade_day(int(st[key][did]), turn)
	for key: String in ["arc_day", "hunt_last_day"]:
		if int(st[key]) > 0:
			st[key] = _today() - (sect_manager.saved_today - int(st[key]))
