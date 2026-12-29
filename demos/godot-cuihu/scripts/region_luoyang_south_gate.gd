class_name RegionLuoyangSouthGate
extends LuoyangBlock

## 定鼎门外（区域 C01_ly_south_gate，看板 #62）：从黑风官道过来，过护城河石桥，走进城门洞就到洛阳南大街。
## 坐标和 assets_build/60_luoyang_layout/layout_data.py 的 SOUTH 一致：原点在城门前，门洞在北，官道在南。
## 桥面和城门前的石板地 0.32，河南岸的土路 0，水面 -0.75。

signal interaction_triggered(point_id: String)

const SOUTH_GLB := "lysg_south_gate.glb"
const NORTH := 0.32
const WATER_Y := -0.75
const GATE_Z := -6.0
const WALL_Z := -6.6
const BANK_N := 2.6 # 北岸石沿
const BANK_S := 8.4 # 南岸石沿
const BRIDGE_X := 2.6
const RAMP := Vector2(9.3, 8.5) # 桥南头的踏步：低的一头、高的一头
const X_END := 36.0
const WALK_N := Rect2(-17.0, -4.9, 35.0, 6.9)
const WALK_S := Rect2(-16.5, 9.0, 36.5, 8.6)
const PASSAGE_X := 1.7 # 门洞里能走的半宽

## 土路：官道从南边来，过桥；两条小岔路沿着河岸往东西去；北岸从石板地通到茶棚和车马歇脚的空地
const PATHS := [
	[Vector3(5.6, 36.0, 1.5), Vector3(4.6, 26.0, 1.5), Vector3(3.6, 19.0, 1.45), Vector3(2.2, 14.6, 1.5), Vector3(0.3, 11.2, 1.7), Vector3(0.0, 8.4, 2.0)],
	[Vector3(2.0, 14.0, 0.9), Vector3(-5.0, 13.4, 0.7), Vector3(-12.0, 13.9, 0.75), Vector3(-22.0, 13.2, 0.6), Vector3(-36.0, 14.2, 0.6)],
	[Vector3(2.4, 14.8, 0.9), Vector3(9.0, 14.3, 0.7), Vector3(15.0, 14.7, 0.8), Vector3(24.0, 14.9, 0.8), Vector3(36.0, 14.4, 0.8)],
	[Vector3(-8.0, -0.6, 1.5), Vector3(-12.0, -1.4, 1.7), Vector3(-16.0, -1.0, 1.0), Vector3(-26.0, -0.6, 0.6)],
	[Vector3(8.0, -0.6, 1.5), Vector3(12.4, -1.6, 1.8), Vector3(16.6, -1.0, 1.1), Vector3(26.0, -0.6, 0.6)],
]
const TREES := [
	["fol_willow_weeping", -20.4, 0.6], ["fol_willow_weeping", 21.2, 0.4], ["fol_willow_weeping", -28.6, 0.2], ["fol_willow_weeping", 29.4, 0.0],
	["fol_maple_full", -20.6, -4.4], ["fol_maple_lean", 20.8, -4.3], ["fol_maple_full", 28.0, -4.4], ["fol_maple_sapling", -27.0, -4.3],
	["fol_willow_weeping", -19.6, 11.4], ["fol_willow_weeping", 23.4, 11.2], ["fol_maple_full", -20.4, 18.6], ["fol_maple_full", 22.6, 19.0], ["fol_willow_weeping", -27.6, 12.6], ["fol_maple_lean", 30.0, 13.0],
	["fol_maple_sapling", -9.0, 19.4], ["fol_maple_lean", 12.4, 20.2], ["fol_maple_full", -15.0, 22.6], ["fol_maple_full", 17.6, 24.0],
]
const LAMPS := [Vector3(-5.6, NORTH, 1.7), Vector3(5.6, NORTH, 1.7), Vector3(-5.6, NORTH, -4.9), Vector3(5.6, NORTH, -4.9)]
const SHED := Vector3(-12.2, NORTH, -3.9)
const STELE := Vector3(6.2, 0.0, 12.2)
## 城墙后头露出来的屋顶：零件、GLB、位置、朝向。只看得见墙头以上，整栋垫高，好让一层层屋顶把天边遮住
const ROOFS := [
	["LYS_HouseA", GLB, Vector3(-12.6, 2.6, -17.0)], ["LYN_Cloth", "lyn_street.glb", Vector3(-21.6, 0.9, -17.6)], ["LYS_HouseB", GLB, Vector3(-30.6, 2.8, -17.0)],
	["LYS_HouseB", GLB, Vector3(12.8, 2.6, -17.2)], ["LYN_Apothecary", "lyn_street.glb", Vector3(21.8, 2.4, -17.6)], ["LYS_HouseA", GLB, Vector3(30.8, 2.8, -17.0)],
	["LYN_Escort", "lyn_street.glb", Vector3(-17.0, 3.0, -30.0)], ["LYE_Teahouse", "lye_market.glb", Vector3(-32.0, 1.0, -31.0)], ["LYN_Smith", "lyn_street.glb", Vector3(-6.0, 4.0, -30.0)],
	["LYE_Teahouse", "lye_market.glb", Vector3(18.0, 0.8, -31.0)], ["LYN_Yamen", "lyn_street.glb", Vector3(33.0, 2.2, -31.0)], ["LYN_Smith", "lyn_street.glb", Vector3(6.4, 4.0, -30.0)],
]
const ROOF_TREES := [["fol_maple_full", -8.6, 3.6, -13.6], ["fol_maple_full", -26.4, 3.8, -15.0], ["fol_maple_full", 17.4, 3.8, -14.2], ["fol_maple_full", 26.6, 3.6, -14.8], ["fol_maple_full", -36.0, 3.8, -16.0], ["fol_maple_full", 36.6, 3.8, -16.0]]
## 远景（看板 #134）：城墙后头是城里的明堂和塔，再远是邙山。近处是垂下来的枝叶
const VISTA := [
	["far", "far_mang_hills", Vector3(-14.0, 0.5, -67.0), {"dist": 112.0, "tiles": 2.0, "haze": 0.62, "foot_haze": 0.9}],
	["far", "far_luoyang_city", Vector3(1.0, -10.0, -57.0), {"dist": 94.0, "tiles": 2.0, "haze": 0.42, "foot_haze": 0.85}],
	["front", "front_grass", Vector3(0.0, -2.15, 8.0), {"width": 1.32, "hang": false}],
]
const VISTA_AREA := Rect2(-16.5, 9.4, 36.5, 8.2) # 只在河南岸露出前景
## 站着的人：贴图、位置、朝向（0 朝镜头 1 左 2 右 3 背面）
const PEOPLE := [
	["npc_ly_guard", Vector3(-3.3, NORTH, -5.2), 0], ["npc_ly_guard", Vector3(3.3, NORTH, -5.2), 0],
	["npc_civ_02", Vector3(-12.5, NORTH, -4.35), 0], ["npc_ly_traveling_merchant", Vector3(-16.7, NORTH, -1.95), 2], ["npc_ly_elder_man", Vector3(-14.5, NORTH, -1.95), 1],
	["npc_civ_01", Vector3(12.8, NORTH, -2.3), 1], ["npc_ly_martial_wanderer", Vector3(11.4, NORTH, -2.3), 2],
]
const WALKERS := [
	{"id": "s_peddler", "sheet": "npc_civ_04_sheet.png", "normal": "npc_civ_04_normal.png", "speed": 1.2, "waypoints": [Vector3(-15.0, NORTH, 0.5), Vector3(16.4, NORTH, 0.5), Vector3(16.4, NORTH, 1.0), Vector3(-15.0, NORTH, 1.0)]},
	{"id": "s_scholar", "sheet": "npc_ly_scholar_walker_sheet.png", "normal": "npc_ly_scholar_walker_normal.png", "speed": 0.95, "waypoints": [Vector3(16.0, 0.0, 14.7), Vector3(-14.0, 0.0, 13.6), Vector3(-14.0, 0.0, 13.9), Vector3(16.0, 0.0, 15.0)]},
]
const OCCLUDERS := ["LYSGTree_*", "LYS_Lamp_*", "LYS_FlagPole*", "SceneSign_lys_flag_*"]
const POINTS := [
	{"id": "south_guard", "label": "守城兵丁", "verb": "打听城里", "pos": Vector3(3.3, NORTH, -4.3), "radius": 1.3},
	{"id": "south_tea", "label": "歇脚茶棚", "verb": "喝碗茶", "pos": Vector3(-12.5, NORTH, -3.2), "radius": 1.3},
	{"id": "south_cart", "label": "赶车的脚夫", "verb": "搭句话", "pos": Vector3(12.8, NORTH, -1.4), "radius": 1.3},
]

var ambient: TownAmbient
var points: LuoyangPoints


static func sample_walkable_height(p: Vector2, _is_upper_layer: bool = false) -> float:
	if absf(p.x) <= BRIDGE_X - 0.25 and p.y >= WALK_N.end.y - 0.2 and p.y <= WALK_S.position.y + 0.4:
		return NORTH if p.y <= RAMP.y else MountainKit.stairs_height(p.y, RAMP.x, 0.0, RAMP.y, NORTH)
	if absf(p.x) <= PASSAGE_X and p.y <= WALK_N.position.y and p.y >= GATE_Z - 2.6:
		return NORTH
	if WALK_N.has_point(p):
		return NORTH
	if WALK_S.has_point(p):
		return 0.0
	return -999.0


## 种花草的地方有多高；石板、水面、茶棚底下返回 NAN
static func plant_height(p: Vector2) -> float:
	if p.y > BANK_S + 0.3:
		if absf(p.x) < BRIDGE_X + 0.7 and p.y < RAMP.x + 0.4:
			return NAN
		if absf(p.x - STELE.x) < 0.9 and absf(p.y - STELE.z) < 0.6:
			return NAN
		return 0.0
	if p.y > BANK_N - 0.35 or p.y < WALL_Z + 0.2:
		return NAN
	if absf(p.x) < 8.9:
		return NAN
	if absf(p.x - SHED.x) < 3.3 and p.y < SHED.z + 2.1:
		return NAN
	return NORTH


## 离土路多近：路上不长草
static func _on_path(p: Vector2, margin: float) -> bool:
	for path: Array in PATHS:
		for i in range(path.size() - 1):
			var a: Vector3 = path[i]
			var b: Vector3 = path[i + 1]
			var q := Geometry2D.get_closest_point_to_segment(p, Vector2(a.x, a.y), Vector2(b.x, b.y))
			if p.distance_to(q) < maxf(a.z, b.z) + margin:
				return true
	return false


static func _bed_height(p: Vector2) -> float:
	return NAN if _on_path(p, 0.25) else plant_height(p)


func build() -> Dictionary:
	begin("Region_C01_LuoyangSouthGate", "RegionC01SouthGateCollisions", OCCLUDERS)
	tree_prefixes = ["LYSGTree"]
	_build_ground()
	_build_gate()
	_build_props()
	_build_plants()
	for i in range(PEOPLE.size()):
		add_idle_figure("SouthFolk_%d" % i, PEOPLE[i][0], PEOPLE[i][1], PEOPLE[i][2])
	ambient = TownAmbient.new()
	ambient.specs = WALKERS
	add_child(ambient)
	ambient.setup(player)
	_light_paper()
	add_child(FarVista.create(VISTA, VISTA_AREA))
	points = LuoyangPoints.new()
	points.table = POINTS
	add_child(points)
	points.triggered.connect(interaction_triggered.emit)
	return result()


func get_nearby_point(p: Vector3) -> Dictionary:
	return points.nearby(p)


func interact_point(point_id: String) -> bool:
	points.interact(point_id)
	return true


func _process(delta: float) -> void:
	super._process(delta)
	if points == null or player == null:
		return
	points.follow(player.position, dusk_now == 1, season_now())
	if points.is_busy():
		points.close()
	follow_leaves(ambient)


# ---------------------------------------------------------------- 地面、护城河、石桥

func _build_ground() -> void:
	var g := group("Ground")
	var kit := MountainKit.new(g, collision_root, 62)
	var road := street_mat("lys_road", 0.54)
	var side := street_mat("lys_road_side", 0.42)
	var stone := MountainKit.world_material("stone_block", 3, Color(0.86, 0.85, 0.80))
	var turf := CragFlora.mountain_ground(GroundBlend.make_material(PATHS, 5.0, 0.35, 1.0))
	region_world_mats.append(turf)
	# 城门前：正中石板路，两边青砖，再往外是草地和土路
	_slab(g, "GateRoad", -2.96, 2.96, -16.0, BANK_N, NORTH, road)
	for s: float in [-1.0, 1.0]:
		_slab(g, "GateSide", minf(s * 3.2, s * 8.6), maxf(s * 3.2, s * 8.6), WALL_Z - 0.6, BANK_N - 0.3, NORTH, side)
		kit.edging([Vector2(s * 3.08, GATE_Z + 0.2), Vector2(s * 3.08, BANK_N - 0.3)], NORTH)
		kit.edging([Vector2(s * 8.7, WALL_Z + 0.2), Vector2(s * 8.7, BANK_N - 0.3)], NORTH)
		_slab(g, "NorthBank", minf(s * 8.8, s * X_END), maxf(s * 8.8, s * X_END), WALL_Z - 0.6, BANK_N, NORTH - 0.01, turf, 1.0)
		_ledge(kit, minf(s * (BRIDGE_X + 0.3), s * X_END), maxf(s * (BRIDGE_X + 0.3), s * X_END), BANK_N, WATER_Y - 0.5, NORTH, BANK_N - 0.16)
		# 南岸只看得见石沿的顶面和压顶石
		_slab(g, "SouthKerb", minf(s * (BRIDGE_X + 0.2), s * X_END), maxf(s * (BRIDGE_X + 0.2), s * X_END), BANK_S - 0.1, BANK_S + 0.3, 0.04, stone, 1.6)
		kit.cope_line(Vector3(s * (BRIDGE_X + 0.5), 0.05, BANK_S + 0.1), Vector3(s * X_END, 0.05, BANK_S + 0.1))
		box_col(Vector3(s * (BRIDGE_X + 0.3 + X_END) * 0.5, 0.6, BANK_S + 0.2), Vector3(X_END - BRIDGE_X - 0.3, 1.6, 0.5))
	_slab(g, "SouthBank", -X_END, X_END, BANK_S + 0.2, 40.0, 0.0, turf, 1.6)
	# 石桥
	_slab(g, "BridgeDeck", -BRIDGE_X - 0.3, BRIDGE_X + 0.3, BANK_N - 0.2, RAMP.y, NORTH, road, 0.55)
	kit.stairs(-BRIDGE_X, BRIDGE_X, RAMP.x, 0.0, RAMP.y, NORTH)
	for s: float in [-1.0, 1.0]:
		kit.rail(Vector3(s * (BRIDGE_X + 0.12), NORTH, BANK_N + 0.5), Vector3(s * (BRIDGE_X + 0.12), NORTH, RAMP.y - 0.45))
		for z: float in [BANK_N + 0.1, RAMP.y - 0.1]:
			_part(g, "LYSG_BridgePost", Vector3(s * (BRIDGE_X + 0.12), NORTH, z), "LYSG_Post_%d_%d" % [int(s), int(z)], 0.0, Vector3.ONE, SOUTH_GLB)
			box_col(Vector3(s * (BRIDGE_X + 0.12), NORTH + 0.7, z), Vector3(0.6, 1.5, 0.6))
		_slab(g, "BridgePier", -BRIDGE_X - 0.1, BRIDGE_X + 0.1, 5.2 + s * 1.5 - 0.35, 5.2 + s * 1.5 + 0.35, NORTH - 0.5, stone, 1.6)
	kit.commit()
	var water := MeshInstance3D.new()
	water.name = "LYSG_Moat"
	var pm := PlaneMesh.new()
	pm.size = Vector2(X_END * 2.0, BANK_S - BANK_N + 0.4)
	water.mesh = pm
	var wm := ShaderMaterial.new()
	wm.shader = load("res://shaders/still_pool.gdshader") as Shader
	wm.set_shader_parameter("deep_color", Color(0.15, 0.26, 0.27))
	wm.set_shader_parameter("light_color", Color(0.29, 0.42, 0.40))
	water.material_override = wm
	water.layers = WaterSystem.LAYER_MAIN_ONLY
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.position = Vector3(0.0, WATER_Y, (BANK_N + BANK_S) * 0.5)
	g.add_child(water)
	# 走得到的边界
	box_col(Vector3(WALK_N.position.x - 0.2, 1.0, -1.6), Vector3(0.4, 2.4, 8.6))
	box_col(Vector3(WALK_N.end.x + 0.2, 1.0, -1.6), Vector3(0.4, 2.4, 8.6))
	box_col(Vector3(WALK_S.position.x - 0.2, 0.8, 13.4), Vector3(0.4, 2.0, 9.6))
	box_col(Vector3(WALK_S.end.x + 0.2, 0.8, 13.4), Vector3(0.4, 2.0, 9.6))
	box_col(Vector3(1.8, 0.8, WALK_S.end.y + 0.2), Vector3(38.0, 2.0, 0.4))


# ---------------------------------------------------------------- 城门、城墙

func _build_gate() -> void:
	var root := group("Gate")
	var wood := MountainKit.world_material("wood_plank", 4, Color(0.62, 0.42, 0.32))
	_part(root, "LYSG_Gate", Vector3(0.0, NORTH, GATE_Z), "", 0.0, Vector3.ONE, SOUTH_GLB)
	SceneSign.board(root, "lys_plaque_south", Vector3(0.0, NORTH + 4.98, GATE_Z + 0.16), Vector3.ZERO)
	for s: float in [-1.0, 1.0]:
		for i in range(4):
			_part(root, "LYSG_Wall", Vector3(s * (11.5 + 8.0 * i), NORTH, WALL_Z), "LYSGWall_%d" % int(s * (i + 1)), 0.0, Vector3.ONE, SOUTH_GLB)
		for x: float in [16.6, 31.0]:
			_part(root, "LYSG_Bastion", Vector3(s * x, NORTH, WALL_Z), "LYSGBastion_%d" % int(s * x), 0.0, Vector3.ONE, SOUTH_GLB)
			box_col(Vector3(s * x, 1.5, WALL_Z + 0.7), Vector3(3.9, 3.0, 1.6))
		box_col(Vector3(s * (PASSAGE_X + 0.45 + X_END) * 0.5, 1.5, GATE_Z - 0.2), Vector3(X_END - PASSAGE_X - 0.45, 3.0, 0.6))
		box_col(Vector3(s * (PASSAGE_X + 0.55), 1.5, GATE_Z - 1.6), Vector3(0.4, 3.0, 3.2))
		_part(root, "LYS_Lantern", Vector3(s * 3.3, NORTH + 3.1, GATE_Z + 0.32), "LYSG_Lantern_%d" % int(s))
		_slab(root, "LanternArm", s * 3.3 - 0.05, s * 3.3 + 0.05, GATE_Z - 0.1, GATE_Z + 0.42, NORTH + 3.80, wood, 0.09)
	box_col(Vector3(0.0, 1.5, GATE_Z - 2.9), Vector3(4.6, 3.0, 0.4))
	add_light(root, Vector3(0.0, 2.8, GATE_Z + 1.4), 9.0)
	add_light(root, Vector3(0.0, 2.4, GATE_Z - 2.6), 6.0)
	# 门洞里望进去的街景：两排房子、一棵树
	_part(root, "LYS_HouseA", Vector3(-6.4, NORTH, -17.0), "LYSG_HouseA")
	_part(root, "LYS_HouseB", Vector3(5.8, NORTH, -18.5), "LYSG_HouseB")
	for i in range(ROOFS.size()):
		_part(root, ROOFS[i][0], ROOFS[i][2], "LYSGRoof_%d" % i, 0.0, Vector3.ONE, ROOFS[i][1])
	for t: Array in ROOF_TREES:
		GlbLoader.instantiate_glb(str(t[0]) + ".glb", root, Vector3(t[1], t[2], t[3]), Vector3(0.0, float(t[1]) * 31.0, 0.0), Vector3.ONE, "LYSGRoofTree_%d" % int(t[1]))


func _build_props() -> void:
	var root := group("Props")
	_no_shadow(_part(root, "LYSG_TeaShed", SHED, "", 0.0, Vector3.ONE, SOUTH_GLB))
	box_col(SHED + Vector3(0.0, 0.7, -1.5), Vector3(5.8, 1.6, 0.2))
	box_col(SHED + Vector3(-1.7, 0.5, -0.4), Vector3(1.9, 1.2, 0.9)) # 灶台前沿
	for x: float in [-2.8, 2.8]:
		cyl_col(SHED + Vector3(x, 0.0, 1.3), 0.16, 2.0)
	for t: Array in [[-10.0, -3.0], [-15.6, -1.8]]:
		_part(root, "LYS_Table", Vector3(t[0], NORTH, t[1]), "LYSG_Table_%d" % int(t[0]))
		box_col(Vector3(t[0], NORTH + 0.4, t[1]), Vector3(1.9, 0.8, 1.0))
	add_light(root, SHED + Vector3(0.0, 1.9, 0.4), 6.0)
	_part(root, "LYS_FlagPole", Vector3(-8.2, NORTH, -2.0), "LYS_FlagPole_tea")
	SceneSign.board(root, "lys_flag_tea", Vector3(-7.78, NORTH + 2.40, -2.0))
	cyl_col(Vector3(-8.2, NORTH, -2.0), 0.22, 2.0)
	_part(root, "LYS_Jars", Vector3(-15.9, NORTH, -4.3), "LYSG_Jars")
	cyl_col(Vector3(-15.9, NORTH, -4.15), 0.62, 0.9)
	# 等着进城的货车
	for c: Array in [[10.2, NORTH, -3.6, 0.0, "LYSG_CartA"], [14.6, NORTH, -2.9, 180.0, "LYSG_CartB"], [-7.4, 0.0, 11.4, 0.0, "LYSG_CartC"]]:
		_part(root, "LYS_Cart", Vector3(c[0], c[1], c[2]), c[4], c[3])
		box_col(Vector3(c[0], float(c[1]) + 0.6, c[2]), Vector3(2.6, 1.2, 1.1))
	for h: Array in [[17.0, NORTH, -4.2, "LYSG_HayA"], [-10.4, 0.0, 11.3, "LYSG_HayB"]]:
		_part(root, "LYSG_Hay", Vector3(h[0], h[1], h[2]), h[3], 0.0, Vector3.ONE, SOUTH_GLB)
		box_col(Vector3(h[0], float(h[1]) + 0.6, h[2]), Vector3(2.2, 1.3, 1.0))
	_part(root, "LYE_Bales", Vector3(12.4, NORTH, -4.2), "LYSG_Bales", 0.0, Vector3.ONE, "lye_market.glb")
	box_col(Vector3(12.4, NORTH + 0.5, -4.2), Vector3(2.0, 1.0, 0.8))
	_part(root, "LYS_Crates", Vector3(8.0, NORTH, -4.6), "LYSG_Crates")
	box_col(Vector3(8.0, NORTH + 0.6, -4.6), Vector3(1.5, 1.2, 0.8))
	SceneSign.stele(root, "sign_luoyang", STELE)
	_part(root, "CV_Skiff", Vector3(11.6, WATER_Y, 5.6), "LYSG_Skiff", 5.0, Vector3.ONE, "cv_village.glb")
	add_lamps(root, LAMPS, "LYS_Lamp")


# ---------------------------------------------------------------- 花木

func _build_plants() -> void:
	var root := group("Plants")
	for i in range(TREES.size()):
		var p := Vector2(TREES[i][1], TREES[i][2])
		plant_tree(root, TREES[i][0], p, fposmod(p.x * 53.0 + p.y * 17.0, 360.0), 1.0, "LYSGTree_%d" % i, func(q: Vector2) -> float: return 0.0 if q.y > BANK_S else NORTH)
	var beds := PlantBeds.new(63, _bed_height)
	for e: float in [-1.0, 1.0]:
		beds.fill(Rect2(minf(e * 9.2, e * 32.0), -6.2, 22.8, 2.4), 70, PlantBeds.SHADE + PlantBeds.SHRUB) # 城墙脚下
		beds.fill(Rect2(minf(e * 9.2, e * 32.0), 0.6, 22.8, 1.6), 56, PlantBeds.MEADOW + PlantBeds.SHRUB) # 北岸
		beds.fill(Rect2(minf(e * 3.6, e * 32.0), 8.9, 28.4, 3.4), 170, PlantBeds.MEADOW + PlantBeds.SHRUB) # 南岸
		beds.fill(Rect2(minf(e * 3.0, e * 32.0), 15.8, 29.0, 6.4), 300, PlantBeds.MEADOW + PlantBeds.SHRUB)
		beds.fill(Rect2(minf(e * 6.0, e * 32.0), 22.2, 26.0, 10.0), 170, PlantBeds.SHRUB)
	beds.commit(root, collision_root)
	var skip := func(q: Vector2) -> bool: return is_nan(_bed_height(q))
	CragFlora.meadow(root, Rect2(-34.0, -6.3, 68.0, 8.6), 0.0, 5.0, 62, skip, 0.2, _bed_height)
	CragFlora.meadow(root, Rect2(-34.0, 8.8, 68.0, 24.0), 0.0, 5.0, 63, skip, 0.25, _bed_height)
	for w: Array in [[-23.0, -18.6], [-14.6, -8.6], [8.8, 14.4], [18.7, 23.0]]:
		hang_vines(root, [w[0], w[1], WALL_Z + 0.1, NORTH + 1.6, NORTH + 4.5], 62)
