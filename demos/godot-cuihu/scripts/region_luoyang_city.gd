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
signal enter_interior_requested(target_region_id: String, target_spawn_id: String)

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
	"wuguan": "中州武馆门前：「院内木桩与教头正候少侠试手。」（按 [1] 推门入内，或走近门扉按 [E] 进门）",
	"shuyuan": "洛邑书院门前：「书香满堂，学正正在讲席候教。」（按 [1] 推门入内，或走近门扉按 [E] 进门）",
	"inn": "洛水客栈门前：「客官里边请，大堂备有热茶暖榻！」（按 [1] 推门入内，或走近门扉按 [E] 进门）",
}

const INTERIOR_TARGETS := {
	"wuguan": {"region": "C01_ly_wuguan_yard", "spawn": "from_city", "btn": "[1] 推门入内 · 中州武馆演武院"},
	"inn": {"region": "C01_ly_inn_hall", "spawn": "from_city", "btn": "[1] 推门入内 · 洛水客栈大堂"},
	"shuyuan": {"region": "C01_ly_shuyuan_hall", "spawn": "from_city", "btn": "[1] 推门入内 · 洛邑书院讲堂"},
}

## 门禁对焦点带的要求：城里街景纵深大，侠客前后都要留出能看清整排店面的距离（数值在 world_regions.json 的 camera_dof）
const DOF_MIN_FAR_MARGIN := 10.0
const DOF_MIN_NEAR_MARGIN := 6.0
const DOF_MAX_AMOUNT := 0.15

var player: PlayerController
var landmark_nodes: Dictionary = {}
var west_district: RegionLuoyangWest
var lantern_lights: Array[OmniLight3D] = []
var collision_body: StaticBody3D
var north_street: RegionLuoyangNorth
var silhouette: OcclusionSilhouette
var east_market: RegionLuoyangEast
var town_ambient: TownAmbient
var region_world_mats: Array[ShaderMaterial] = []
var region_veg_mats: Array[ShaderMaterial] = []
var _local_lattice_mats: Array[StandardMaterial3D] = []
var _local_lantern_mats: Array[StandardMaterial3D] = []
var _local_plaque_mats: Array[StandardMaterial3D] = []
var _far_hill_mat: ShaderMaterial = null
var _mid_hill_mat: ShaderMaterial = null
var _city_elapsed: float = 0.0
var _forced_dusk_override: int = -1 # -1 = 跟随 AtmosphereSystem, 0 = 昼, 1 = 夜
var _current_dusk_f: float = 0.0
var _current_is_night: bool = false
var _bound_atmo: AtmosphereSystem = null

var dialog_layer: CanvasLayer
var dialog_panel: PanelContainer
var dialog_lbl: Label
var dialog_enter_btn: Button

const OCCLUSION_NORTH_Z := -8.0
const OCCLUSION_SAMPLE_HEIGHTS := [0.4, 0.9, 1.4]
const OCCLUDER_PLAZA_IDS := ["inn", "shuyuan", "paifang", "wuguan"]
const OCCLUDER_NORTH_IDS := ["cloth_shop", "escort_bureau", "liushanmen", "apothecary", "blacksmith"]

var current_point: String = ""
var last_triggered: String = ""
var _occlusion_cache: Array = []
var _occluded_ids: Dictionary = {}
var _occluder_fader: OccluderFader


## 洛阳城的可走高度：广场、南大街、北街、东市与西坊（西大街/偏巷）都是 y = 0 的石板地，范围外返回 -999 让侠客停住
static func sample_walkable_height(p: Vector2, _is_upper: bool = false) -> float:
	var in_plaza := p.x >= PLAZA_MIN.x and p.x <= PLAZA_MAX.x and p.y >= PLAZA_MIN.y and p.y <= PLAZA_MAX.y
	var on_road := absf(p.x) <= ROAD_HALF_W and p.y >= PLAZA_MAX.y and p.y <= ROAD_END_Z
	if in_plaza or on_road:
		return 0.0
	if p.x < PLAZA_MIN.x:
		return RegionLuoyangWest.sample_walkable_height(p)
	var east_h := RegionLuoyangEast.sample_walkable_height_east(p)
	if east_h > -900.0:
		return east_h
	return RegionLuoyangNorth.sample_walkable_height_north(p)


func build(p_player: PlayerController) -> Dictionary:
	name = "Region_C01_LuoyangCity"
	player = p_player
	_build_landmarks()
	north_street = RegionLuoyangNorth.new()
	add_child(north_street)
	north_street.build(collision_body)
	_build_props()
	east_market = RegionLuoyangEast.new()
	add_child(east_market)
	east_market.build(collision_body)
	lantern_lights.append_array(east_market.get_all_lanterns())
	town_ambient = TownAmbient.new()
	add_child(town_ambient)
	town_ambient.setup(player)
	_build_backdrop()
	_build_bounds()
	_build_lanterns()
	_build_west_district()
	_build_dialog()
	_dim_luoyang_willows()
	_collect_city_emissive_mats()
	_collect_materials()
	_sync_market_audio(false)
	_sync_dusk_from_atmosphere(true)
	# 侠客被房子挡住时显示剪影；节点挂在本区域下，离开洛阳时跟着释放并摘掉 next_pass
	if player != null:
		silhouette = OcclusionSilhouette.attach(player.sprite_mesh, player.sprite_mat, Color(0.52, 0.70, 0.72, 0.42), self)
	return {
		"world_materials": region_world_mats,
		"veg_materials": region_veg_mats,
		"collision_body": collision_body,
		"env_override": LUOYANG_ENV_OVERRIDE,
	}


func _build_west_district() -> void:
	west_district = RegionLuoyangWest.new()
	add_child(west_district)
	west_district.build(collision_body)


func _exit_tree() -> void:
	_set_market_audio_level(0.0, false)
	restore_all_occluders()
	if _bound_atmo != null and is_instance_valid(_bound_atmo):
		if _bound_atmo.state_changed.is_connected(_on_atmo_state_changed):
			_bound_atmo.state_changed.disconnect(_on_atmo_state_changed)
	_bound_atmo = null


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
			elif GlbLoader.get_vegetation_materials().has(sm) or sm == _local_willow_mat:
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
		["willow_left.glb", Vector3(-17.2, 0.0, -5.6), 0.0, -1.0],
		["willow_right.glb", Vector3(17.8, 0.0, -4.8), 0.0, -1.0],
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


## 补景：广场以外按 docs/LUOYANG_MAP.md 的街区摆多样式民居/商铺、角楼、城墙、城门与远山天际线。只做景，不加碰撞。
const CITY_MIN := Vector2(-52.0, -50.0)
const CITY_MAX := Vector2(52.0, 32.0)
const BACKDROP_SEED := 2026
## 不放民居的区域：广场和第一版地标（留出余量）、十字主街两侧各 4 m
const BACKDROP_KEEP_OUT := [
	Rect2(-18.0, -13.0, 36.0, 22.0),    # 广场 + 地标
	Rect2(-56.0, -5.0, 38.0, 10.0),     # 西大街
	Rect2(18.0, -5.0, 38.0, 10.0),      # 东大街
	Rect2(21.0, -15.0, 19.0, 12.0),     # 东市·清茗茶楼区（严避北街 x<=20.5）
	Rect2(20.0, 2.5, 29.5, 13.0),       # 东市·摊贩街区
	Rect2(17.0, 2.5, 33.5, 25.0),       # 东市南侧默认跟随镜头视野锥（清除 (26,19)/(35,19)/(44,19) 一带遮挡房屋）
	Rect2(-1.5, -54.0, 11.0, 41.0),     # 北街主轴
	Rect2(-13.5, -46.5, 34.0, 36.5),    # 任务 #18 北街专属区（清除占位民居，严禁 x > 20.5 侵入东市）
	Rect2(-16.5, 7.0, 33.0, 16.0),      # 广场南侧镜头视野锥（防止较宽的带檐廊/布棚铺面挡镜头）
	Rect2(-51.0, 2.5, 36.0, 20.0),      # 西大街南侧默认跟随镜头视野锥（#21 零遮挡前置铁律）
	Rect2(-9.0, 7.0, 18.0, 28.0),       # 南大街
	Rect2(-42.5, -32.0, 8.0, 27.0),     # 西坊偏巷
	Rect2(-47.5, -10.0, 30.0, 13.0),    # 西大街北侧建筑群（由正式西坊建筑接管，禁止补景重叠）
]

## 任务 #17：洛阳秋日天空、阳光角度、雾色与泛光调校（提高 glow_hdr_threshold，解决秋柳过曝偏白）
const LUOYANG_ENV_OVERRIDE := {
	"sky_top_color": Color(0.28, 0.42, 0.56),
	"sky_horizon_color": Color(0.82, 0.76, 0.66),
	"ground_horizon_color": Color(0.58, 0.55, 0.48),
	"sun_color": Color(1.00, 0.85, 0.62),
	"sun_energy": 1.42,
	"sun_rot_deg": Vector3(-31.0, -70.0, 0.0),
	"ambient_color": Color(0.46, 0.50, 0.53),
	"ambient_energy": 0.44,
	"fog_color": Color(0.69, 0.72, 0.73),
	"fog_density": 0.0052,
	"fog_aerial_perspective": 0.56,
	"glow_intensity": 0.34,
	"glow_bloom": 0.08,
	"glow_hdr_threshold": 1.32,
	"tonemap_exposure": 0.94,
	"camera_far": 180.0,
	# 任务 #21：秋夜深蓝天穹 + 清冷月光 + 暖暗夜雾（仅 is_dusk=true 时由 AtmosphereSystem 混入，白昼零变化）
	"night_sky_top_color": Color(0.06, 0.09, 0.21),
	"night_sky_horizon_color": Color(0.16, 0.16, 0.28),
	"night_ground_horizon_color": Color(0.09, 0.10, 0.16),
	"night_sun_color": Color(0.62, 0.74, 0.96),
	"night_sun_energy": 0.44,
	"night_ambient_color": Color(0.18, 0.24, 0.40),
	"night_ambient_energy": 0.36,
	"night_fog_color": Color(0.16, 0.16, 0.26),
	"night_fog_density": 0.0085,
	"night_glow_intensity": 0.56,
	"night_glow_bloom": 0.10,
}

const HOUSE_VARIANTS := [
	"ly_house_a.glb",
	"ly_house_b.glb",
	"ly_house_c.glb",
	"ly_house_d.glb",
	"ly_shop_a.glb",
	"ly_shop_b.glb",
]

const HOUSE_FOOTPRINTS := {
	"ly_house_a.glb": Vector2(6.16, 5.16),
	"ly_house_b.glb": Vector2(7.16, 6.16),
	"ly_house_c.glb": Vector2(6.10, 5.20),
	"ly_house_d.glb": Vector2(7.80, 6.25),
	"ly_shop_a.glb": Vector2(6.34, 5.61),
	"ly_shop_b.glb": Vector2(7.18, 5.86),
}

var backdrop_root: Node3D
var hills_root: Node3D
var backdrop_house_count: int = 0
var backdrop_variant_counts: Dictionary = {}
var backdrop_watchtower_count: int = 0
var backdrop_gate_detail_count: int = 0
var backdrop_hill_count: int = 0
var _local_willow_mat: ShaderMaterial = null


static func _house_rect(glb: String, pos: Vector2, yaw_deg: float) -> Rect2:
	var sz: Vector2 = HOUSE_FOOTPRINTS.get(glb, Vector2(7.2, 6.0))
	var rad := deg_to_rad(yaw_deg)
	var c := absf(cos(rad))
	var s := absf(sin(rad))
	var w := sz.x * c + sz.y * s
	var d := sz.x * s + sz.y * c
	return Rect2(pos.x - w * 0.5, pos.y - d * 0.5, w, d)


static func _rect_overlaps_any(cand: Rect2, placed: Array[Rect2], min_gap: float = 0.0) -> bool:
	var grown := cand.grow(min_gap * 0.5)
	for r: Rect2 in placed:
		if grown.intersects(r):
			return true
	return false


func _count_variant(glb: String) -> void:
	backdrop_variant_counts[glb] = int(backdrop_variant_counts.get(glb, 0)) + 1
	backdrop_house_count += 1


func _pick_district_building(p: Vector2, rng: RandomNumberGenerator) -> String:
	var r := rng.randf()
	# 近主街多放商铺与二层檐廊，深巷多放青砖硬山与平房，营造古都街坊层次
	var near_main := absf(p.y) < 15.0 or (p.y < -10.0 and absf(p.x - 4.0) < 16.0)
	if near_main:
		if r < 0.22:
			return "ly_shop_a.glb"
		elif r < 0.42:
			return "ly_shop_b.glb"
		elif r < 0.66:
			return "ly_house_d.glb"
		elif r < 0.84:
			return "ly_house_b.glb"
		return "ly_house_c.glb"
	else:
		if r < 0.26:
			return "ly_house_c.glb"
		elif r < 0.48:
			return "ly_house_a.glb"
		elif r < 0.68:
			return "ly_house_b.glb"
		elif r < 0.84:
			return "ly_house_d.glb"
		elif r < 0.92:
			return "ly_shop_a.glb"
		return "ly_shop_b.glb"


func _build_backdrop() -> void:
	backdrop_root = Node3D.new()
	backdrop_root.name = "Backdrop"
	add_child(backdrop_root)
	var rng := RandomNumberGenerator.new()
	rng.seed = BACKDROP_SEED

	var placed_house_rects: Array[Rect2] = []

	# 1. 城北东西两坊（西北 / 东北）与西南城墙内沿：按含屋檐实际包围盒（留 >= 0.35m 巷距）规整排布，
	#    混排全部 6 种民居/商铺（ly_house_a/b/c/d, ly_shop_a/b），确保零新增叠屋且总补景屋 >= 50
	var city_inner_rect := Rect2(-49.6, -48.6, 99.2, 78.8)
	var extra_keep_clear := [
		Rect2(-18.2, -13.2, 36.4, 22.4), # 中央广场 + 地标
		Rect2(-48.2, -3.6, 33.4, 7.6),   # 西大街
		Rect2(-39.8, -29.0, 6.0, 27.2),  # 偏巷与暗市
		Rect2(-13.8, -46.8, 34.4, 37.2), # 北街
		Rect2(20.0, -14.2, 27.8, 12.0),  # 东市茶楼
		Rect2(15.0, -3.0, 33.2, 15.2),   # 东大街与摊贩街
		Rect2(-51.0, 2.5, 36.0, 20.0),   # 西大街南侧镜头视野锥
		Rect2(17.0, 2.5, 33.5, 25.0),    # 东市南侧镜头视野锥
	]
	var _try_place_ward := func(eglb: String, epos: Vector2, eyaw: float) -> bool:
		if _in_keep_out(epos, 0.8):
			return false
		var erect := _house_rect(eglb, epos, eyaw)
		if not city_inner_rect.encloses(erect):
			return false
		for kr: Rect2 in extra_keep_clear:
			if erect.intersects(kr):
				return false
		if _rect_overlaps_any(erect, placed_house_rects, 0.35):
			return false
		GlbLoader.instantiate_glb(eglb, backdrop_root, Vector3(epos.x, 0.0, epos.y), Vector3(0.0, eyaw, 0.0))
		placed_house_rects.append(erect)
		_count_variant(eglb)
		return true

	# 先放少量高耸/带棚商铺（b/d/shop），再以紧凑民居（a/c）补满整坊，兼顾天际线层次与 6 种全覆盖
	var ward_slots: Array = []
	for wz in [-45.5, -39.2, -32.8, -26.4, -20.0, -15.6]:
		for wx in [-46.0, -39.0, -32.0, -25.0, -18.0]:
			ward_slots.append([Vector2(wx, wz), 0.0])
	for wz in [-45.5, -39.2, -32.8, -26.4, -20.0, -16.2]:
		for wx in [24.2, 31.2, 38.2, 45.2]:
			ward_slots.append([Vector2(wx, wz), 0.0])
	for wx in [-45.5, -38.5, -31.5, -24.5]:
		ward_slots.append([Vector2(wx, 26.4), 180.0])
	# 坊角点缀柳树/竹丛（避免和房屋抢占地）
	var ward_idx := 0
	for slot: Array in ward_slots:
		var spos: Vector2 = slot[0]
		var syaw := float(slot[1])
		var pref_order: Array[String]
		match ward_idx % 6:
			0: pref_order = ["ly_house_a.glb", "ly_house_c.glb"]
			1: pref_order = ["ly_house_c.glb", "ly_house_a.glb"]
			2: pref_order = ["ly_shop_a.glb", "ly_house_a.glb", "ly_house_c.glb"]
			3: pref_order = ["ly_house_b.glb", "ly_house_c.glb", "ly_house_a.glb"]
			4: pref_order = ["ly_shop_b.glb", "ly_house_a.glb", "ly_house_c.glb"]
			_: pref_order = ["ly_house_d.glb", "ly_house_c.glb", "ly_house_a.glb"]
		for cand_glb: String in pref_order:
			if _try_place_ward.call(cand_glb, spos, syaw):
				break
		ward_idx += 1

	# 2. 南大街两侧：丰富临街布棚铺面（侠客在广场时相机最远到 z ≈ 21，铺面落在 z ≥ 23.2，不挡镜头）
	var south_shops := [
		["ly_shop_b.glb", -8.4, 26.2, 128.0],
		["ly_shop_a.glb", 8.4, 26.2, -128.0],
		["ly_house_c.glb", -14.8, 25.0, 90.0],
		["ly_house_c.glb", 14.8, 25.0, -90.0],
		["ly_shop_a.glb", -14.4, 28.6, 180.0],
		["ly_house_d.glb", 14.4, 28.6, 180.0],
	]
	for ss: Array in south_shops:
		var sglb := str(ss[0])
		GlbLoader.instantiate_glb(sglb, backdrop_root, Vector3(float(ss[1]), 0.0, float(ss[2])), Vector3(0.0, float(ss[3]), 0.0))
		_count_variant(sglb)
	# 路边生活小景（低矮灌木 + 木桶木箱，不挡南门视线）
	for bz in [9.5, 14.5, 19.5, 24.5, 28.2]:
		for side in [-1.0, 1.0]:
			GlbLoader.instantiate_glb("shrub_kit.glb", backdrop_root, Vector3(side * 3.8, 0.0, bz), Vector3(0.0, rng.randf_range(0.0, 360.0), 0.0), Vector3.ONE * 0.78)
	for side_crate: Array in [[-4.8, 12.2, 18.0], [4.9, 15.8, -22.0], [-5.2, 20.8, 10.0], [5.0, 21.6, -12.0]]:
		GlbLoader.instantiate_glb("prop_crate.glb", backdrop_root, Vector3(float(side_crate[0]), 0.0, float(side_crate[1])), Vector3(0.0, float(side_crate[2]), 0.0))
	for side_bar: Array in [[-4.2, 12.6], [4.3, 16.4], [-4.4, 26.8], [4.4, 26.5]]:
		GlbLoader.instantiate_glb("prop_barrel.glb", backdrop_root, Vector3(float(side_bar[0]), 0.0, float(side_bar[1])), Vector3.ZERO)
	# 广场南沿外侧：矮灌木压住空地
	for bx in [-13.2, -9.2, -5.2, 5.2, 9.2, 13.2]:
		GlbLoader.instantiate_glb("shrub_kit.glb", backdrop_root, Vector3(bx, 0.0, 8.6), Vector3(0.0, rng.randf_range(0.0, 360.0), 0.0), Vector3.ONE * 0.72)

	# 3. 城墙一圈 + 强化版三座城门楼（定鼎门/北邙门/嵩阳门，北门与东门保持关闭）+ 四角角楼 & 北墙敌楼
	_place_wall_run(Vector2(CITY_MIN.x, CITY_MIN.y), Vector2(CITY_MAX.x, CITY_MIN.y), [4.0])
	_place_wall_run(Vector2(CITY_MIN.x, CITY_MAX.y), Vector2(CITY_MAX.x, CITY_MAX.y), [0.0])
	_place_wall_run(Vector2(CITY_MIN.x, CITY_MIN.y), Vector2(CITY_MIN.x, CITY_MAX.y), [])
	_place_wall_run(Vector2(CITY_MAX.x, CITY_MIN.y), Vector2(CITY_MAX.x, CITY_MAX.y), [0.0])
	_place_detailed_gate("SouthGate", Vector3(0.0, 0.0, CITY_MAX.y), 180.0, "ly_plaque_gate_south.glb")
	_place_detailed_gate("NorthGate", Vector3(4.0, 0.0, CITY_MIN.y), 0.0, "ly_plaque_gate_north.glb")
	_place_detailed_gate("EastGate", Vector3(CITY_MAX.x, 0.0, 0.0), -90.0, "ly_plaque_gate_east.glb")

	var towers := [
		["CornerTower_NW", Vector3(CITY_MIN.x, 0.0, CITY_MIN.y), 45.0, Vector3.ONE],
		["CornerTower_NE", Vector3(CITY_MAX.x, 0.0, CITY_MIN.y), -45.0, Vector3.ONE],
		["CornerTower_SW", Vector3(CITY_MIN.x, 0.0, CITY_MAX.y), 135.0, Vector3.ONE],
		["CornerTower_SE", Vector3(CITY_MAX.x, 0.0, CITY_MAX.y), -135.0, Vector3.ONE],
		["NorthBastion_W", Vector3(-24.0, 0.0, CITY_MIN.y), 0.0, Vector3(0.82, 0.88, 0.82)],
		["NorthBastion_E", Vector3(30.0, 0.0, CITY_MIN.y), 0.0, Vector3(0.82, 0.88, 0.82)],
	]
	for tw: Array in towers:
		GlbLoader.instantiate_glb("ly_watchtower.glb", backdrop_root, tw[1] as Vector3, Vector3(0.0, float(tw[2]), 0.0), tw[3] as Vector3, str(tw[0]))
		backdrop_watchtower_count += 1

	# 4. 城外植被：竹丛与柳树过渡城墙外缘
	for op: Vector2 in [
		Vector2(-60.0, -30.0), Vector2(-62.0, 10.0), Vector2(60.0, -28.0), Vector2(61.0, 18.0),
		Vector2(-30.0, -58.0), Vector2(30.0, -58.0), Vector2(-24.0, 40.0), Vector2(24.0, 40.0),
	]:
		_place_tree(op, rng)

	# 5. 城外远山天际线（嵩山/邙山层峦剪影，环绕四周彻底消除地平线空洞感）
	_build_distant_hills()


func _place_detailed_gate(gate_name: String, pos: Vector3, yaw_deg: float, plaque_glb: String) -> void:
	var res := GlbLoader.instantiate_glb("ly_city_gate_detail.glb", backdrop_root, pos, Vector3(0.0, yaw_deg, 0.0), Vector3.ONE, gate_name)
	var gate_node := res["node"] as Node3D
	if gate_node != null:
		GlbLoader.instantiate_glb(plaque_glb, gate_node, Vector3(0.0, 5.72, 2.08), Vector3.ZERO, Vector3.ONE, gate_name + "_Plaque")
	backdrop_gate_detail_count += 1


func _build_distant_hills() -> void:
	hills_root = Node3D.new()
	hills_root.name = "DistantHillsSkyline"
	backdrop_root.add_child(hills_root)
	var hill_shader := load("res://shaders/ly_distant_hills.gdshader") as Shader
	var far_mat := ShaderMaterial.new()
	far_mat.shader = hill_shader
	far_mat.set_shader_parameter("base_color", Color(0.47, 0.51, 0.51))
	far_mat.set_shader_parameter("ridge_color", Color(0.28, 0.37, 0.44))
	far_mat.set_shader_parameter("mist_color", LUOYANG_ENV_OVERRIDE["fog_color"])
	far_mat.set_shader_parameter("height_max", 21.0)
	far_mat.set_shader_parameter("mist_amount", 0.54)
	far_mat.set_shader_parameter("fog_band_height", 6.2)
	_far_hill_mat = far_mat

	var mid_mat := ShaderMaterial.new()
	mid_mat.shader = hill_shader
	mid_mat.set_shader_parameter("base_color", Color(0.45, 0.46, 0.42))
	mid_mat.set_shader_parameter("ridge_color", Color(0.32, 0.40, 0.43))
	mid_mat.set_shader_parameter("mist_color", LUOYANG_ENV_OVERRIDE["fog_color"])
	mid_mat.set_shader_parameter("height_max", 12.5)
	mid_mat.set_shader_parameter("mist_amount", 0.38)
	mid_mat.set_shader_parameter("fog_band_height", 4.6)
	_mid_hill_mat = mid_mat

	# 环城布置远近两层山脉（全部在城墙外圈 r ≈ 66..98 m，绝不侵入可走区）
	# 适度压低近层山体并将主峰错开城门中轴，让北邙门/定鼎门与四角角楼稳居天际线主角
	var placements := [
		# 北面主景：邙山层峦（中轴留山坳衬托北邙门飞檐）
		["ly_hills_range_b.glb", "Hills_North_Mid_W", Vector3(-38.0, 0.0, -70.0), 8.0, Vector3(1.10, 0.86, 1.0), false],
		["ly_hills_range_b.glb", "Hills_North_Mid_E", Vector3(40.0, 0.0, -72.0), -10.0, Vector3(1.08, 0.90, 1.0), false],
		["ly_hills_range_a.glb", "Hills_North_Far_C", Vector3(-4.0, 0.0, -92.0), 2.0, Vector3(1.26, 0.96, 1.0), true],
		["ly_hills_range_a.glb", "Hills_North_Far_W", Vector3(-68.0, 0.0, -76.0), 34.0, Vector3(1.18, 0.98, 1.0), true],
		["ly_hills_range_a.glb", "Hills_North_Far_E", Vector3(68.0, 0.0, -78.0), -34.0, Vector3(1.18, 1.00, 1.0), true],
		# 南面：嵩山远脊（错开定鼎门正中，低缓起伏衬托重檐城楼）
		["ly_hills_range_b.glb", "Hills_South_Mid_W", Vector3(-34.0, 0.0, 58.0), 172.0, Vector3(1.08, 0.84, 1.0), false],
		["ly_hills_range_b.glb", "Hills_South_Mid_E", Vector3(36.0, 0.0, 60.0), -170.0, Vector3(1.08, 0.88, 1.0), false],
		["ly_hills_range_a.glb", "Hills_South_Far_C", Vector3(4.0, 0.0, 76.0), 178.0, Vector3(1.24, 0.94, 1.0), true],
		# 东西两翼：缓坡丘陵合围
		["ly_hills_range_b.glb", "Hills_West_Mid", Vector3(-76.0, 0.0, -10.0), 90.0, Vector3(1.20, 0.88, 1.0), false],
		["ly_hills_range_a.glb", "Hills_West_Far", Vector3(-90.0, 0.0, -24.0), 78.0, Vector3(1.22, 0.98, 1.0), true],
		["ly_hills_range_b.glb", "Hills_East_Mid", Vector3(76.0, 0.0, -10.0), -90.0, Vector3(1.20, 0.90, 1.0), false],
		["ly_hills_range_a.glb", "Hills_East_Far", Vector3(90.0, 0.0, -22.0), -78.0, Vector3(1.22, 0.98, 1.0), true],
	]
	for pl: Array in placements:
		var res := GlbLoader.instantiate_glb(str(pl[0]), hills_root, pl[2] as Vector3, Vector3(0.0, float(pl[3]), 0.0), pl[4] as Vector3, str(pl[1]))
		var node := res["node"] as Node3D
		if node != null:
			var use_far := bool(pl[5])
			for child in node.find_children("*", "MeshInstance3D", true, false):
				var mi := child as MeshInstance3D
				mi.material_override = far_mat if use_far else mid_mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		backdrop_hill_count += 1


## 洛阳秋柳防过曝：复制一份局部 willow_leaves 材质并压低基础亮度，使秋日暖金温润不刺白，且完全不影响翠湖共用材质
func _dim_luoyang_willows() -> void:
	for n in find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in range(mi.mesh.get_surface_count()):
			var sm := mi.get_active_material(s) as ShaderMaterial
			if sm == null:
				continue
			if sm.resource_name.to_lower().contains("willow_leaves"):
				if _local_willow_mat == null:
					_local_willow_mat = sm.duplicate() as ShaderMaterial
					_local_willow_mat.resource_name = sm.resource_name + "_ly_dim"
					var base_c: Color = sm.get_shader_parameter("albedo_color")
					_local_willow_mat.set_shader_parameter("albedo_color", Color(base_c.r * 0.66, base_c.g * 0.60, base_c.b * 0.44, base_c.a))
				mi.set_surface_override_material(s, _local_willow_mat)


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


## 广场四周的隐形边界：东侧、南侧（留出官道口）、西侧（留出西大街口 z∈[-2.0, 3.0]），北侧由建筑 + 院墙围住
func _build_bounds() -> void:
	var h := 3.0
	# 西侧拆两段，留出西大街通道 z ∈ [-2.0, 3.0]
	_add_box_shape(Vector3(PLAZA_MIN.x - 0.3, h * 0.5, -5.8), Vector3(0.6, h, 7.6), "BoundWN")
	_add_box_shape(Vector3(PLAZA_MIN.x - 0.3, h * 0.5, 5.5), Vector3(0.6, h, 5.0), "BoundWS")
	# 广场东侧留出东大街路口 z∈[-2.6, 2.6]，南北两段仍封堵
	_add_box_shape(Vector3(PLAZA_MAX.x + 0.3, h * 0.5, -5.8), Vector3(0.6, h, 6.4), "BoundEN")
	_add_box_shape(Vector3(PLAZA_MAX.x + 0.3, h * 0.5, 4.8), Vector3(0.6, h, 4.4), "BoundES")
	var south_z := PLAZA_MAX.y + 0.3
	var west_len := PLAZA_MAX.x - ROAD_HALF_W
	_add_box_shape(Vector3(-(ROAD_HALF_W + west_len * 0.5), h * 0.5, south_z), Vector3(west_len, h, 0.6), "BoundSW")
	_add_box_shape(Vector3(ROAD_HALF_W + west_len * 0.5, h * 0.5, south_z), Vector3(west_len, h, 0.6), "BoundSE")
	_add_box_shape(Vector3(-ROAD_HALF_W - 0.3, h * 0.5, (PLAZA_MAX.y + ROAD_END_Z) * 0.5), Vector3(0.6, h, ROAD_END_Z - PLAZA_MAX.y), "RoadW")
	_add_box_shape(Vector3(ROAD_HALF_W + 0.3, h * 0.5, (PLAZA_MAX.y + ROAD_END_Z) * 0.5), Vector3(0.6, h, ROAD_END_Z - PLAZA_MAX.y), "RoadE")
	_add_box_shape(Vector3(0.0, h * 0.5, ROAD_END_Z - 0.3), Vector3(ROAD_HALF_W * 2.0, h, 0.6), "RoadEnd")
	# 北侧两侧缝隙封住，中央北街牌坊通道（x ∈ [2.6, 5.4]）开放通往北街
	_add_box_shape(Vector3(-6.7, h * 0.5, PLAZA_MIN.y + 2.2), Vector3(18.6, h, 0.6), "BoundNW")
	_add_box_shape(Vector3(10.7, h * 0.5, PLAZA_MIN.y + 2.2), Vector3(10.6, h, 0.6), "BoundNE")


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
	var dlg_vb := VBoxContainer.new()
	dlg_vb.add_theme_constant_override("separation", 10)
	dialog_panel.add_child(dlg_vb)
	dialog_lbl = Label.new()
	dialog_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialog_lbl.add_theme_font_size_override("font_size", 17)
	dialog_lbl.add_theme_color_override("font_color", Color(0.93, 0.90, 0.82))
	dlg_vb.add_child(dialog_lbl)
	dialog_enter_btn = Button.new()
	dialog_enter_btn.text = "[1] 推门入内"
	dialog_enter_btn.visible = false
	dialog_enter_btn.add_theme_font_size_override("font_size", 15)
	dialog_enter_btn.pressed.connect(_on_dialog_enter_interior_pressed)
	dlg_vb.add_child(dialog_enter_btn)
	dialog_panel.visible = false
	ui_root.add_child(dialog_panel)


func _on_dialog_enter_interior_pressed() -> void:
	if not INTERIOR_TARGETS.has(last_triggered):
		return
	var spec: Dictionary = INTERIOR_TARGETS[last_triggered]
	dialog_panel.visible = false
	enter_interior_requested.emit(str(spec["region"]), str(spec["spawn"]))


func _unhandled_input(event: InputEvent) -> void:
	if dialog_panel == null or not dialog_panel.visible or not INTERIOR_TARGETS.has(last_triggered):
		return
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var kev := event as InputEventKey
		var key := kev.physical_keycode if kev.physical_keycode != KEY_NONE else kev.keycode
		if key == KEY_1:
			_on_dialog_enter_interior_pressed()
			get_viewport().set_input_as_handled()


## 独立复制全城（广场 + 补景 + 西坊）所有非幽青的 lattice_emissive / lantern_emissive / plaque_* 材质，
## 统一使用 EMISSION_OP_MULTIPLY + 像素遮罩贴图：
## - 格窗保留清晰深木格栅（参照清茗茶楼效果，绝不糊成整块橙黄）
## - 红橘灯笼保留清晰竹骨纹理
## - 「恒通当」「洛水客栈」「洛邑书院」等匾额夜里仅字面微亮可读，底板保持深暗
func _collect_city_emissive_mats() -> void:
	var dup_map := {}
	for n in find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in range(mi.mesh.get_surface_count()):
			var raw_mat := mi.get_active_material(s)
			if raw_mat == null:
				continue
			var mn := raw_mat.resource_name.to_lower()
			if mn.contains("ghost_lantern") or mn.contains("plaque_dark"):
				continue
			if raw_mat is StandardMaterial3D:
				var sm := raw_mat as StandardMaterial3D
				if mn.contains("lattice_emissive"):
					if not dup_map.has(sm):
						var d := sm.duplicate() as StandardMaterial3D
						d.resource_name = sm.resource_name + "_ly_local"
						d.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
						d.emission_enabled = true
						d.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
						var lmask := RegionLuoyangWest.build_masked_emission_tex(d.albedo_texture, 0.50, Color(0.95, 0.56, 0.22))
						if lmask != null:
							d.emission_texture = lmask
						d.emission = Color.WHITE
						d.emission_energy_multiplier = 0.0
						dup_map[sm] = d
						_local_lattice_mats.append(d)
					mi.set_surface_override_material(s, dup_map[sm])
				elif mn.contains("lantern_emissive"):
					if not dup_map.has(sm):
						var d := sm.duplicate() as StandardMaterial3D
						d.resource_name = sm.resource_name + "_ly_local"
						d.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
						d.emission_enabled = true
						d.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
						var lnmask := RegionLuoyangWest.build_masked_emission_tex(d.albedo_texture, 0.36, Color(1.0, 0.38, 0.14))
						if lnmask != null:
							d.emission_texture = lnmask
						d.emission = Color.WHITE
						d.emission_energy_multiplier = 0.10
						dup_map[sm] = d
						_local_lantern_mats.append(d)
					mi.set_surface_override_material(s, dup_map[sm])
				elif mn.contains("plaque_") and sm.albedo_texture != null:
					if not dup_map.has(sm):
						var d := sm.duplicate() as StandardMaterial3D
						d.resource_name = sm.resource_name + "_ly_local"
						d.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
						d.emission_enabled = true
						d.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
						var pmask := RegionLuoyangWest.build_plaque_text_emission_tex(sm.albedo_texture)
						if pmask != null:
							d.emission_texture = pmask
						d.emission = Color.WHITE
						d.emission_energy_multiplier = 0.0
						dup_map[sm] = d
						_local_plaque_mats.append(d)
					mi.set_surface_override_material(s, dup_map[sm])
			elif raw_mat is ShaderMaterial and mn.contains("plaque_") and not mn.contains("plaque_banner"):
				if not dup_map.has(raw_mat):
					var ptex_v: Variant = (raw_mat as ShaderMaterial).get_shader_parameter("albedo_tex")
					if ptex_v is Texture2D:
						var ptex := ptex_v as Texture2D
						var pm := StandardMaterial3D.new()
						pm.resource_name = raw_mat.resource_name + "_ly_local"
						pm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
						pm.albedo_texture = ptex
						pm.roughness = 0.72
						pm.emission_enabled = true
						pm.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
						pm.emission_texture = RegionLuoyangWest.build_plaque_text_emission_tex(ptex)
						pm.emission = Color.WHITE
						pm.emission_energy_multiplier = 0.0
						dup_map[raw_mat] = pm
						_local_plaque_mats.append(pm)
				if dup_map.has(raw_mat):
					mi.set_surface_override_material(s, dup_map[raw_mat])


func _get_atmosphere() -> AtmosphereSystem:
	if _bound_atmo != null and is_instance_valid(_bound_atmo):
		return _bound_atmo
	var p := get_parent()
	if p != null and "atmosphere_system" in p:
		var a = p.get("atmosphere_system")
		if a is AtmosphereSystem:
			_bound_atmo = a
			if not _bound_atmo.state_changed.is_connected(_on_atmo_state_changed):
				_bound_atmo.state_changed.connect(_on_atmo_state_changed)
	return _bound_atmo


func _on_atmo_state_changed(_season: int, _weather: int, _dusk: bool) -> void:
	_forced_dusk_override = -1


func set_dusk_visuals(dusk: bool, immediate: bool = true) -> void:
	_forced_dusk_override = 1 if dusk else 0
	var atmo := _get_atmosphere()
	if atmo != null and immediate:
		atmo.set_dusk(dusk, true)
	_apply_city_dusk(1.0 if dusk else 0.0, dusk)


func _sync_dusk_from_atmosphere(immediate: bool = false) -> void:
	var dusk_f := 0.0
	var is_night := false
	if _forced_dusk_override >= 0:
		is_night = _forced_dusk_override == 1
		dusk_f = 1.0 if is_night else 0.0
	else:
		var atmo := _get_atmosphere()
		if atmo != null:
			is_night = atmo.is_dusk
			dusk_f = 1.0 if (immediate and is_night) else atmo._dusk_f
	_apply_city_dusk(dusk_f, is_night)


func _apply_city_dusk(dusk_f: float, is_night: bool) -> void:
	_current_dusk_f = clampf(dusk_f, 0.0, 1.0)
	_current_is_night = is_night
	# 1. 广场灯笼点光（白昼维持 0.6，夜间升至 4.6 + 微摇曳）
	var plaza_base := lerpf(0.6, 4.4, _current_dusk_f)
	for i in range(lantern_lights.size()):
		var l := lantern_lights[i]
		if l != null:
			var flick := (sin(_city_elapsed * 3.8 + float(i) * 1.9) * 0.24 + cos(_city_elapsed * 6.1 + float(i) * 1.1) * 0.10) * _current_dusk_f
			l.light_energy = maxf(0.0, plaza_base + flick)
			l.omni_range = lerpf(3.2, 7.6, _current_dusk_f)
	# 2. 全城格栅窗暖黄自发光 & 红橘灯笼自发光 & 匾额字面微亮（均走 EMISSION_OP_MULTIPLY 保留清晰木格栅/竹骨/深暗匾底！）
	var lat_e := lerpf(0.0, 0.82, _current_dusk_f)
	for lm in _local_lattice_mats:
		if lm != null:
			lm.emission_energy_multiplier = lat_e
	var lan_e := lerpf(0.10, 0.85, _current_dusk_f)
	for lm in _local_lantern_mats:
		if lm != null:
			lm.emission_energy_multiplier = lan_e
	# 白天匾额都在檐下阴影里，留一点字面微亮才看得清
	var plq_e := lerpf(0.35, 0.92, _current_dusk_f)
	for pm in _local_plaque_mats:
		if pm != null:
			pm.emission_energy_multiplier = plq_e
	# 2b. 远山天际线随昼夜切入墨蓝夜山剪影，消除夜景山体发白
	if _far_hill_mat != null:
		_far_hill_mat.set_shader_parameter("base_color", Color(0.47, 0.51, 0.51).lerp(Color(0.09, 0.12, 0.22), _current_dusk_f))
		_far_hill_mat.set_shader_parameter("ridge_color", Color(0.28, 0.37, 0.44).lerp(Color(0.06, 0.09, 0.19), _current_dusk_f))
		_far_hill_mat.set_shader_parameter("mist_color", (LUOYANG_ENV_OVERRIDE["fog_color"] as Color).lerp(LUOYANG_ENV_OVERRIDE["night_fog_color"] as Color, _current_dusk_f))
	if _mid_hill_mat != null:
		_mid_hill_mat.set_shader_parameter("base_color", Color(0.45, 0.46, 0.42).lerp(Color(0.08, 0.10, 0.18), _current_dusk_f))
		_mid_hill_mat.set_shader_parameter("ridge_color", Color(0.32, 0.40, 0.43).lerp(Color(0.05, 0.08, 0.16), _current_dusk_f))
		_mid_hill_mat.set_shader_parameter("mist_color", (LUOYANG_ENV_OVERRIDE["fog_color"] as Color).lerp(LUOYANG_ENV_OVERRIDE["night_fog_color"] as Color, _current_dusk_f))
	# 3. 西坊灯火、暗市门扉双态与接引人
	if west_district != null:
		west_district.apply_dusk_state(_current_dusk_f, is_night, _city_elapsed)


# ================================================================ 交互（由 DialogueQuestManager 经 WorldRouter 调用）
func _sync_market_audio(immediate: bool) -> void:
	if player == null:
		return
	_set_market_audio_level(RegionLuoyangEast.compute_market_audio_level(player.position), immediate)


func _set_market_audio_level(level: float, immediate: bool) -> void:
	var p := get_parent()
	if p == null:
		return
	var am := p.get_node_or_null("AudioManager") as AudioManager
	if am != null:
		am.set_city_market_level(level, immediate)


func _process(delta: float) -> void:
	_city_elapsed += delta
	_sync_dusk_from_atmosphere(false)
	if player == null:
		return
	_sync_market_audio(false)
	var vp := get_viewport()
	var cam := vp.get_camera_3d() if vp != null else null
	# 进战斗时本区域隐藏，当前镜头是战斗镜头，不能拿来判定遮挡；状态原样留到回来
	if cam != null and is_visible_in_tree():
		sync_camera_occlusion(cam.global_position, player.position, false)
		if _occluder_fader != null:
			_occluder_fader.advance(delta)
	current_point = find_interaction_at(player.position)
	# 走开（离开触发对白的那个点）就收起对白
	if dialog_panel != null and dialog_panel.visible and current_point != last_triggered:
		dialog_panel.visible = false


# ================================================================ 北街 + 西坊统一镜头视线遮挡让位（OccluderFader）
func _ensure_occlusion_cache() -> void:
	if not _occlusion_cache.is_empty():
		return
	_occluder_fader = OccluderFader.new()
	_occluder_fader.name = "OccluderFader"
	add_child(_occluder_fader)
	visibility_changed.connect(_occluder_fader.sync_shadow_visibility)
	var targets: Array = []
	for pid: String in OCCLUDER_PLAZA_IDS:
		var pn := landmark_nodes.get(pid) as Node3D
		if pn != null:
			targets.append([pid, pn, false])
	if north_street != null:
		for nid: String in OCCLUDER_NORTH_IDS:
			var nn := north_street.landmark_nodes.get(nid) as Node3D
			if nn != null:
				targets.append([nid, nn, false])
	if west_district != null:
		var wnodes := west_district.get_occluder_nodes()
		for wk in wnodes.keys():
			var wn := wnodes[wk] as Node3D
			if wn != null:
				targets.append([str(wk), wn, true])
	for triple: Array in targets:
		var oid := str(triple[0])
		var root_node := triple[1] as Node3D
		var is_west := bool(triple[2])
		var meshes: Array = []
		var merged := AABB()
		var has_aabb := false
		for n in root_node.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			if mi.mesh == null:
				continue
			var faces := mi.mesh.get_faces()
			if faces.is_empty():
				continue
			var xf := mi.global_transform
			var w_aabb := xf * mi.get_aabb()
			var w_faces := PackedVector3Array()
			w_faces.resize(faces.size())
			for i in range(faces.size()):
				w_faces[i] = xf * faces[i]
			meshes.append({"aabb": w_aabb, "faces": w_faces})
			merged = w_aabb if not has_aabb else merged.merge(w_aabb)
			has_aabb = true
		if has_aabb:
			_occluder_fader.register(oid, root_node)
			_occlusion_cache.append({"id": oid, "node": root_node, "aabb": merged, "meshes": meshes, "is_west": is_west})


static func _ray_hits_entry(orig: Vector3, dir: Vector3, max_t: float, entry: Dictionary) -> bool:
	var seg_end := orig + dir * max_t
	var e_aabb: AABB = entry["aabb"]
	if not e_aabb.has_point(orig) and not e_aabb.intersects_segment(orig, seg_end):
		return false
	for m: Dictionary in entry["meshes"]:
		var m_aabb: AABB = m["aabb"]
		if not m_aabb.has_point(orig) and not m_aabb.intersects_segment(orig, seg_end):
			continue
		var faces: PackedVector3Array = m["faces"]
		var i := 0
		var n := faces.size()
		while i + 2 < n:
			var hit = Geometry3D.ray_intersects_triangle(orig, dir, faces[i], faces[i + 1], faces[i + 2])
			if hit != null:
				var t := (hit as Vector3).distance_to(orig)
				if t > 0.001 and t < max_t - 0.001:
					return true
			i += 3
	return false


## 立刻恢复所有被让位隐藏的建筑（离城、门禁用；统一走 OccluderFader）
func restore_all_occluders() -> void:
	_occluded_ids.clear()
	if _occluder_fader != null:
		_occluder_fader.restore_all()


## 北街 + 西坊统一镜头遮挡自动让位（全部走 OccluderFader 淡出/淡入与影子替身，绝不直接改 visible）：
## - 侠客在西坊（x < -14.8）时筛选西坊条目（拱门、院墙、铺面、古树）；
## - 侠客在北街（x >= -14.8 且 z < -8.0）时筛选广场北排地标与北街铺面；
## - 回广场后自动恢复全部建筑。
func sync_camera_occlusion(cam_pos: Vector3, hero_pos: Vector3, immediate: bool = true) -> Array[String]:
	var hidden: Array[String] = []
	var in_west := hero_pos.x < -14.8
	var in_north := (not in_west) and hero_pos.z < OCCLUSION_NORTH_Z
	if not in_west and not in_north:
		_occluded_ids.clear()
		if _occluder_fader != null:
			_occluder_fader.set_blocked({}, immediate)
		return hidden
	if not is_inside_tree():
		return hidden
	_ensure_occlusion_cache()
	var next_occluded := {}
	for entry: Dictionary in _occlusion_cache:
		if bool(entry["is_west"]) != in_west:
			continue
		var oid := str(entry["id"])
		var node := entry["node"] as Node3D
		if not is_instance_valid(node):
			continue
		var blocks := false
		for h in OCCLUSION_SAMPLE_HEIGHTS:
			var tgt := hero_pos + Vector3(0.0, float(h), 0.0)
			var dvec := tgt - cam_pos
			var max_t := dvec.length()
			if max_t < 0.05:
				continue
			if _ray_hits_entry(cam_pos, dvec / max_t, max_t, entry):
				blocks = true
				break
		if not blocks and oid == "paifang":
			var p_aabb: AABB = entry["aabb"]
			var p_z := (p_aabb.position.z + p_aabb.end.z) * 0.5
			if cam_pos.z > p_z - 0.5 and hero_pos.z < p_z:
				var tz := (p_z - cam_pos.z) / (hero_pos.z - cam_pos.z)
				var cross_x := lerpf(cam_pos.x, hero_pos.x, tz)
				if cross_x >= p_aabb.position.x - 1.2 and cross_x <= p_aabb.end.x + 1.2:
					blocks = true
		# 已让位的建筑：侠客走到它北侧后，视线完全离开它的包围盒才算不挡，免得从屋顶和檐角的缝隙里反复闪出来
		if not blocks and not immediate and _occluded_ids.has(oid):
			var e_aabb: AABB = entry["aabb"]
			blocks = hero_pos.z < e_aabb.position.z and e_aabb.intersects_segment(cam_pos, hero_pos + Vector3(0.0, 0.9, 0.0)) != null
		if blocks:
			next_occluded[oid] = node
			hidden.append(oid)
	_occluded_ids = next_occluded
	_occluder_fader.set_blocked(next_occluded, immediate)
	return hidden


## 返回当前可参与遮挡让位的地标节点字典 {id: Node3D}（北街 + 西坊并集），供门禁验证可见性恢复
func get_occluder_nodes() -> Dictionary:
	_ensure_occlusion_cache()
	var out := {}
	for entry: Dictionary in _occlusion_cache:
		out[str(entry["id"])] = entry["node"]
	return out


func find_interaction_at(p: Vector3) -> String:
	var best := ""
	var best_d := INF
	for it: Dictionary in INTERACTIONS:
		var ip: Vector3 = it["pos"]
		var d := Vector2(p.x - ip.x, p.z - ip.z).length()
		if d <= float(it["radius"]) and d < best_d:
			best_d = d
			best = str(it["id"])
	for it: Dictionary in RegionLuoyangEast.EAST_INTERACTIONS:
		var ip: Vector3 = it["pos"]
		var d := Vector2(p.x - ip.x, p.z - ip.z).length()
		if d <= float(it["radius"]) and d < best_d:
			best_d = d
			best = str(it["id"])
	if best != "":
		return best
	var n_id := RegionLuoyangNorth.find_interaction_at(p)
	if n_id != "":
		return n_id
	if west_district != null:
		return west_district.find_interaction_at(p)
	return ""


func interaction_def(point_id: String) -> Dictionary:
	for it: Dictionary in INTERACTIONS:
		if str(it["id"]) == point_id:
			return it
	for it: Dictionary in RegionLuoyangEast.EAST_INTERACTIONS:
		if str(it["id"]) == point_id:
			return it
	var n_def := RegionLuoyangNorth.interaction_def(point_id)
	if not n_def.is_empty():
		return n_def
	if west_district != null:
		return west_district.interaction_def(point_id)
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
		if dialog_enter_btn != null:
			dialog_enter_btn.visible = false
		_show_dialog("\n".join(NOTICE_LINES))
	elif west_district != null and not west_district.interaction_def(point_id).is_empty():
		if dialog_enter_btn != null:
			dialog_enter_btn.visible = false
		_show_dialog(west_district.get_interaction_text(point_id))
	else:
		if dialog_enter_btn != null:
			if INTERIOR_TARGETS.has(point_id):
				dialog_enter_btn.text = str((INTERIOR_TARGETS[point_id] as Dictionary)["btn"])
				dialog_enter_btn.visible = true
			else:
				dialog_enter_btn.visible = false
		var txt := str(INTERACT_TEXT.get(point_id, ""))
		if txt == "":
			txt = str(RegionLuoyangEast.EAST_INTERACT_TEXT.get(point_id, ""))
		if txt == "":
			txt = RegionLuoyangNorth.interaction_text(point_id)
		_show_dialog(txt)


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
