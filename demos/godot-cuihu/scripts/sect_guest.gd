class_name SectGuest
extends RefCounted

## 散修在门派里做客（看板 #151）：不拜师，靠帮忙和切磋攒交情学武功。内容在 data/sect_guest.json。
## - 每月帮两件忙、头一回打赢谁，都涨声望；声望从 0 起，最多 80，门派衰败时 60
## - 武功都要先打赢教的人（松鹤不打架，帮他理药材）。外门的声望 20，真传要先当上客卿
## - 声望到 60，在山上过夜时演《封山那一夜》，演完是客卿
## - 一门练到七重，老艄公来卖鱼；跟掌教说了，接他五招，能挑一门绝学，只有一回
## - 重数：客人学到七重，散修当了客卿能到十重，拜过别派的一直是七重；自己照谱子练的只到四重
## 进度存在门派剧情状态的 guest 里。真拜了师，这些就都不算了，只把声望带过去

const PATH := "res://data/sect_guest.json"
const PREFIX := "guest:"
const RANK_OUTSIDER := 7
const RANK_SELF := 4
const RANK_FULL := 10
const JOIN_CARRY := 39 # 改拜师时最多带过去多少声望
const KINDS := ["taught", "self", "chosen"]
const WORDS := ["guest", "insider", "keqing", "guest_snow", "guest_boat", "guest_picked"]

## 老艄公那段走到哪了
enum Ferry { NONE, MET, PROVED, PICKED }

var dir: SectStoryDirector
var content: Dictionary = {}
var snow := false # 封山那一夜正在演，不存档


func _init(p_dir: SectStoryDirector) -> void:
	dir = p_dir
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if raw is Dictionary:
		content = raw["sects"]
	else:
		push_error("SectGuest: invalid " + PATH)


static func new_state() -> Dictionary:
	return {
		"visiting": false,
		"renown": 0,
		"keqing": false,
		"arts": {}, # 做客时学来的武功 -> taught / self / chosen，管最高能练到几重
		"jobs": {}, # 找谁帮过忙 -> 最近哪天，一人一月一回
		"job_count": {}, # 找谁帮过几回，决定下回轮到哪件
		"herbs": 0, # 理好过几回药材
		"wins": [], # 头一回打赢、涨过声望的
		"ferry": Ferry.NONE,
		"returned": false, # 铁掌谱还回去了
		"heard": false, # 听清虚讲过老艄公的事
	}


func state(sid: String) -> Dictionary:
	return dir.get_story(sid).get("guest", {})


func cfg(sid: String) -> Dictionary:
	return content.get(sid, {})


## 山门肯留人：没拜进来过，眼下也没有别的师门
func can_visit(sid: String) -> bool:
	return content.has(sid) and dir.sect_manager != null and dir._status(sid) == SectManager.STATUS_NONE and dir.sect_manager.active_sect_id() == "" and dir.sect_manager.can_enter(sid)["ok"]


func is_guest(sid: String) -> bool:
	return bool(state(sid).get("visiting", false)) and can_visit(sid)


## 别派出了师的人，不能再拜师
func has_master() -> bool:
	return dir.sect_manager.home_sect_id() != ""


func renown_cap(sid: String) -> int:
	return mini(int(cfg(sid)["renown_cap"]), dir.sect_manager.get_renown_cap(sid))


func add_renown(sid: String, amount: int) -> int:
	var st := state(sid)
	var before := int(st["renown"])
	st["renown"] = clampi(before + amount, 0, maxi(before, renown_cap(sid)))
	return int(st["renown"]) - before


func check_word(sid: String, word: String) -> bool:
	var st := state(sid)
	match word:
		"guest":
			return is_guest(sid)
		"insider": # 门里人，或者在山上做客的
			return dir._is_disciple(sid) or is_guest(sid)
		"keqing":
			return is_guest(sid) and bool(st["keqing"])
		"guest_snow":
			return is_guest(sid) and not bool(st["keqing"]) and int(st["renown"]) >= int(cfg(sid)["keqing_at"])
		"guest_boat":
			return is_guest(sid) and bool(st["keqing"]) and int(st["ferry"]) == Ferry.NONE and _deep_arts(sid) >= 1
		"guest_picked":
			return is_guest(sid) and int(st["ferry"]) == Ferry.PICKED
	return false


## 在这儿学的武功，有几门练到了能挑绝学的重数
func _deep_arts(sid: String) -> int:
	var need := int(cfg(sid)["pick_rank"])
	return (state(sid)["arts"] as Dictionary).keys().filter(func(a: String) -> bool: return str(state(sid)["arts"][a]) == "taught" and dir._art_rank(a) >= need).size()


# ------------------------------------------------------------------ 武功

## 这门武功最高能练到几重：只管做客学来的，真拜了师、或是别处学的，都是十重
func cap_of(art: String) -> int:
	for sid: String in content:
		var st := state(sid)
		var kind := str((st.get("arts", {}) as Dictionary).get(art, ""))
		if kind == "" or dir._is_disciple(sid):
			continue
		match kind:
			"self":
				return RANK_SELF
			"chosen":
				return RANK_FULL
		return RANK_FULL if bool(st["keqing"]) and not has_master() else RANK_OUTSIDER
	return RANK_FULL


## 练到顶以后那句话
func cap_text(art: String) -> String:
	match cap_of(art):
		RANK_SELF:
			return "没人指点，自己练到这儿就上不去了"
		RANK_OUTSIDER:
			return "不是武当弟子，只能练到这一重" if has_master() else "当上客卿，才能接着往上练"
	return ""


## 不经人教的武功，做客的人能不能学：老虎身上悟的要声望够，谱子要没还回去
func can_grant(sid: String, art: String) -> bool:
	if not is_guest(sid):
		return false
	if art == str(cfg(sid)["manual"]["art"]):
		return not bool(state(sid)["returned"])
	var need: Dictionary = cfg(sid)["win_arts"]
	if not need.has(art) or int(state(sid)["renown"]) < int(need[art]):
		return false
	return not bool(_lesson(sid, art).get("keqing", false)) or bool(state(sid)["keqing"])


func note_art(sid: String, art: String) -> void:
	state(sid)["arts"][art] = "self" if art == str(cfg(sid)["manual"]["art"]) else "taught"


func _lesson(sid: String, art: String) -> Dictionary:
	for l: Dictionary in cfg(sid).get("lessons", []):
		if str(l["learn"]) == art:
			return l
	return {}


## 这个人能教、主角还没学的。自己照谱子练过的，还了谱子可以从头听他讲
func _lessons(sid: String, role: String) -> Array:
	var arts: Dictionary = state(sid)["arts"]
	return (cfg(sid)["lessons"] as Array).filter(func(l: Dictionary) -> bool:
		if bool(l.get("manual", false)) and not bool(state(sid)["returned"]):
			return false
		return str(l["npc"]) == role and (not dir.martial.is_learned(str(l["learn"])) or str(arts.get(str(l["learn"]), "")) == "self"))


func _beaten(sid: String, enc: String) -> bool:
	return (dir.get_story(sid)["beaten"] as Array).has(enc)


## 眼下还差什么：hint 写在灰掉的选项上，line 是对方说的话；match 为真是交情够了，只差打赢他
func block(sid: String, l: Dictionary) -> Dictionary:
	var st := state(sid)
	if bool(l.get("keqing", false)) and not bool(st["keqing"]):
		return {"hint": "客卿才能学"}
	if int(st["renown"]) < int(l["at"]):
		return {"hint": "声望 %d/%d" % [int(st["renown"]), int(l["at"])]}
	if l.has("beat") and not _beaten(sid, str(l["beat"])):
		return {"hint": "先破剑阵" if str(l["beat"]).ends_with("_array") else "先打赢他" if str(l["npc"]) != "senior" else "先打赢她", "line": str(l.get("beat_line", "")), "match": true}
	if l.has("herbs") and int(st["herbs"]) < int(l["herbs"]):
		return {"hint": "理药材 %d/%d" % [int(st["herbs"]), int(l["herbs"])], "line": str(l["herbs_line"])}
	if l.has("cond") and (dir.conditions == null or not dir.conditions.test(l["cond"])):
		return {"hint": str(l["cond_hint"]), "line": str(l["cond_line"])}
	return _short_of(sid, l)


## 学识和武学点够不够
func _short_of(sid: String, l: Dictionary) -> Dictionary:
	var know := _knowledge_for(str(l["learn"]))
	if int(dir._game_get("knowledge_level", 1)) < know:
		return {"hint": "学识要到 %d" % know, "line": str(cfg(sid)["poor_line"])}
	var lack := int(l.get("cost", 0)) - int(dir._game_get("martial_points", 0))
	if lack > 0:
		return {"hint": "武学点还差 %d" % lack, "line": str(cfg(sid)["poor_line"])}
	return {}


func _knowledge_for(art: String) -> int:
	var d: Resource = dir.martial.skills_by_id.get(art, dir.martial.internal_arts_by_id.get(art))
	return int(d.get("knowledge_req")) if d != null else 99


func _learn(sid: String, l: Dictionary, kind: String) -> bool:
	var art := str(l["learn"])
	if not dir.martial.is_learned(art) and not dir.martial.learn(art):
		return false
	if int(l.get("cost", 0)) > 0:
		dir.game_state.call("spend_martial_points", int(l["cost"]))
	state(sid)["arts"][art] = kind
	dir._emit(sid, "lesson_learned", {"art": art})
	return true


# ------------------------------------------------------------------ 说话

## 守山弟子对还没拜师的人多问一句
func offer(sid: String) -> Array:
	return [dir._choice(str(cfg(sid)["stay_label"]), PREFIX + "stay:" + sid), dir._farewell()] if can_visit(sid) else []


func dialogue(sid: String, npc: String, role: String) -> String:
	var c := cfg(sid)
	var pages: Array = []
	for g: Dictionary in c["greet"][role]:
		if not g.has("cond") or dir.conditions != null and dir.conditions.test(g["cond"]):
			pages = [str(g["line"])]
			break
	var choices := _story_choices(sid, role)
	var job := _job_choice(sid, role)
	if not job.is_empty():
		choices.append(job)
	if not _lessons(sid, role).is_empty():
		choices.append(dir._choice(str(c["ask_label"]), PREFIX + "ask:" + sid))
	if role == "gatekeeper" and not has_master():
		choices.append(dir._choice(str(c["join_label"]), PREFIX + "join:" + sid))
	if choices.is_empty():
		return dir._make_dialogue(npc, pages)
	choices.append(dir._farewell())
	return dir._make_dialogue(npc, pages, choices)


func _story_choices(sid: String, role: String) -> Array:
	var out: Array = []
	if role != "master":
		return out
	var st := state(sid)
	var m: Dictionary = cfg(sid)["manual"]
	if not bool(st["returned"]) and (dir._game_get("inventory_items", []) as Array).has(str(m["item"])):
		out.append(dir._choice(str(m["label"]), PREFIX + "manual:" + sid))
	match int(st["ferry"]):
		Ferry.MET:
			out.append(dir._choice(str(cfg(sid)["ferry"]["label"]), PREFIX + "boat:" + sid))
		Ferry.PROVED:
			out.append(dir._choice("挑一门武功", PREFIX + "picks:" + sid))
		Ferry.PICKED: # 赢了那场没接着去祖师像前，随时能去
			for p: Dictionary in cfg(sid)["ferry"]["picks"]:
				if p.has("scene") and str(st["arts"].get(str(p["learn"]), "")) == "chosen" and not bool(dir.game_state.call("get_flag", "cs_seen_" + str(p["scene"]), false)):
					out.append(dir._choice(str(p["scene_label"]), "cutscene:" + str(p["scene"])))
	return out


func indicator(sid: String, role: String) -> String:
	if not _story_choices(sid, role).is_empty():
		return "！"
	if _lessons(sid, role).any(func(l: Dictionary) -> bool: return block(sid, l).is_empty()):
		return "！"
	var job := _job_choice(sid, role)
	return "！" if not job.is_empty() and not bool(job.get("disabled", false)) else ""


# ------------------------------------------------------------------ 帮忙

func jobs_left(sid: String) -> int:
	return int(cfg(sid)["jobs_per_month"]) - (state(sid)["jobs"] as Dictionary).values().filter(func(d: Variant) -> bool: return dir._this_month(int(d))).size()


func _job_choice(sid: String, role: String) -> Dictionary:
	var job: Dictionary = (cfg(sid)["jobs"] as Dictionary).get(role, {})
	if job.is_empty() or dir._this_month(int((state(sid)["jobs"] as Dictionary).get(role, -1))):
		return {}
	var c := dir._choice(str(job["label"]), PREFIX + "job:%s:%s" % [sid, role])
	if jobs_left(sid) <= 0:
		c.merge({"disabled": true, "hint": str(cfg(sid)["jobs_done_hint"])})
	return c


func job_scene(sid: String, role: String) -> Dictionary:
	var scenes: Array = cfg(sid)["jobs"][role]["scenes"]
	return scenes[int((state(sid)["job_count"] as Dictionary).get(role, 0)) % scenes.size()]


func do_job(sid: String, role: String, idx: int) -> Dictionary:
	var c := _job_choice(sid, role) if is_guest(sid) and cfg(sid)["jobs"].has(role) else {}
	if c.is_empty() or bool(c.get("disabled", false)):
		return {"ok": false}
	var opts: Array = job_scene(sid, role)["options"]
	if idx < 0 or idx >= opts.size():
		return {"ok": false}
	var opt: Dictionary = opts[idx]
	var g: Dictionary = cfg(sid)["grades"][str(opt["grade"])]
	var st := state(sid)
	st["jobs"][role] = dir._today()
	st["job_count"][role] = int((st["job_count"] as Dictionary).get(role, 0)) + 1
	if bool(cfg(sid)["jobs"][role].get("herbs", false)) and str(opt["grade"]) != "fail":
		st["herbs"] = int(st["herbs"]) + 1
	var got := add_renown(sid, int(g["renown"]))
	if int(g["silver"]) > 0:
		dir.game_state.call("add_silver", int(g["silver"]))
	if dir.game_state.has_method("advance_shichen"):
		var cur := int((dir._game_get("world_calendar", {}) as Dictionary).get("shichen_index", 0))
		dir.game_state.call("advance_shichen", clampi(11 - cur, 0, SectStoryDirector.DAILY_SHICHEN))
	dir._emit(sid, "guest_job", {"role": role, "grade": opt["grade"]})
	return {"ok": true, "line": str(opt["line"]), "gain": dir._gain_text(got, int(g["silver"]), 0)}


## 这个月帮过忙，静坐时也把功夫理一遍
func worked(sid: String) -> bool:
	return is_guest(sid) and jobs_left(sid) < int(cfg(sid)["jobs_per_month"])


# ------------------------------------------------------------------ 学武功

## 学武功的菜单：缺什么写在选项上；交情够了、只差打赢他的，底下多一条「来比」
func _menu(sid: String, role: String) -> Array:
	var out: Array = []
	var asked: Array[String] = []
	for l: Dictionary in _lessons(sid, role):
		var price := "（%d 武学点）" % int(l["cost"]) if int(l["cost"]) > 0 else ""
		var c := dir._choice(dir.martial.display_name_of(str(l["learn"])) + price, PREFIX + "learn:%s:%s" % [sid, l["learn"]])
		var b := block(sid, l)
		if not b.is_empty():
			c.merge({"disabled": true, "hint": b["hint"]})
		out.append(c)
		if bool(b.get("match", false)) and not asked.has(str(l["beat"])):
			asked.append(str(l["beat"]))
	for enc in asked:
		out.append(dir._choice(str(_match_of(sid, enc)["beat_ask"]), PREFIX + "match:%s:%s" % [sid, enc]))
	out.append(dir._farewell())
	return out


## 一场切磋的话写在第一门要打这一场的武功上
func _match_of(sid: String, enc: String) -> Dictionary:
	for l: Dictionary in (cfg(sid)["lessons"] as Array) + (cfg(sid)["ferry"]["picks"] as Array):
		if str(l.get("beat", "")) == enc and l.has("win_line"):
			return l
	return {}


## 打开菜单时：有现在就能学的，问学哪门；没有就说缺什么
func _ask_pages(sid: String, role: String) -> Array:
	if _lessons(sid, role).any(func(l: Dictionary) -> bool: return block(sid, l).is_empty()):
		return [str(cfg(sid)["ready_line"][role])]
	for l: Dictionary in _lessons(sid, role):
		var line := str(block(sid, l).get("line", ""))
		if line != "":
			return [line]
	return [str(cfg(sid)["ask_line"][role])]


func learn(sid: String, role: String, art: String) -> Dictionary:
	for l in _lessons(sid, role):
		if str(l["learn"]) == art and block(sid, l).is_empty() and _learn(sid, l, "taught"):
			return {"ok": true, "pages": [str(l["line"])], "gain": dir._learned_text(art)}
	return {"ok": false, "pages": []}


func _can_match(sid: String, enc: String) -> bool:
	return (cfg(sid)["lessons"] as Array).any(func(l: Dictionary) -> bool: return str(l.get("beat", "")) == enc and bool(block(sid, l).get("match", false)))


## 打完一场。first 是从没赢过；涨声望只有头一回
func finish_duel(sid: String, npc: String, enc: String, won: bool) -> void:
	var f: Dictionary = cfg(sid)["ferry"]
	if enc == str(f["encounter"]):
		if won and int(state(sid)["ferry"]) == Ferry.MET:
			state(sid)["ferry"] = Ferry.PROVED
		dir._emit(sid, "guest_five", {"won": won})
		dir._open_after_battle(sid, npc, [str(f["win_line" if won else "lose_line"])], _pick_menu(sid) if won else [dir._choice("再来五招", PREFIX + "five:" + sid), dir._choice(str(f["later_label"]))])
		return
	var l := _match_of(sid, enc)
	var gain := 0
	if won and not (state(sid)["wins"] as Array).has(enc):
		(state(sid)["wins"] as Array).append(enc)
		gain = add_renown(sid, int(cfg(sid)["first_win"]))
	dir._emit(sid, "guest_duel", {"encounter": enc, "won": won})
	if l.has("scene"): # 打赢掌教的那一场，接着去祖师像前
		if won and _pick(sid, str(l["learn"])):
			dir._open_after_battle(sid, npc, [str(l["win_line"])], [dir._choice("我这就去", "cutscene:" + str(l["scene"]))], "", dir._learned_text(str(l["learn"])))
		else:
			dir._open_after_battle(sid, npc, [str(l["lose_line"])], [dir._choice("再来一回", PREFIX + "pick:%s:%s" % [sid, l["learn"]]), dir._choice("改日再来")])
		return
	var role := str((dir.npc_roles.get(npc, {}) as Dictionary).get("role", ""))
	if won:
		dir._open_after_battle(sid, npc, [str(l["win_line"])], _menu(sid, role) if not _lessons(sid, role).is_empty() else [], "", dir._gain_text(gain, 0, 0))
	else:
		dir._open_after_battle(sid, npc, [str(l["lose_line"])], [dir._choice("再来一回", PREFIX + "match:%s:%s" % [sid, enc]), dir._choice("改日再来")])


# ------------------------------------------------------------------ 客卿和绝学

## 去睡觉：声望够了，先演封山那一夜
func on_rest(sid: String) -> bool:
	if not check_word(sid, "guest_snow"):
		return false
	snow = true
	if dir.side._play(sid, cfg(sid)["snow"]):
		return true
	snow = false
	return false


func give_token(sid: String) -> void:
	if not is_guest(sid) or bool(state(sid)["keqing"]):
		return
	state(sid)["keqing"] = true
	snow = false
	dir.side.end_night()
	dir._to_morning_after(1)
	if dir.game_state.has_method("modify_stamina"): # 睡下去才演的这一夜，天亮了气力照样回满
		dir.game_state.call("modify_stamina", int(dir._game_get("max_stamina", 100)))
	dir._queue_toast(str(cfg(sid)["snow"]["toast"]))
	dir._emit(sid, "guest_keqing", {})


func meet_boatman(sid: String) -> void:
	if check_word(sid, "guest_boat"):
		state(sid)["ferry"] = Ferry.MET
		dir._emit(sid, "guest_boat", {})


func return_manual(sid: String) -> Dictionary:
	var m: Dictionary = cfg(sid)["manual"]
	var bag: Array = dir._game_get("inventory_items", [])
	if bool(state(sid)["returned"]) or not bag.has(str(m["item"])):
		return {"ok": false}
	bag.erase(str(m["item"]))
	state(sid)["returned"] = true
	var got := add_renown(sid, int(m["renown"]))
	dir._emit(sid, "guest_manual", {})
	return {"ok": true, "pages": [str(m["line"])], "gain": dir._gain_text(got, 0, 0)}


func _pick_block(sid: String, p: Dictionary) -> Dictionary:
	if dir.martial.is_learned(str(p["learn"])):
		return {"hint": "已经会了"}
	var deep := _deep_arts(sid)
	if deep < int(p.get("inner", 1)):
		return {"hint": "武当武功要有 %d 门练到七重" % int(p["inner"])}
	return _short_of(sid, p)


func _pick_menu(sid: String) -> Array:
	var out: Array = []
	for p: Dictionary in cfg(sid)["ferry"]["picks"]:
		var c := dir._choice(str(p.get("ask", dir.martial.display_name_of(str(p["learn"])))), PREFIX + "pick:%s:%s" % [sid, p["learn"]])
		var b := _pick_block(sid, p)
		if not b.is_empty():
			c.merge({"disabled": true, "hint": b["hint"]})
		out.append(c)
	out.append(dir._choice(str(cfg(sid)["ferry"]["later_pick"])))
	return out


func _pick_of(sid: String, art: String) -> Dictionary:
	for p: Dictionary in cfg(sid)["ferry"]["picks"]:
		if str(p["learn"]) == art:
			return p
	return {}


func _pick(sid: String, art: String) -> bool:
	var p := _pick_of(sid, art)
	if p.is_empty() or not is_guest(sid) or int(state(sid)["ferry"]) != Ferry.PROVED or not _pick_block(sid, p).is_empty() or not _learn(sid, p, "chosen"):
		return false
	state(sid)["ferry"] = Ferry.PICKED
	dir._emit(sid, "guest_pick", {"art": art})
	return true


# ------------------------------------------------------------------ 动作

func handle(action: String) -> void:
	var parts := action.substr(PREFIX.length()).split(":")
	var sid := parts[1] if parts.size() > 1 else ""
	if not content.has(sid):
		return
	var arg := parts[2] if parts.size() > 2 else ""
	var npc := dir.dq.active_dialogue_npc_id
	var role := str((dir.npc_roles.get(npc, {}) as Dictionary).get("role", ""))
	var c := cfg(sid)
	if parts[0] == "stay":
		if can_visit(sid):
			state(sid)["visiting"] = true
			dir._emit(sid, "guest_stay", {})
			dir._redirect(npc, [str(c["stay_line"])])
			dir._queue_toast(str(c["stay_toast"]))
		return
	if not is_guest(sid):
		return
	match parts[0]:
		"join":
			if not has_master():
				state(sid)["visiting"] = false
				dir._emit(sid, "guest_leave", {})
				dir._redirect(npc, [str(c["join_line"])])
		"job":
			if c["jobs"].has(arg) and not _job_choice(sid, arg).is_empty():
				var choices: Array = []
				var opts: Array = job_scene(sid, arg)["options"]
				for i in range(opts.size()):
					choices.append(dir._choice(str(opts[i]["label"]), PREFIX + "do:%s:%s:%d" % [sid, arg, i]))
				dir._redirect(npc, [str(job_scene(sid, arg)["prompt"])], choices)
		"do":
			var r := do_job(sid, arg, int(parts[3]) if parts.size() > 3 else -1)
			if bool(r["ok"]):
				dir._redirect(npc, [str(r["line"])])
				dir._queue_toast(str(r["gain"]))
		"ask":
			dir._redirect(npc, _ask_pages(sid, role), _menu(sid, role))
		"learn":
			_teach(sid, npc, arg, learn(sid, role, arg), role)
		"match":
			if _can_match(sid, arg):
				dir._fight_when_ready(dir.start_duel.bind("guest", sid, arg, npc))
		"manual":
			var back := return_manual(sid)
			if bool(back["ok"]):
				dir._redirect(npc, back["pages"])
				dir._queue_toast(str(back["gain"]))
		"token":
			give_token(sid)
		"dawn":
			dir._to_morning_after(1)
		"met":
			meet_boatman(sid)
		"boat":
			if int(state(sid)["ferry"]) == Ferry.MET:
				var f: Dictionary = c["ferry"]
				var told := bool(state(sid)["heard"])
				state(sid)["heard"] = true
				dir._redirect(npc, [str(f["again"])] if told else f["pages"], [dir._choice(str(f["fight_label"]), PREFIX + "five:" + sid), dir._choice(str(f["later_label"]))])
		"five":
			if int(state(sid)["ferry"]) == Ferry.MET:
				dir._fight_when_ready(dir.start_duel.bind("guest", sid, str(c["ferry"]["encounter"]), npc))
		"picks":
			if int(state(sid)["ferry"]) == Ferry.PROVED:
				dir._redirect(npc, [str(c["ferry"]["pick_line"])], _pick_menu(sid))
		"pick":
			var p := _pick_of(sid, arg)
			if p.is_empty() or int(state(sid)["ferry"]) != Ferry.PROVED or not _pick_block(sid, p).is_empty():
				return
			if p.has("beat"):
				dir._redirect(npc, [str(p["line"])], [dir._choice("来吧", PREFIX + "full:%s:%s" % [sid, arg]), dir._choice(str(c["ferry"]["later_label"]))])
			elif _pick(sid, arg):
				_teach(sid, npc, arg, {"ok": true, "pages": [str(p["line"])], "gain": dir._learned_text(arg)})
		"full":
			var q := _pick_of(sid, arg)
			if q.has("beat") and int(state(sid)["ferry"]) == Ferry.PROVED and _pick_block(sid, q).is_empty():
				dir._fight_when_ready(dir.start_duel.bind("guest", sid, str(q["beat"]), npc))


## 学会以后照师父教徒弟那样演一遍；演不成就只说话
func _teach(sid: String, npc: String, art: String, got: Dictionary, role: String = "") -> void:
	if not bool(got["ok"]):
		return
	var show := dir._can_show_lesson(art)
	var more := [] if show else ask_more(sid, role)
	dir._redirect(npc, got["pages"], more[1] if not more.is_empty() else [])
	if show:
		dir._lesson_show = {"npc": npc, "sid": sid, "art": art, "gain": str(got["gain"])}
	else:
		dir._queue_toast(str(got["gain"]))


## 学完一门，这个人还有能教的，接着问：[说的话, 选项]，没有就是空的
func ask_more(sid: String, role: String) -> Array:
	if not _lessons(sid, role).any(func(l: Dictionary) -> bool: return block(sid, l).is_empty()):
		return []
	return [_ask_pages(sid, role), _menu(sid, role)]


## 客卿、绝学也送经脉点，只给没有师门的散修；拜了师的按弟子算
func meridian_gifts(sid: String, pts: Dictionary) -> int:
	if not content.has(sid) or has_master():
		return 0
	return int(pts["inner"]) * int(bool(state(sid)["keqing"])) + int(pts["insight"]) * int(int(state(sid)["ferry"]) == Ferry.PICKED)


# ------------------------------------------------------------------ 指引

func hint(sid: String) -> String:
	var g: Dictionary = cfg(sid)["guide"]
	if check_word(sid, "guest_snow"):
		return str(g["snow"])
	if check_word(sid, "guest_boat"):
		return str(g["boat"])
	match int(state(sid)["ferry"]):
		Ferry.MET:
			return str(g["told"])
		Ferry.PROVED:
			return str(g["pick"])
	var left := jobs_left(sid)
	if left <= 0:
		return str(g["rest"])
	var open: Array = (cfg(sid)["jobs"] as Dictionary).keys().filter(func(r: String) -> bool: return not _job_choice(sid, r).is_empty())
	return str(g["jobs"]) % [left, str(cfg(sid)["places"][open[0]])]


## 门派页面上：[[武功, 怎么样了], …]
func art_rows(sid: String) -> Array:
	var out: Array = []
	for l: Dictionary in cfg(sid)["lessons"]:
		if bool(l.get("manual", false)) and not bool(state(sid)["returned"]):
			continue
		var art := str(l["learn"])
		if dir.martial.is_learned(art):
			out.append([dir.martial.display_name_of(art), "%s重" % SectStoryDirector._num(dir._art_rank(art)), true])
		else:
			var b := block(sid, l)
			out.append([dir.martial.display_name_of(art), "可以学了" if b.is_empty() else str(b["hint"]), b.is_empty()])
	return out


# ------------------------------------------------------------------ 拜师、存档、检查

## 拜了师：声望带一部分过去，做客时的账清掉。铁掌谱还了、还没学的，再交给他自己参
func on_joined(sid: String) -> void:
	if not content.has(sid):
		return
	var had := mini(JOIN_CARRY, int(state(sid)["renown"]))
	var m: Dictionary = cfg(sid)["manual"]
	if bool(state(sid)["returned"]) and not dir.martial.is_learned(str(m["art"])):
		dir.game_state.call("add_item", str(m["item"]))
		dir._queue_toast(str(m["join_toast"]))
		dir._check_manuals.call_deferred()
	dir.get_story(sid)["guest"] = new_state()
	var more := had - dir.sect_manager.get_renown(sid)
	if more > 0:
		dir.sect_manager.grant_renown(sid, more, "guest")


func import_state(sid: String, raw: Variant) -> Dictionary:
	var out := new_state()
	if not raw is Dictionary or not content.has(sid):
		return out
	var r: Dictionary = raw
	for key: String in ["visiting", "keqing", "returned", "heard"]:
		out[key] = SectManager.to_bool(r.get(key, false))
	out["renown"] = clampi(SectManager.to_int(r.get("renown", 0), 0), 0, int(cfg(sid)["renown_cap"]))
	out["herbs"] = maxi(0, SectManager.to_int(r.get("herbs", 0), 0))
	out["ferry"] = clampi(SectManager.to_int(r.get("ferry", 0), 0), Ferry.NONE, Ferry.PICKED) if bool(out["keqing"]) else Ferry.NONE
	var known: Array = ((cfg(sid)["lessons"] as Array) + (cfg(sid)["ferry"]["picks"] as Array)).map(func(l: Dictionary) -> String: return str(l["learn"])) + (cfg(sid)["win_arts"] as Dictionary).keys()
	if r.get("arts") is Dictionary:
		for art: Variant in r["arts"]:
			if known.has(str(art)) and KINDS.has(str(r["arts"][art])):
				out["arts"][str(art)] = str(r["arts"][art])
	for key: String in ["jobs", "job_count"]:
		if r.get(key) is Dictionary:
			for role: Variant in r[key]:
				if (cfg(sid)["jobs"] as Dictionary).has(str(role)):
					out[key][str(role)] = maxi(0, SectManager.to_int(r[key][role], 0))
	if r.get("wins") is Array:
		for enc: Variant in r["wins"]:
			if enc is String and not (out["wins"] as Array).has(enc):
				out["wins"].append(enc)
	return out


func validate() -> Array[String]:
	var errs: Array[String] = []
	for sid: String in content:
		var c := cfg(sid)
		if not dir.content.has(sid):
			errs.append("sect_guest: unknown sect " + sid)
			continue
		var roles: Dictionary = dir.content[sid]["roles"]
		for role: String in roles:
			if (c["greet"].get(role, []) as Array).is_empty() or str(c["ask_line"].get(role, "")) == "" or str(c["ready_line"].get(role, "")) == "" or str(c["places"].get(role, "")) == "":
				errs.append("sect_guest %s: %s needs greet, ask_line, ready_line and places" % [sid, role])
		for role: String in c["jobs"]:
			for s: Dictionary in c["jobs"][role]["scenes"]:
				var grades: Array = (s["options"] as Array).map(func(o: Dictionary) -> String: return str(o["grade"]))
				if not roles.has(role) or str(s["prompt"]) == "" or not grades.has("best") or grades.any(func(g: String) -> bool: return not (c["grades"] as Dictionary).has(g)):
					errs.append("sect_guest %s: bad job of %s" % [sid, role])
		for l: Dictionary in (c["lessons"] as Array) + (c["ferry"]["picks"] as Array):
			var art := str(l["learn"])
			if not dir.martial.skills_by_id.has(art) and not dir.martial.internal_arts_by_id.has(art) or str(l["line"]) == "":
				errs.append("sect_guest %s: bad lesson %s" % [sid, art])
			if l.has("beat") and ((EnemyAI.get_encounter(str(l["beat"])).get("units", []) as Array).is_empty() or _match_of(sid, str(l["beat"])).is_empty()):
				errs.append("sect_guest %s: %s has no such fight" % [sid, art])
			if l.has("cond") and dir.conditions != null and dir.conditions.check_syntax(l["cond"]) != "":
				errs.append("sect_guest %s: %s bad cond" % [sid, art])
		errs.append_array(dir.side._check_place(c["snow"], "sect_guest %s: snow" % sid))
		dir._walk_text(c, "sect_guest." + sid, errs)
	return errs
