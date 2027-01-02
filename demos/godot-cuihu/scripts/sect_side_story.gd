class_name SectSideStory
extends RefCounted

## 同门支线（任务 #108）：内容在 sect_content.json 的 side_stories，一条支线几步，一步一步往下走。
## 一步可以是：
## - "on": "rest"：玩家去睡觉或静坐时先演 scene，演完接着睡
## - "role"：找门里某个人，点 label 演 scene
## - "errands"：同时要跑的几件事，各找一个人，挑一句话说，全办完才走下一步
## 每一步还可以写 "asides"：这段时间能对谁提起、对方怎么岔开，不影响往下走；说过一回就没了，"after" 是要先说过哪句
## 靠睡觉触发、又不是头一步的，还有带 "tail" 的，都要写 "hint"；这样的步骤有 cond 就再写 "wait"，条件没到时追踪栏显示它
## 演出里用 "sect:side_done:<门派>:<步骤 id>" 记一步办完。支线可以不做；登册之后没做完的就此作罢。
## 进度存在门派剧情状态的 side 里：{支线 id: {"step": 第几步, "done": [办完的跑腿和提过的话]}}

var dir: SectStoryDirector
var night := false # 支线的夜戏正在演（中间那场架也算），不存档
var rain := false # 这一夜下着大雨
var tail: SectTail = null # 正在跟踪
var _rest: Dictionary = {} # 夜里那段演完要接着睡的那一觉
var _cover: ColorRect = null # 跟踪还没开始、先盖着的黑幕
var _tail_gen := 0 # 每次作罢加一：排着队还没开始的跟踪看见号不对就不来了
var _idle := 0.0
var _resuming := false # 夜戏演完接着睡：一夜最多一段，不再查

const IDLE_SEC := 1.5


func _init(p_dir: SectStoryDirector) -> void:
	dir = p_dir


func clear_runtime() -> void:
	drop_tail()
	_rest = {}
	if dir.router != null and night:
		_set_night(false)
	night = false
	rain = false


## 切图的一刻：正在跟踪就作罢。天色留到新图铺开时再换，免得墨幕没合拢就天亮
func on_region_changing() -> void:
	if tail == null:
		return
	drop_tail()
	_rest = {}
	night = false
	rain = false
	dir.router.encounters_off = false


## 夜戏没人接着演了（换图失败、演出没开成）：过一会儿自己天亮，不能一直黑着、存不了档
func watch(delta: float) -> void:
	_idle = _idle + minf(delta, 0.1) if night and tail == null and _cover == null else 0.0 # 卡一大帧不算数
	if _idle > IDLE_SEC:
		_idle = 0.0
		_rest = {}
		_set_night(false)


func progress(sid: String, id: String) -> Dictionary:
	return (dir.get_story(sid)["side"] as Dictionary).get(id, {"step": 0, "done": []})


func is_started(sid: String, id: String) -> bool:
	return (dir.get_story(sid)["side"] as Dictionary).has(id)


func is_done(sid: String, id: String) -> bool:
	var s := _story(sid, id)
	return not s.is_empty() and int(progress(sid, id)["step"]) >= (s["steps"] as Array).size()


func _story(sid: String, id: String) -> Dictionary:
	for s: Dictionary in dir.content[sid].get("side_stories", []):
		if str(s["id"]) == id:
			return s
	return {}


## 眼下能往前走的几步：[{"story", "step"}]
func open_steps(sid: String) -> Array[Dictionary]:
	return _current_steps(sid).filter(func(o: Dictionary) -> bool: return bool(o["ready"]))


## 每条支线停在哪一步；ready 是条件到了没有
func _current_steps(sid: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var sm := dir.sect_manager
	if sm == null or not sm.is_member(sid) or sm.is_confined(sid) or int(dir.get_story(sid)["arc_stage"]) != SectStoryDirector.ARC_NONE:
		return out
	for s: Dictionary in dir.content[sid].get("side_stories", []):
		var i := int(progress(sid, str(s["id"]))["step"])
		if i >= (s["steps"] as Array).size():
			continue
		var step: Dictionary = s["steps"][i]
		out.append({"story": s, "step": step, "ready": _meets(step)})
	return out


func _meets(d: Dictionary) -> bool:
	return not d.has("cond") or dir.conditions != null and dir.conditions.test(d["cond"])


## 这一步还能提起的话：开了头才有，不用等条件到
func _asides(sid: String, o: Dictionary) -> Array[Dictionary]:
	var id := str(o["story"]["id"])
	var out: Array[Dictionary] = []
	if not is_started(sid, id):
		return out
	var said: Array = progress(sid, id)["done"]
	for a: Dictionary in (o["step"] as Dictionary).get("asides", []):
		if not said.has(str(a["id"])) and (not a.has("after") or said.has(str(a["after"]))) and _meets(a):
			out.append(a)
	return out


## 提起一句：返回对方的回答，记下说过了
func aside(sid: String, id: String, aside_id: String) -> Array:
	for o in _current_steps(sid):
		if str(o["story"]["id"]) != id:
			continue
		for a in _asides(sid, o):
			if str(a["id"]) == aside_id:
				_note_done(sid, id, aside_id)
				dir._emit(sid, "side_aside", {"story": id, "aside": aside_id})
				return a["pages"]
	return []


func _note_done(sid: String, id: String, what: String) -> void:
	var p := progress(sid, id)
	(dir.get_story(sid)["side"] as Dictionary)[id] = {"step": int(p["step"]), "done": (p["done"] as Array) + [what]}


## 这个人身上的支线选项
func choices(sid: String, role: String) -> Array:
	var out: Array = []
	for o in open_steps(sid):
		var id := str(o["story"]["id"])
		var step: Dictionary = o["step"]
		if str(step.get("role", "")) == role:
			out.append(dir._choice(str(step["label"]), "sect:side_play:%s:%s" % [sid, id]))
		for e in _left(sid, id, step):
			if str(e["role"]) == role:
				out.append(dir._choice(str(e["label"]), "sect:side_errand:%s:%s:%s" % [sid, id, e["id"]]))
	for o in _current_steps(sid):
		for a in _asides(sid, o):
			if str(a["role"]) == role:
				out.append(dir._choice(str(a["label"]), "sect:side_aside:%s:%s:%s" % [sid, o["story"]["id"], a["id"]]))
	return out


func _left(sid: String, id: String, step: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Dictionary in step.get("errands", []):
		if not (progress(sid, id)["done"] as Array).has(str(e["id"])):
			out.append(e)
	return out


func _open_step(sid: String, id: String) -> Dictionary:
	for o in open_steps(sid):
		if str(o["story"]["id"]) == id:
			return o["step"]
	return {}


## 演出、对话、打斗正忙着，不算没人接
func stay() -> void:
	_idle = 0.0


## 去睡觉：有夜里的戏就先演，返回 true；演完由 resume_rest 接着睡
func on_rest(sid: String, bed: String, art: String) -> bool:
	if _resuming:
		return false
	var alone: Dictionary = (dir.content[sid].get("rest", {}) as Dictionary).get("confined_night", {}) # 面壁思过的那一夜
	if not alone.is_empty() and dir.sect_manager.is_confined(sid) and dir.conditions != null and dir.conditions.test(alone["cond"]) and _play(sid, alone):
		_rest = {"sid": sid, "bed": bed, "art": art}
		return true
	for o in open_steps(sid):
		if str((o["step"] as Dictionary).get("on", "")) == "rest" and _play(sid, o["step"]):
			_rest = {"sid": sid, "bed": bed, "art": art}
			return true
	return false


func resume_rest() -> void:
	_set_night(false)
	if _rest.is_empty():
		return
	var r := _rest
	_rest = {}
	_resuming = true
	dir.rest_one_day(str(r["sid"]), true, str(r["bed"]), str(r["art"]))
	_resuming = false


func play_step(sid: String, id: String) -> bool:
	var step := _open_step(sid, id)
	return step.has("scene") and _play(sid, step)


func _play(sid: String, step: Dictionary) -> bool:
	var before := dir.router.current_region_id
	night = bool(step.get("night", false))
	rain = bool(step.get("rain", false))
	dir.router.encounters_off = night
	if step.has("region") and before != str(step["region"]) and not dir.router.travel_to(str(step["region"]), str(step["spawn"]), true):
		_set_night(false)
		return false
	dir.router.refresh_atmosphere()
	if dir._play_scene(step, "scene"):
		return true
	push_warning("SectSideStory: %s 没演成（%s）" % [step["scene"], sid])
	_set_night(false)
	return false


func _set_night(on: bool) -> void:
	if night != on or not on and (rain or dir.guest.snow):
		night = on
		dir.guest.snow = dir.guest.snow and on
		rain = rain and on
		dir.router.encounters_off = on
		dir.router.refresh_atmosphere()


# ------------------------------------------------------------------ 跟踪

## 演出交棒：换到要跟的那张图，他在前头走，玩家自己跟。跟到头演 tail.scene；半路出了这张图就算作罢，下回睡觉再来
func begin_tail(sid: String, step_id: String) -> void:
	for o in open_steps(sid):
		if str(o["step"]["id"]) == step_id and (o["step"] as Dictionary).has("tail"):
			drop_tail()
			_cover = SectTail.black_cover(dir)
			if not is_started(sid, str(o["story"]["id"])): # 跟出去过就算开了头：跟丢了，追踪栏提醒再来
				(dir.get_story(sid)["side"] as Dictionary)[str(o["story"]["id"])] = {"step": 0, "done": []}
			dir._fight_when_ready(_start_tail.bind(o["step"]["tail"], _tail_gen))
			return


func _start_tail(cfg: Dictionary, gen: int) -> void:
	if gen != _tail_gen: # 等墨幕的工夫读了档或者重来了
		return
	var cover := _cover
	var router := dir.router
	if router.current_region_id != str(cfg["region"]) and not router.travel_to(str(cfg["region"]), str(cfg["spawn"]), true):
		drop_tail()
		_rest = {}
		_set_night(false)
		return
	_cover = null
	var npc: Dictionary = dir.dq.npcs_by_id[str(cfg["npc"])]
	var who := CutsceneActor.new()
	who.actor_id = str(cfg["npc"])
	who.def = {}
	who.setup_npc(str(npc["sprite_sheet"]), str(npc["normal_sheet"]))
	who.add_moves(str(cfg["moves"]))
	tail = SectTail.new()
	router.dynamic_trigger_root.add_child(tail)
	tail.setup(cfg, who, router.player, router.active_region_script_ref.get_script().sample_walkable_height, cover)
	tail.finished.connect(_tail_done.bind(cfg))
	tail.failed.connect(func(why: String) -> void: dir._toast(str(cfg[why])))
	dir.dq.refresh_tracker()
	dir._toast(str(cfg["hint"]))


func _tail_done(cfg: Dictionary) -> void:
	drop_tail()
	if not dir._play_scene(cfg, "scene"):
		_rest = {}
		_set_night(false)


func drop_tail() -> void:
	_tail_gen += 1
	if is_instance_valid(_cover):
		_cover.get_parent().queue_free()
	_cover = null
	if is_instance_valid(tail):
		tail.set_physics_process(false)
		var locked := tail.locked
		tail.queue_free()
		if locked: # 被发现之后等着重来，操作是跟踪锁上的
			dir._release_controls()
	tail = null


## 演出里记一步办完
func finish_step(sid: String, step_id: String) -> void:
	for o in open_steps(sid):
		if str(o["step"]["id"]) == step_id:
			_advance(sid, o["story"], o["step"])
			return


func _advance(sid: String, s: Dictionary, step: Dictionary) -> void:
	var id := str(s["id"])
	(dir.get_story(sid)["side"] as Dictionary)[id] = {"step": int(progress(sid, id)["step"]) + 1, "done": []}
	if step.has("martial_points"):
		dir.game_state.call("add_martial_points", int(step["martial_points"]))
		dir._queue_toast(dir._gain_text(0, 0, int(step["martial_points"])))
	dir._emit(sid, "side_step", {"story": id, "step": step["id"]})


## 天亮了
func end_night() -> void:
	_set_night(false)


func errand(sid: String, id: String, errand_id: String) -> Dictionary:
	for e in _left(sid, id, _open_step(sid, id)):
		if str(e["id"]) == errand_id:
			return e
	return {}


func errand_choices(sid: String, id: String, e: Dictionary) -> Array:
	var out: Array = []
	for i in range((e["options"] as Array).size()):
		out.append(dir._choice(str(e["options"][i]["label"]), "sect:side_say:%s:%s:%s:%d" % [sid, id, e["id"], i]))
	return out


## 跑腿时挑的那句话：返回对方的回答，几件都办完就走下一步
func say(sid: String, id: String, errand_id: String, idx: int) -> Array:
	var step := _open_step(sid, id)
	var e := errand(sid, id, errand_id)
	var opts: Array = e.get("options", [])
	if idx < 0 or idx >= opts.size():
		return []
	var opt: Dictionary = opts[idx]
	if opt.has("flag"):
		dir.game_state.call("set_flag", str(opt["flag"]), true)
	_note_done(sid, id, errand_id)
	if _left(sid, id, step).is_empty():
		_advance(sid, _story(sid, id), step)
	else:
		dir._emit(sid, "side_errand", {"story": id, "errand": errand_id})
	return opt["pages"]


## 追踪栏：支线名和眼下该找谁；有话能提就先指那个人，条件还没到就说等到什么时候
func tasks(sid: String) -> Array:
	var out: Array = []
	for o in _current_steps(sid):
		var id := str(o["story"]["id"])
		if not is_started(sid, id):
			continue
		var step: Dictionary = o["step"]
		if step.has("tail") and (is_instance_valid(tail) or is_instance_valid(_cover)): # 正跟着呢
			out.append({"title": str(o["story"]["title"]), "step": str(step["tail"]["hint"])})
			continue
		var talk := _asides(sid, o)
		if not talk.is_empty():
			out.append({"title": str(o["story"]["title"]), "step": str(talk[0]["hint"])})
			continue
		if not bool(o["ready"]):
			if step.has("wait"):
				out.append({"title": str(o["story"]["title"]), "step": str(step["wait"])})
			continue
		var left := _left(sid, id, step)
		if step.has("errands"):
			out.append({"title": "%s %d/%d" % [o["story"]["title"], (step["errands"] as Array).size() - left.size(), (step["errands"] as Array).size()], "step": str(left[0]["hint"])})
		elif step.has("hint"):
			out.append({"title": str(o["story"]["title"]), "step": str(step["hint"])})
	return out


func import_state(sid: String, raw: Variant) -> Dictionary:
	var out: Dictionary = {}
	if not raw is Dictionary:
		return out
	for s: Dictionary in dir.content[sid].get("side_stories", []):
		var r: Variant = (raw as Dictionary).get(str(s["id"]))
		if not r is Dictionary:
			continue
		var i := clampi(SectManager.to_int((r as Dictionary).get("step", 0), 0), 0, (s["steps"] as Array).size())
		var known: Array = ((s["steps"][i] as Dictionary).get("errands", []) as Array).map(func(e: Dictionary) -> String: return str(e["id"])) if i < (s["steps"] as Array).size() else []
		var asides: Array = ((s["steps"][i] as Dictionary).get("asides", []) as Array).map(func(e: Dictionary) -> String: return str(e["id"])) if i < (s["steps"] as Array).size() else []
		var got: Variant = (r as Dictionary).get("done", [])
		var done: Array = known.filter(func(e: String) -> bool: return got is Array and (got as Array).has(e))
		if not known.is_empty() and done.size() == known.size(): # 全办完却没走下一步的坏档，留一件重办
			done.pop_back()
		done.append_array(asides.filter(func(e: String) -> bool: return got is Array and (got as Array).has(e)))
		out[str(s["id"])] = {"step": i, "done": done}
	return out


func validate(sid: String, pre: String) -> Array[String]:
	var errs: Array[String] = []
	var ids: Array[String] = []
	var step_ids: Array[String] = []
	var roles: Dictionary = dir.content[sid].get("roles", {})
	var alone: Dictionary = (dir.content[sid].get("rest", {}) as Dictionary).get("confined_night", {})
	if not alone.is_empty():
		errs.append_array(_check_place(alone, "%s: rest.confined_night" % pre))
		if not alone.has("cond") or dir.conditions != null and dir.conditions.check_syntax(alone["cond"]) != "":
			errs.append("%s: rest.confined_night needs a valid cond" % pre)
	for s: Dictionary in dir.content[sid].get("side_stories", []):
		if str(s.get("id", "")) == "" or ids.has(str(s.get("id", ""))) or str(s.get("title", "")) == "" or (s.get("steps", []) as Array).is_empty():
			errs.append("%s: side story %s needs a unique id, title and steps" % [pre, s.get("id", "")])
			continue
		ids.append(str(s["id"]))
		var steps: Array[String] = []
		for step: Dictionary in s["steps"]:
			if step_ids.has(str(step.get("id", ""))): # 演出里按步骤 id 记办完，整个门派不能重名
				errs.append("%s: side step id %s is used twice" % [pre, step["id"]])
			step_ids.append(str(step.get("id", "")))
			var at := "%s: side story %s/%s" % [pre, s["id"], step.get("id", "")]
			if str(step.get("id", "")) == "" or steps.has(str(step["id"])):
				errs.append(at + " step id missing or repeated")
				continue
			steps.append(str(step["id"]))
			if step.has("cond") and dir.conditions != null and dir.conditions.check_syntax(step["cond"]) != "":
				errs.append(at + " " + dir.conditions.check_syntax(step["cond"]))
			if str(step.get("on", "")) == "rest" and (steps.size() > 1 or step.has("tail")): # 开了头又要等夜里的，追踪栏得说清楚
				if str(step.get("hint", "")) == "":
					errs.append(at + " waits for a rest, needs a hint")
			if (steps.size() > 1 or step.has("tail")) and step.has("cond") and str(step.get("wait", "")) == "":
				errs.append(at + " has a cond, needs a wait line")
			errs.append_array(_check_asides(step, at, roles))
			if step.has("errands"):
				var known: Array[String] = []
				if (step["errands"] as Array).is_empty():
					errs.append(at + " has no errands")
				for e: Dictionary in step["errands"]:
					if str(e.get("id", "")) == "" or known.has(str(e["id"])):
						errs.append(at + " errand id missing or repeated")
					known.append(str(e.get("id", "")))
					if (e.get("options", []) as Array).any(func(o: Dictionary) -> bool: return str(o.get("label", "")) == "" or (o.get("pages", []) as Array).is_empty()):
						errs.append("%s errand %s options need label and pages" % [at, e.get("id", "")])
					if not roles.has(str(e.get("role", ""))) or str(e.get("label", "")) == "" or str(e.get("hint", "")) == "" or (e.get("pages", []) as Array).is_empty() or (e.get("options", []) as Array).size() < 2:
						errs.append("%s errand %s needs role, label, hint, pages and two options" % [at, e.get("id", "")])
				continue
			if str(step.get("scene", "")) == "" or step.has("region") and str(step.get("spawn", "")) == "":
				errs.append(at + " needs a scene, and a spawn with its region")
			errs.append_array(_check_place(step, at))
			if str(step.get("on", "")) != "rest" and (not roles.has(str(step.get("role", ""))) or str(step.get("label", "")) == "" or str(step.get("hint", "")) == ""):
				errs.append(at + " needs role, label and hint")
			if step.has("tail"):
				errs.append_array(SectTail.validate(step["tail"], at))
				errs.append_array(_check_place(step["tail"], at + " tail"))
				if dir.dq != null and not dir.dq.npcs_by_id.has(str(step["tail"].get("npc", ""))):
					errs.append(at + " tail unknown npc")
	return errs


func _check_asides(step: Dictionary, at: String, roles: Dictionary) -> Array[String]:
	var errs: Array[String] = []
	var known: Array = (step.get("errands", []) as Array).map(func(e: Dictionary) -> String: return str(e.get("id", ""))) # 和跑腿记在一处，不能重名
	for a: Dictionary in step.get("asides", []):
		var id := str(a.get("id", ""))
		if id == "" or known.has(id) or a.has("after") and not known.has(str(a["after"])):
			errs.append("%s aside %s: id missing or repeated, or after comes later" % [at, id])
		known.append(id)
		if not roles.has(str(a.get("role", ""))) or str(a.get("label", "")) == "" or str(a.get("hint", "")) == "" or (a.get("pages", []) as Array).is_empty():
			errs.append("%s aside %s needs role, label, hint and pages" % [at, id])
		if a.has("cond") and dir.conditions != null and dir.conditions.check_syntax(a["cond"]) != "":
			errs.append("%s aside %s: %s" % [at, id, dir.conditions.check_syntax(a["cond"])])
	return errs


## 演出、地图和落脚点都真有
func _check_place(d: Dictionary, at: String) -> Array[String]:
	var errs: Array[String] = []
	if dir.scene_exists.is_valid() and not bool(dir.scene_exists.call(str(d.get("scene", "")))):
		errs.append("%s unknown scene %s" % [at, d.get("scene", "")])
	if d.has("region") and dir.router != null and not ((dir.router.regions_by_id.get(str(d["region"]), {}) as Dictionary).get("spawns", {}) as Dictionary).has(str(d.get("spawn", ""))):
		errs.append("%s unknown region or spawn %s/%s" % [at, d["region"], d.get("spawn", "")])
	return errs
