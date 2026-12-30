class_name WorldMapTrip
extends Node

## 在大地图上赶路（看板 #67）：走够 metres_per_day 米过一天，换季、落雪跟着日历走；左上角地名底下写着上路第几天。
## 在 M 页点一个去过的地方，就顺着路自己跑过去；按方向键、被人追上来都会停下。

const ARRIVE := 0.55
const STUCK_SEC := 1.2
const SEEN := "wm_seen_" # 没有小图的地方（襄阳渡），走到跟前记一笔
const WALKED := "wm_walked" # 不足一天的路记在存档里，进出小图、读档都接得上

static var days := 0 # 这一趟走了几天

var map: RegionWorldMap
var player: PlayerController
var router: WorldRouter
var path := PackedVector2Array()
var goal := ""
var _last := Vector3.ZERO
var _stuck := 0.0
var _text: Label
var _layer: CanvasLayer


func setup(p_map: RegionWorldMap, p_player: PlayerController, p_router: WorldRouter) -> void:
	name = "Trip"
	map = p_map
	player = p_player
	router = p_router
	days = 0
	_last = player.position
	_layer = CanvasLayer.new()
	_layer.layer = 4
	add_child(_layer)
	var root := Control.new()
	root.theme = InkUI.theme()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(root)
	_text = InkUI.label(root, "", InkUI.rect(38, 302, 420, 40), 27, InkUI.PAPER, false, HORIZONTAL_ALIGNMENT_LEFT, 7)
	refresh_text()


func _exit_tree() -> void:
	stop()
	if player != null and is_instance_valid(player):
		_stretch_hero(1.0)


func refresh_text() -> void:
	_text.text = "上路第%s天" % CuihuHUD._cn_day(days + 1)


func _stretch_hero(k: float) -> void:
	player.sprite_mesh.scale.y = k
	player.sprite_mesh.position.y = PlayerController.FEET_OFFSET_PX * PlayerController.PIXEL_SIZE * k


func _process(_delta: float) -> void:
	var on := map.is_visible_in_tree()
	_layer.visible = on and router.main_root.hud.root_panel.visible and not router.main_root.menu_pages.is_open
	_stretch_hero(WorldMapFolk.STRETCH if on else 1.0) # 换动作会重设高度，每帧都摆一次


func _physics_process(delta: float) -> void:
	if not map.is_visible_in_tree():
		stop()
		_last = player.position
		return
	var step := Vector2(player.position.x - _last.x, player.position.z - _last.z).length()
	_last = player.position
	_note_places()
	if step < 1.0 and not player.controls_locked: # 出生、读档时的一跳不算走路
		walk(step)
	if map.ferry.riding: # 在船上，到岸接着走
		_stuck = 0.0
	elif goal != "":
		_steer(delta, step)


## 没有小图的地方，走到跟前就算去过，以后在图上点得了
func _note_places() -> void:
	var gs: GameStateStore = router.main_root.game_state
	for p: Dictionary in WorldMapLand.config["places"]:
		if p.has("region") or not p.has("door"):
			continue
		var door := Vector2(p["door"][0], p["door"][1])
		if door.distance_to(Vector2(player.position.x, player.position.z)) < 4.0 and not gs.has_flag(SEEN + str(p["id"])):
			gs.set_flag(SEEN + str(p["id"]))


static func walked_of(gs: GameStateStore) -> float:
	return float(gs.get_flag(WALKED, 0.0))


func walk(metres: float) -> void:
	var gs: GameStateStore = router.main_root.game_state
	var walked := walked_of(gs) + metres
	var per_day := float(WorldMapLand.config["metres_per_day"])
	while walked >= per_day:
		walked -= per_day
		days += 1
		gs.set_flag(WALKED, walked, false)
		gs.advance_day(1)
		refresh_text()
		router.refresh_atmosphere() # 走着走着换了季，草木、落叶落雪当场跟上
	gs.set_flag(WALKED, walked, false)


# ---------------------------------------------------------------- 自动赶路

## 到 id 这个地方要过几天；没有路返回 -1。门口一米来宽就算到了，坐渡船那一段不算走路
func days_to(id: String) -> int:
	var p := route_to(id)
	if p.is_empty():
		return -1
	var len := 0.0
	for i in range(1, p.size()):
		if WorldMapLand.off_water(p[i]) >= 0.6 and WorldMapLand.off_water(p[i - 1]) >= 0.6:
			len += p[i].distance_to(p[i - 1])
	return maxi(0, floori((walked_of(router.main_root.game_state) + len - 1.2) / float(WorldMapLand.config["metres_per_day"])))


func route_to(id: String) -> PackedVector2Array:
	var pl := WorldMapLand.place(id)
	var door := Vector2(pl["door"][0], pl["door"][1])
	var p := WorldMapLand.route(Vector2(player.position.x, player.position.z), door)
	if p.is_empty() or p[-1].distance_to(door) > 4.0:
		return PackedVector2Array()
	p.append(door)
	return _keep_ashore(p)


## 站在渡口边上，最近的路点可能已经在水里；要去的地方就在这一岸的话，把开头这几个水点去掉，免得白坐一趟船
func _keep_ashore(p: PackedVector2Array) -> PackedVector2Array:
	var i := 0
	while i < p.size() - 1 and WorldMapLand.off_water(p[i]) < 0.6:
		i += 1
	return p.slice(i) if i > 0 and map.ferry.side_of(p[i]) == map.ferry.side_of(Vector2(player.position.x, player.position.z)) else p


func go_to(id: String) -> bool:
	path = route_to(id)
	if path.is_empty():
		return false
	goal = id
	_stuck = 0.0
	return true


## 赶去别处时路过的山口：小图去过、拦路的打跑了，就直接穿过去
func passes_by(portal: Dictionary) -> bool:
	var target := str(portal.get("target_region", ""))
	return goal != "" and target != str(WorldMapLand.place(goal).get("region", "")) and router.visited_regions.has(target) \
		and (router.get_region_data(target).get("encounters", []) as Array).all(func(e: String) -> bool: return router.is_encounter_cleared(e))


func stop() -> void:
	if goal == "":
		return
	goal = ""
	path.clear()
	if player != null and is_instance_valid(player):
		player.use_forced_input = false
		player.forced_input = Vector2.ZERO
		player.forced_sprint = false


func _steer(delta: float, step: float) -> void:
	_stuck = _stuck + delta if step < 0.01 else 0.0
	var pressed := ["move_left", "move_right", "move_up", "move_down"].any(func(a: String) -> bool: return Input.is_action_pressed(a))
	if pressed or player.controls_locked or _stuck > STUCK_SEC or map.folk.is_chased():
		stop()
		return
	var here := Vector2(player.position.x, player.position.z)
	if not path.is_empty() and WorldMapLand.off_water(path[0]) < 0.6 and map.ferry.bank_at(here) >= 0: # 前头是江，上船；到了对岸从岸边接着走
		var over: Vector2 = map.ferry.land[1 - map.ferry.bank_at(here)]
		if map.ferry.board():
			while path.size() > 1 and (WorldMapLand.off_water(path[0]) < 0.6 or path[0].distance_to(over) > path[1].distance_to(over)):
				path.remove_at(0)
			player.use_forced_input = false
			player.forced_input = Vector2.ZERO
			player.forced_sprint = false
		return
	while not path.is_empty() and here.distance_to(path[0]) < ARRIVE:
		path.remove_at(0)
	if path.is_empty():
		stop()
		return
	player.use_forced_input = true
	player.forced_sprint = true
	player.forced_input = here.direction_to(path[0])
