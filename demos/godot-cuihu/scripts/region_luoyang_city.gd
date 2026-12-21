class_name RegionLuoyangCity
extends Node3D
## 洛阳城（任务 #12，Phase 3A 首座枢纽城）：秋日白昼的城中广场，作为 WorldRouter 区域 C01_luoyang_city 在主场景里加载
## （和 T02 黑风官道同一种方式：WorldRouter._execute_region_switch 里 new + build，离开时整棵释放）。
## 北侧沿街从西到东依次是 洛水客栈、洛邑书院、北街牌坊、中州武馆，广场中央古井，布告栏立在书院和牌坊之间，
## 南面石板官道出城，就是 T02 黑风官道的西端。
##
## 这里只搭场景、碰撞、补景和四个地标交互点；出生点和南门出城口写在 data/world_regions.json 的 C01 段，
## 由 WorldRouter 统一处理。拜师 / 日常 / 悬赏等玩法由后续任务接到 interaction_triggered 上。
##
## 运行：godot --path demos/godot-cuihu -- --luoyang（启动后直接进城，调试用）
## 门禁：-- --verify-luoyang；截图：--windowed --resolution 1280x720 -- --capture-luoyang=<png>[,<视角>]

signal interaction_triggered(point_id: String)

const REGION_ID := "C01_luoyang_city"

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

## 地标交互点：玩家走进半径内由对话管理器出 [E] 提示，按 E 触发（出城口在 world_regions.json 里，由 WorldRouter 管）
const INTERACTIONS := [
	{"id": "wuguan", "label": "中州武馆", "verb": "拜师学艺", "pos": Vector3(11.5, 0.0, -2.4), "radius": 1.6},
	{"id": "shuyuan", "label": "洛邑书院", "verb": "读书识字", "pos": Vector3(-3.0, 0.0, -2.2), "radius": 1.6},
	{"id": "notice_board", "label": "布告栏", "verb": "查看布告", "pos": Vector3(-6.9, 0.0, -0.3), "radius": 1.3},
	{"id": "inn", "label": "洛水客栈", "verb": "打尖住店", "pos": Vector3(INN_X, 0.0, -2.6), "radius": 1.6},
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

## 门禁对焦点带的要求：城里街景纵深大，侠客前后都要留出能看清整排店面的距离（数值在 world_regions.json 的 camera_dof）
const DOF_MIN_FAR_MARGIN := 10.0
const DOF_MIN_NEAR_MARGIN := 6.0
const DOF_MAX_AMOUNT := 0.15

var player: PlayerController
var landmark_nodes: Dictionary = {}
var lantern_lights: Array[OmniLight3D] = []
var collision_body: StaticBody3D
var silhouette: OcclusionSilhouette
var region_world_mats: Array[ShaderMaterial] = []
var region_veg_mats: Array[ShaderMaterial] = []

var dialog_layer: CanvasLayer
var dialog_panel: PanelContainer
var dialog_lbl: Label

var current_point: String = ""
var last_triggered: String = ""


## 洛阳城的可走高度：广场和官道都是 y = 0 的石板地，范围外返回 -999 让侠客停住
static func sample_walkable_height(p: Vector2, _is_upper: bool = false) -> float:
	var in_plaza := p.x >= PLAZA_MIN.x and p.x <= PLAZA_MAX.x and p.y >= PLAZA_MIN.y and p.y <= PLAZA_MAX.y
	var on_road := absf(p.x) <= ROAD_HALF_W and p.y >= PLAZA_MAX.y and p.y <= ROAD_END_Z
	return 0.0 if (in_plaza or on_road) else -999.0


func build(p_player: PlayerController) -> Dictionary:
	name = "Region_C01_LuoyangCity"
	player = p_player
	_build_landmarks()
	_build_props()
	_build_backdrop()
	_build_bounds()
	_build_lanterns()
	_build_dialog()
	_collect_materials()
	# 侠客被房子挡住时显示剪影；节点挂在本区域下，离开洛阳时跟着释放并摘掉 next_pass
	if player != null:
		silhouette = OcclusionSilhouette.attach(player.sprite_mesh, player.sprite_mat, Color(0.52, 0.70, 0.72, 0.42), self)
	return {
		"world_materials": region_world_mats,
		"veg_materials": region_veg_mats,
		"collision_body": collision_body,
	}


## 本区域用到的 world_season_pbr / 植被材质，交给 AtmosphereSystem 统一驱动季节、天气（和 T02 一样）
func _collect_materials() -> void:
	var seen := {}
	for n in find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for si in range(mi.mesh.get_surface_count() if mi.mesh != null else 0):
			var sm := mi.get_active_material(si) as ShaderMaterial
			if sm == null or sm.shader == null or seen.has(sm):
				continue
			seen[sm] = true
			if sm.shader.resource_path.contains("world_season_pbr"):
				region_world_mats.append(sm)
			elif GlbLoader.get_vegetation_materials().has(sm):
				region_veg_mats.append(sm)


func _build_landmarks() -> void:
	var root := Node3D.new()
	root.name = "Landmarks"
	add_child(root)
	GlbLoader.instantiate_glb("ly_ground.glb", root, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, "Ground")

	collision_body = StaticBody3D.new()
	collision_body.name = "CityCollisions"
	collision_body.collision_layer = CollisionBuilder.LAYER_LOWER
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


func _build_dialog() -> void:
	dialog_layer = CanvasLayer.new()
	dialog_layer.name = "LuoyangDialog"
	add_child(dialog_layer)
	# 和主 HUD 同一条中文字体回退链（macOS 的 PingFang.ttc 缺部分简体字，Linux CI 用 Noto）
	var font := SystemFont.new()
	font.font_names = PackedStringArray(CuihuHUD.CJK_FONT_NAMES)
	var theme := Theme.new()
	theme.default_font = font
	var ui_root := Control.new()
	ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.theme = theme
	dialog_layer.add_child(ui_root)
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


# ================================================================ 交互（由 DialogueQuestManager 经 WorldRouter 调用）
func _process(_delta: float) -> void:
	if player == null:
		return
	current_point = find_interaction_at(player.position)
	# 走开（离开触发对白的那个点）就收起对白
	if dialog_panel != null and dialog_panel.visible and current_point != last_triggered:
		dialog_panel.visible = false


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


func interaction_def(point_id: String) -> Dictionary:
	for it: Dictionary in INTERACTIONS:
		if str(it["id"]) == point_id:
			return it
	return {}


## 给对话管理器的仲裁用：{id, prompt, pos}，附近没有就返回空
func get_nearby_point(p: Vector3) -> Dictionary:
	var pid := find_interaction_at(p)
	if pid == "":
		return {}
	var it := interaction_def(pid)
	return {"id": pid, "prompt": "%s · %s" % [it["label"], it["verb"]], "pos": it["pos"]}


## 按 E：对白开着就收起，否则打开这个点的对白
func interact_point(point_id: String) -> bool:
	if dialog_panel.visible:
		dialog_panel.visible = false
		return true
	trigger_interaction(point_id)
	return true


func trigger_interaction(point_id: String) -> void:
	last_triggered = point_id
	interaction_triggered.emit(point_id)
	if point_id == "notice_board":
		_show_dialog("\n".join(NOTICE_LINES))
	else:
		_show_dialog(str(INTERACT_TEXT.get(point_id, "")))


func _show_dialog(text: String) -> void:
	dialog_lbl.text = text
	dialog_panel.visible = true


func is_dialog_open() -> bool:
	return dialog_panel != null and dialog_panel.visible


func set_encounter_cleared(_encounter_id: String, _cleared: bool) -> void:
	pass


# ================================================================ 门禁 / 截图辅助
## 找出可走区域里镜头到侠客的视线被建筑挡住的位置（按网格 AABB 粗查），返回 [位置, 挡住的节点名]
## pose_fn(player_pos) 返回跟随机位 {pos, target}（主场景的 get_preset_pose(0)）
func scan_occluded_spots(pose_fn: Callable, step: float = 1.0) -> Array:
	var boxes: Array = []
	for n in find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.get_parent().name == "Ground":
			continue
		var tag := "backdrop:" if backdrop_root != null and backdrop_root.is_ancestor_of(mi) else ""
		boxes.append([mi.global_transform * mi.get_aabb(), "%s%s@%s" % [tag, mi.get_parent().name, str(mi.get_parent().get("position"))]])
	var out: Array = []
	var x := PLAZA_MIN.x + 0.5
	while x <= PLAZA_MAX.x - 0.5:
		var z := PLAZA_MIN.y + 0.5
		while z <= ROAD_END_Z - 0.5:
			if sample_walkable_height(Vector2(x, z)) > -900.0:
				var hero := Vector3(x, 0.0, z)
				var pose: Dictionary = pose_fn.call(hero)
				var from: Vector3 = pose["pos"]
				var to := hero + Vector3(0.0, 0.9, 0.0)
				for b: Array in boxes:
					var aabb: AABB = b[0]
					if aabb.has_point(to) or aabb.has_point(hero + Vector3(0.0, 0.2, 0.0)):
						continue
					if aabb.intersects_segment(from, to):
						out.append([hero, b[1]])
						break
			z += step
		x += step
	return out


func _front_limit(lm_id: String) -> float:
	match lm_id:
		"inn": return -3.6
		"shuyuan": return -3.2
		"wuguan": return -3.9 # 门楼台阶可以站上去，朱门门板在 z = -4.44
		"notice_board": return -1.2
		"well": return 0.86 + 0.6
		"paifang": return -5.0
	return 0.0
