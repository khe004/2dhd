class_name WorldMapFerry
extends Node3D

## 襄阳渡的渡船（看板 #67）：汉水没有桥，走到岸边按 [E] 上船，船家撑着送到对岸；自动赶路时到了岸边自己上船。
## 渡口写在 data/world_map.json 的 ferry：两岸的落脚点 a（江北）、b（江南）。人在哪一岸，船就等在哪一岸。

const POINT_ID := "map_ferry"
const REACH := 1.7
const BOARD_SEC := 0.55
const SPEED := 2.3 # 米每秒
const DECK := 0.20 # 船板比水面高多少
const BOAT_OUT := 2.7 # 船停在离落脚点这么远的水上

var map: Node3D
var player: PlayerController
var router: WorldRouter
var land := PackedVector2Array() # 江北、江南落脚点
var berth := PackedVector2Array() # 两岸泊船的地方
var side := 0 # 船在哪一岸
var riding := false
var boat: Node3D
var boatman: CutsceneActor
var _t := 0.0
var _from := 0
var _placed := false # 搭好场景以后主角才落位，头一帧再定船在哪岸


func setup(p_map: Node3D, p_player: PlayerController, p_router: WorldRouter) -> void:
	name = "Ferry"
	map = p_map
	player = p_player
	router = p_router
	var f: Dictionary = WorldMapLand.config["ferry"]
	land = PackedVector2Array([Vector2(f["a"][0], f["a"][1]), Vector2(f["b"][0], f["b"][1])])
	var across := land[0].direction_to(land[1])
	berth = PackedVector2Array([land[0] + across * BOAT_OUT, land[1] - across * BOAT_OUT])
	boat = Node3D.new()
	boat.name = "Boat"
	add_child(boat)
	var mini := MiniModels.new()
	mini.put("cv_village", Vector3.ZERO, rad_to_deg(-across.angle()), 0.72, "CV_Skiff")
	mini.commit(boat, "Hull")
	boatman = CutsceneActor.new()
	boatman.name = "Boatman"
	boatman.actor_id = "map_boatman"
	boatman.scale = Vector3(1.0, WorldMapFolk.STRETCH, 1.0)
	boat.add_child(boatman)
	boatman.setup_npc("npc_civ_06_sheet.png", "npc_civ_06_normal.png")
	var dock := MiniModels.new()
	for i in range(2): # 岸边的小栈桥
		var out := across if i == 0 else -across
		var beside := land[i] + out * 1.3 + Vector2(-across.y, across.x) * 1.5 # 靠在路边，不挡上船
		dock.put("cv_village", Vector3(beside.x, RegionWorldMap.WATER_Y, beside.y), rad_to_deg(-out.angle()) + 90.0, 0.33, "CV_Jetty")
	dock.commit(self, "Docks")


## 船到主角这一岸等着：刚到大地图、读档之后
func wait_near_hero() -> void:
	side = side_of(_hero())
	_float_at(berth[side])
	_face(land[side] - berth[side])
	boatman.position = _stern()


## 离哪一岸的渡口近
func side_of(p: Vector2) -> int:
	return 0 if p.distance_to(land[0]) <= p.distance_to(land[1]) else 1


func _hero() -> Vector2:
	return Vector2(player.position.x, player.position.z)


func _float_at(p: Vector2) -> void:
	boat.position = Vector3(p.x, RegionWorldMap.WATER_Y + 0.03, p.y)


## 船家站在船尾：在江北岸时是靠岸那头，过了江再走到另一头
func _stern() -> Vector3:
	var out := land[side].direction_to(land[1 - side]) * -1.12
	return Vector3(out.x, DECK, out.y)


## 主角站在船头一点
func _seat(p: Vector2, from: int) -> Vector2:
	return p + land[from].direction_to(land[1 - from]) * 0.35


func _face(dir: Vector2) -> void:
	boatman.face_dir(dir)


## 站在岸边能上船吗；-1 是离得远
func bank_at(p: Vector2) -> int:
	return 0 if p.distance_to(land[0]) < REACH else 1 if p.distance_to(land[1]) < REACH else -1


func board() -> bool:
	var bank := bank_at(_hero())
	if riding or bank < 0 or player.controls_locked:
		return false
	riding = true
	_from = bank
	side = bank
	_float_at(berth[bank])
	boatman.position = _stern()
	_t = 0.0
	player.set_pose(player.position, player.facing_row, 0)
	player.controls_locked = true
	_start = _hero()
	return true


var _start := Vector2.ZERO


## 这一趟从哪个岸边上的船
func left_bank() -> Vector2:
	return land[_from]


func ride_seconds() -> float:
	return BOARD_SEC * 2.0 + berth[0].distance_to(berth[1]) / SPEED


func _process(delta: float) -> void:
	if not _placed:
		_placed = true
		wait_near_hero()
	if map.is_visible_in_tree():
		if not riding:
			boatman.position = boatman.position.move_toward(_stern(), delta * 1.2)
		boatman.advance(delta)


func _physics_process(delta: float) -> void:
	if riding:
		tick(delta)


func tick(delta: float) -> void:
	_t += delta
	var to := 1 - _from
	var sail := berth[0].distance_to(berth[1]) / SPEED
	var deck_y := RegionWorldMap.WATER_Y + 0.03 + DECK
	if _t < BOARD_SEC:
		_step(_start, WorldMapLand.height(_start), _seat(berth[_from], _from), deck_y, _t / BOARD_SEC)
	elif _t < BOARD_SEC + sail:
		var k := smoothstep(0.0, 1.0, (_t - BOARD_SEC) / sail)
		var p := berth[_from].lerp(berth[to], k)
		_float_at(p)
		boat.position.y += sin(_t * 3.0) * 0.015
		_face(berth[to] - berth[_from])
		var at := _seat(p, _from)
		player.position = Vector3(at.x, boat.position.y + DECK, at.y)
	elif _t < BOARD_SEC * 2.0 + sail:
		_step(_seat(berth[to], _from), deck_y, land[to], WorldMapLand.height(land[to]), (_t - BOARD_SEC - sail) / BOARD_SEC)
	else:
		_land(to)


func _step(a: Vector2, ay: float, b: Vector2, by: float, k: float) -> void:
	var p := a.lerp(b, k)
	player.position = Vector3(p.x, lerpf(ay, by, k) + sin(k * PI) * 0.22, p.y)


func _land(to: int) -> void:
	riding = false
	side = to
	_float_at(berth[to])
	_face(land[to] - berth[to])
	player.controls_locked = false
	player.set_pose(WorldMapLand.on_ground(land[to]), player.facing_row, 0)


func _exit_tree() -> void:
	if riding and is_instance_valid(player): # 半路换了地图；墨幕还没拉开的话，锁由 WorldRouter 放
		riding = false
		if not router.is_transition_busy():
			player.controls_locked = false
