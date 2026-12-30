class_name WorldMapFolk
extends Node3D

## 大地图上看得见的人（看板 #67）。行人顺着路来回走，走近了停下看你一眼；山贼和野狼守着一块地方，
## 离得近了头上冒个叹号追过来，碰上就开打，跑得快或者绕开就没事。打赢的过几天才会再来（data/world_map.json 的 bands）。

const CHASE_SPEED := 3.2 # 主角走 2.6、跑 4.6：走着会被追上，跑得掉
const PATROL_SPEED := 0.9
const HOME_SPEED := 1.6
const TOUCH := 0.8 # 离这么近就打起来
const LOSE_SIGHT := 9.0
const LEASH := 13.0 # 追出这么远就回去
const GRACE_SEC := 8.0 # 打输以后让你走开
const LANE := 0.42 # 靠右走
const STRETCH := 1.16 # 镜头俯得低，人画高一点，看着才是平常身材
const BEAST_CELL := [128, 112]

var map: Node3D
var player: PlayerController
var router: WorldRouter
var walkers: Array[Dictionary] = []
var bands: Array[Dictionary] = []


static func gone_flag(band_id: String) -> String:
	return "wm_gone_" + band_id


func setup(p_map: Node3D, p_player: PlayerController, p_router: WorldRouter) -> void:
	name = "Folk"
	map = p_map
	player = p_player
	router = p_router
	for d: Dictionary in WorldMapLand.config["travellers"]:
		var line: PackedVector2Array = WorldMapLand.roads[d["road"]]
		var a := _new_actor(str(d["id"]))
		a.setup_npc(str(d["sprite"]) + "_sheet.png", str(d["sprite"]) + "_normal.png")
		var from := float(d["from"])
		var to := minf(float(d["to"]), float(line.size() - 2))
		walkers.append({"actor": a, "line": line, "at": from, "lo": minf(from, to), "hi": maxf(from, to), "dir": signf(to - from), "speed": float(d["speed"]), "rest": 0.0})
	for d: Dictionary in WorldMapLand.config["bands"]:
		var home := Vector2(d["home"][0], d["home"][1])
		var actors: Array[CutsceneActor] = []
		for i in range((d["units"] as Array).size()):
			var a := _new_actor("%s_%d" % [d["id"], i])
			var sprite := str(d["units"][i])
			if sprite.begins_with("beast_"):
				a.def = {"cell": _beast_cell(str(d["encounter"]), sprite), "height": 0.95}
				a.row = 1
				a.scale.y = 1.0 # 四条腿的本来就矮，不用拉高
			a.setup_enemy(sprite)
			actors.append(a)
		bands.append({"id": str(d["id"]), "def": d, "actors": actors, "home": home, "pos": home, "to": home, "state": "patrol", "rest": 1.0, "grace": 0.0})
	if router != null and router.main_root.has_signal("encounter_finished"):
		router.main_root.connect("encounter_finished", _on_encounter_finished)
	for w in walkers:
		_place_walker(w)
	refresh_bands()


## 野兽一格多大记在遭遇表里：狼 128×112，老虎 160×128
static func _beast_cell(encounter: String, sprite: String) -> Array:
	for u: Dictionary in EnemyAI.get_encounter(encounter).get("units", []):
		if str(u.get("sprite", "")) == sprite and u.has("sheet_cell"):
			return [int(u["sheet_cell"][0]), int(u["sheet_cell"][1])]
	return BEAST_CELL


func _new_actor(id: String) -> CutsceneActor:
	var a := CutsceneActor.new()
	a.name = "Folk_" + id
	a.actor_id = id
	a.scale = Vector3(1.0, STRETCH, 1.0)
	add_child(a)
	return a


func today() -> int:
	return EscortFate.day_of(router.main_root.game_state.world_calendar)


## 打赢过的这几天不在；日子到了又回来
func is_gone(band: Dictionary) -> bool:
	var day := int(router.main_root.game_state.get_flag(gone_flag(band["id"]), -9999))
	return today() - day < int(band["def"]["back_days"])


func refresh_bands() -> void:
	for b in bands:
		var away := is_gone(b) or router.encounters_off
		if b["state"] == "gone" and not away:
			b["pos"] = b["home"]
			b["state"] = "patrol"
		elif away:
			b["state"] = "gone"
		_place_band(b, Vector2.ZERO, false)


func _on_encounter_finished(encounter_id: String, victory: bool) -> void:
	for b in bands:
		if str(b["def"]["encounter"]) != encounter_id:
			continue
		if victory:
			router.main_root.game_state.set_flag(gone_flag(b["id"]), today())
			b["state"] = "gone"
		else:
			b["state"] = "home"
			b["grace"] = GRACE_SEC
	refresh_bands()


## 有没有人正追着主角；自动赶路要停下来
func is_chased() -> bool:
	return bands.any(func(b: Dictionary) -> bool: return b["state"] in ["chase", "fight"])


func _process(delta: float) -> void:
	if is_visible_in_tree():
		tick(delta)


## 主角动不了、正在切图或者进出战斗，山贼就别动
func is_frozen() -> bool:
	var main := router.main_root
	return player == null or player.controls_locked or router.is_transition_busy() or bool(main.in_battle_mode) or main.is_battle_transition_locked()


func tick(delta: float) -> void:
	for w in walkers:
		_tick_walker(w, delta)
	for b in bands:
		var frozen := is_frozen() # 前一伙刚开打，后一伙就得停下，每伙都重看一遍
		if b["state"] == "gone":
			if not is_gone(b) and not router.encounters_off and _hero().distance_to(b["home"]) > 16.0: # 回来也别当着面冒出来
				refresh_bands()
			continue
		if router.encounters_off:
			refresh_bands()
			return
		if not frozen or b["state"] == "home":
			_tick_band(b, delta)
		for a: CutsceneActor in b["actors"]:
			a.moving = a.moving and not frozen
			a.advance(delta)


func _hero() -> Vector2:
	return Vector2(player.position.x, player.position.z)


# ---------------------------------------------------------------- 行人

func _tick_walker(w: Dictionary, delta: float) -> void:
	var a: CutsceneActor = w["actor"]
	w["rest"] = maxf(0.0, float(w["rest"]) - delta)
	var near := Vector2(a.position.x, a.position.z).distance_to(_hero()) < 1.3
	a.moving = not near and float(w["rest"]) <= 0.0
	if near:
		a.face_point(player.position)
	elif a.moving:
		w["at"] = clampf(float(w["at"]) + float(w["dir"]) * float(w["speed"]) * delta, w["lo"], w["hi"])
		if float(w["at"]) <= float(w["lo"]) or float(w["at"]) >= float(w["hi"]):
			w["dir"] = -float(w["dir"])
			w["rest"] = 2.5
		_place_walker(w)
	a.advance(delta)


func _place_walker(w: Dictionary) -> void:
	var line: PackedVector2Array = w["line"]
	var i := clampi(floori(w["at"]), 0, line.size() - 2)
	var along := (line[i + 1] - line[i]).normalized() * float(w["dir"])
	var p := line[i].lerp(line[i + 1], float(w["at"]) - float(i)) + Vector2(-along.y, along.x) * LANE
	var a: CutsceneActor = w["actor"]
	a.position = WorldMapLand.on_ground(p)
	a.face_dir(along)


# ---------------------------------------------------------------- 山贼和狼

func _tick_band(b: Dictionary, delta: float) -> void:
	var pos: Vector2 = b["pos"]
	var home: Vector2 = b["home"]
	var gap := pos.distance_to(_hero())
	b["grace"] = maxf(0.0, float(b["grace"]) - delta)
	var step := Vector2.ZERO
	match str(b["state"]):
		"patrol":
			b["rest"] = float(b["rest"]) - delta
			if gap < float(b["def"]["notice"]) and float(b["grace"]) <= 0.0:
				b["state"] = "chase"
				for a: CutsceneActor in b["actors"]:
					a.show_emote("alert", 1.2)
			elif float(b["rest"]) <= 0.0:
				step = pos.direction_to(b["to"]) * PATROL_SPEED
				if pos.distance_to(b["to"]) < 0.2:
					b["to"] = home + Vector2.from_angle(randf() * TAU) * float(b["def"]["range"]) * randf_range(0.3, 1.0)
					b["rest"] = randf_range(1.0, 3.0)
		"chase":
			step = pos.direction_to(_hero()) * CHASE_SPEED
			if gap < TOUCH:
				b["state"] = "fight"
				if not router.trigger_encounter(str(b["def"]["encounter"])):
					b["state"] = "home"
					b["grace"] = GRACE_SEC
			elif gap > LOSE_SIGHT or pos.distance_to(home) > LEASH:
				b["state"] = "home"
				b["grace"] = 2.0
				(b["actors"][0] as CutsceneActor).show_emote("dots", 1.4)
		"fight": # 仗没打起来，或者打完没收到结果，就当放你一马
			b["state"] = "home"
			b["grace"] = GRACE_SEC
		"home":
			step = pos.direction_to(home) * HOME_SPEED
			if pos.distance_to(home) < 0.4:
				b["state"] = "patrol"
				b["to"] = home
	var moved := false
	if step != Vector2.ZERO:
		var to := pos + step * delta
		for q: Vector2 in [to, Vector2(to.x, pos.y), Vector2(pos.x, to.y)]: # 走不过去就贴着边走
			if WorldMapLand.off_walk(q) < 0.2:
				b["pos"] = q
				moved = not q.is_equal_approx(pos)
				break
		if not moved and b["state"] != "chase":
			b["to"] = home
	_place_band(b, step, moved)


func _place_band(b: Dictionary, step: Vector2, moved: bool) -> void:
	var n: int = b["actors"].size()
	for i in range(n):
		var a: CutsceneActor = b["actors"][i]
		a.visible = b["state"] != "gone"
		var side := Vector2(0.95, 0.42) * (float(i) - float(n - 1) * 0.5)
		a.position = WorldMapLand.on_ground(b["pos"] + side)
		a.moving = moved
		a.running = b["state"] == "chase"
		var look := Vector2(step.x, 0.0) if a.scale.y == 1.0 else step # 野兽只用侧面：俯着看，正背面像立着的人
		if look != Vector2.ZERO:
			a.face_dir(look)
