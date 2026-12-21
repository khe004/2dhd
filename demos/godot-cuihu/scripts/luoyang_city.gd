class_name LuoyangCity
extends Node3D
## 洛阳城（任务 #12，Phase 3A 首座枢纽城）：秋日白昼的城中广场。
## 北侧沿街从西到东依次是 洛水客栈、洛邑书院、北街牌坊、中州武馆，广场中央古井，布告栏立在书院和牌坊之间，
## 南面石板官道出城通往黑风官道（W01）。
##
## 这里只搭场景、碰撞、交互点和出城锚点，拜师 / 日常 / 悬赏等玩法由后续任务接到 interaction_triggered 上；
## 出城由 WorldRouter（任务 #5）接 portal_requested。
##
## 运行：godot --path demos/godot-cuihu -- --luoyang
## 门禁：-- --verify-luoyang；截图：--windowed --resolution 1280x720 -- --capture-luoyang=<png>[,<视角>]

signal interaction_triggered(point_id: String)
signal portal_requested(route_id: String, spawn_id: String)

const PLAYER_SCENE := preload("res://scenes/player.tscn")

# ---- 布局（和 assets_build/12_luoyang/build_luoyang.py 的建模尺寸一致）
const PLAZA_MIN := Vector2(-15.0, -9.0)
const PLAZA_MAX := Vector2(15.0, 7.0)
const ROAD_HALF_W := 2.2
const ROAD_END_Z := 14.0

## 客栈中心 x：酒旗杆在客栈东侧 3.7 m，要和书院西檐（x ≈ -7.05）留出空隙
const INN_X := -11.2

## 地标：glb、位置、绕 Y 旋转、碰撞盒（本地坐标的 [中心, 尺寸] 列表）
const LANDMARKS := [
	{"id": "inn", "glb": "ly_inn.glb", "name": "LuoshuiInn", "pos": Vector3(INN_X, 0.0, -6.0),
		"boxes": [[Vector3(0.0, 1.5, -0.05), Vector3(6.4, 3.0, 4.9)], [Vector3(3.7, 1.5, 2.42), Vector3(0.3, 3.0, 0.3)]]},
	{"id": "shuyuan", "glb": "ly_shuyuan.glb", "name": "LuoyiAcademy", "pos": Vector3(-3.0, 0.0, -6.0),
		"boxes": [[Vector3(0.0, 1.5, 0.1), Vector3(7.6, 3.0, 5.0)], [Vector3(0.0, 0.2, 2.9), Vector3(2.6, 0.4, 0.7)]]},
	{"id": "paifang", "glb": "ly_paifang.glb", "name": "NorthStreetPaifang", "pos": Vector3(4.0, 0.0, -5.0),
		"boxes": [[Vector3(-3.0, 1.5, 0.0), Vector3(0.7, 3.0, 0.7)], [Vector3(-1.4, 1.5, 0.0), Vector3(0.7, 3.0, 0.7)],
			[Vector3(1.4, 1.5, 0.0), Vector3(0.7, 3.0, 0.7)], [Vector3(3.0, 1.5, 0.0), Vector3(0.7, 3.0, 0.7)]]},
	{"id": "wuguan", "glb": "ly_wuguan.glb", "name": "ZhongzhouWuguan", "pos": Vector3(11.5, 0.0, -4.5),
		"boxes": [[Vector3(-3.05, 1.5, 0.0), Vector3(2.9, 3.0, 0.6)], [Vector3(3.05, 1.5, 0.0), Vector3(2.9, 3.0, 0.6)],
			[Vector3(0.0, 1.5, -0.1), Vector3(3.8, 3.0, 1.6)], [Vector3(-4.5, 1.5, -3.0), Vector3(0.5, 3.0, 6.0)],
			[Vector3(4.5, 1.5, -3.0), Vector3(0.5, 3.0, 6.0)]]},
	{"id": "notice_board", "glb": "ly_notice_board.glb", "name": "NoticeBoard", "pos": Vector3(-6.9, 0.0, -1.2),
		"boxes": [[Vector3(0.0, 1.2, 0.0), Vector3(2.2, 2.4, 0.4)]]},
	{"id": "well", "glb": "ly_well.glb", "name": "OldWell", "pos": Vector3(-0.08, 0.0, 0.86),
		"cylinder": [0.85, 1.4]},
]

## 交互点：玩家走进半径内出提示，按 E 触发
const INTERACTIONS := [
	{"id": "wuguan", "label": "中州武馆", "verb": "拜师学艺", "pos": Vector3(11.5, 0.0, -2.4), "radius": 1.6},
	{"id": "shuyuan", "label": "洛邑书院", "verb": "读书识字", "pos": Vector3(-3.0, 0.0, -2.2), "radius": 1.6},
	{"id": "notice_board", "label": "布告栏", "verb": "查看布告", "pos": Vector3(-6.9, 0.0, -0.3), "radius": 1.3},
	{"id": "inn", "label": "洛水客栈", "verb": "打尖住店", "pos": Vector3(INN_X, 0.0, -2.6), "radius": 1.6},
	{"id": "portal_heifeng", "label": "南门官道", "verb": "出城 · 黑风官道", "pos": Vector3(0.0, 0.0, 12.6), "radius": 1.8},
]

## 布告栏首版文案（占位，悬赏系统接入后由数据驱动）
const NOTICE_LINES := [
	"【悬赏】黑风寨匪首「铁臂煞」雷彪劫掠官道，生擒或击退者赏银五十两。",
	"【招徒】中州武馆秋季开馆，不问出身，筋骨可教者皆收。",
	"【镖局】威远镖局招募随行护镖，往来洛阳—长安，按趟计酬。",
]

const INTERACT_TEXT := {
	"wuguan": "中州武馆教头：「想学功夫？先扎三个月马步再说。」（拜师玩法待接入）",
	"shuyuan": "洛邑书院学正：「读书明理，习武方知分寸。」（书院玩法待接入）",
	"inn": "洛水客栈掌柜：「客官里边请，上房一晚三十文。」（住店玩法待接入）",
}

## WorldRouter 契约（data/world_regions.json 的 C01_luoyang_city 段）：出生点和出城口从那里读，这里只是读不到时的兜底。
## 南门官道就是 T02 黑风官道的西端（T02 里写作「西去洛阳城」），所以出城落到 T02 的 from_west，
## 从 T02 回城落到本城的 from_east_road（南门内）。正式切图在 #22 接。
const REGION_ID := "C01_luoyang_city"
const REGIONS_JSON := "res://data/world_regions.json"
const DEFAULT_SPAWN := "from_east_road"
var SPAWN_POINTS := {
	"from_east_road": Vector3(0.0, 0.0, 10.5),
	"plaza": Vector3(-1.2, 0.0, 3.2),
}
var portal_def := {
	"portal_id": "portal_south_gate_to_heifeng", "target_region": "T02_heifeng_road_proto",
	"target_spawn": "from_west", "trigger_pos": [0.0, 0.0, 12.6], "trigger_radius": 1.8, "enabled": false,
}

## 镜头：和翠湖探索默认跟随预设同一组数值（任务 #2）
const CAM_DIST := 14.0
const CAM_PITCH := 11.0
const CAM_YAW := -7.0
const CAM_LOOK_H := 1.1
const CAM_FOV := 26.0
const FOLLOW_LERP := 4.0
## 城里街景纵深大，焦点带比翠湖宽：前后各留出能看清整排店面的距离，虚化也减弱
const DOF_AMOUNT := 0.12
const DOF_NEAR_MARGIN := 7.0
const DOF_FAR_MARGIN := 12.0

const SEASON_AUTUMN := Vector4(0.0, 0.0, 1.0, 0.0)

var player: CharacterBody3D
var camera: Camera3D
var world_env: WorldEnvironment
var sun: DirectionalLight3D
var landmark_nodes: Dictionary = {}
var portal_anchor: Marker3D
var spawn_markers: Dictionary = {}
var lantern_lights: Array[OmniLight3D] = []
var collision_body: StaticBody3D

var hud_layer: CanvasLayer
var title_lbl: Label
var prompt_lbl: Label
var dialog_panel: PanelContainer
var dialog_lbl: Label

var current_point: String = ""
var last_triggered: String = ""
var cam_pos: Vector3
var cam_target: Vector3

var _capture_path: String = ""
var _capture_view: String = ""
var _capture_frames: int = 0
var _verify_mode: bool = false
## 截图用的全景机位：拉远抬高、焦点带放宽，四座地标同框
var _overview: bool = false
const OVERVIEW_POS := Vector3(-1.5, 9.5, 21.0)
const OVERVIEW_TARGET := Vector3(0.5, 1.6, -3.5)


func _ready() -> void:
	GlbLoader.clear_caches()
	_build_environment()
	_build_landmarks()
	_build_props()
	_build_backdrop()
	_build_bounds()
	_build_markers()
	_build_lanterns()
	_apply_autumn_materials()
	_load_region_contract()
	_spawn_player(DEFAULT_SPAWN)
	_build_hud()
	_snap_camera()

	for a in OS.get_cmdline_user_args():
		if a == "--verify-luoyang":
			_verify_mode = true
		elif a.begins_with("--capture-luoyang="):
			var spec := a.substr("--capture-luoyang=".length()).split(",")
			_capture_path = spec[0]
			_capture_view = spec[1] if spec.size() > 1 else "plaza"
	if _verify_mode:
		call_deferred("_run_verify")
	elif _capture_path != "":
		_setup_capture(_capture_view)


# ================================================================ 搭建
func _build_environment() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	# 秋日白昼：天顶淡青灰、地平线偏暖，配合中原腹地色板（夯土褐 / 古瓦灰 / 朱门 / 苍松）
	sky_mat.sky_top_color = Color(0.50, 0.62, 0.70)
	sky_mat.sky_horizon_color = Color(0.80, 0.80, 0.74)
	sky_mat.ground_bottom_color = Color(0.22, 0.19, 0.15)
	sky_mat.ground_horizon_color = Color(0.70, 0.64, 0.54)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.58, 0.55, 0.48)
	env.ambient_light_energy = 0.62
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.96
	env.glow_enabled = true
	env.glow_intensity = 0.45
	env.glow_strength = 0.8
	env.glow_bloom = 0.14
	env.glow_hdr_threshold = 0.95
	env.fog_enabled = true
	env.fog_light_color = Color(0.78, 0.72, 0.60)
	env.fog_density = 0.010
	env.fog_aerial_perspective = 0.7
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.92
	world_env = WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	add_child(world_env)

	sun = DirectionalLight3D.new()
	sun.name = "SunLight"
	sun.light_color = Color(1.0, 0.86, 0.66)
	sun.light_energy = 2.0
	sun.shadow_enabled = true
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 50.0
	sun.rotation_degrees = Vector3(-42.0, -38.0, 0.0)
	add_child(sun)

	camera = Camera3D.new()
	camera.name = "Camera3D"
	camera.fov = CAM_FOV
	camera.near = 0.2
	camera.far = 140.0
	var attrs := CameraAttributesPractical.new()
	attrs.dof_blur_far_enabled = true
	attrs.dof_blur_near_enabled = true
	attrs.dof_blur_amount = DOF_AMOUNT
	attrs.dof_blur_far_transition = 10.0
	attrs.dof_blur_near_transition = 4.0
	camera.attributes = attrs
	add_child(camera)
	camera.make_current()


func _build_landmarks() -> void:
	var root := Node3D.new()
	root.name = "Landmarks"
	add_child(root)
	GlbLoader.instantiate_glb("ly_ground.glb", root, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, "Ground")

	collision_body = StaticBody3D.new()
	collision_body.name = "CityCollisions"
	collision_body.collision_layer = 1
	collision_body.collision_mask = 0
	add_child(collision_body)
	# 地面
	_add_box_shape(Vector3(0.0, -0.15, -1.0), Vector3(44.0, 0.3, 30.0), "Ground")

	for lm: Dictionary in LANDMARKS:
		var res := GlbLoader.instantiate_glb(str(lm["glb"]), root, lm["pos"], Vector3.ZERO, Vector3.ONE, str(lm["name"]))
		var node := res["node"] as Node3D
		landmark_nodes[str(lm["id"])] = node
		var base: Vector3 = lm["pos"]
		if lm.has("boxes"):
			for b: Array in lm["boxes"]:
				_add_box_shape(base + (b[0] as Vector3), b[1], str(lm["id"]))
		if lm.has("cylinder"):
			var cyl: Array = lm["cylinder"]
			var cs := CollisionShape3D.new()
			cs.name = "Col_%s" % lm["id"]
			var shape := CylinderShape3D.new()
			shape.radius = float(cyl[0])
			shape.height = float(cyl[1])
			cs.shape = shape
			cs.position = base + Vector3(0.0, float(cyl[1]) * 0.5, 0.0)
			collision_body.add_child(cs)


func _add_box_shape(center: Vector3, size: Vector3, tag: String) -> void:
	var cs := CollisionShape3D.new()
	cs.name = "Col_%s_%d" % [tag, collision_body.get_child_count()]
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	cs.position = center
	collision_body.add_child(cs)


## 复用翠湖的木桶 / 木箱 / 柳树 / 竹丛，让街面不空
func _build_props() -> void:
	var root := Node3D.new()
	root.name = "Props"
	add_child(root)
	var props := [
		["prop_barrel.glb", Vector3(-13.9, 0.0, -0.4), 0.0, 0.45],
		["prop_barrel.glb", Vector3(-13.2, 0.0, 0.1), 30.0, 0.45],
		["prop_crate.glb", Vector3(-14.0, 0.0, -2.8), 12.0, 0.55],
		["prop_crate.glb", Vector3(-13.6, 0.0, -1.7), -8.0, 0.55],
		["prop_barrel.glb", Vector3(7.6, 0.0, -2.6), 0.0, 0.45],
		["willow_left.glb", Vector3(-17.5, 0.0, 1.0), 0.0, -1.0],
		["willow_right.glb", Vector3(17.8, 0.0, -1.5), 0.0, -1.0],
		["bamboo_cluster.glb", Vector3(-6.9, 0.0, -9.6), 0.0, -1.0],
		["bamboo_cluster.glb", Vector3(17.5, 0.0, -6.5), 0.0, -1.0],
	]
	for p: Array in props:
		GlbLoader.instantiate_glb(str(p[0]), root, p[1], Vector3(0.0, float(p[2]), 0.0))
		var r := float(p[3])
		if r > 0.0:
			var cs := CollisionShape3D.new()
			var shape := CylinderShape3D.new()
			shape.radius = r
			shape.height = 1.2
			cs.shape = shape
			cs.position = (p[1] as Vector3) + Vector3(0.0, 0.6, 0.0)
			collision_body.add_child(cs)


## 补景：广场以外按 docs/LUOYANG_MAP.md 的街区摆民居、城墙、城门和树。只做景，不加碰撞（边界墙已经把侠客挡在广场内）。
const CITY_MIN := Vector2(-52.0, -50.0)
const CITY_MAX := Vector2(52.0, 32.0)
const BACKDROP_SEED := 2026
## 不放民居的区域：广场和第一版地标（留出余量）、十字主街两侧各 4 m
const BACKDROP_KEEP_OUT := [
	Rect2(-18.0, -13.0, 36.0, 22.0),    # 广场 + 地标
	Rect2(-56.0, -5.0, 38.0, 10.0),     # 西大街
	Rect2(18.0, -5.0, 38.0, 10.0),      # 东大街
	Rect2(-1.5, -54.0, 11.0, 41.0),     # 北街
	Rect2(-9.0, 7.0, 18.0, 28.0),       # 南大街 + 镜头所在的区域（侠客在广场时相机在这里，别挡镜头）
	Rect2(-42.5, -32.0, 8.0, 27.0),     # 西坊偏巷
]

var backdrop_root: Node3D
var silhouette: OcclusionSilhouette
var backdrop_house_count: int = 0


func _build_backdrop() -> void:
	backdrop_root = Node3D.new()
	backdrop_root.name = "Backdrop"
	add_child(backdrop_root)
	var rng := RandomNumberGenerator.new()
	rng.seed = BACKDROP_SEED

	# 1. 街区民居：9 m 网格，避开广场和主街，朝向最近的主街
	var x := CITY_MIN.x + 6.0
	while x <= CITY_MAX.x - 6.0:
		var z := CITY_MIN.y + 6.0
		while z <= CITY_MAX.y - 5.0:
			var p := Vector2(x + rng.randf_range(-0.6, 0.6), z + rng.randf_range(-0.6, 0.6))
			var roll := rng.randf()
			if not _in_keep_out(p, 3.4):
				if roll < 0.18 and p.y < 8.0: # 广场以南在镜头前面，不种树挡画面
					_place_tree(p, rng)
				else:
					var glb := "ly_house_b.glb" if roll > 0.62 else "ly_house_a.glb"
					GlbLoader.instantiate_glb(glb, backdrop_root, Vector3(p.x, 0.0, p.y), Vector3(0.0, _face_street_yaw(p), 0.0))
					backdrop_house_count += 1
			z += 9.0
		x += 9.0

	# 2. 主街两侧的行道树（不进可走区）
	for tz in [-16.0, -26.0, -36.0]:
		_place_tree(Vector2(-0.6, tz), rng)
		_place_tree(Vector2(8.6, tz), rng)
	for tx in [-22.0, -34.0, -46.0, 22.0, 34.0, 46.0]:
		_place_tree(Vector2(tx, -3.6), rng)
		_place_tree(Vector2(tx + 4.0, 3.6), rng)

	# 2b. 南大街两侧：临街铺面 + 路边灌木。侠客在广场时相机最远到 z ≈ 21，铺面要整栋落在它后面（z ≥ 21.5），
	#     否则会挡在镜头和侠客之间（Kai 试玩反馈）
	var south_i := 0
	for sz in [24.5]:
		for side in [-1.0, 1.0]:
			var glb2 := "ly_house_b.glb" if (south_i % 2 == 0) else "ly_house_a.glb"
			GlbLoader.instantiate_glb(glb2, backdrop_root, Vector3(side * 7.2, 0.0, sz), Vector3(0.0, -90.0 * side, 0.0))
			backdrop_house_count += 1
			south_i += 1
	for bz in [9.5, 16.0, 23.0, 29.5]:
		for side in [-1.0, 1.0]:
			GlbLoader.instantiate_glb("shrub_kit.glb", backdrop_root, Vector3(side * 3.6, 0.0, bz), Vector3(0.0, rng.randf_range(0.0, 360.0), 0.0), Vector3.ONE * 0.8)
	# 广场南沿外侧：矮灌木压住空地
	for bx in [-13.0, -9.0, -5.0, 5.0, 9.0, 13.0]:
		GlbLoader.instantiate_glb("shrub_kit.glb", backdrop_root, Vector3(bx, 0.0, 8.6), Vector3(0.0, rng.randf_range(0.0, 360.0), 0.0), Vector3.ONE * 0.7)

	# 3. 城墙一圈 + 南门城楼、北门 / 东门（关闭）
	_place_wall_run(Vector2(CITY_MIN.x, CITY_MIN.y), Vector2(CITY_MAX.x, CITY_MIN.y), [4.0])
	_place_wall_run(Vector2(CITY_MIN.x, CITY_MAX.y), Vector2(CITY_MAX.x, CITY_MAX.y), [0.0])
	_place_wall_run(Vector2(CITY_MIN.x, CITY_MIN.y), Vector2(CITY_MIN.x, CITY_MAX.y), [])
	_place_wall_run(Vector2(CITY_MAX.x, CITY_MIN.y), Vector2(CITY_MAX.x, CITY_MAX.y), [0.0])
	GlbLoader.instantiate_glb("ly_city_gate.glb", backdrop_root, Vector3(0.0, 0.0, CITY_MAX.y), Vector3(0.0, 180.0, 0.0), Vector3.ONE, "SouthGate")
	GlbLoader.instantiate_glb("ly_city_gate.glb", backdrop_root, Vector3(4.0, 0.0, CITY_MIN.y), Vector3.ZERO, Vector3.ONE, "NorthGate")
	GlbLoader.instantiate_glb("ly_city_gate.glb", backdrop_root, Vector3(CITY_MAX.x, 0.0, 0.0), Vector3(0.0, -90.0, 0.0), Vector3.ONE, "EastGate")

	# 4. 城外：几丛竹子和柳树，压住城墙外的空地
	for op: Vector2 in [Vector2(-60.0, -30.0), Vector2(-62.0, 10.0), Vector2(60.0, -28.0), Vector2(61.0, 18.0), Vector2(-30.0, -58.0), Vector2(30.0, -58.0)]:
		_place_tree(op, rng)


func _in_keep_out(p: Vector2, margin: float) -> bool:
	for r: Rect2 in BACKDROP_KEEP_OUT:
		if r.grow(margin).has_point(p):
			return true
	return false


## 民居正面（+Z）朝向最近的主街
func _face_street_yaw(p: Vector2) -> float:
	var cands := [
		[absf(p.y), 0.0 if p.y < 0.0 else 180.0],                         # 东西大街 z = 0
		[absf(p.x - 4.0) if p.y < -9.0 else INF, 90.0 if p.x < 4.0 else -90.0],  # 北街 x = 4
		[absf(p.x) if p.y > 7.0 else INF, 90.0 if p.x < 0.0 else -90.0],        # 南大街 x = 0
	]
	var best: Array = cands[0]
	for c: Array in cands:
		if float(c[0]) < float(best[0]):
			best = c
	return float(best[1])


func _place_tree(p: Vector2, rng: RandomNumberGenerator) -> void:
	var pick := rng.randi_range(0, 3)
	var glb := ["willow_left.glb", "willow_right.glb", "bamboo_cluster.glb", "bamboo_cluster.glb"][pick] as String
	GlbLoader.instantiate_glb(glb, backdrop_root, Vector3(p.x, 0.0, p.y), Vector3(0.0, rng.randf_range(0.0, 360.0), 0.0))


## 沿一条边摆城墙段：两端各伸出半个墙厚把转角包住，段数取整后按实际长度微缩放（≤ 5%），不留缝；
## gaps 是城门所在的坐标（沿这条边的 x 或 z），留出 16 m
const WALL_HALF_THICK := 1.5


func _place_wall_run(a: Vector2, b: Vector2, gaps: Array) -> void:
	var along_x := absf(b.x - a.x) > absf(b.y - a.y)
	var dir := (b - a).normalized()
	a -= dir * WALL_HALF_THICK
	b += dir * WALL_HALF_THICK
	var length := (b - a).length()
	var n := int(ceil(length / 10.0))
	var seg := length / float(n)
	for i in range(n):
		var t := seg * (float(i) + 0.5)
		var p := a + dir * t
		var coord := p.x if along_x else p.y
		var blocked := false
		for g in gaps:
			if absf(coord - float(g)) < 8.5:
				blocked = true
		if not blocked:
			GlbLoader.instantiate_glb("ly_wall_seg.glb", backdrop_root, Vector3(p.x, 0.0, p.y), Vector3(0.0, 0.0 if along_x else 90.0, 0.0), Vector3(seg / 10.0, 1.0, 1.0))


## 广场四周的隐形边界：东西两侧和南侧（留出官道口），北侧由建筑 + 院墙围住
func _build_bounds() -> void:
	var h := 3.0
	_add_box_shape(Vector3(PLAZA_MIN.x - 0.3, h * 0.5, -1.0), Vector3(0.6, h, 18.0), "BoundW")
	_add_box_shape(Vector3(PLAZA_MAX.x + 0.3, h * 0.5, -1.0), Vector3(0.6, h, 18.0), "BoundE")
	var south_z := PLAZA_MAX.y + 0.3
	var west_len := PLAZA_MAX.x - ROAD_HALF_W
	_add_box_shape(Vector3(-(ROAD_HALF_W + west_len * 0.5), h * 0.5, south_z), Vector3(west_len, h, 0.6), "BoundSW")
	_add_box_shape(Vector3(ROAD_HALF_W + west_len * 0.5, h * 0.5, south_z), Vector3(west_len, h, 0.6), "BoundSE")
	_add_box_shape(Vector3(-ROAD_HALF_W - 0.3, h * 0.5, (PLAZA_MAX.y + ROAD_END_Z) * 0.5), Vector3(0.6, h, ROAD_END_Z - PLAZA_MAX.y), "RoadW")
	_add_box_shape(Vector3(ROAD_HALF_W + 0.3, h * 0.5, (PLAZA_MAX.y + ROAD_END_Z) * 0.5), Vector3(0.6, h, ROAD_END_Z - PLAZA_MAX.y), "RoadE")
	_add_box_shape(Vector3(0.0, h * 0.5, ROAD_END_Z - 0.3), Vector3(ROAD_HALF_W * 2.0, h, 0.6), "RoadEnd")
	# 北侧缝隙（建筑之间）也封住，北街牌坊后面暂不开放
	_add_box_shape(Vector3(0.0, h * 0.5, PLAZA_MIN.y + 2.2), Vector3(32.0, h, 0.6), "BoundN")


func _build_markers() -> void:
	var root := Node3D.new()
	root.name = "Markers"
	add_child(root)
	for sid: String in SPAWN_POINTS:
		var m := Marker3D.new()
		m.name = "Spawn_" + sid
		m.position = SPAWN_POINTS[sid]
		root.add_child(m)
		spawn_markers[sid] = m
	portal_anchor = Marker3D.new()
	portal_anchor.name = "Portal_" + str(portal_def["portal_id"])
	var tp: Array = portal_def["trigger_pos"]
	portal_anchor.position = Vector3(float(tp[0]), float(tp[1]), float(tp[2]))
	portal_anchor.set_meta("portal_id", str(portal_def["portal_id"]))
	portal_anchor.set_meta("target_region", str(portal_def["target_region"]))
	portal_anchor.set_meta("target_spawn", str(portal_def["target_spawn"]))
	root.add_child(portal_anchor)


func _load_region_contract() -> void:
	var f := FileAccess.open(REGIONS_JSON, FileAccess.READ)
	if f == null:
		return
	var data: Variant = JSON.parse_string(f.get_as_text())
	if not (data is Dictionary):
		return
	for r: Dictionary in (data as Dictionary).get("regions", []):
		if str(r.get("region_id", "")) != REGION_ID:
			continue
		var spawns: Dictionary = r.get("spawns", {})
		if not spawns.is_empty():
			SPAWN_POINTS.clear()
			for sid: String in spawns:
				var pa: Array = (spawns[sid] as Dictionary).get("pos", [0.0, 0.0, 0.0])
				SPAWN_POINTS[sid] = Vector3(float(pa[0]), 0.0, float(pa[2]))
		var portals: Array = r.get("portals", [])
		if not portals.is_empty():
			portal_def = portals[0]


## 门楼 / 客栈灯笼的暖色点光（白天弱，夜里由后续昼夜系统调亮）
func _build_lanterns() -> void:
	var spots := [
		Vector3(11.5 - 1.72, 3.1, -4.5 + 0.75), Vector3(11.5 + 1.72, 3.1, -4.5 + 0.75),
		Vector3(INN_X - 1.6, 2.5, -6.0 + 2.42), Vector3(INN_X + 1.6, 2.5, -6.0 + 2.42),
	]
	for p: Vector3 in spots:
		var l := OmniLight3D.new()
		l.position = p
		l.light_color = Color(1.0, 0.62, 0.32)
		l.light_energy = 0.6
		l.omni_range = 3.2
		l.shadow_enabled = false
		add_child(l)
		lantern_lights.append(l)


func _apply_autumn_materials() -> void:
	for m in GlbLoader.get_world_materials():
		m.set_shader_parameter("season_weights", SEASON_AUTUMN)
		# 翠湖茶馆的避雪盒在这里没有意义，挪到场景外
		m.set_shader_parameter("shelter_min", Vector3(1000.0, 1000.0, 1000.0))
		m.set_shader_parameter("shelter_max", Vector3(1001.0, 1001.0, 1001.0))
	for m in GlbLoader.get_vegetation_materials():
		m.set_shader_parameter("season_weights", SEASON_AUTUMN)


func _spawn_player(spawn_id: String) -> void:
	player = PLAYER_SCENE.instantiate() as CharacterBody3D
	player.name = "Player"
	add_child(player)
	# 翠湖的地形高度表和茶馆座位 / 木桩交互只属于翠湖；这里改用洛阳的平地高度
	# （这两个钩子和任务 #5 WorldRouter 的 player_controller 改动逐行一致，两边合入不冲突）
	player.walkable_height_provider = sample_walkable_height
	player.t01_native_interacts_enabled = false
	# 侠客被房子挡住时显示剪影
	silhouette = OcclusionSilhouette.attach(player.get("sprite_mesh"), player.get("sprite_mat"))
	place_player(SPAWN_POINTS.get(spawn_id, SPAWN_POINTS.values()[0]))


## 洛阳城的可走高度：广场和官道都是 y = 0 的石板地，范围外返回 -999 让侠客停住
func sample_walkable_height(p: Vector2, _is_upper: bool = false) -> float:
	var in_plaza := p.x >= PLAZA_MIN.x and p.x <= PLAZA_MAX.x and p.y >= PLAZA_MIN.y and p.y <= PLAZA_MAX.y
	var on_road := absf(p.x) <= ROAD_HALF_W and p.y >= PLAZA_MAX.y and p.y <= ROAD_END_Z
	return 0.0 if (in_plaza or on_road) else -999.0


func place_player(p: Vector3) -> void:
	player.position = p
	player.velocity = Vector3.ZERO


func _build_hud() -> void:
	hud_layer = CanvasLayer.new()
	hud_layer.name = "LuoyangHUD"
	add_child(hud_layer)
	# 明确指定中文字体回退链，默认字体缺字（如「远」）时不出豆腐块
	var font := SystemFont.new()
	font.font_names = PackedStringArray(CuihuHUD.CJK_FONT_NAMES)
	var theme := Theme.new()
	theme.default_font = font
	var ui_root := Control.new()
	ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.theme = theme
	hud_layer.add_child(ui_root)
	var title_card := Panel.new()
	title_card.position = Vector2(16, 14)
	title_card.size = Vector2(300, 72)
	title_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tsb := StyleBoxFlat.new()
	tsb.bg_color = Color(0.08, 0.07, 0.06, 0.45)
	tsb.set_corner_radius_all(4)
	title_card.add_theme_stylebox_override("panel", tsb)
	ui_root.add_child(title_card)
	title_lbl = Label.new()
	title_lbl.text = "洛阳城 · 秋"
	title_lbl.position = Vector2(28, 22)
	title_lbl.add_theme_font_size_override("font_size", 26)
	title_lbl.add_theme_color_override("font_color", Color(0.95, 0.90, 0.78))
	title_lbl.add_theme_color_override("font_outline_color", Color(0.12, 0.09, 0.07))
	title_lbl.add_theme_constant_override("outline_size", 6)
	ui_root.add_child(title_lbl)
	var sub := Label.new()
	sub.text = "WASD 移动 · Shift 疾行 · E 交互"
	sub.position = Vector2(30, 60)
	sub.add_theme_font_size_override("font_size", 14)
	sub.add_theme_color_override("font_color", Color(0.86, 0.84, 0.76, 0.85))
	sub.add_theme_color_override("font_outline_color", Color(0.1, 0.08, 0.06))
	sub.add_theme_constant_override("outline_size", 4)
	ui_root.add_child(sub)

	prompt_lbl = Label.new()
	prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_lbl.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	prompt_lbl.offset_left = -260
	prompt_lbl.offset_right = 260
	prompt_lbl.offset_top = -96
	prompt_lbl.offset_bottom = -64
	prompt_lbl.add_theme_font_size_override("font_size", 20)
	prompt_lbl.add_theme_color_override("font_color", Color(0.98, 0.90, 0.66))
	prompt_lbl.add_theme_color_override("font_outline_color", Color(0.12, 0.08, 0.05))
	prompt_lbl.add_theme_constant_override("outline_size", 6)
	prompt_lbl.visible = false
	ui_root.add_child(prompt_lbl)

	dialog_panel = PanelContainer.new()
	dialog_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	dialog_panel.offset_left = -380
	dialog_panel.offset_right = 380
	dialog_panel.offset_top = -250
	dialog_panel.offset_bottom = -110
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.10, 0.09, 0.08, 0.86)
	sb.border_color = Color(0.62, 0.48, 0.28)
	sb.set_border_width_all(2)
	sb.set_content_margin_all(16)
	dialog_panel.add_theme_stylebox_override("panel", sb)
	dialog_lbl = Label.new()
	dialog_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialog_lbl.add_theme_font_size_override("font_size", 17)
	dialog_lbl.add_theme_color_override("font_color", Color(0.93, 0.90, 0.82))
	dialog_panel.add_child(dialog_lbl)
	dialog_panel.visible = false
	ui_root.add_child(dialog_panel)


# ================================================================ 运行
func _process(delta: float) -> void:
	_update_interaction_prompt()
	var pose := get_camera_pose()
	var k := clampf(delta * FOLLOW_LERP, 0.0, 1.0)
	cam_pos = cam_pos.lerp(pose["pos"], k)
	cam_target = cam_target.lerp(pose["target"], k)
	_apply_camera()

	if _capture_path != "":
		_capture_frames += 1
		if _capture_frames == 40:
			var img := get_viewport().get_texture().get_image()
			img.save_png(_capture_path)
			print("[LUOYANG_CAPTURE] saved ", _capture_path)
			get_tree().quit()


## 用 _input 而不是 _unhandled_input：侠客（子节点）的 _unhandled_input 会先收到 E 并吃掉它（翠湖的落座 / 木桩交互）
func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var key := event as InputEventKey
	if not (key.is_action("interact") or key.physical_keycode == KEY_E or key.keycode == KEY_E):
		return
	if player != null and bool(player.get("controls_locked")):
		return
	# 只在真的有东西可交互时吃掉 E，别的时候留给侠客自己的按键逻辑
	if dialog_panel.visible:
		dialog_panel.visible = false
		get_viewport().set_input_as_handled()
	elif current_point != "":
		trigger_interaction(current_point)
		get_viewport().set_input_as_handled()


func get_camera_pose() -> Dictionary:
	if _overview:
		return {"pos": OVERVIEW_POS, "target": OVERVIEW_TARGET}
	var look := player.position + Vector3(0.0, CAM_LOOK_H, 0.0)
	var pitch := deg_to_rad(CAM_PITCH)
	var yaw := deg_to_rad(CAM_YAW)
	var dir := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	return {"pos": look + dir * CAM_DIST, "target": look}


func _snap_camera() -> void:
	var pose := get_camera_pose()
	cam_pos = pose["pos"]
	cam_target = pose["target"]
	_apply_camera()


func _apply_camera() -> void:
	camera.position = cam_pos
	camera.look_at(cam_target, Vector3.UP)
	var attrs := camera.attributes as CameraAttributesPractical
	var focus := cam_pos.distance_to(cam_target)
	var far_m := maxf(12.0, DOF_FAR_MARGIN) if _overview else DOF_FAR_MARGIN
	var near_m := maxf(9.0, DOF_NEAR_MARGIN) if _overview else DOF_NEAR_MARGIN
	attrs.dof_blur_far_distance = focus + far_m
	attrs.dof_blur_near_distance = maxf(0.5, focus - near_m)


func find_interaction_at(p: Vector3) -> String:
	var best := ""
	var best_d := INF
	for it: Dictionary in INTERACTIONS:
		var ip: Vector3 = it["pos"]
		var d := Vector2(p.x - ip.x, p.z - ip.z).length()
		if d <= float(it["radius"]) and d < best_d:
			best_d = d
			best = str(it["id"])
	return best


func _interaction_def(point_id: String) -> Dictionary:
	for it: Dictionary in INTERACTIONS:
		if str(it["id"]) == point_id:
			return it
	return {}


func _update_interaction_prompt() -> void:
	var pid := find_interaction_at(player.position)
	if pid != current_point:
		current_point = pid
		if pid == "":
			prompt_lbl.visible = false
			dialog_panel.visible = false
		else:
			var it := _interaction_def(pid)
			prompt_lbl.text = "[E] %s · %s" % [it["label"], it["verb"]]
			prompt_lbl.visible = true


func trigger_interaction(point_id: String) -> void:
	last_triggered = point_id
	interaction_triggered.emit(point_id)
	if point_id == "portal_heifeng":
		portal_requested.emit(str(portal_anchor.get_meta("target_region")), str(portal_anchor.get_meta("target_spawn")))
		_show_dialog("出城南去便是黑风官道。（地图切换由世界路由接入）")
	elif point_id == "notice_board":
		_show_dialog("\n".join(NOTICE_LINES))
	else:
		_show_dialog(str(INTERACT_TEXT.get(point_id, "")))


func _show_dialog(text: String) -> void:
	dialog_lbl.text = text
	dialog_panel.visible = true


# ================================================================ 截图
func _setup_capture(view: String) -> void:
	player.set_physics_process(false)
	match view:
		"board":
			place_player(Vector3(-6.4, 0.0, 0.1))
			_update_interaction_prompt()
			trigger_interaction("notice_board")
		"wuguan":
			place_player(Vector3(10.8, 0.0, -1.9))
		"inn":
			place_player(Vector3(INN_X + 0.9, 0.0, -2.0))
		"south_gate":
			place_player(Vector3(0.0, 0.0, 12.0))
		"occluded":
			place_player(Vector3(0.3, 0.0, -0.5))
		"overview":
			place_player(Vector3(-1.6, 0.0, 3.4))
			_overview = true
		_:
			place_player(Vector3(-1.6, 0.0, 3.4))
	_snap_camera()


# ================================================================ 门禁
func _run_verify() -> void:
	var counts := [0, 0] # [passed, total]
	var failed: Array[String] = []
	var check := func(ok: bool, name: String, detail: String = "") -> void:
		counts[1] += 1
		if ok:
			counts[0] += 1
			print("[LY_OK] %s %s" % [name, detail])
		else:
			failed.append(name)
			print("[LY_FAIL] %s %s" % [name, detail])

	await get_tree().process_frame
	await get_tree().physics_frame

	# 1. 四座地标 + 布告栏 + 古井 + 地面都在
	for id in ["inn", "shuyuan", "paifang", "wuguan", "notice_board", "well"]:
		var n: Node3D = landmark_nodes.get(id)
		var mi_count := 0
		if n != null:
			mi_count = n.find_children("*", "MeshInstance3D", true, false).size()
		check.call(n != null and mi_count > 0, "landmark_" + id, "meshes=%d" % mi_count)

	# 1b. 补景：广场外有民居、城墙和三座城门，且都在可走区外
	var gates := 0
	for gname in ["SouthGate", "NorthGate", "EastGate"]:
		if backdrop_root.get_node_or_null(gname) != null:
			gates += 1
	var walls := 0
	var house_in_walk := false
	for c in backdrop_root.get_children():
		var n3 := c as Node3D
		if n3.name.begins_with("LyWallSeg") or str(n3.scene_file_path).contains("ly_wall_seg"):
			walls += 1
		if sample_walkable_height(Vector2(n3.position.x, n3.position.z)) > -900.0 and not str(n3.name).contains("Gate"):
			house_in_walk = true
	check.call(backdrop_house_count >= 30 and gates == 3 and walls >= 20 and not house_in_walk, "backdrop_city_dressing",
		"houses=%d walls=%d gates=%d in_walk=%s" % [backdrop_house_count, walls, gates, str(house_in_walk)])

	# 2. 匾额材质：四块匾 + 布告都换成了自己的贴图
	var plaque_found := {}
	for n in find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for s in range(mi.mesh.get_surface_count() if mi.mesh != null else 0):
			var mat := mi.get_active_material(s)
			if mat != null and mat.resource_name.begins_with("ly_plaque_"):
				plaque_found[mat.resource_name] = true
	check.call(plaque_found.size() >= 5, "plaque_materials_present", str(plaque_found.keys()))

	# 3. 像素密度：本场景所有贴图在 0.7~1.45 倍范围内
	var report := PixelDensityAudit.collect(self)
	var bad: Array[String] = []
	var ly_rows := 0
	for key: String in report:
		var e: Dictionary = report[key]
		if str(e["tex"]).get_file().begins_with("ly_"):
			ly_rows += 1
		var ratio := float(e["m_per_px"]) / PixelDensityAudit.TARGET_M_PER_PX
		if ratio < PixelDensityAudit.MIN_RATIO or ratio > PixelDensityAudit.MAX_RATIO:
			bad.append("%s=%.2f" % [key, ratio])
	check.call(ly_rows >= 8 and bad.is_empty(), "pixel_density_in_range", "ly_textures=%d bad=%s" % [ly_rows, str(bad)])

	# 4. 贴图采样：点采样（world_season / 发光材质）
	var linear_found := ""
	for n in find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for s in range(mi.mesh.get_surface_count() if mi.mesh != null else 0):
			var sm := mi.get_active_material(s) as StandardMaterial3D
			if sm != null and sm.albedo_texture != null and sm.texture_filter != BaseMaterial3D.TEXTURE_FILTER_NEAREST:
				linear_found = sm.resource_name
	check.call(linear_found == "", "textures_nearest_filter", linear_found)

	# 5. 秋季权重已推到全部世界材质
	var season_ok := true
	for m in GlbLoader.get_world_materials():
		if m.get_shader_parameter("season_weights") != SEASON_AUTUMN:
			season_ok = false
	check.call(season_ok and GlbLoader.get_world_materials().size() > 0, "autumn_season_applied", "mats=%d" % GlbLoader.get_world_materials().size())

	# 6. 交互点：每个点都能在原地触发，提示文字对得上
	for it: Dictionary in INTERACTIONS:
		var pid := find_interaction_at(it["pos"])
		check.call(pid == str(it["id"]), "interaction_" + str(it["id"]), "got=%s" % pid)
	place_player(Vector3(-6.9, 0.0, -0.2))
	_update_interaction_prompt()
	check.call(prompt_lbl.visible and prompt_lbl.text.contains("布告"), "notice_board_prompt", prompt_lbl.text)
	trigger_interaction("notice_board")
	check.call(dialog_panel.visible and dialog_lbl.text.contains("黑风寨"), "notice_board_dialog_lists_bounty")
	# 真实按键路径：模拟按 E，对白要弹出来（侠客自己的 E 处理不能把它吃掉），再按一次关闭
	dialog_panel.visible = false
	for pt: Array in [["inn", Vector3(INN_X, 0.0, -2.4)], ["wuguan", Vector3(11.5, 0.0, -2.2)], ["notice_board", Vector3(-6.9, 0.0, -0.2)]]:
		place_player(pt[1])
		_update_interaction_prompt()
		_press_e()
		await get_tree().process_frame
		var opened := dialog_panel.visible and dialog_lbl.text != "" and last_triggered == str(pt[0])
		_press_e()
		await get_tree().process_frame
		check.call(opened and not dialog_panel.visible, "key_e_opens_dialog_" + str(pt[0]), dialog_lbl.text.left(16))
	place_player(Vector3(-1.2, 0.0, 3.4))
	_update_interaction_prompt()
	check.call(not prompt_lbl.visible and current_point == "", "no_prompt_in_open_plaza")

	# 7. 出城锚点 + 信号
	var got_route := [""]
	var cb := func(route: String, _spawn: String) -> void: got_route[0] = route
	portal_requested.connect(cb)
	trigger_interaction("portal_heifeng")
	portal_requested.disconnect(cb)
	check.call(portal_anchor != null and got_route[0] == "T02_heifeng_road_proto" and str(portal_anchor.get_meta("target_spawn")) == "from_west", "portal_anchor_heifeng_road", str(portal_anchor.position))
	check.call(spawn_markers.has("from_east_road") and spawn_markers.has("plaza"), "spawn_markers_present")
	# 和 world_regions.json 对齐：场景路径、出生点在可走区、出城口目标存在
	var regions: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(REGIONS_JSON))
	var c01: Dictionary = {}
	var t02_spawns: Dictionary = {}
	for r: Dictionary in regions.get("regions", []):
		if str(r["region_id"]) == REGION_ID:
			c01 = r
		elif str(r["region_id"]) == "T02_heifeng_road_proto":
			t02_spawns = r.get("spawns", {})
	var spawns_walkable := true
	for sid: String in SPAWN_POINTS:
		var sp3: Vector3 = SPAWN_POINTS[sid]
		if sample_walkable_height(Vector2(sp3.x, sp3.z)) < -900.0:
			spawns_walkable = false
	check.call(str(c01.get("scene_path", "")) == scene_file_path and ResourceLoader.exists(scene_file_path) and spawns_walkable \
		and t02_spawns.has(str(portal_def["target_spawn"])) and absf(float((portal_def["trigger_pos"] as Array)[2]) - _interaction_def("portal_heifeng")["pos"].z) < 0.01,
		"world_regions_contract", "scene=%s spawns=%s" % [str(c01.get("scene_path", "")), str(SPAWN_POINTS.keys())])

	# 8. 碰撞：从广场朝每座建筑正面走，都会被挡在门口；出生点脚下有地面
	var space := get_world_3d().direct_space_state
	var down := PhysicsRayQueryParameters3D.create(Vector3(0.0, 5.0, 10.5), Vector3(0.0, -2.0, 10.5), 1)
	var hit := space.intersect_ray(down)
	check.call(not hit.is_empty() and absf((hit["position"] as Vector3).y) < 0.05, "spawn_has_ground", str(hit.get("position", "none")))
	for probe: Array in [["inn", Vector3(INN_X, 0.0, -1.5)], ["shuyuan", Vector3(-3.0, 0.0, -1.0)],
			["wuguan", Vector3(11.5, 0.0, -1.0)], ["notice_board", Vector3(-6.9, 0.0, 0.2)], ["well", Vector3(-0.08, 0.0, 3.0)],
			["paifang_column", Vector3(5.4, 0.0, -2.0)]]:
		var reached := await _walk_probe(probe[1], Vector3(0.0, 0.0, -1.0), 6.0)
		var lm_id := str(probe[0]).trim_suffix("_column")
		var front_z := _front_limit(lm_id)
		var moved := (probe[1] as Vector3).z - reached.z
		check.call(reached.z > front_z and moved > 0.3, "collision_blocks_" + str(probe[0]), "moved %.2f, stopped z=%.2f limit=%.2f" % [moved, reached.z, front_z])
	var east := await _walk_probe(Vector3(12.0, 0.0, 3.0), Vector3(1.0, 0.0, 0.0), 8.0)
	check.call(east.x < PLAZA_MAX.x + 0.1 and east.x > 14.0, "collision_plaza_east_bound", "x=%.2f" % east.x)
	var south := await _walk_probe(Vector3(0.0, 0.0, 10.0), Vector3(0.0, 0.0, 1.0), 8.0)
	check.call(south.z < ROAD_END_Z and south.z > 12.5, "collision_road_end_bound", "z=%.2f" % south.z)
	var free_walk := await _walk_probe(Vector3(-8.0, 0.0, 3.0), Vector3(1.0, 0.0, 0.0), 3.0)
	check.call(free_walk.x > -5.5, "plaza_open_walkable", "x=%.2f" % free_walk.x)

	# 9. 景深：焦点带至少覆盖侠客前后各 6 m（北街店面在侠客身后约 8 m 内保持清晰）
	var attrs := camera.attributes as CameraAttributesPractical
	var focus := camera.global_position.distance_to(player.position + Vector3(0.0, CAM_LOOK_H, 0.0))
	check.call(attrs.dof_blur_far_distance - focus >= 10.0 and focus - attrs.dof_blur_near_distance >= 6.0 and attrs.dof_blur_amount <= 0.15,
		"dof_focus_band_wide_enough", "near=%.1f focus=%.1f far=%.1f" % [attrs.dof_blur_near_distance, focus, attrs.dof_blur_far_distance])

	# 10. 被遮挡时的剪影：挂在精灵材质 next_pass 上，帧号随本体同步；列出视线被挡的位置
	var occl := scan_occluded_spots(1.0)
	var occl_by := {}
	for o: Array in occl:
		occl_by[o[1]] = int(occl_by.get(o[1], 0)) + 1
	print("[LY_INFO] occluded_spots=%d by=%s" % [occl.size(), str(occl_by)])
	var sm := player.get("sprite_mat") as ShaderMaterial
	player.set("anim_frame", 2)
	await get_tree().process_frame
	await get_tree().process_frame
	var synced: bool = silhouette != null and sm.next_pass == silhouette.silhouette_mat \
		and silhouette.silhouette_mat.get_shader_parameter("frame_coords") == sm.get_shader_parameter("frame_coords") \
		and silhouette.silhouette_mat.get_shader_parameter("albedo_tex") == sm.get_shader_parameter("albedo_tex")
	var house_block := 0
	for o: Array in occl:
		# 城外柳树离得远只挡一角，不算；民居 / 城墙等补景不允许挡
		if str(o[1]).begins_with("backdrop:") and not str(o[1]).contains("willow") and not str(o[1]).contains("bamboo"):
			house_block += 1
	check.call(house_block == 0, "backdrop_houses_never_block_camera", "blocked=%d" % house_block)
	check.call(synced and silhouette.silhouette_mat.shader.code.contains("depth_test_inverted"), "hero_occlusion_silhouette", "frame=%s" % str(sm.get_shader_parameter("frame_coords")))

	# 11. 镜头：跟随预设、看向侠客
	place_player(Vector3(-1.2, 0.0, 3.4))
	_snap_camera()
	var to_player := (player.position - camera.global_position).normalized()
	var fwd := -camera.global_transform.basis.z
	check.call(fwd.dot(to_player) > 0.995 and absf(camera.fov - CAM_FOV) < 0.01, "camera_follows_player", "dot=%.4f" % fwd.dot(to_player))

	if failed.is_empty():
		print("[LUOYANG_VERIFY_PASS] All %d luoyang city checks passed!" % counts[1])
		get_tree().quit(0)
	else:
		print("[LUOYANG_VERIFY_FAIL] %d/%d passed, failed: %s" % [counts[0], counts[1], str(failed)])
		get_tree().quit(1)


func _press_e() -> void:
	var ev := InputEventKey.new()
	ev.keycode = KEY_E
	ev.physical_keycode = KEY_E
	ev.pressed = true
	get_viewport().push_input(ev)
	var up := ev.duplicate() as InputEventKey
	up.pressed = false
	get_viewport().push_input(up)


## 找出可走区域里镜头到侠客的视线被建筑挡住的位置（按网格 AABB 粗查），返回 [位置, 挡住的节点名]
func scan_occluded_spots(step: float = 1.0) -> Array:
	var boxes: Array = []
	for n in find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.is_ancestor_of(player) or player.is_ancestor_of(mi) or mi.get_parent().name == "Ground":
			continue
		var tag := "backdrop:" if backdrop_root != null and backdrop_root.is_ancestor_of(mi) else ""
		boxes.append([mi.global_transform * mi.get_aabb(), "%s%s@%s" % [tag, mi.get_parent().name, str(mi.get_parent().get("position"))]])
	var out: Array = []
	var saved := player.position
	var x := PLAZA_MIN.x + 0.5
	while x <= PLAZA_MAX.x - 0.5:
		var z := PLAZA_MIN.y + 0.5
		while z <= ROAD_END_Z - 0.5:
			if sample_walkable_height(Vector2(x, z)) > -900.0:
				player.position = Vector3(x, 0.0, z)
				var pose := get_camera_pose()
				var from: Vector3 = pose["pos"]
				var to := player.position + Vector3(0.0, 0.9, 0.0)
				for b: Array in boxes:
					var aabb: AABB = b[0]
					if aabb.has_point(to) or aabb.has_point(player.position + Vector3(0.0, 0.2, 0.0)):
						continue
					if aabb.intersects_segment(from, to):
						out.append([Vector3(x, 0.0, z), b[1]])
						break
			z += step
		x += step
	player.position = saved
	return out


## 门禁用：把侠客放到起点，强制朝一个方向走 seconds 秒，返回停下的位置
func _walk_probe(start: Vector3, dir: Vector3, seconds: float) -> Vector3:
	place_player(start)
	player.set("use_forced_input", true)
	player.set("forced_input", Vector2(dir.x, dir.z))
	player.set("forced_sprint", true)
	var t := 0.0
	while t < seconds:
		await get_tree().physics_frame
		t += 1.0 / float(Engine.physics_ticks_per_second)
	player.set("use_forced_input", false)
	player.set("forced_input", Vector2.ZERO)
	return player.position


func _front_limit(lm_id: String) -> float:
	match lm_id:
		"inn": return -3.6
		"shuyuan": return -3.2
		"wuguan": return -3.9 # 门楼台阶可以站上去，朱门门板在 z = -4.44
		"notice_board": return -1.2
		"well": return 0.86 + 0.6
		"paifang": return -5.0
	return 0.0
