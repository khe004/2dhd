class_name SectFieldDuty
extends Node

## 要真走一趟的门派差事（任务 #101）：接了差事 → 去地图上把几处地方看过来 → 路上碰见一桩事 → 回去找派差的人回话。
## 差事写了 "field" 的走这里（sect_content.json）：几处地方按组抽，每组一处；路上的事就是这件差事的情景（scenes），
## 做一回换一桩。进度放在门派剧情状态的 field 里，跟着存档；过了这个月没办完就作废。
## 场景里的牌子、人、野兽挂在 WorldRouter.dynamic_trigger_root 下，切图时一起清掉，打起来时一起藏起来。

const EVENT_ID := "event"
const ID_PREFIX := "field:"
const POINT_RADIUS := 1.7
const EVENT_RADIUS := 2.1
const MARK_Y := 2.35
const BODY_RADIUS := 0.35

var dir: SectStoryDirector = null
var _props: Node3D = null
const LANTERN_ENERGY := 2.6
const LANTERN_REACH := 7.0
var _props_key := ""


func setup(p_dir: SectStoryDirector) -> void:
	name = "SectFieldDuty"
	dir = p_dir


func cfg(sid: String, did: String) -> Dictionary:
	return ((dir.content.get(sid, {}).get("dailies", {}) as Dictionary).get(did, {}) as Dictionary).get("field", {})


## 手上正办着的那一件，没有就是空的
func state(sid: String) -> Dictionary:
	var f: Dictionary = dir.get_story(sid).get("field", {})
	if f.is_empty() or dir._dailies_left(sid) <= 0 or dir.check_cond(sid + ":arc_day"): # 大典开场那天早上，没巡完的山不巡了
		return {}
	return f if dir._open_dailies(sid).has(str(f["did"])) else {}


func is_ready(f: Dictionary) -> bool:
	return str(f["grade"]) != "" and (f["seen"] as Array).size() == (f["points"] as Array).size()


## 接差事：每组抽一处，同一个月里重接也还是这几处
func start(sid: String, did: String) -> bool:
	var c := cfg(sid, did)
	if c.is_empty() or not state(sid).is_empty() or dir.check_cond(sid + ":arc_day") or not dir._undone_dailies(sid).has(did):
		return false
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s#%s#%d" % [sid, did, SectManager.month_index(dir._today())])
	var picked: Array = []
	for group: Array in c["points"]:
		picked.append(str((group[rng.randi_range(0, group.size() - 1)] as Dictionary)["id"]))
	dir.get_story(sid)["field"] = {"did": did, "points": picked, "seen": [], "grade": ""}
	_changed(sid, "field_started", {"daily_id": did})
	return true


func clear(sid: String) -> void:
	dir.get_story(sid)["field"] = {}
	_changed(sid, "field_ended", {})


func _changed(sid: String, ev: String, data: Dictionary) -> void:
	dir._emit(sid, ev, data) # 里头会刷新今日指引，顺带 sync()


## 跟着今日指引一起刷新：过了月、思过、被逐、叛门、大典开场，手上这件都算作废（留着的话下回派到同一件会接着算）；
## 牌子、灯笼、天色照眼下的样子来
func sync() -> void:
	for sid: String in dir.story:
		if not (dir.get_story(sid).get("field", {}) as Dictionary).is_empty() and state(sid).is_empty():
			dir.get_story(sid)["field"] = {}
	refresh_props()
	if dir.router != null:
		dir.router.refresh_atmosphere()


func point(sid: String, did: String, id: String) -> Dictionary:
	for group: Array in cfg(sid, did).get("points", []):
		for p: Dictionary in group:
			if str(p["id"]) == id:
				return p
	return {}


## 路上那桩事：还没了结、而且到了该碰见的时候
func open_event(sid: String) -> Dictionary:
	var f := state(sid)
	if f.is_empty() or str(f["grade"]) != "":
		return {}
	var ev := dir.daily_scene(sid, str(f["did"]))
	if bool(ev.get("after", false)) and (f["seen"] as Array).size() < (f["points"] as Array).size():
		return {}
	return ev


# ------------------------------------------------------------------ 和派差的人说话

func label(sid: String, did: String) -> String:
	var plain := dir.sect_manager.get_sect(sid).get_daily(did).label
	var f := state(sid)
	return "回话：" + plain if not f.is_empty() and str(f["did"]) == did and is_ready(f) else plain


func can_talk(sid: String, did: String) -> bool:
	var f := state(sid)
	return f.is_empty() or str(f["did"]) == did and is_ready(f)


func dialogue(npc: String, sid: String, did: String) -> String:
	var c := cfg(sid, did)
	var f := state(sid)
	if f.is_empty():
		return dir._make_dialogue(npc, c["brief"], [
			dir._choice(str(c["accept"]), "sect:field_start:%s:%s" % [sid, did]),
			dir._choice("先等等"),
		])
	if str(f["did"]) != did:
		return dir._make_dialogue(npc, [dir._line(sid, "field_busy")])
	if not is_ready(f):
		return dir._make_dialogue(npc, [str(c["halfway"])])
	return dir._make_dialogue(npc, [str(c["report"])], [dir._choice(str(c["report_label"]), "sect:field_report:%s:%s" % [sid, did])])


func report(sid: String, did: String) -> Dictionary:
	var f := state(sid)
	if f.is_empty() or str(f["did"]) != did or not is_ready(f):
		return {"ok": false, "lines": []}
	var res := dir._finish_daily(sid, did, str(f["grade"]))
	if bool(res["ok"]):
		clear(sid)
	return res


# ------------------------------------------------------------------ 地图上

## 给 WorldRouter：这张图上眼下能按键的几处
func points_in(region_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var sid := dir._sect_for_region(region_id)
	if sid == "" or dir.sect_manager == null:
		return out
	var f := state(sid)
	if f.is_empty() or str(cfg(sid, str(f["did"]))["region"]) != region_id:
		return out
	for id: String in f["points"]:
		if not (f["seen"] as Array).has(id):
			var p := point(sid, str(f["did"]), id)
			out.append({"facility_id": ID_PREFIX + id, "label": "%s · %s" % [p["name"], cfg(sid, str(f["did"]))["verb"]], "pos": _ground(p["pos"]), "radius": POINT_RADIUS})
	var ev := open_event(sid)
	if not ev.is_empty():
		out.append({"facility_id": ID_PREFIX + EVENT_ID, "label": str(ev["name"]), "pos": _ground(ev["pos"]), "radius": EVENT_RADIUS})
	return out


func _ground(at: Array) -> Array:
	var p := Vector2(float(at[0]), float(at[1]))
	var y := 0.0
	if dir.router != null and dir.router.player != null and dir.router.player.walkable_height_provider.is_valid():
		y = float(dir.router.player.walkable_height_provider.call(p))
	return [p.x, y, p.y]


func interact(region_id: String, full_id: String) -> bool:
	if not points_in(region_id).any(func(p: Dictionary) -> bool: return str(p["facility_id"]) == full_id):
		return false
	var sid := dir._sect_for_region(region_id)
	var f := state(sid)
	var id := full_id.trim_prefix(ID_PREFIX)
	if id == EVENT_ID:
		return _open_event_dialogue(sid)
	var p := point(sid, str(f["did"]), id)
	(f["seen"] as Array).append(id)
	_changed(sid, "field_point", {"id": id})
	var ok := dir._open_facility_dialogue(str(p["name"]), {"pages": [str(p["look"])]})
	dir._queue_toast(progress_text(sid))
	return ok


func _open_event_dialogue(sid: String) -> bool:
	var ev := open_event(sid)
	var choices: Array = []
	var opts: Array = ev["options"]
	for i in range(opts.size()):
		choices.append(dir._choice(str((opts[i] as Dictionary)["label"]), "sect:field_pick:%s:%d" % [sid, i]))
	return dir._open_facility_dialogue(str(ev["name"]), {"pages": [str(ev["prompt"])], "choices": choices})


## 在路上做了选择。要动手的返回遭遇，打完由 settle_fight 记输赢；声望等回去回话再算
func pick(sid: String, idx: int) -> Dictionary:
	var ev := open_event(sid)
	var opts: Array = ev.get("options", [])
	if idx < 0 or idx >= opts.size():
		return {"ok": false, "lines": []}
	var opt: Dictionary = opts[idx]
	if str(opt["grade"]) == "battle":
		return {"ok": true, "battle": str(opt["encounter"]), "option": opt, "speaker": str(ev["name"]), "lines": []}
	_settle(sid, str(opt["grade"]))
	return {"ok": true, "lines": [str(opt["line"])], "speaker": str(ev["name"])}


func settle_fight(sid: String, opt: Dictionary, won: bool) -> Array:
	if open_event(sid).is_empty():
		return []
	_settle(sid, str(opt["win" if won else "lose"]))
	return [str(opt["win_line" if won else "lose_line"])]


func _settle(sid: String, grade: String) -> void:
	state(sid)["grade"] = grade
	_changed(sid, "field_event", {"grade": grade})


## 「巡山 1/3」；都办完了就提醒回去
func progress_text(sid: String) -> String:
	var f := state(sid)
	if f.is_empty():
		return ""
	var did := str(f["did"])
	if is_ready(f):
		return "%s办妥了，回%s回话" % [dir.sect_manager.get_sect(sid).get_daily(did).label, dir.daily_place(sid, did)]
	return "%s %d/%d" % [dir.sect_manager.get_sect(sid).get_daily(did).label, (f["seen"] as Array).size(), (f["points"] as Array).size()]


func hint(sid: String) -> String:
	var f := state(sid)
	if f.is_empty() or is_ready(f):
		return progress_text(sid)
	var did := str(f["did"])
	var left: Array[String] = []
	for id: String in f["points"]:
		if not (f["seen"] as Array).has(id):
			left.append(str(point(sid, did, id)["name"]))
	var ev := open_event(sid)
	var where := "、".join(left) if not left.is_empty() else str(ev.get("near", ""))
	return "%s：去%s，%s" % [progress_text(sid), str(cfg(sid, did)["place"]), where]


## 夜里巡山：办着的时候山上是黑的，回完话才天亮
func is_night(sid: String) -> bool:
	var f := state(sid)
	return not f.is_empty() and bool(cfg(sid, str(f["did"])).get("night", false))


# ------------------------------------------------------------------ 牌子、人和野兽

func refresh_props() -> void:
	if dir.router == null:
		return
	refresh_lantern()
	var here := points_in(dir.router.current_region_id)
	var key := "%s|%s" % [dir.router.current_region_id, ",".join(here.map(func(p: Dictionary) -> String: return str(p["facility_id"]) + str(p["label"])))]
	if key == _props_key and (here.is_empty() or is_instance_valid(_props)):
		return
	_props_key = key
	if is_instance_valid(_props):
		_props.free()
	_props = null
	if here.is_empty() or not is_instance_valid(dir.router.dynamic_trigger_root):
		return
	_props = Node3D.new()
	_props.name = "FieldDutyProps"
	dir.router.dynamic_trigger_root.add_child(_props)
	var sid := dir._sect_for_region(dir.router.current_region_id)
	var f := state(sid)
	var sign_tex := str(cfg(sid, str(f["did"])).get("sign", ""))
	for p: Dictionary in here:
		var at := Vector3(p["pos"][0], p["pos"][1], p["pos"][2])
		if str(p["facility_id"]) == ID_PREFIX + EVENT_ID:
			_add_event_props(open_event(sid))
			_add_mark(at)
			continue
		var who: Dictionary = point(sid, str(f["did"]), str(p["facility_id"]).trim_prefix(ID_PREFIX)).get("actor", {})
		if not who.is_empty():
			_add_actor(who, [p["pos"][0], p["pos"][2]])
		if sign_tex != "":
			SceneSign.post(_props, sign_tex, at + Vector3(0.0, 0.0, -0.45), 1.0)
		_add_mark(at)


## 路边的人站在路外一点，那里没有落脚的高度：朝碰面的地方挪到有路的地方，借那里的高度
func _beside_road(at: Array, road: Array) -> Array:
	for i in range(11):
		var t := i / 10.0
		var g := _ground([lerpf(float(at[0]), float(road[0]), t), lerpf(float(at[1]), float(road[1]), t)])
		if float(g[1]) > -100.0:
			return [float(at[0]), g[1], float(at[1])]
	return _ground(road)


func _light(parent: Node3D, at: Vector3, energy: float, reach: float) -> void:
	var l := OmniLight3D.new()
	l.name = "Lantern"
	l.position = at
	l.light_color = Color(1.0, 0.72, 0.38)
	l.light_energy = energy
	l.omni_range = reach
	l.shadow_enabled = false
	parent.add_child(l)


## 夜里巡山提着灯笼：灯挂在主角身上，照亮脚下一圈。回完话、出了这座山就收起来
func refresh_lantern() -> void:
	var p := dir.router.player if dir.router != null else null
	if p == null:
		return
	var lit := bool(dir.region_atmosphere(dir.router.current_region_id).get("night", false))
	var old := p.get_node_or_null("PatrolLantern")
	if lit and old == null:
		var hold := Node3D.new()
		hold.name = "PatrolLantern"
		p.add_child(hold)
		_light(hold, Vector3(0.35, 1.1, 0.8), LANTERN_ENERGY, LANTERN_REACH)
	elif not lit and old != null:
		p.remove_child(old)
		old.queue_free()


func _add_event_props(ev: Dictionary) -> void:
	for a: Dictionary in ev.get("actors", []):
		_add_actor(a, ev["pos"])


## 路边站着的一个人（或一头野兽），有身子，走不穿
func _add_actor(a: Dictionary, road: Array) -> void:
	var g := _beside_road(a["pos"], road)
	if bool(a.get("fire", false)): # 他带着火把
		_light(_props, Vector3(g[0] - 0.5, g[1] + 0.9, g[2] + 0.5), 3.0, 4.5)
	var body := StaticBody3D.new()
	body.name = "FieldActor"
	body.position = Vector3(g[0], g[1], g[2])
	body.collision_layer = CollisionBuilder.LAYER_LOWER
	body.collision_mask = 0
	var cell := Vector2(PlayerController.CELL_W_STD, PlayerController.CELL_H)
	if a.has("cell"):
		cell = Vector2(float(a["cell"][0]), float(a["cell"][1]))
	body.add_child(HuntAmbushActors.make_sprite(BattleUnit.resolve_enemy_sprite_paths(str(a["sprite"])), int(a["row"]), cell))
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = BODY_RADIUS
	cyl.height = 1.6
	cs.shape = cyl
	cs.position.y = 0.8
	body.add_child(cs)
	_props.add_child(body)


## 头顶的「！」，和派差的人头上那个一样
func _add_mark(at: Vector3) -> void:
	var l := Label3D.new()
	l.name = "FieldMark"
	l.text = "！"
	l.position = at + Vector3(0.0, MARK_Y, -0.45)
	l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	l.font = InkUI.body_font()
	l.font_size = 40
	l.pixel_size = DialogueQuestManager.NAME_PIXEL
	l.modulate = Color(0.98, 0.84, 0.34)
	l.outline_modulate = Color(0.10, 0.06, 0.04, 0.96)
	l.outline_size = 12
	l.layers = WaterSystem.LAYER_MAIN_ONLY
	_props.add_child(l)


# ------------------------------------------------------------------ 数据和存档

func validate(sid: String, did: String, pre: String) -> Array[String]:
	var errs: Array[String] = []
	var c := cfg(sid, did)
	if c.is_empty():
		return errs
	for key in ["region", "place", "verb", "accept", "halfway", "report", "report_label"]:
		if str(c.get(key, "")) == "":
			errs.append("%s field needs %s" % [pre, key])
	if (c.get("brief", []) as Array).is_empty() or (c.get("points", []) as Array).is_empty():
		errs.append("%s field needs brief and points" % pre)
	if not (dir.content[sid].get("region_ids", []) as Array).has(str(c.get("region", ""))):
		errs.append("%s field region %s is not this sect's" % [pre, str(c.get("region", ""))])
	var ids: Array[String] = []
	for group: Array in c.get("points", []):
		if group.is_empty():
			errs.append("%s field has an empty point group" % pre)
		for p: Dictionary in group:
			if ids.has(str(p.get("id", ""))) or (p.get("pos", []) as Array).size() != 2 or str(p.get("name", "")) == "" or str(p.get("look", "")) == "":
				errs.append("%s field bad point %s" % [pre, str(p)])
			ids.append(str(p.get("id", "")))
	var dc: Dictionary = (dir.content[sid]["dailies"] as Dictionary)[did]
	for ev: Dictionary in (dc.get("scenes", []) as Array) + (dc.get("followups", []) as Array):
		if str(ev.get("name", "")) == "" or str(ev.get("near", "")) == "" or (ev.get("pos", []) as Array).size() != 2:
			errs.append("%s field scene needs name, near and pos: %s" % [pre, str(ev.get("prompt", ""))])
		if (ev.get("options", []) as Array).any(func(o: Dictionary) -> bool: return str(o.get("grade", "")) == "deed"):
			errs.append("%s field scenes cannot break rules" % pre)
	return errs


func import_state(sid: String, raw: Variant) -> Dictionary:
	if not (raw is Dictionary) or cfg(sid, str((raw as Dictionary).get("did", ""))).is_empty():
		return {}
	var did := str(raw["did"])
	var out := {"did": did, "points": [], "seen": [], "grade": ""}
	for key in ["points", "seen"]:
		if raw.get(key) is Array:
			for id in raw[key]:
				if not point(sid, did, str(id)).is_empty() and not (out[key] as Array).has(str(id)):
					(out[key] as Array).append(str(id))
	out["seen"] = (out["seen"] as Array).filter(func(id: String) -> bool: return (out["points"] as Array).has(id))
	if str(raw.get("grade", "")) in ["best", "ok", "fail"]:
		out["grade"] = str(raw["grade"])
	return out if (out["points"] as Array).size() == (cfg(sid, did)["points"] as Array).size() else {}
