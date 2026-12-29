class_name RegionLuoyangEastMarket
extends LuoyangBlock

## 洛阳东市（看板 #64）：果蔬摊、点心摊、清茗茶楼、通济粮行、古玩摊、青瓷坊、嵩阳门、绸布摊一字排开，南边下几级台阶到漕渠码头。
## 挂在 region_luoyang_city.gd 下面，本文件用自己的坐标，AT 是在整张洛阳图里的位置。布局来自 assets_build/60_luoyang_layout/layout_data.py 的 EAST。

const EAST_GLB := "lye_market.glb"
const NORTH_GLB := "lyn_street.glb"
const BOAT_GLB := "cv_village.glb"
const AT := Vector3(60.0, 0.0, -0.7)
const X0 := -31.0 # 和广场的石板路对缝
const X1 := 49.0 # 东头多铺一截，走到边上不露底
const WALK_X := Vector2(-32.0, 30.4)
const YARD_Z := -5.45
const ROAD_Z := Vector2(-2.9, 1.7)
const EDGE_Z := 3.5 # 街面南沿，下面是码头
const QUAY := -1.2
const QUAY_Z := 7.4
const WATER_Y := -2.0
const DOCK_STAIRS := [Vector2(-12.0, 2.0), Vector2(13.0, 2.0)] # 正中 x、半宽
const DOCK_FOOT := 5.9
const JETTY := Vector2(0.5, 9.7) # 正中 x、伸到哪儿
const WALL_Z := -10.7 # 城门这一截
const WALL_BACK := -20.5 # 城门东边的城墙退到这儿；西边让给台地，见 region_luoyang_city.gd
const GATE_HALF := 4.9
const GATE_X := 21.0
const LANE_X := 3.6
const LANE_END := -9.4

## 铺面：部件、正中 x、墙面 z、台基顶高、台基宽、踏步半宽、半面宽、进深
const SHOPS := [
	["LYE_Teahouse", -10.7, -9.6, 0.6, 1.6, 2.0, 6.3, 5.6],
	["LYE_Grain", 0.2, -5.6, 0.15, 0.9, 1.5, 3.2, 4.0],
	["LYE_Porcelain", 11.4, -8.8, 0.15, 0.9, 1.5, 3.2, 4.0],
]
## 门前院子：x0、x1、北沿、南沿、高度。点心摊的小食院、茶楼的露天茶座、瓷器铺晾坯的院子；粮行贴着街
const COURTS := [[-23.4, -19.2, -9.0, YARD_Z, 0.0], [-17.3, -4.1, -8.0, YARD_Z, 0.0], [7.9, 15.0, -7.9, YARD_Z, 0.0]]
## 民居：部件、x、墙面 z、占地半宽、哪个文件
const HOUSES := [["LYS_HouseA", -25.0, -10.4, 4.7, GLB], ["LYC_CottageA", 31.2, -13.4, 2.9, "lyn_court.glb"], ["LYS_HouseB", 39.6, -9.6, 4.4, GLB]]
## 有棚的摊子：部件、正中 x、摊主、柜台上摆的货（lys_goods 第几格）、名字、z
const STALLS := [
	["LYS_StallOchre", -26.6, "npc_ly_vendor_fruit", 0, "LYE_StallFruit", STALL_Z], ["LYS_StallRed", -21.3, "npc_ly_vendor_snack", 2, "LYE_StallSnack", -7.4],
	["LYS_StallBlue", 5.8, "npc_ly_vendor_curio", 3, "LYE_StallCurio", STALL_Z], ["LYS_StallOchre", 28.2, "npc_ly_vendor_silk", 1, "LYE_StallSilk", STALL_Z],
]
const STALL_Z := -4.6
const PLANTERS := [
	[-30.8, -29.4, -5.7, -4.9, 0.0], [-18.9, -17.8, -6.6, -5.6, 0.0], [15.3, 16.6, -6.6, -5.5, 0.0], [25.0, 25.9, -7.4, -5.5, 0.0],
	[-16.9, -15.5, -7.8, -7.0, 0.0], [-5.9, -4.5, -7.8, -7.0, 0.0],
	[-27.4, -24.0, 2.35, 3.0, 0.0], [-7.6, -4.4, 2.35, 3.0, 0.0], [3.2, 6.4, 2.35, 3.0, 0.0], [18.6, 22.2, 2.35, 3.0, 0.0],
	[-30.4, -25.2, 3.65, 4.4, QUAY], [-23.4, -16.2, 3.65, 4.4, QUAY], [-8.6, -4.0, 3.65, 4.4, QUAY], [-2.6, 3.4, 3.65, 4.4, QUAY], [4.8, 9.6, 3.65, 4.4, QUAY], [16.4, 22.2, 3.65, 4.4, QUAY], [24.0, 30.2, 3.65, 4.4, QUAY],
]
const TREES := [
	["fol_maple_full", -30.0, -8.9], ["fol_maple_lean", -18.8, -9.4], ["fol_maple_full", 5.8, -8.4], ["fol_maple_sapling", 16.0, -8.4], ["fol_maple_sapling", 27.0, -8.6], ["fol_maple_full", 34.6, -10.4], ["fol_maple_lean", 45.4, -9.8], ["fol_maple_full", 28.4, -17.6], ["fol_pine_young", 36.8, -17.0], ["fol_maple_full", 43.0, -17.4], ["fol_maple_sapling", -3.3, -9.2],
]
const LAMPS := [Vector3(-29.4, 0.0, 2.7), Vector3(-20.0, 0.0, 2.7), Vector3(-9.0, 0.0, 2.7), Vector3(9.4, 0.0, 2.7), Vector3(16.4, 0.0, 2.7), Vector3(27.6, 0.0, 2.7), Vector3(17.9, 0.0, -8.6), Vector3(24.1, 0.0, -8.6), Vector3(-15.4, QUAY, 4.5), Vector3(-3.3, QUAY, 4.3), Vector3(23.1, QUAY, 4.3)]
## 站着的人：贴图、位置、朝向（0 朝镜头 1 左 2 右 3 背面）
const PEOPLE := [
	["npc_ly_vendor_fruit", Vector3(-26.6, 0.1, -5.18), 0], ["npc_ly_vendor_snack", Vector3(-21.3, 0.1, -7.98), 0], ["npc_ly_vendor_curio", Vector3(5.8, 0.1, -5.18), 0], ["npc_ly_vendor_silk", Vector3(28.2, 0.1, -5.18), 0],
	["npc_civ_02", Vector3(0.9, 0.15, -5.15), 0], ["npc_civ_03", Vector3(11.4, 0.15, -8.35), 0], ["npc_civ_05", Vector3(-9.4, 0.6, -8.35), 0],
	["npc_ly_guard", Vector3(19.3, 0.0, -8.7), 0], ["npc_ly_guard", Vector3(22.7, 0.0, -8.7), 0],
	["npc_ly_townswoman", Vector3(-25.9, 0.0, -3.1), 3], ["npc_ly_elder_man", Vector3(6.5, 0.0, -3.1), 3], ["npc_ly_scholar_walker", Vector3(-6.8, 0.0, -3.4), 1], ["npc_ly_martial_wanderer", Vector3(-7.9, 0.0, -3.4), 2],
	["npc_civ_01", Vector3(-6.2, QUAY, 5.1), 2], ["npc_ly_traveling_merchant", Vector3(-5.1, QUAY, 5.1), 1],
]
const WALKERS := [
	{"id": "e_elder", "sheet": "npc_ly_elder_woman_sheet.png", "normal": "npc_ly_elder_woman_normal.png", "speed": 0.8, "waypoints": [Vector3(-18.0, 0.0, 1.2), Vector3(26.0, 0.0, 1.2), Vector3(26.0, 0.0, 0.6), Vector3(-18.0, 0.0, 0.6)]},
	{"id": "e_guest", "sheet": "npc_civ_04_sheet.png", "normal": "npc_civ_04_normal.png", "speed": 1.25, "waypoints": [Vector3(27.0, 0.0, -1.4), Vector3(-27.0, 0.0, -1.4), Vector3(-27.0, 0.0, -0.8), Vector3(27.0, 0.0, -0.8)]},
]
## 码头上来回扛活的
const DOCKERS := [
	{"id": "e_docker", "sheet": "npc_civ_01_sheet.png", "normal": "npc_civ_01_normal.png", "speed": 1.3, "waypoints": [Vector3(-8.0, 0.0, 6.65), Vector3(-26.0, 0.0, 6.65), Vector3(-26.0, 0.0, 6.42), Vector3(-8.0, 0.0, 6.42)]},
]
const OCCLUDERS := ["LYETree_*", "LYS_FlagPole*", "LYS_Lamp_*", "SceneSign_lys_flag_*", "SceneSign_lys_plaque_*", "LYE_Stall*", "LYEBoat_*", "LYC_*"]

var ambient: TownAmbient
var dockers: TownAmbient


static func sample_walkable_height(p: Vector2, _is_upper_layer: bool = false) -> float:
	if p.x < WALK_X.x or p.x > WALK_X.y:
		return -999.0
	if absf(p.x - GATE_X) <= LANE_X - 0.2 and p.y < -4.4:
		return 0.0 if p.y >= LANE_END else -999.0
	for s: Array in SHOPS:
		var zf := float(s[2]) + float(s[4])
		var dx := absf(p.x - float(s[1]))
		if dx <= float(s[5]) - 0.1 and p.y <= step_front(s) and p.y > zf:
			return MountainKit.stairs_height(p.y, step_front(s), 0.0, zf, s[3])
		if dx <= float(s[6]) + 0.2 and p.y <= zf:
			return float(s[3]) if p.y >= float(s[2]) + 0.25 else -999.0
	var yard := court_height(COURTS, p) if p.y < YARD_Z + 0.4 else -999.0
	if yard > -900.0:
		return yard
	if p.y < YARD_Z + 0.15 or (p.x < X0 and p.y < -4.6): # 和广场对缝那一截，路牙往北是草地
		return -999.0
	if p.y > ROAD_Z.y + 0.2 and p.x < X0 + 0.5:
		return -999.0 # 南边人行道到石栏为止，外面是广场的草坡
	for s: Vector2 in DOCK_STAIRS:
		if absf(p.x - s.x) <= s.y and p.y > EDGE_Z - 0.4 and p.y <= DOCK_FOOT:
			return 0.0 if p.y <= EDGE_Z else MountainKit.stairs_height(p.y, DOCK_FOOT, QUAY, EDGE_Z, 0.0)
	if p.y <= EDGE_Z - 0.4:
		return 0.0
	if p.x < X0 + 0.4 or p.y < EDGE_Z + 0.1:
		return -999.0
	if p.y <= QUAY_Z - 0.3 or (absf(p.x - JETTY.x) <= 1.35 and p.y <= JETTY.y):
		return QUAY
	return -999.0


## 种花草的地方有多高；铺了石板的地方返回 NAN
static func plant_height(p: Vector2) -> float:
	for r: Array in PLANTERS:
		if p.x > float(r[0]) + 0.1 and p.x < float(r[1]) - 0.1 and p.y > float(r[2]) + 0.05 and p.y < float(r[3]) - 0.05:
			return float(r[4]) + 0.34
	if p.y > YARD_Z - 0.05 or p.y < (WALL_BACK + 0.2 if p.x > GATE_X else -11.5) or in_court(COURTS, p) or p.x < X0 + 0.1 or absf(p.x - GATE_X) < LANE_X + 0.4:
		return NAN
	if absf(p.x - GATE_X) < 5.1 and p.y < WALL_Z + 1.0:
		return NAN # 城门的石墩脚下
	for h: Array in HOUSES:
		if absf(p.x - float(h[1])) < float(h[3]) and p.y > float(h[2]) - 4.4 and p.y < float(h[2]) + 0.95:
			return NAN
	for s: Array in STALLS: # 摊子后面留空，别从摊主头上冒出一丛
		if absf(p.x - float(s[1])) < 1.7 and p.y > float(s[5]) - 2.1:
			return NAN
	for s: Array in SHOPS:
		if absf(p.x - float(s[1])) < float(s[6]) + 0.55 and p.y > float(s[2]) - float(s[7]) - 0.4:
			return NAN
	return 0.0


func build() -> Dictionary:
	begin("Region_C01_LuoyangEast", "RegionC01EastCollisions", OCCLUDERS)
	tree_prefixes = ["LYETree"]
	faint = {"LYEBoat_Ferry": 0.35}
	_build_ground()
	_build_shops()
	_build_stalls()
	_build_props()
	_build_dock()
	_build_plants()
	for i in range(PEOPLE.size()):
		add_idle_figure("EastFolk_%d" % i, PEOPLE[i][0], PEOPLE[i][1], PEOPLE[i][2])
	ambient = _walkers(WALKERS, 0.0)
	dockers = _walkers(DOCKERS, QUAY)
	_light_paper()
	return result()


func _walkers(specs: Array, y: float) -> TownAmbient:
	var a := TownAmbient.new()
	a.specs = specs
	a.leaves = false # 落叶全城共用一份，跟着主角走，见 region_luoyang_city.gd
	a.position.y = y
	add_child(a)
	a.setup(player)
	return a


func _build_ground() -> void:
	var g := group("EastGround")
	var kit := MountainKit.new(g, collision_root, 64)
	var road := street_mat("lys_road", 0.54)
	var side := street_mat("lys_road_side", 0.42)
	var turf := CragFlora.mountain_ground(GroundBlend.make_material([], 5.0, 0.35))
	region_world_mats.append(turf)
	_slab(g, "EastRoad", X0, X1, ROAD_Z.x, ROAD_Z.y, 0.0, road)
	_slab(g, "EastSide", X0, X1, YARD_Z, ROAD_Z.x - 0.24, 0.0, side)
	_slab(g, "EastSouthSide", X0, X1, ROAD_Z.y + 0.24, EDGE_Z - 0.28, 0.0, side)
	_slab(g, "EastYard", X0, GATE_X, WALL_Z - 1.4, YARD_Z, -0.01, turf)
	_slab(g, "EastYardFar", GATE_X, X1, WALL_BACK - 0.4, YARD_Z, -0.01, turf)
	_pave_courts(g, kit, COURTS, side)
	for z: float in [ROAD_Z.x - 0.12, ROAD_Z.y + 0.12]:
		kit.edging([Vector2(X0, z), Vector2(X1, z)], 0.0)
	# 街面南沿的石栏和挡墙，两处踏步下码头
	var x := X0
	for s: Vector2 in DOCK_STAIRS:
		_ledge(kit, x, s.x - s.y - MountainKit.CHEEK_W, EDGE_Z, QUAY, 0.0, EDGE_Z - 0.14)
		kit.stairs(s.x - s.y, s.x + s.y, DOCK_FOOT, QUAY, EDGE_Z, 0.0)
		_slab(g, "DockStairHead", s.x - s.y - MountainKit.CHEEK_W, s.x + s.y + MountainKit.CHEEK_W, EDGE_Z - 0.28, EDGE_Z, 0.0, side)
		x = s.x + s.y + MountainKit.CHEEK_W
	_ledge(kit, x, X1, EDGE_Z, QUAY, 0.0, EDGE_Z - 0.14)
	kit.rail(Vector3(X0 + 0.14, 0.02, ROAD_Z.y + 0.3), Vector3(X0 + 0.14, 0.02, EDGE_Z - 0.2)) # 西头挨着广场的草坡
	box_col(Vector3(X0 + 0.14, 0.6, 2.6), Vector3(0.3, 1.4, 1.8))
	# 码头和水边的石岸
	_slab(g, "Quay", X0, X1, EDGE_Z - 0.1, QUAY_Z - 0.28, QUAY, road)
	_ledge(kit, X0, X1, QUAY_Z, WATER_Y - 0.6, QUAY, INF)
	for e: Vector2 in [Vector2(X0, JETTY.x - 1.6), Vector2(JETTY.x + 1.6, X1)]:
		box_col(Vector3((e.x + e.y) * 0.5, QUAY + 0.6, QUAY_Z + 0.1), Vector3(e.y - e.x, 1.6, 0.3))
	for e: float in [-1.0, 1.0]:
		box_col(Vector3(JETTY.x + e * 1.75, QUAY + 0.6, QUAY_Z + 1.4), Vector3(0.3, 1.6, 2.8))
	box_col(Vector3(JETTY.x, QUAY + 0.6, JETTY.y + 0.35), Vector3(3.6, 1.6, 0.3))
	box_col(Vector3(X0 + 0.1, QUAY + 0.8, 5.5), Vector3(0.4, 1.8, 4.0))
	box_col(Vector3(WALK_X.y + 0.3, 0.6, 1.0), Vector3(0.4, 3.6, 13.0))
	# 嵩阳门前的石板道
	_slab(g, "EastGateLane", GATE_X - LANE_X, GATE_X + LANE_X, WALL_Z - 1.6, YARD_Z, 0.004, road)
	for e: float in [-1.0, 1.0]:
		kit.edging([Vector2(GATE_X + e * (LANE_X + 0.12), WALL_Z), Vector2(GATE_X + e * (LANE_X + 0.12), YARD_Z)], 0.0)
		box_col(Vector3(GATE_X + e * (LANE_X + 0.1), 0.8, -7.6), Vector3(0.3, 1.6, 4.3))
	box_col(Vector3(GATE_X, 1.0, LANE_END - 0.3), Vector3(7.4, 2.4, 0.4))
	for s: Array in SHOPS:
		kit.stairs(float(s[1]) - float(s[5]), float(s[1]) + float(s[5]), step_front(s), 0.0, float(s[2]) + float(s[4]), s[3])
	kit.commit()
	var water := MeshInstance3D.new()
	water.name = "LYE_Canal"
	var pm := PlaneMesh.new()
	pm.size = Vector2(X1 - X0, 26.0)
	water.mesh = pm
	var wm := ShaderMaterial.new()
	wm.shader = load("res://shaders/still_pool.gdshader") as Shader
	wm.set_shader_parameter("deep_color", Color(0.15, 0.26, 0.27)) # 比武当的池子亮一点，和街面的暖光配
	wm.set_shader_parameter("light_color", Color(0.29, 0.42, 0.40))
	water.material_override = wm
	water.layers = WaterSystem.LAYER_MAIN_ONLY
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.position = Vector3((X0 + X1) * 0.5, WATER_Y, QUAY_Z - 0.3 + 13.0)
	g.add_child(water)


func _build_shops() -> void:
	var root := group("Shops")
	for s: Array in SHOPS:
		_shop(root, s, EAST_GLB)
		add_light(root, Vector3(s[1], float(s[3]) + 2.1, float(s[2]) + (3.4 if s[0] == "LYE_Teahouse" else 2.2)), 8.0)
	for x: float in [-6.1, -4.3, -1.9, 1.9, 4.3, 6.1]: # 茶楼前廊的柱子
		cyl_col(Vector3(-10.7 + x, 0.6, -8.4), 0.22, 2.0)
	add_light(root, Vector3(-10.7, 5.6, -8.4), 7.0)
	const TILT := Vector3(-6.0, 0.0, 0.0)
	SceneSign.board(root, "lys_plaque_teahouse", Vector3(-10.7, 0.6 + 2.80, -7.40), TILT)
	SceneSign.board(root, "lys_plaque_grain", Vector3(0.2, 0.15 + 2.56, -4.62), TILT)
	SceneSign.board(root, "lys_plaque_porcelain", Vector3(11.4, 0.15 + 2.56, -7.82), TILT)
	_part(root, "LYN_Gate", Vector3(GATE_X, 0.0, WALL_Z + 0.3), "", 0.0, Vector3.ONE, NORTH_GLB)
	SceneSign.board(root, "lys_plaque_east", Vector3(GATE_X, 4.46, WALL_Z + 0.42), Vector3.ZERO)
	# 城墙在城门两边往北拐：西边贴着台地上去，东边拐个角再往东
	for q: Array in [[-1.0, -14.7, 0.0], [-1.0, -22.7, 3.9], [-1.0, -30.7, 3.9], [1.0, -14.7, 0.0], [1.0, -16.5, -0.02]]:
		_part(root, "LYN_Wall", Vector3(GATE_X + float(q[0]) * (GATE_HALF - 0.2), q[2], q[1]), "LYEWall_%d" % root.get_child_count(), 90.0 * float(q[0]), Vector3.ONE, NORTH_GLB)
	for i in range(3):
		_part(root, "LYN_Wall", Vector3(GATE_X + GATE_HALF + 3.8 + 8.0 * float(i), 0.0, WALL_BACK), "LYEWall_%dE" % i, 0.0, Vector3.ONE, NORTH_GLB)
	for h: Array in HOUSES:
		_part(root, h[0], Vector3(h[1], 0.0, h[2]), "LYEHouse_%d" % int(h[1]), 0.0, Vector3.ONE, h[4])
	_build_courts(root)
	for l: Array in [[-16.4, 3.5, -7.7], [-13.0, 3.5, -7.7], [-8.4, 3.5, -7.7], [-5.0, 3.5, -7.7], [-2.2, 2.9, -4.75], [2.6, 2.9, -4.75], [9.0, 2.9, -7.95], [13.8, 2.9, -7.95]]:
		_part(root, "LYS_Lantern", Vector3(l[0], l[1], l[2]), "LYE_Lantern_%d" % int(l[0] * 10.0))
	add_light(root, Vector3(GATE_X, 2.8, -8.0), 8.0)


## 茶座：四角灯杆、两段栅栏；瓷器铺院里码着大缸和木箱
func _build_courts(root: Node3D) -> void:
	for x: float in [-16.7, -4.7]:
		_part(root, "LYC_LanternPole", Vector3(x, 0.0, -5.9), "LYC_LanternPole_%d" % int(-x), 0.0, Vector3.ONE, "lyn_court.glb")
		cyl_col(Vector3(x, 0.0, -5.9), 0.4, 2.0)
		add_light(root, Vector3(x, 2.3, -5.3), 6.0)
	for x: Vector2 in [Vector2(7.9, 9.7), Vector2(13.1, 15.0)]:
		_run(root, "LYC_Fence", Vector3(x.x, 0.0, -5.6), Vector3(x.y, 0.0, -5.6))
	for q: Array in [[8.6, -7.2], [9.5, -7.0], [8.9, -6.3], [14.3, -7.1]]:
		_wd(root, "wd_back.glb", "WB_Jar", Vector3(q[0], 0.0, q[1]), Vector3(0.9, 1.0, 0.9), float(q[0]) * 40.0)
	_run(root, "LYC_Fence", Vector3(-23.5, 0.0, -5.7), Vector3(-23.5, 0.0, -9.0)) # 小食院西边一排栅栏，和果摊隔开


func _build_stalls() -> void:
	var root := group("Stalls")
	var goods := _sprite_mat("lys_goods")
	for s: Array in STALLS:
		var x := float(s[1])
		var z := float(s[5])
		_no_shadow(_part(root, s[0], Vector3(x, 0.0, z), s[4]))
		box_col(Vector3(x, 0.6, z + 0.15), Vector3(3.2, 1.2, 0.9))
		for dx: float in [-1.18, 1.18]:
			_cell(root, goods, s[3], Vector3(x + dx, 0.79, z + 0.3))
		add_light(root, Vector3(x, 1.9, z + 1.0), 5.0)


func _build_props() -> void:
	var root := group("Props")
	for f: Array in [[-29.0, "lys_flag_fruit", -4.4], [-24.1, "lys_flag_snack", -4.7], [-18.2, "lys_flag_tea", -4.5], [3.5, "lys_flag_curio", -4.7], [25.3, "lys_flag_silk", -4.5]]:
		_part(root, "LYS_FlagPole", Vector3(f[0], 0.0, f[2]), "LYS_FlagPoleE_%d" % int(f[0]))
		SceneSign.board(root, f[1], Vector3(float(f[0]) + 0.42, 2.40, f[2]))
		cyl_col(Vector3(f[0], 0.0, f[2]), 0.22, 2.0)
	for t: Vector2 in [Vector2(-14.8, -6.1), Vector2(-6.7, -6.2), Vector2(-3.0, -4.1)]:
		_part(root, "LYS_Table", Vector3(t.x, 0.0, t.y), "LYE_Table_%d" % int(t.x))
		box_col(Vector3(t.x, 0.4, t.y), Vector3(1.9, 0.8, 1.0))
	var market := _sprite_mat("lys_market")
	for q: Array in [[2.6, 0, -4.35], [30.2, 1, -4.5], [-19.4, 2, -4.5], [15.7, 3, -5.0]]:
		_stand(root, market, q)
	var goods := _sprite_mat("lys_goods")
	for q: Array in [[10.2, 3, -6.2], [13.4, 3, -6.6]]:
		_stand(root, goods, q)
	_part(root, "LYS_Jars", Vector3(16.6, 0.0, -4.7), "LYE_Jars")
	cyl_col(Vector3(16.6, 0.0, -4.55), 0.62, 0.9)
	for c: Array in [[32.6, -1.6, 0.0], [33.0, 1.0, 180.0]]: # 东头拿两辆大车拦住
		_part(root, "LYS_Cart", Vector3(c[0], 0.0, c[1]), "LYE_Cart_%d" % int(float(c[1]) * 10.0), c[2])
	add_lamps(root, LAMPS, "LYS_Lamp")


func _stand(root: Node3D, mat: StandardMaterial3D, q: Array) -> void:
	_cell(root, mat, q[1], Vector3(q[0], 0.0, q[2]))
	box_col(Vector3(q[0], 0.5, float(q[2]) - 0.1), Vector3(1.0, 1.0, 0.4))


func _build_dock() -> void:
	var root := group("Dock")
	_part(root, "LYE_Jetty", Vector3(JETTY.x, QUAY, QUAY_Z), "", 0.0, Vector3.ONE, EAST_GLB)
	for x: float in [-28.0, -18.0, -8.0, -1.9, 2.9, 11.2, 20.0, 29.0]:
		_part(root, "LYE_Mooring", Vector3(x, QUAY, 6.95), "LYE_Mooring_%d" % int(x), 0.0, Vector3.ONE, EAST_GLB)
		cyl_col(Vector3(x, QUAY, 6.95), 0.24, 0.9)
	for b: Array in [[-2.7, 6.3], [6.6, 6.3], [8.9, 6.4], [18.0, 6.2]]:
		_part(root, "LYE_Bales", Vector3(b[0], QUAY, b[1]), "LYE_Bales_%d" % int(float(b[0]) * 10.0), 0.0, Vector3.ONE, EAST_GLB)
		box_col(Vector3(b[0], QUAY + 0.5, b[1]), Vector3(2.0, 1.0, 0.8))
	for c: Array in [[4.6, 6.4], [21.8, 6.3], [-29.0, 5.6]]:
		_part(root, "LYS_Crates", Vector3(c[0], QUAY, c[1]), "LYE_Crates_%d" % int(c[0]))
		box_col(Vector3(c[0], QUAY + 0.6, c[1]), Vector3(1.5, 1.2, 0.8))
	_part(root, "LYS_Cart", Vector3(25.6, QUAY, 5.7), "LYE_CartDock")
	box_col(Vector3(25.6, QUAY + 0.6, 5.7), Vector3(2.6, 1.2, 1.1))
	for b: Array in [["CV_Skiff", Vector3(4.4, WATER_Y, 9.0), 6.0, "LYEBoat_SkiffA"], ["CV_Skiff", Vector3(-21.0, WATER_Y, 9.2), -8.0, "LYEBoat_SkiffB"], ["CV_Ferry", Vector3(17.0, WATER_Y, 11.2), 3.0, "LYEBoat_Ferry"], ["CV_Ferry", Vector3(-10.0, WATER_Y, 13.2), 180.0, "LYEBoat_FerryB"]]:
		_part(root, b[0], b[1], b[3], b[2], Vector3.ONE, BOAT_GLB)
	for b: Array in [[-8.9, 4.9], [-8.2, 5.05], [3.3, 6.2]]:
		_part(root, "CV_Basket", Vector3(b[0], QUAY, b[1]), "LYE_Basket_%d" % int(float(b[0]) * 10.0), float(b[0]) * 31.0, Vector3.ONE, BOAT_GLB)
		cyl_col(Vector3(b[0], QUAY, b[1]), 0.3, 0.6)


func _build_plants() -> void:
	var root := group("Plants")
	_planters(root, PLANTERS)
	for i in range(TREES.size()):
		var x := float(TREES[i][1])
		plant_tree(root, TREES[i][0], Vector2(x, TREES[i][2]), fposmod(x * 53.0, 360.0), 0.9, "LYETree_%d" % i, func(_q: Vector2) -> float: return 0.0)
	var beds := PlantBeds.new(64, plant_height)
	for r: Array in PLANTERS:
		beds.fill(Rect2(r[0], r[2], float(r[1]) - float(r[0]), float(r[3]) - float(r[2])), 8 if float(r[1]) - float(r[0]) < 3.5 else 15, PlantBeds.SHRUB)
	beds.fill(Rect2(X0, WALL_Z, X1 - X0 - 4.0, 5.3), 130, PlantBeds.SHADE + PlantBeds.SHRUB)
	beds.fill(Rect2(GATE_X, WALL_BACK, 26.0, 9.8), 90, PlantBeds.SHADE + PlantBeds.SHRUB)
	beds.commit(root)
	var skip := func(q: Vector2) -> bool: return is_nan(plant_height(q)) or in_planter(PLANTERS, q)
	CragFlora.meadow(root, Rect2(GATE_X, WALL_BACK, 26.0, 10.0), 0.0, 3.0, 68, skip, 0.2, plant_height)
	CragFlora.meadow(root, Rect2(X0, WALL_Z, X1 - X0 - 4.0, 5.4), 0.0, 4.0, 64, skip, 0.2, plant_height)
