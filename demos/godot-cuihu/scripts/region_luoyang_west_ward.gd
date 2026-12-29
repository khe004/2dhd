class_name RegionLuoyangWestWard
extends LuoyangBlock

## 洛阳西坊（看板 #64）：恒通当铺、西坊杂货铺、往北下沉的幽巷和尽头的暗市、民居院门、晾衣竿、影壁；路南是水沟和菜畦。
## 挂在 region_luoyang_city.gd 下面，本文件用自己的坐标，AT 是在整张洛阳图里的位置。布局来自 assets_build/60_luoyang_layout/layout_data.py 的 WEST。
## 暗市的门白天关着；入夜半开，巷里亮青灯，接引人才出来。

const WARD_GLB := "lyw_ward.glb"
const NORTH_GLB := "lyn_street.glb"
const AT := Vector3(-56.0, 0.0, -1.0)
const X0 := -46.0 # 西头多铺一截，走到边上不露底
const X1 := 27.0 # 和广场的石板路对缝
const WALK_X := Vector2(-26.4, 28.0)
const YARD_Z := -4.45
const ROAD_Z := Vector2(-2.6, 1.72)
const EDGE_Z := 3.8 # 路南沿，下面是水沟
const GRASS_Z := 4.6
const GRASS := -0.3
const LANE := -0.9
const LANE_X := 2.6
const LANE_TOP := -6.4 # 从这儿往北下六级，最后一级就是巷底
const LANE_STEPS := 6
const LANE_TREAD := 0.35
const LANE_END := -21.6
const GATE_Z := -22.6
const WALL_Z := -26.0
const BACK_X := 14.0 # 再往东的后面是广场北边的台地
const NORTH_X := 4.0 # 北街西头的高台从这儿开始
const NORTH_Z := -19.5

## 铺面：部件、正中 x、墙面 z、台基顶高、台基宽、踏步半宽、半面宽、进深
const SHOPS := [
	["LYW_Pawn", 20.5, -8.6, 0.85, 1.0, 1.6, 3.9, 5.0],
	["LYW_Grocer", 9.6, -5.6, 0.3, 1.0, 1.6, 3.8, 5.0],
	["LYW_Yard", -11.0, -8.2, 0.3, 1.0, 1.6, 3.9, 3.2],
]
## 门前院子：x0、x1、北沿、南沿、高度。当铺高台前的墙院、民居门口的井台；杂货铺贴着街
const COURTS := [[15.8, 25.2, -7.6, YARD_Z, 0.0], [-15.4, -6.6, -7.2, YARD_Z, 0.0]]
const HOUSES := [["LYS_HouseB", -22.4, -8.8], ["LYS_HouseA", -11.0, -13.6], ["LYS_HouseB", 9.0, -14.6], ["LYS_HouseA", -33.0, -7.2], ["LYS_HouseB", -42.4, -7.6]]
const PLANTERS := [
	[-4.6, -3.4, -6.4, -5.5, 0.0], [3.5, 4.8, -6.4, -5.5, 0.0], [14.0, 15.3, -6.0, -5.2, 0.0], [-17.4, -16.0, -6.2, -5.4, 0.0], [25.7, 26.6, -6.4, -5.5, 0.0], [16.2, 18.0, -7.2, -6.0, 0.0], [23.0, 24.8, -7.2, -6.0, 0.0], [-15.1, -13.6, -7.0, -5.8, 0.0],
	[-25.4, -21.6, 2.65, 3.35, 0.0], [-18.8, -14.8, 2.65, 3.35, 0.0], [-13.0, -9.2, 2.65, 3.35, 0.0], [-3.8, -0.8, 2.65, 3.35, 0.0], [0.8, 3.6, 2.65, 3.35, 0.0], [12.2, 16.6, 2.65, 3.35, 0.0], [20.4, 25.0, 2.65, 3.35, 0.0],
	[-2.55, -2.05, -12.6, -10.8, LANE], [2.05, 2.55, -16.4, -14.4, LANE], [-2.55, -2.05, -20.2, -18.2, LANE],
]
## 菜畦：x 范围；三垄的 z
const FIELDS := [Vector2(-24.0, -15.4), Vector2(7.6, 16.6)]
const ROWS := [6.3, 7.5, 8.7]
const TREES := [
	["fol_maple_full", -16.8, -7.4], ["bamboo_cluster", 4.5, -8.8], ["fol_maple_sapling", -4.6, -8.4], ["fol_maple_lean", 15.0, -8.6], ["fol_maple_full", 26.4, -8.8], ["fol_maple_sapling", -14.4, -6.4], ["fol_maple_full", -5.4, -14.4], ["fol_pine_young", 4.6, -13.0], ["fol_maple_lean", -17.6, -14.6],
	["fol_maple_full", -7.4, -20.6], ["bamboo_cluster", -4.6, -22.4], ["fol_maple_full", -15.0, -21.0], ["fol_maple_full", -27.6, -14.0], ["fol_maple_full", -38.0, -10.4], ["fol_willow_weeping", -29.6, 6.6],
]
const LAMPS := [Vector3(-20.2, 0.0, 3.0), Vector3(-7.6, 0.0, 3.0), Vector3(4.8, 0.0, 3.0), Vector3(18.5, 0.0, 3.0)]
## 站着的人：贴图、位置、朝向（0 朝镜头 1 左 2 右 3 背面）
const PEOPLE := [
	["npc_ly_fan", Vector3(21.5, 0.85, -7.95), 0], ["npc_civ_02", Vector3(9.6, 0.3, -5.0), 0], ["npc_civ_05", Vector3(10.4, 0.0, -2.9), 3],
	["npc_ly_elder_woman", Vector3(-20.6, 0.0, -3.5), 2], ["npc_ly_townswoman", Vector3(-12.1, 0.0, -2.9), 2], ["npc_civ_04", Vector3(-11.0, 0.0, -2.9), 1], ["npc_ly_elder_man", Vector3(-6.0, 0.0, 2.2), 0],
]
const WALKERS := [
	{"id": "w_porter", "sheet": "npc_civ_07_sheet.png", "normal": "npc_civ_07_normal.png", "speed": 1.2, "waypoints": [Vector3(24.0, 0.0, -0.4), Vector3(-24.0, 0.0, -0.4), Vector3(-24.0, 0.0, -1.0), Vector3(24.0, 0.0, -1.0)]},
	{"id": "w_neighbor", "sheet": "npc_ly_traveling_merchant_sheet.png", "normal": "npc_ly_traveling_merchant_normal.png", "speed": 1.05, "waypoints": [Vector3(-22.0, 0.0, 1.0), Vector3(22.0, 0.0, 1.0), Vector3(22.0, 0.0, 0.5), Vector3(-22.0, 0.0, 0.5)]},
]
## 巷里的青灯：位置、朝哪边挂
const GHOST_LAMPS := [[Vector3(-2.28, 0.55, -10.0), 90.0], [Vector3(2.28, 0.55, -13.4), -90.0], [Vector3(-2.28, 0.55, -17.0), 90.0], [Vector3(-2.2, 1.35, -22.15), 0.0], [Vector3(2.2, 1.35, -22.15), 0.0]]
const GUIDE_POS := Vector3(1.15, LANE, -20.2)
const GHOST := Color(0.46, 0.92, 0.86)
const DOOR_OPEN := 0.62
const OCCLUDERS := ["LYWTree_*", "LYS_FlagPole*", "LYS_Lamp_*", "SceneSign_lys_flag_*", "SceneSign_lys_plaque_*", "LYW_Laundry", "LYW_Pillar_*", "LYC_*", "LYYard_WB_Well*"]

var ambient: TownAmbient
var guide: Node3D
var _market := -1 # 1 开 0 关，没变就不重设
var _leaves: Array[Node3D] = []
var _ghost_mats: Array[StandardMaterial3D] = []
var _ghost_lights: Array[OmniLight3D] = []


static func sample_walkable_height(p: Vector2, _is_upper_layer: bool = false) -> float:
	if p.x < WALK_X.x or p.x > WALK_X.y:
		return -999.0
	if absf(p.x) <= LANE_X - 0.2 and p.y < YARD_Z + 0.15:
		if p.y >= LANE_TOP + LANE_TREAD:
			return 0.0
		return lane_height(p.y) if absf(p.x) <= 2.1 and p.y >= LANE_END else -999.0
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
	if p.y > ROAD_Z.y + 0.2 and p.x > X1 - 0.5:
		return -999.0 # 南边人行道到石栏为止，外面是广场的草坡
	return 0.0 if p.y >= YARD_Z + 0.1 and p.y <= EDGE_Z - 0.35 else -999.0


## 巷子台阶的走路高度：连续斜坡，压在每级踏面中点上
static func lane_height(z: float) -> float:
	return clampf(((LANE_TOP - z) / LANE_TREAD + 0.5) * LANE / LANE_STEPS, LANE, 0.0)


## 种花草的地方有多高；铺了石板的地方返回 NAN
static func plant_height(p: Vector2) -> float:
	for r: Array in PLANTERS:
		if p.x > float(r[0]) + 0.08 and p.x < float(r[1]) - 0.08 and p.y > float(r[2]) + 0.05 and p.y < float(r[3]) - 0.05:
			return float(r[4]) + 0.34
	if p.x > X1 - 0.1:
		return NAN
	if p.y > GRASS_Z + 0.2:
		for f: Vector2 in FIELDS:
			if p.x > f.x - 0.3 and p.x < f.y + 0.3 and p.y > ROWS[0] - 0.6 and p.y < ROWS[2] + 0.6:
				return NAN
		return GRASS
	if p.y > YARD_Z - 0.05 or in_court(COURTS, p) or p.y < WALL_Z + 0.1 or (absf(p.x) < 3.3 and p.y > -24.4):
		return NAN
	if (p.x > BACK_X - 0.2 and p.y < -11.4) or (p.x > NORTH_X - 0.4 and p.y < NORTH_Z + 0.2):
		return NAN
	for h: Array in HOUSES:
		if absf(p.x - float(h[1])) < 4.7 and p.y > float(h[2]) - 4.3 and p.y < float(h[2]) + 0.95:
			return NAN
	for s: Array in SHOPS:
		if absf(p.x - float(s[1])) < float(s[6]) + 0.55 and p.y > float(s[2]) - float(s[7]) - 0.4:
			return NAN
	return 0.0


func build() -> Dictionary:
	begin("Region_C01_LuoyangWest", "RegionC01WestCollisions", OCCLUDERS)
	tree_prefixes = ["LYWTree"]
	_build_ground()
	_build_shops()
	_build_lane()
	_build_props()
	_build_plants()
	for i in range(PEOPLE.size()):
		add_idle_figure("WestFolk_%d" % i, PEOPLE[i][0], PEOPLE[i][1], PEOPLE[i][2])
	add_idle_figure("DarkMarketGuide", "npc_west_dm_guide", GUIDE_POS, 0, false)
	guide = get_node("DarkMarketGuide")
	ambient = TownAmbient.new()
	ambient.specs = WALKERS
	ambient.leaves = false # 落叶全城共用一份，见 region_luoyang_city.gd
	add_child(ambient)
	ambient.setup(player)
	ambient.add_solid(guide) # 人藏起来就不挡，现身时和主角叠着就先让开
	guide.get_node("Body").position.y = -PlayerController.FEET_OFFSET_PX * PlayerController.PIXEL_SIZE
	_light_paper()
	_set_market(false)
	return result()


func set_dusk(dusk: bool) -> void:
	super.set_dusk(dusk)
	_set_market(dusk)


## 暗市：入夜开门、亮青灯、接引人出来；白天反过来
func _set_market(open: bool) -> void:
	if guide == null or _market == int(open):
		return
	_market = int(open)
	guide.visible = open
	for i in range(_leaves.size()):
		_leaves[i].rotation.y = (DOOR_OPEN if i == 0 else -DOOR_OPEN) if open else 0.0
	for m in _ghost_mats:
		m.emission_energy_multiplier = 1.9 if open else 0.0
	for l in _ghost_lights:
		l.light_energy = 1.25 if open else 0.0


func _build_ground() -> void:
	var g := group("WestGround")
	var kit := MountainKit.new(g, collision_root, 65)
	var road := street_mat("lys_road", 0.54)
	var side := street_mat("lys_road_side", 0.42)
	var stone := MountainKit.world_material("stone_block", 3, Color(0.86, 0.85, 0.80))
	var turf := CragFlora.mountain_ground(GroundBlend.make_material([], 5.0, 0.35))
	region_world_mats.append(turf)
	_slab(g, "WestRoad", X0, X1, ROAD_Z.x, ROAD_Z.y, 0.0, road)
	_slab(g, "WestSide", X0, X1, YARD_Z, ROAD_Z.x - 0.24, 0.0, side)
	_slab(g, "WestSouthSide", X0, X1, ROAD_Z.y + 0.24, EDGE_Z - 0.28, 0.0, side)
	for z: float in [ROAD_Z.x - 0.12, ROAD_Z.y + 0.12]:
		kit.edging([Vector2(X0, z), Vector2(X1, z)], 0.0)
	for e: Vector2 in [Vector2(X0, -LANE_X - 0.1), Vector2(LANE_X + 0.1, X1)]: # 院子和街面一样高，中间的巷子往下沉
		_slab(g, "WestYard", e.x, e.y, WALL_Z - 0.6, YARD_Z, -0.01, turf, 1.2)
	_pave_courts(g, kit, COURTS, side)
	# 路南：矮坎、水沟、草坡
	_ledge(kit, X0, X1, EDGE_Z, -0.6, 0.0, INF)
	box_col(Vector3((X0 + X1) * 0.5, 0.6, EDGE_Z - 0.1), Vector3(X1 - X0, 1.6, 0.3))
	# 东头挨着广场的草坡：石栏加挡墙
	kit.rail(Vector3(X1 - 0.14, 0.02, ROAD_Z.y + 0.3), Vector3(X1 - 0.14, 0.02, EDGE_Z - 0.2))
	box_col(Vector3(X1 - 0.14, 0.6, 2.75), Vector3(0.3, 1.4, 1.9))
	_slab(g, "WestSideEnd", X1 - 0.3, X1 + 0.02, ROAD_Z.y + 0.1, EDGE_Z, -0.02, stone, 1.2)
	box_col(Vector3(WALK_X.x - 0.3, 1.0, -0.5), Vector3(0.4, 2.4, 9.0))
	_slab(g, "DitchLip", X0, X1, GRASS_Z - 0.12, GRASS_Z + 0.16, GRASS + 0.05, stone, 0.5)
	_slab(g, "WestGrass", X0, X1, GRASS_Z, 32.0, GRASS, turf, 0.6)
	_slab(g, "WestGrassEnd", X1 - 0.3, X1, EDGE_Z - 0.4, 33.0, GRASS + 0.06, stone, 1.6) # 挨着广场的草坡
	var wm := ShaderMaterial.new()
	wm.shader = load("res://shaders/still_pool.gdshader") as Shader
	var ditch := MeshInstance3D.new()
	ditch.name = "LYW_Ditch"
	var pm := PlaneMesh.new()
	pm.size = Vector2(X1 - X0 - 0.4, 0.9)
	ditch.mesh = pm
	ditch.material_override = wm
	ditch.layers = WaterSystem.LAYER_MAIN_ONLY
	ditch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ditch.position = Vector3((X0 + X1) * 0.5 - 0.2, -0.46, (EDGE_Z + GRASS_Z) * 0.5)
	g.add_child(ditch)
	var soil := MountainKit.world_material("wd2_trail", 0, Color(0.72, 0.66, 0.58))
	for f: Vector2 in FIELDS:
		_slab(g, "Field", f.x - 0.3, f.y + 0.3, ROWS[0] - 0.6, ROWS[2] + 0.6, GRASS + 0.04, soil)
		for z: float in ROWS:
			_slab(g, "Ridge", f.x, f.y, z - 0.34, z + 0.34, GRASS + 0.16, soil)
	# 巷子
	_slab(g, "LaneHead", -LANE_X, LANE_X, LANE_TOP, YARD_Z, 0.0, side)
	for i in range(1, LANE_STEPS): # 往北下，MountainKit.stairs 只会往北上，这里一级一级铺
		_slab(g, "LaneStep_%d" % i, -LANE_X, LANE_X, LANE_TOP - LANE_TREAD * i, LANE_TOP - LANE_TREAD * (i - 1), LANE / LANE_STEPS * i, stone, 0.5)
	_slab(g, "LaneFloor", -LANE_X - 0.1, LANE_X + 0.1, WALL_Z, LANE_TOP - LANE_TREAD * (LANE_STEPS - 1), LANE, side)
	for e: float in [-1.0, 1.0]:
		box_col(Vector3(e * 2.75, 0.4, -14.6), Vector3(0.7, 3.0, 17.0))
	box_col(Vector3(0.0, 0.4, LANE_END - 0.4), Vector3(6.0, 3.0, 0.4))
	for s: Array in SHOPS:
		kit.stairs(float(s[1]) - float(s[5]), float(s[1]) + float(s[5]), step_front(s), 0.0, float(s[2]) + float(s[4]), s[3])
	# 北街西头高出来的台子：南面和西面
	kit.wall(NORTH_X, BACK_X, NORTH_Z, -0.1, 4.0)
	_slab(g, "NorthEnd", NORTH_X - 0.3, NORTH_X, WALL_Z - 12.0, NORTH_Z + 0.1, 4.43, stone, 4.6)
	kit.commit()


func _build_shops() -> void:
	var root := group("Shops")
	for s: Array in SHOPS:
		_shop(root, s, WARD_GLB)
		add_light(root, Vector3(s[1], float(s[3]) + 2.1, float(s[2]) + 2.2), 7.5)
	const TILT := Vector3(-6.0, 0.0, 0.0)
	SceneSign.board(root, "lys_plaque_pawn", Vector3(20.5, 0.85 + 2.74, -7.54), TILT)
	SceneSign.board(root, "lys_plaque_grocer", Vector3(9.6, 0.3 + 2.70, -4.44), TILT)
	for i in range(HOUSES.size()):
		_part(root, HOUSES[i][0], Vector3(HOUSES[i][1], 0.0, HOUSES[i][2]), "LYWHouse_%d" % i)
	for i in range(6):
		_part(root, "LYN_Wall", Vector3(-0.4 - 8.0 * i, 0.0, WALL_Z), "LYWWall_%d" % i, 0.0, Vector3.ONE, NORTH_GLB)
	for l: Array in [[17.6, 3.6, -7.75], [23.4, 3.6, -7.75], [6.4, 3.0, -4.7], [12.8, 3.0, -4.7], [-12.0, 2.75, -7.6], [-10.0, 2.75, -7.6]]:
		_part(root, "LYS_Lantern", Vector3(l[0], l[1], l[2]), "LYW_Lantern_%d" % int(l[0] * 10.0))


## 当铺临街两段高墙，民居门口一口井
func _build_courts(root: Node3D) -> void:
	for x: Vector2 in [Vector2(15.8, 18.1), Vector2(22.9, 25.2)]:
		_run(root, "LYC_Wall", Vector3(x.x, 0.0, -4.85), Vector3(x.y, 0.0, -4.85))
	for x: float in [15.8, 25.2]:
		_run(root, "LYC_Wall", Vector3(x, 0.0, -5.0), Vector3(x, 0.0, -8.6))
	_wd(root, "wd_back.glb", "WB_Well", Vector3(-8.0, 0.0, -5.7), Vector3(1.9, 1.4, 1.4))


func _build_lane() -> void:
	var root := group("Lane")
	for e: float in [-1.0, 1.0]:
		_part(root, "LYW_Pillar", Vector3(e * 3.05, 0.0, -4.75), "LYW_Pillar_%s" % ("W" if e < 0.0 else "E"), 0.0, Vector3.ONE, WARD_GLB)
		cyl_col(Vector3(e * 3.05, 0.0, -4.75), 0.36, 2.4)
		for i in range(4):
			var deep := 5.0 if i < 3 else 1.3
			var z := -6.3 - 5.0 * i
			_part(root, "LYW_LaneWall", Vector3(e * 2.8, LANE, z if e < 0.0 else z - deep), "LYW_LaneWall_%d%s" % [i, "W" if e < 0.0 else "E"], 0.0 if e < 0.0 else 180.0, Vector3(1.0, 1.0, deep / 5.0), WARD_GLB)
	_part(root, "LYW_DarkGate", Vector3(0.0, LANE, GATE_Z), "", 0.0, Vector3.ONE, WARD_GLB)
	SceneSign.board(root, "lys_plaque_dark", Vector3(0.0, LANE + 3.14, GATE_Z + 0.16), Vector3.ZERO)
	_leaves = [_part(root, "LYW_DarkLeaf", Vector3(-1.4, LANE, GATE_Z - 0.32), "", 0.0, Vector3.ONE, WARD_GLB), _part(root, "LYW_DarkLeafR", Vector3(1.4, LANE, GATE_Z - 0.32), "", 0.0, Vector3.ONE, WARD_GLB)]
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.02, 0.035, 0.04)
	dark.emission_enabled = true
	dark.emission = GHOST * 0.10
	dark.emission_energy_multiplier = 0.0
	_ghost_mats.append(dark)
	_slab(root, "MarketInside", -1.7, 1.7, GATE_Z - 1.75, GATE_Z - 1.6, LANE + 2.8, dark, 2.8)
	var core := StandardMaterial3D.new()
	core.albedo_color = Color(0.62, 0.72, 0.68)
	core.emission_enabled = true
	core.emission = GHOST
	core.emission_energy_multiplier = 0.0
	core.roughness = 0.9
	_ghost_mats.append(core)
	for i in range(GHOST_LAMPS.size()):
		var at: Vector3 = GHOST_LAMPS[i][0]
		_part(root, "LYW_LaneLamp", at, "LYW_LaneLamp_%d" % i, GHOST_LAMPS[i][1], Vector3.ONE, WARD_GLB)
		_slab(root, "LaneLampCore", at.x - 0.12, at.x + 0.12, at.z - 0.12, at.z + 0.12, at.y + 0.22, core, 0.40)
		var light := OmniLight3D.new()
		light.name = "GhostLight_%d" % i
		light.light_color = GHOST
		light.light_energy = 0.0
		light.omni_range = 5.0
		light.position = at + Vector3(-signf(at.x) * 0.4, 0.2, 0.3)
		root.add_child(light)
		_ghost_lights.append(light)


func _build_props() -> void:
	var root := group("Props")
	_build_courts(root)
	for f: Array in [[23.3, "lys_flag_pawn", -4.1], [14.6, "lys_flag_grocer", -4.3], [-4.6, "lys_flag_lane", -4.3]]:
		_part(root, "LYS_FlagPole", Vector3(f[0], 0.0, f[2]), "LYS_FlagPoleW_%d" % int(f[0]))
		SceneSign.board(root, f[1], Vector3(float(f[0]) + (0.48 if f[1] == "lys_flag_pawn" else 0.42), 2.40, f[2]))
		cyl_col(Vector3(f[0], 0.0, f[2]), 0.22, 2.0)
	_part(root, "LYW_Screen", Vector3(-25.0, 0.0, -4.3), "", 0.0, Vector3.ONE, WARD_GLB)
	SceneSign.board(root, "lys_sign_fu", Vector3(-25.0, 1.5, -4.09), Vector3.ZERO)
	box_col(Vector3(-25.0, 1.2, -4.3), Vector3(3.6, 2.6, 0.8))
	_part(root, "LYW_Laundry", Vector3(-19.6, 0.0, -4.7), "", 0.0, Vector3.ONE, WARD_GLB)
	box_col(Vector3(-19.6, 1.0, -4.7), Vector3(5.2, 2.0, 0.4))
	for x: float in [-6.0, 10.0]:
		_part(root, "LYW_Bench", Vector3(x, 0.0, 3.0), "LYW_Bench_%d" % int(x), 0.0, Vector3.ONE, WARD_GLB)
		box_col(Vector3(x, 0.4, 3.0), Vector3(1.7, 0.9, 0.5))
	var yard := _sprite_mat("lys_yard")
	for q: Array in [[5.4, 2, -3.9], [13.7, 2, -3.9], [-19.4, 3, -3.6]]:
		_cell(root, yard, q[1], Vector3(q[0], 0.0, q[2]))
		box_col(Vector3(q[0], 0.4, float(q[2]) - 0.1), Vector3(1.0, 0.9, 0.4))
	for i in range(FIELDS.size()):
		for r in range(ROWS.size()):
			var x: float = FIELDS[i].x + 0.6
			while x < FIELDS[i].y - 0.4:
				_cell(root, yard, (r + i) % 2, Vector3(x, GRASS + 0.15, ROWS[r] + 0.05))
				x += 1.08
	var sundries := _sprite_mat("lys_sundries")
	for q: Array in [[-15.2, 3, -4.0], [-6.6, 2, -4.1], [16.0, 1, -3.9]]:
		_cell(root, sundries, q[1], Vector3(q[0], 0.0, q[2]))
		box_col(Vector3(q[0], 0.4, float(q[2]) - 0.1), Vector3(0.9, 0.9, 0.4))
	_part(root, "LYS_Jars", Vector3(4.2, 0.0, -4.2), "LYW_Jars")
	cyl_col(Vector3(4.2, 0.0, -4.05), 0.62, 0.9)
	for c: Array in [[-28.4, -1.5, 0.0], [-28.9, 1.0, 180.0]]: # 西头拿两辆大车拦住
		_part(root, "LYS_Cart", Vector3(c[0], 0.0, c[1]), "LYW_Cart_%d" % int(float(c[1]) * 10.0), c[2])
	add_lamps(root, LAMPS, "LYS_Lamp")


func _build_plants() -> void:
	var root := group("Plants")
	_planters(root, PLANTERS)
	for i in range(TREES.size()):
		var x := float(TREES[i][1])
		var ground := GRASS if float(TREES[i][2]) > 0.0 else 0.0
		plant_tree(root, TREES[i][0], Vector2(x, TREES[i][2]), fposmod(x * 53.0, 360.0), 0.85 if TREES[i][0] == "bamboo_cluster" else 0.9, "LYWTree_%d" % i, func(q: Vector2) -> float:
			var h := plant_height(q)
			return ground if is_nan(h) else h)
	var beds := PlantBeds.new(65, plant_height)
	for r: Array in PLANTERS:
		beds.fill(Rect2(r[0], r[2], float(r[1]) - float(r[0]), float(r[3]) - float(r[2])), 10 if float(r[1]) - float(r[0]) > 2.0 else 6, PlantBeds.SHRUB)
	beds.fill(Rect2(X0 + 4.0, WALL_Z, X1 - X0 - 4.0, 21.4), 300, PlantBeds.SHADE + PlantBeds.SHRUB)
	beds.fill(Rect2(X0 + 8.0, GRASS_Z + 0.3, X1 - X0 - 8.0, 1.0), 80, PlantBeds.MEADOW + PlantBeds.SHRUB)
	beds.fill(Rect2(X0 + 8.0, GRASS_Z + 1.3, X1 - X0 - 8.0, 6.5), 120, PlantBeds.MEADOW + PlantBeds.SHRUB)
	beds.commit(root)
	var skip := func(q: Vector2) -> bool: return is_nan(plant_height(q)) or in_planter(PLANTERS, q)
	CragFlora.meadow(root, Rect2(X0 + 4.0, WALL_Z, X1 - X0 - 4.0, 21.5), 0.0, 3.0, 65, skip, 0.2, plant_height)
	CragFlora.meadow(root, Rect2(X0 + 6.0, GRASS_Z, X1 - X0 - 6.0, 9.0), 0.0, 4.5, 66, skip, 0.2, plant_height)
