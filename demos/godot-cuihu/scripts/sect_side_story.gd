class_name SectSideStory
extends RefCounted

## 同门支线（任务 #108）：内容在 sect_content.json 的 side_stories，一条支线几步，一步一步往下走。
## 一步可以是：
## - "on": "rest"：玩家去睡觉或静坐时先演 scene，演完接着睡
## - "role"：找门里某个人，点 label 演 scene
## - "errands"：同时要跑的几件事，各找一个人，挑一句话说，全办完才走下一步
## 演出里用 "sect:side_done:<门派>:<步骤 id>" 记一步办完。支线可以不做；登册之后没做完的就此作罢。
## 进度存在门派剧情状态的 side 里：{支线 id: {"step": 第几步, "done": [办完的跑腿]}}

var dir: SectStoryDirector
var night := false # 支线的夜戏正在演（中间那场架也算），不存档
var rain := false # 这一夜下着大雨
var tail: SectTail = null # 正在跟踪
var _rest: Dictionary = {} # 夜里那段演完要接着睡的那一觉


func _init(p_dir: SectStoryDirector) -> void:
	dir = p_dir


func clear_runtime() -> void:
	drop_tail()
	night = false
	rain = false
	_rest = {}
	if dir.router != null:
		dir.router.encounters_off = false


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
	var out: Array[Dictionary] = []
	var sm := dir.sect_manager
	if sm == null or not sm.is_member(sid) or sm.is_confined(sid) or int(dir.get_story(sid)["arc_stage"]) != SectStoryDirector.ARC_NONE:
		return out
	for s: Dictionary in dir.content[sid].get("side_stories", []):
		var i := int(progress(sid, str(s["id"]))["step"])
		if i >= (s["steps"] as Array).size():
			continue
		var step: Dictionary = s["steps"][i]
		if not step.has("cond") or dir.conditions != null and dir.conditions.test(step["cond"]):
			out.append({"story": s, "step": step})
	return out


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


## 去睡觉：有夜里的戏就先演，返回 true；演完由 resume_rest 接着睡
func on_rest(sid: String, bed: String, art: String) -> bool:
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
	dir.rest_one_day(str(r["sid"]), true, str(r["bed"]), str(r["art"]))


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
	if night != on or not on and rain:
		night = on
		rain = rain and on
		dir.router.encounters_off = on
		dir.router.refresh_atmosphere()


# ------------------------------------------------------------------ 跟踪

## 演出交棒：换到要跟的那张图，他在前头走，玩家自己跟。跟到头演 tail.scene；半路出了这张图就算作罢，下回睡觉再来
func begin_tail(sid: String, step_id: String) -> void:
	for o in open_steps(sid):
		if str(o["step"]["id"]) == step_id and (o["step"] as Dictionary).has("tail"):
			var cover := SectTail.black_cover(dir)
			dir._fight_when_ready(_start_tail.bind(o["step"]["tail"], cover))
			return


func _start_tail(cfg: Dictionary, cover: ColorRect) -> void:
	drop_tail()
	var router := dir.router
	if router.current_region_id != str(cfg["region"]) and not router.travel_to(str(cfg["region"]), str(cfg["spawn"]), true):
		cover.get_parent().queue_free()
		return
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
	tail.left.connect(_tail_left)
	dir._toast(str(cfg["hint"]))


func _tail_done(cfg: Dictionary) -> void:
	drop_tail()
	dir._play_scene(cfg, "scene")


## 自己走出了这张图
func _tail_left() -> void:
	tail = null
	if night:
		_rest = {}
		_set_night(false)


func drop_tail() -> void:
	if is_instance_valid(tail):
		tail.left.disconnect(_tail_left)
		tail.queue_free()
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
	var p := {"step": int(progress(sid, id)["step"]), "done": (progress(sid, id)["done"] as Array) + [errand_id]}
	(dir.get_story(sid)["side"] as Dictionary)[id] = p
	if _left(sid, id, step).is_empty():
		_advance(sid, _story(sid, id), step)
	else:
		dir._emit(sid, "side_errand", {"story": id, "errand": errand_id})
	return opt["pages"]


## 追踪栏：支线名和眼下该找谁
func tasks(sid: String) -> Array:
	var out: Array = []
	for o in open_steps(sid):
		var id := str(o["story"]["id"])
		if not is_started(sid, id):
			continue
		var step: Dictionary = o["step"]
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
		var got: Variant = (r as Dictionary).get("done", [])
		var done: Array = known.filter(func(e: String) -> bool: return got is Array and (got as Array).has(e))
		if not known.is_empty() and done.size() == known.size(): # 全办完却没走下一步的坏档，留一件重办
			done.pop_back()
		out[str(s["id"])] = {"step": i, "done": done}
	return out


func validate(sid: String, pre: String) -> Array[String]:
	var errs: Array[String] = []
	var ids: Array[String] = []
	var roles: Dictionary = dir.content[sid].get("roles", {})
	for s: Dictionary in dir.content[sid].get("side_stories", []):
		if ids.has(str(s.get("id", ""))) or str(s.get("title", "")) == "" or (s.get("steps", []) as Array).is_empty():
			errs.append("%s: side story %s needs a unique id, title and steps" % [pre, s.get("id", "")])
			continue
		ids.append(str(s["id"]))
		var steps: Array[String] = []
		for step: Dictionary in s["steps"]:
			var at := "%s: side story %s/%s" % [pre, s["id"], step.get("id", "")]
			if str(step.get("id", "")) == "" or steps.has(str(step["id"])):
				errs.append(at + " step id missing or repeated")
				continue
			steps.append(str(step["id"]))
			if step.has("cond") and dir.conditions != null and dir.conditions.check_syntax(step["cond"]) != "":
				errs.append(at + " " + dir.conditions.check_syntax(step["cond"]))
			if step.has("errands"):
				for e: Dictionary in step["errands"]:
					if not roles.has(str(e.get("role", ""))) or str(e.get("label", "")) == "" or str(e.get("hint", "")) == "" or (e.get("pages", []) as Array).is_empty() or (e.get("options", []) as Array).size() < 2:
						errs.append("%s errand %s needs role, label, hint, pages and two options" % [at, e.get("id", "")])
				continue
			if str(step.get("scene", "")) == "" or step.has("region") and str(step.get("spawn", "")) == "":
				errs.append(at + " needs a scene, and a spawn with its region")
			if str(step.get("on", "")) != "rest" and (not roles.has(str(step.get("role", ""))) or str(step.get("label", "")) == "" or str(step.get("hint", "")) == ""):
				errs.append(at + " needs role, label and hint")
			if step.has("tail"):
				errs.append_array(SectTail.validate(step["tail"], at))
	return errs
