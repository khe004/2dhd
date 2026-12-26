class_name SectXunEvents
extends RefCounted

## 每旬一桩的同门小事（任务 #101）：内容在 sect_content.json 的 xun_events，挂在某个同门身上，他头顶会冒「！」。
## 节令的事（写了 when）到那一旬优先；其余从没见过的里面按旬抽一桩。见过的不再来，全见过就清静了。
## 入门头一旬、思过和大典那几日没有。好处只是一点心意，不能靠它升声望。

var dir: SectStoryDirector


func _init(p_dir: SectStoryDirector) -> void:
	dir = p_dir


## 一年里的第几旬，正月上旬是 0
static func xun_of_year(cal: Dictionary) -> int:
	return clampi(int(cal["season_index"]), 0, 3) * 9 + floori((int(cal["day"]) - 1) / 10.0)


## 这一旬还没了结的那桩；role 不空时只看是不是找这个人的
func current(sid: String, role: String = "") -> Dictionary:
	var sm := dir.sect_manager
	var cal: Dictionary = dir._game_get("world_calendar", {})
	if sm == null or cal.is_empty() or not sm.is_member(sid) or sm.is_confined(sid) or sm.xuns_since_join(sid) < 1:
		return {}
	var st := dir.get_story(sid)
	if int(st["arc_stage"]) in [SectStoryDirector.ARC_PREP, SectStoryDirector.ARC_ARENA, SectStoryDirector.ARC_VERDICT] or sm.in_this_xun(int(st["xun_event_day"])):
		return {}
	var now := xun_of_year(cal)
	var pool: Array[Dictionary] = []
	for ev: Dictionary in dir.content[sid].get("xun_events", []):
		if (st["xun_seen"] as Array).has(str(ev["id"])):
			continue
		if ev.has("when") and now == int(ev["when"]):
			pool = [ev]
			break
		if ev.has("when") or ev.has("season") and int(ev["season"]) != int(cal["season_index"]):
			continue
		if ev.has("cond") and (dir.conditions == null or not dir.conditions.test(ev["cond"])):
			continue
		pool.append(ev)
	if pool.is_empty():
		return {}
	var got := pool[posmod(hash("%s#event#%d" % [sid, SectManager.xun_of(sm.current_day)]), pool.size())]
	return got if role == "" or str(got["npc"]) == role else {}


func choices(sid: String, ev: Dictionary) -> Array:
	var out: Array = []
	var opts: Array = ev["options"]
	for i in range(opts.size()):
		out.append(dir._choice(str((opts[i] as Dictionary)["label"]), "sect:xun_pick:%s:%d" % [sid, i]))
	return out


func pick(sid: String, idx: int) -> Dictionary:
	var ev := current(sid)
	var opts: Array = ev.get("options", [])
	if idx < 0 or idx >= opts.size():
		return {"ok": false}
	var opt: Dictionary = opts[idx]
	var st := dir.get_story(sid)
	(st["xun_seen"] as Array).append(str(ev["id"]))
	st["xun_event_day"] = dir._today()
	var before := dir.sect_manager.get_renown(sid)
	var renown := int(opt.get("renown", 0))
	if renown > 0:
		dir.sect_manager.grant_renown(sid, renown, "xun_event:" + str(ev["id"]))
	var silver := int(opt.get("silver", 0))
	if silver > 0:
		dir.game_state.call("add_silver", silver)
	var mp := int(opt.get("martial_points", 0))
	if mp > 0:
		dir.game_state.call("add_martial_points", mp)
	dir._emit(sid, "xun_event", {"id": ev["id"], "option": idx})
	return {"ok": true, "line": str(opt["line"]), "gain": dir._gain_text(dir.sect_manager.get_renown(sid) - before, silver, mp)}


func validate(sid: String, pre: String) -> Array[String]:
	var errs: Array[String] = []
	var ids: Array[String] = []
	for ev: Dictionary in dir.content[sid].get("xun_events", []):
		var id := str(ev.get("id", ""))
		if id == "" or ids.has(id):
			errs.append("%s: xun event id missing or repeated: %s" % [pre, id])
		ids.append(id)
		if str((dir.content[sid]["roles"] as Dictionary).get(str(ev.get("npc", "")), "")) == "" or str(ev.get("label", "")) == "" or (ev.get("pages", []) as Array).is_empty():
			errs.append("%s: xun event %s needs npc, label and pages" % [pre, id])
		if (ev.get("options", []) as Array).size() < 2 or (ev.get("options", []) as Array).any(func(o: Dictionary) -> bool: return str(o.get("label", "")) == "" or str(o.get("line", "")) == "" or int(o.get("renown", 0)) > 1):
			errs.append("%s: xun event %s needs two answered options, renown at most 1" % [pre, id])
		if ev.has("when") and (int(ev["when"]) < 0 or int(ev["when"]) > 35):
			errs.append("%s: xun event %s when must be 0-35" % [pre, id])
		if ev.has("cond") and dir.conditions != null and dir.conditions.check_syntax(ev["cond"]) != "":
			errs.append("%s: xun event %s bad cond" % [pre, id])
	return errs
