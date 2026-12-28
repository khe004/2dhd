class_name RegionLuoyangSquare
extends WoodedRegion

## 洛阳重做的样板：中央广场、南大街和去北街的长坡（看板 #62）。坐标和 assets_build/60_luoyang_layout 的大图一致，原点是广场街面正中。
## 现在只能用 --capture-follow 的 sq_* 机位和 --measure-square 进来看，正式的洛阳还是 region_luoyang_city.gd；整座城做完再换。
## 南大街 -1.05 → 广场 -0.45 → 街面 0 → 铺面台基 0.3 到 0.9 → 长坡 → 北街 4.0。

const GLB := "ly_square.glb"
const STREET := 0.0
const SQUARE := -0.45
const SOUTH := -1.05
const BANK := -1.25 # 广场两边和南边的草坡
const TOP := 4.0
const X_END := 46.0 # 东西两头多铺一截，走到边上不露底
const WALK_X := 28.4
const ROAD_Z := Vector2(-3.6, 1.0)

## 铺面：部件、正中 x、墙面 z、台基高、台基宽、踏步半宽、半面宽、进深
const SHOPS := [
	["LYS_Inn", -20.0, -6.4, 0.45, 1.0, 1.6, 5.5, 5.4],
	["LYS_Academy", -9.0, -7.2, 0.9, 1.6, 1.4, 3.6, 5.0],
	["LYS_Wuguan", 13.2, -6.6, 0.6, 1.4, 2.0, 5.0, 5.2],
	["LYS_Tavern", 24.0, -6.2, 0.3, 1.0, 1.6, 3.6, 5.0],
]
const SQUARE_STAIRS := [Vector2(-13.0, 1.8), Vector2(0.0, 3.2), Vector2(13.0, 1.8)] # 正中 x、半宽
const SOUTH_STAIR := Vector2(10.2, 8.8)
const SLOPE_X := 2.6
## 去北街的三段台阶：低的一头 z、高的一头 z、低处高度、高处高度
const SLOPE := [[-5.9, -9.5, 0.0, 1.3], [-11.5, -15.1, 1.3, 2.6], [-17.1, -20.7, 2.6, 4.0]]
const SLOPE_END := -11.2 # 样板只开到第一个平台
## 坡两边的台地：南沿 z、北沿 z、高度
const TERRACES := [[-12.5, -16.0, 1.2], [-16.0, -20.5, 2.6]]

const LAMPS := [
	Vector3(-24.0, 0.0, 0.3), Vector3(24.0, 0.0, 0.3), Vector3(-4.2, SQUARE, 2.6), Vector3(4.2, SQUARE, 2.6), Vector3(-18.8, SQUARE, 2.6), Vector3(18.8, SQUARE, 2.6),
	Vector3(-4.2, SQUARE, 7.6), Vector3(4.2, SQUARE, 7.6), Vector3(-4.2, SOUTH, 12.6), Vector3(4.2, SOUTH, 12.6), Vector3(-4.2, SOUTH, 18.4), Vector3(4.2, SOUTH, 18.4),
]
const TREES := [
	["fol_maple_full", -13.6, -11.0], ["fol_maple_sapling", 5.6, -10.6], ["fol_maple_lean", 19.4, -10.6], ["fol_maple_full", -28.4, -9.8], ["fol_maple_sapling", -4.3, -10.8], ["bamboo_cluster", -4.6, -8.4], ["fol_maple_full", 30.6, -9.6],
	["fol_maple_sapling", -34.0, -14.2], ["fol_maple_lean", -24.6, -14.4], ["fol_maple_sapling", -6.5, -14.4], ["fol_maple_sapling", 6.5, -14.4], ["fol_maple_lean", 26.6, -14.4], ["fol_maple_sapling", 37.0, -14.2],
	["fol_maple_full", -17.0, -18.4], ["fol_pine_young", -9.4, -18.6], ["fol_maple_full", 10.0, -18.4], ["fol_pine_young", 19.0, -18.6], ["fol_maple_full", 31.0, -18.4], ["fol_maple_full", -30.0, -18.4], ["fol_maple_full", 42.0, -18.0], ["fol_maple_full", -42.0, -18.0],
	["fol_willow_weeping", -25.0, 13.4], ["fol_willow_weeping", 25.0, 13.4], ["fol_maple_sapling", -22.4, 3.0], ["fol_maple_sapling", 22.4, 3.0], ["fol_maple_sapling", -28.6, 4.6], ["fol_maple_sapling", 28.6, 4.6], ["fol_maple_sapling", -19.4, 14.4], ["fol_maple_sapling", 19.4, 14.4],
]
## 街面上的石花坛：x0、x1、z0、z1、脚下高度。靠墙根，不挡路
const PLANTERS := [
	[-14.2, -12.9, -6.0, -5.3, STREET], [-5.1, -3.6, -6.6, -5.6, STREET], [6.9, 7.9, -6.6, -5.5, STREET], [18.7, 19.9, -6.4, -5.4, STREET],
	[-18.0, -15.6, 7.6, 8.3, SQUARE], [-12.6, -10.2, 7.6, 8.3, SQUARE], [6.0, 8.4, 7.6, 8.3, SQUARE], [15.2, 17.6, 7.6, 8.3, SQUARE],
]
## 站着的人：贴图、位置、朝向（0 朝镜头 1 左 2 右 3 背面）
const PEOPLE := [
	["npc_ly_elder_woman", Vector3(-9.0, SQUARE, 5.5), 1], ["npc_ly_martial_wanderer", Vector3(-16.6, 0.0, -2.8), 0], ["npc_ly_scholar_walker", Vector3(-6.4, 0.0, -3.4), 1], ["npc_ly_elder_man", Vector3(5.0, 0.0, -3.4), 3],
	["npc_ly_townswoman", Vector3(-5.6, SQUARE, 3.9), 3], ["npc_ly_traveling_merchant", Vector3(10.4, SQUARE, 6.0), 0], ["npc_civ_05", Vector3(15.6, 0.0, -2.9), 1], ["npc_civ_04", Vector3(24.5, 0.0, -3.7), 2],
	["npc_ly_vendor_fruit", Vector3(-6.5, SQUARE, 2.02), 0], ["npc_ly_vendor_snack", Vector3(7.0, SQUARE, 2.02), 0], ["npc_ly_vendor_silk", Vector3(-28.6, 0.0, -5.05), 0], ["npc_civ_03", Vector3(8.0, SQUARE, 3.9), 3],
]
## 走来走去的人，都在街面上（高度 0）
const WALKERS := [
	{"id": "porter", "sheet": "npc_civ_01_sheet.png", "normal": "npc_civ_01_normal.png", "speed": 1.3, "waypoints": [Vector3(-26.0, 0.0, -0.6), Vector3(26.0, 0.0, -0.6), Vector3(26.0, 0.0, -1.4), Vector3(-26.0, 0.0, -1.4)]},
	{"id": "merchant", "sheet": "npc_civ_02_sheet.png", "normal": "npc_civ_02_normal.png", "speed": 1.15, "waypoints": [Vector3(20.0, 0.0, -2.2), Vector3(-24.0, 0.0, -2.2), Vector3(-24.0, 0.0, -1.8), Vector3(20.0, 0.0, -1.8)]},
	{"id": "elder", "sheet": "npc_civ_07_sheet.png", "normal": "npc_civ_07_normal.png", "speed": 0.95, "waypoints": [Vector3(-3.0, 0.0, 0.2), Vector3(18.0, 0.0, 0.2), Vector3(18.0, 0.0, -0.2), Vector3(-3.0, 0.0, -0.2)]},
]
const OCCLUDERS := ["LYSTree_*", "LYS_Paifang*", "LYS_FlagPole*", "LYS_Well*", "LYSHouse_*", "LYS_Lamp_*", "SceneSign_lys_flag_*", "SceneSign_lys_plaque_inn", "SceneSign_lys_plaque_shuyuan", "SceneSign_lys_plaque_wuguan"] # 洛阳匾跟着牌坊淡，不能单独再登记
const COUNTER_K := 0.8 # 柜台压矮一点，露出后面的摊主
const PAPER := ["lys_shop_door", "lys_shop_window", "wt_window"] # 夜里从里面透光的门窗

var ambient: TownAmbient
var _glow: Array[StandardMaterial3D] = []


static func slope_height(z: float) -> float:
	for s: Array in SLOPE:
		if z > float(s[0]):
			return float(s[2])
		if z >= float(s[1]):
			return MountainKit.stairs_height(z, s[0], s[2], s[1], s[3])
	return TOP


static func step_front(s: Array) -> float:
	return float(s[2]) + float(s[4]) + maxf(0.3, float(s[3]) * 2.1)


static func sample_walkable_height(p: Vector2, _is_upper_layer: bool = false) -> float:
	if absf(p.x) <= SLOPE_X - 0.2 and p.y < -5.2:
		return slope_height(p.y) if p.y >= SLOPE_END else -999.0
	for s: Array in SHOPS:
		var zf := float(s[2]) + float(s[4])
		if absf(p.x - float(s[1])) <= float(s[5]) - 0.1 and p.y <= step_front(s) and p.y > zf:
			return MountainKit.stairs_height(p.y, step_front(s), 0.0, zf, s[3])
		if absf(p.x - float(s[1])) <= float(s[6]) + 0.2 and p.y <= zf:
			return float(s[3]) if p.y >= float(s[2]) + 0.25 else -999.0
	if p.y < -5.3 or absf(p.x) > WALK_X:
		return -999.0
	if p.y <= 1.0:
		return STREET
	if p.y <= SOUTH_STAIR.y:
		if absf(p.x) > 19.7 or (p.y > 8.4 and absf(p.x) > 3.0):
			return -999.0
		for s: Vector2 in SQUARE_STAIRS:
			if p.y < 2.0 and absf(p.x - s.x) <= s.y:
				return MountainKit.stairs_height(p.y, 2.0, SQUARE, 1.0, STREET)
		return SQUARE
	if absf(p.x) > 3.0 or p.y > 24.0:
		return -999.0
	return MountainKit.stairs_height(p.y, SOUTH_STAIR.x, SOUTH, SOUTH_STAIR.y, SQUARE)


## 种花草的地方有多高；铺了石板的地方返回 NAN
static func plant_height(p: Vector2) -> float:
	for r: Array in PLANTERS:
		if p.x > float(r[0]) + 0.1 and p.x < float(r[1]) - 0.1 and p.y > float(r[2]) + 0.05 and p.y < float(r[3]) - 0.05:
			return float(r[4]) + 0.34
	if p.y > 8.75:
		return BANK if absf(p.x) > 5.4 or (p.y < 10.1 and absf(p.x) > 3.8) else NAN
	if p.y > 1.05:
		return -0.55 if absf(p.x) > 20.3 else NAN
	if p.y > -5.4 or absf(p.x) < SLOPE_X + 0.5:
		return NAN
	for s: Array in SHOPS:
		if absf(p.x - float(s[1])) < float(s[6]) + 0.55 and p.y > float(s[2]) - float(s[7]) - 0.4:
			return NAN
	if p.x > -30.6 and p.x < -26.0 and p.y > -7.6:
		return NAN # 布摊后面留空，别从摊主头上冒出一丛
	for t: Array in TERRACES:
		if p.y < float(t[0]) - 0.55 and p.y > float(t[1]) + 0.02:
			return float(t[2])
	return 0.0 if p.y > -12.45 else NAN


func build() -> Dictionary:
	begin("Region_C01_LuoyangSquare", "RegionC01SquareCollisions", OCCLUDERS)
	tree_prefixes = ["LYSTree"]
	faint = {"LYS_Paifang": 0.15}
	_build_ground()
	_build_shops()
	_build_props()
	_build_plants()
	_build_people()
	_light_paper()
	return result()


func set_dusk(dusk: bool) -> void:
	super.set_dusk(dusk)
	for m in _glow:
		m.emission_energy_multiplier = (2.0 if m.resource_name.contains("lantern") else 1.7) if dusk else (0.12 if m.resource_name.contains("lantern") else 0.0)


# ---------------------------------------------------------------- 地面

func _slab(root: Node3D, node_name: String, x0: float, x1: float, z0: float, z1: float, y: float, mat: Material, thick: float = 0.3) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = Vector3(x1 - x0, thick, z1 - z0)
	mi.mesh = bm
	mi.material_override = mat
	mi.position = Vector3((x0 + x1) * 0.5, y - thick * 0.5, (z0 + z1) * 0.5)
	mi.layers = WaterSystem.LAYER_ABOVE_WATER
	root.add_child(mi)


func _build_ground() -> void:
	var g := group("Ground")
	var kit := MountainKit.new(g, collision_root, 23)
	var road := MountainKit.world_material("lys_road", 3, Color.WHITE)
	var side := MountainKit.world_material("lys_road_side", 3, Color.WHITE)
	var turf := CragFlora.mountain_ground(GroundBlend.make_material([], 5.0, 0.35))
	region_world_mats.append(turf)
	# 街面：中间石板路，北边一条青砖人行道
	_slab(g, "Street", -X_END, X_END, ROAD_Z.x, 0.72, STREET, road)
	_slab(g, "StreetSide", -X_END, X_END, -5.45, ROAD_Z.x - 0.24, STREET, side)
	kit.edging([Vector2(-X_END, ROAD_Z.x - 0.12), Vector2(X_END, ROAD_Z.x - 0.12)], STREET)
	# 广场：青砖底，正中石板路横竖两条
	_slab(g, "SquareWest", -20.0, -3.2, 1.0, 8.7, SQUARE, side)
	_slab(g, "SquareEast", 3.2, 20.0, 1.0, 8.7, SQUARE, side)
	_slab(g, "SquareRoad", -2.96, 2.96, 1.0, 8.8, SQUARE, road)
	for s: float in [-1.0, 1.0]:
		kit.edging([Vector2(s * 3.08, 2.2), Vector2(s * 3.08, 8.6)], SQUARE)
	# 街面和广场之间的矮墙、石栏、三处踏步
	var x := -20.0
	for s: Vector2 in SQUARE_STAIRS:
		_ledge(kit, x, s.x - s.y - MountainKit.CHEEK_W, 1.0, SQUARE, STREET, 0.86)
		kit.stairs(s.x - s.y, s.x + s.y, 2.0, SQUARE, 1.0, STREET)
		_slab(g, "StairHead", s.x - s.y - MountainKit.CHEEK_W, s.x + s.y + MountainKit.CHEEK_W, 0.7, 1.0, STREET, road)
		x = s.x + s.y + MountainKit.CHEEK_W
	_ledge(kit, x, 20.0, 1.0, SQUARE, STREET, 0.86)
	for s: float in [-1.0, 1.0]: # 广场东西两头，街面直接落到草地
		_ledge(kit, minf(s * 20.0, s * X_END), maxf(s * 20.0, s * X_END), 1.0, -0.6, STREET, 0.86)
		kit.cope_line(Vector3(s * 20.05, SQUARE - 0.12, 1.1), Vector3(s * 20.05, SQUARE - 0.12, 8.7))
		_ledge(kit, minf(s * (3.2 + MountainKit.CHEEK_W), s * 20.2), maxf(s * (3.2 + MountainKit.CHEEK_W), s * 20.2), 8.8, BANK, SQUARE, 8.62)
		box_col(Vector3(s * 20.2, 0.2, 4.8), Vector3(0.4, 1.6, 7.8))
	# 南大街
	kit.stairs(-3.2, 3.2, SOUTH_STAIR.x, SOUTH, SOUTH_STAIR.y, SQUARE)
	_slab(g, "SouthRoad", -3.2, 3.2, SOUTH_STAIR.x - 0.3, 32.0, SOUTH, road)
	for s: float in [-1.0, 1.0]:
		_slab(g, "SouthSide", minf(s * 3.44, s * 5.2), maxf(s * 3.44, s * 5.2), SOUTH_STAIR.x, 32.0, SOUTH, side)
		kit.edging([Vector2(s * 3.32, SOUTH_STAIR.x), Vector2(s * 3.32, 32.0)], SOUTH)
		kit.edging([Vector2(s * 5.3, SOUTH_STAIR.x), Vector2(s * 5.3, 32.0)], SOUTH)
		box_col(Vector3(s * 3.35, SOUTH + 0.7, 17.4), Vector3(0.2, 1.5, 14.4))
	# 草地
	_slab(g, "BankWest", -X_END, -20.0, 0.9, 8.75, -0.55, turf)
	_slab(g, "BankEast", 20.0, X_END, 0.9, 8.75, -0.55, turf)
	_slab(g, "BankSouthWest", -X_END, -3.3, 8.6, 32.0, BANK, turf)
	_slab(g, "BankSouthEast", 3.3, X_END, 8.6, 32.0, BANK, turf)
	for s: float in [-1.0, 1.0]:
		_ledge(kit, minf(s * 20.0, s * X_END), maxf(s * 20.0, s * X_END), 8.75, BANK, -0.55, INF)
	_slab(g, "Yard", -X_END, X_END, -12.6, -5.45, -0.01, turf)
	# 去北街的长坡
	for i in range(SLOPE.size()):
		var s: Array = SLOPE[i]
		kit.stairs(-SLOPE_X, SLOPE_X, s[0], s[2], s[1], s[3], true)
		if i > 0:
			_slab(g, "Landing", -SLOPE_X - 0.46, SLOPE_X + 0.46, s[0], SLOPE[i - 1][1], s[2], road, 2.8)
			for e: float in [-1.0, 1.0]:
				kit.rail(Vector3(e * (SLOPE_X + 0.23), s[2], s[0]), Vector3(e * (SLOPE_X + 0.23), s[2], SLOPE[i - 1][1]))
	box_col(Vector3(0.0, 2.2, SLOPE_END - 0.3), Vector3(6.4, 3.0, 0.4))
	var low := 0.0
	for t: Array in TERRACES + [[-20.5, -40.0, TOP]]:
		for e: float in [-1.0, 1.0]:
			var a := minf(e * (SLOPE_X + 0.46), e * X_END)
			var b := maxf(e * (SLOPE_X + 0.46), e * X_END)
			kit.wall(a, b, float(t[0]), low - 0.1, t[2])
			_slab(g, "Terrace", a, b, float(t[1]), float(t[0]) - 0.5, float(t[2]) - 0.01, turf if float(t[2]) < TOP else side)
		low = float(t[2])
	_slab(g, "NorthRoad", -SLOPE_X - 0.46, SLOPE_X + 0.46, -40.0, -20.7, TOP, road, 3.0)
	# 铺面的踏步
	for s: Array in SHOPS:
		kit.stairs(float(s[1]) - float(s[5]), float(s[1]) + float(s[5]), step_front(s), STREET, float(s[2]) + float(s[4]), s[3])
	kit.commit()


## 矮挡墙加石栏。rail_z 是石栏中线，INF 表示只要墙
func _ledge(kit: MountainKit, x0: float, x1: float, z: float, y0: float, y1: float, rail_z: float) -> void:
	kit.wall(x0, x1, z, y0 - 0.15, y1, 0.34)
	if is_finite(rail_z):
		kit.rail(Vector3(x0 + 0.13, y1 + 0.02, rail_z), Vector3(x1 - 0.13, y1 + 0.02, rail_z))


# ---------------------------------------------------------------- 铺面和街上的东西

func _part(root: Node3D, part: String, pos: Vector3, node_name: String = "", yaw: float = 0.0, scl: Vector3 = Vector3.ONE) -> Node3D:
	var n := GlbLoader.instantiate_kit_part(GLB, part, root, pos, Vector3(0.0, yaw, 0.0), scl, part if node_name == "" else node_name)
	MountainKit.own_part(n)
	return n


func _build_shops() -> void:
	var root := group("Shops")
	for s: Array in SHOPS:
		var at := Vector3(s[1], s[3], s[2])
		_part(root, s[0], at)
		box_col(at + Vector3(0.0, 1.5, -float(s[7]) * 0.5), Vector3(float(s[6]) * 2.0 + 0.3, 3.4, float(s[7])))
		for e: float in [-1.0, 1.0]: # 台基两头：踏步以外的正面不能迈上去，也不能从上面走下来
			var w := float(s[6]) + 0.45 - float(s[5]) - MountainKit.CHEEK_W
			box_col(Vector3(float(s[1]) + e * (float(s[5]) + MountainKit.CHEEK_W + w * 0.5), float(s[3]) * 0.5 + 0.7, float(s[2]) + float(s[4]) * 0.5), Vector3(w, float(s[3]) + 1.4, float(s[4])))
	for x: float in [-10.3, -7.7]: # 书院前廊的柱子
		cyl_col(Vector3(x, 0.9, -6.05), 0.22, 2.0)
	# 匾额挂在檐口外面
	SceneSign.board(root, "lys_plaque_inn", Vector3(-20.0, 0.45 + 2.72, -5.2), Vector3(-6.0, 0.0, 0.0))
	SceneSign.board(root, "lys_plaque_shuyuan", Vector3(-9.0, 0.9 + 2.62, -5.72), Vector3(-6.0, 0.0, 0.0))
	SceneSign.board(root, "lys_plaque_wuguan", Vector3(13.2, 0.6 + 3.1, -6.1), Vector3(-6.0, 0.0, 0.0))
	# 匾挂在牌坊下面，跟着一起淡出
	SceneSign.board(_part(root, "LYS_Paifang", Vector3(0.0, 0.0, -5.4)), "lys_plaque_luoyang", Vector3(0.0, 4.27, 0.14))
	for px: float in [-3.75, -1.95, 1.95, 3.75]:
		box_col(Vector3(px, 1.0, -5.4), Vector3(0.68, 2.0, 1.0))
	# 北街一排、南边两座民居，都只当街景
	var houses := [["LYS_HouseA", -36.0, -27.0, TOP], ["LYS_HouseB", -26.0, -27.6, TOP], ["LYS_HouseA", -15.6, -27.0, TOP], ["LYS_HouseB", -6.4, -28.0, TOP], ["LYS_HouseB", 7.0, -28.0, TOP], ["LYS_HouseA", 16.4, -27.0, TOP], ["LYS_HouseB", 26.4, -27.6, TOP], ["LYS_HouseA", 36.4, -27.0, TOP],
		["LYS_HouseA", -12.0, 19.6, SOUTH], ["LYS_HouseB", 12.0, 19.6, SOUTH], ["LYS_HouseB", -34.8, -6.6, 0.0], ["LYS_HouseA", 33.6, -6.4, 0.0], ["LYS_HouseA", 43.0, -6.8, 0.0], ["LYS_HouseA", -43.6, -6.4, 0.0]]
	for i in range(houses.size()):
		_part(root, houses[i][0], Vector3(houses[i][1], houses[i][3], houses[i][2]), "LYSHouse_%d" % i)


func _build_props() -> void:
	var root := group("Props")
	_part(root, "LYS_Notice", Vector3(5.7, 0.0, -5.0))
	box_col(Vector3(5.7, 1.0, -5.0), Vector3(2.8, 2.0, 0.6))
	_part(root, "LYS_Well", Vector3(-10.4, SQUARE, 5.3))
	cyl_col(Vector3(-10.4, SQUARE, 5.3), 1.0, 1.2)
	MountainKit.own_part(GlbLoader.instantiate_kit_part("wd_taiji.glb", "WT_WeaponRack", root, Vector3(9.5, 0.6, -6.05), Vector3.ZERO, Vector3(0.78, 0.86, 0.8), "LYS_Rack"), true)
	for x: float in [10.55, 15.85]:
		_part(root, "LYS_DrumStone", Vector3(x, 0.0, -4.5), "LYS_DrumStone_%d" % int(x))
		box_col(Vector3(x, 0.6, -4.5), Vector3(0.7, 1.2, 0.9))
	for c: Array in [[9.4, 6.9, SQUARE, 0.0], [-18.0, 6.4, SQUARE, 180.0], [-4.35, 21.6, SOUTH, 90.0]]:
		_part(root, "LYS_Cart", Vector3(c[0], c[2], c[1]), "LYS_Cart_%d" % int(c[1] * 10.0), c[3])
		box_col(Vector3(c[0], float(c[2]) + 0.6, c[1]), Vector3(2.6, 1.2, 1.1), c[3])
	for j: Array in [[-14.9, -4.75, 0.0], [-25.0, -4.75, 0.0], [20.9, -4.7, 0.0], [27.4, -4.7, 0.0], [18.6, 7.0, SQUARE]]:
		_part(root, "LYS_Jars", Vector3(j[0], j[2], j[1]), "LYS_Jars_%d" % int(j[0] * 10.0))
		cyl_col(Vector3(j[0], j[2], float(j[1]) + 0.15), 0.62, 0.9)
	for c: Array in [[12.6, 7.1, SQUARE], [-14.0, 7.0, SQUARE], [4.4, 20.6, SOUTH], [-26.4, -4.7, 0.0]]:
		_part(root, "LYS_Crates", Vector3(c[0], c[2], c[1]), "LYS_Crates_%d" % int(c[0] * 10.0))
		box_col(Vector3(c[0], float(c[2]) + 0.6, c[1]), Vector3(1.5, 1.2, 0.8))
	for t: Array in [[-17.0, -5.05, 0.0], [26.0, -4.6, 0.0]]:
		_part(root, "LYS_Table", Vector3(t[0], t[2], float(t[1]) + 0.7), "LYS_Table_%d" % int(t[0]))
		box_col(Vector3(t[0], 0.4, float(t[1]) + 0.7), Vector3(1.9, 0.8, 1.0))
	# 有棚的摊子放在街的西头；广场上的只用矮柜台，不挡街面上的人
	_part(root, "LYS_StallBlue", Vector3(-28.6, 0.0, -4.4)).scale.y = 0.88
	box_col(Vector3(-28.6, 0.6, -4.25), Vector3(3.2, 1.2, 0.9))
	for s: Array in [["LYS_CounterOchre", -6.5], ["LYS_CounterRed", 7.0]]:
		_part(root, s[0], Vector3(s[1], SQUARE, 2.5)).scale.y = COUNTER_K
		box_col(Vector3(s[1], SQUARE + 0.6, 2.68), Vector3(4.4, 1.2, 0.8))
		for e: float in [-1.0, 1.0]: # 柜台后面只站摊主，两头堵上
			box_col(Vector3(float(s[1]) + e * 2.1, SQUARE + 0.6, 1.65), Vector3(0.2, 1.2, 1.3))
	var goods := _sprite_mat("lys_goods")
	var sundries := _sprite_mat("lys_sundries")
	for q: Array in [[-7.5, 0], [-5.5, 0], [6.0, 2], [8.05, 2]]:
		_cell(root, goods, q[1], Vector3(q[0], SQUARE + 0.79 * COUNTER_K, 2.72))
	for q: Array in [[-29.6, 1], [-27.6, 1]]:
		_cell(root, goods, q[1], Vector3(q[0], 0.79 * 0.88, -4.1))
	for q: Array in [[-9.1, 1, 2.3, SQUARE], [9.6, 1, 2.3, SQUARE], [19.0, 3, -4.9, 0.0], [-13.55, 2, -4.95, 0.0], [21.9, 0, -4.85, 0.0]]:
		_cell(root, sundries, q[1], Vector3(q[0], q[3], q[2]))
	# 布棚、灯笼、酒旗
	_part(root, "LYS_AwningOchre", Vector3(-16.9, 0.45, -6.4), "LYS_AwningInn").scale = Vector3(0.9, 0.92, 0.7)
	_part(root, "LYS_AwningBlue", Vector3(21.7, 0.3, -6.2), "LYS_AwningTavern").scale = Vector3(0.75, 0.9, 0.75)
	for l: Array in [[-22.4, 3.0, -5.15], [-17.6, 3.0, -5.15], [-11.3, 3.75, -5.4], [-6.7, 3.75, -5.4], [10.4, 3.9, -5.7], [16.0, 3.9, -5.7], [22.6, 3.0, -5.4], [25.4, 3.0, -5.4], [-3.0, 3.0, -5.25], [3.0, 3.0, -5.25]]:
		_part(root, "LYS_Lantern", Vector3(l[0], l[1], l[2]), "LYS_Lantern_%d" % int(l[0] * 10.0))
	for x: float in [-20.0, -9.0, 13.2, 24.0]:
		add_light(root, Vector3(x, 2.5, -4.2), 8.0)
	add_light(root, Vector3(0.0, 2.6, -4.0), 9.0)
	add_light(root, Vector3(0.0, 3.6, -10.4), 9.0)
	add_light(root, Vector3(5.7, 2.0, -3.6), 5.0)
	for f: Array in [[-13.6, "lys_flag_inn", -4.7], [20.0, "lys_flag_wine", -4.8]]:
		_part(root, "LYS_FlagPole", Vector3(f[0], 0.0, f[2]), "LYS_FlagPole_%d" % int(f[0]))
		SceneSign.board(root, f[1], Vector3(float(f[0]) + 0.42, 2.40, f[2]))
		cyl_col(Vector3(f[0], 0.0, f[2]), 0.22, 2.0)
	add_lamps(root, LAMPS, "LYS_Lamp")


func _sprite_mat(prefix: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.resource_name = prefix
	m.albedo_texture = TextureLoader.load_tex(prefix + "_albedo.png")
	m.normal_enabled = true
	m.normal_texture = TextureLoader.load_tex(prefix + "_normal.png")
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.roughness = 0.9
	return m


## 货物小图：一行四格，每格 64 像素，按统一像素密度摆，不缩放
func _cell(root: Node3D, mat: StandardMaterial3D, cell: int, foot: Vector3) -> void:
	const M := 64.0 * PlayerController.PIXEL_SIZE
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var u := float(cell) * 0.25
	for v: Array in [[-0.5, 1.0, 0.0, 0.0], [0.5, 1.0, 0.25, 0.0], [0.5, 0.0, 0.25, 1.0], [-0.5, 1.0, 0.0, 0.0], [0.5, 0.0, 0.25, 1.0], [-0.5, 0.0, 0.0, 1.0]]:
		st.set_normal(Vector3.BACK)
		st.set_tangent(Plane(1.0, 0.0, 0.0, 1.0))
		st.set_uv(Vector2(u + float(v[2]), v[3]))
		st.add_vertex(Vector3(float(v[0]) * M, float(v[1]) * M, 0.0))
	var mi := MeshInstance3D.new()
	mi.name = "Goods"
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.position = foot
	mi.layers = WaterSystem.LAYER_ABOVE_WATER
	root.add_child(mi)


# ---------------------------------------------------------------- 花木、人、灯光

func _build_plants() -> void:
	var root := group("Plants")
	var stone := MountainKit.world_material("stone_block", 3, Color(0.86, 0.85, 0.80))
	var soil := MountainKit.world_material("wd2_trail", 0, Color(0.72, 0.66, 0.58))
	for r: Array in PLANTERS:
		var y := float(r[4])
		_slab(root, "PlanterBody", r[0], r[1], r[2], r[3], y + 0.30, stone, 0.34)
		_slab(root, "PlanterSoil", float(r[0]) + 0.1, float(r[1]) - 0.1, float(r[2]) + 0.1, float(r[3]) - 0.1, y + 0.34, soil, 0.2)
		box_col(Vector3((float(r[0]) + float(r[1])) * 0.5, y + 0.4, (float(r[2]) + float(r[3])) * 0.5), Vector3(float(r[1]) - float(r[0]), 0.9, float(r[3]) - float(r[2])))
	for i in range(TREES.size()):
		var t: Array = TREES[i]
		var p := Vector2(t[1], t[2])
		var id: String = t[0]
		plant_tree(root, id, p, fposmod(p.x * 53.0 + p.y * 17.0, 360.0), 0.85 if id == "bamboo_cluster" else 1.0, "LYSTree_%d" % i, func(q: Vector2) -> float: return _ground_y(q))
	var beds := PlantBeds.new(62, plant_height)
	for r: Array in PLANTERS:
		beds.fill(Rect2(r[0], r[2], float(r[1]) - float(r[0]), float(r[3]) - float(r[2])), 7, PlantBeds.SHRUB)
	for t: Array in TERRACES:
		for e: float in [-1.0, 1.0]:
			beds.fill(Rect2(minf(e * 3.2, e * 44.0), float(t[1]) + 0.2, 40.8, float(t[0]) - float(t[1]) - 0.9), 90, PlantBeds.SHRUB)
	for e: float in [-1.0, 1.0]:
		beds.fill(Rect2(minf(e * 20.6, e * 40.0), 1.5, 19.4, 7.0), 130, PlantBeds.MEADOW + PlantBeds.SHRUB)
		beds.fill(Rect2(minf(e * 5.6, e * 34.0), 9.2, 28.4, 6.6), 110, PlantBeds.SHRUB)
		beds.fill(Rect2(minf(e * 5.6, e * 26.0), 20.4, 20.4, 6.0), 60, PlantBeds.MEADOW)
	beds.fill(Rect2(-40.0, -12.2, 80.0, 6.2), 90, PlantBeds.SHADE)
	beds.commit(root)
	var skip := func(q: Vector2) -> bool: return is_nan(plant_height(q)) or PLANTERS.any(func(r: Array) -> bool: return q.y < 8.4 and q.y > float(r[2]) - 0.2 and q.y < float(r[3]) + 0.2 and q.x > float(r[0]) - 0.2 and q.x < float(r[1]) + 0.2)
	CragFlora.meadow(root, Rect2(-X_END, 1.2, 25.6, 7.4), 0.0, 5.0, 3, skip, 0.2, plant_height)
	CragFlora.meadow(root, Rect2(20.4, 1.2, 25.6, 7.4), 0.0, 5.0, 4, skip, 0.2, plant_height)
	CragFlora.meadow(root, Rect2(-36.0, 9.0, 72.0, 16.0), 0.0, 4.0, 5, skip, 0.25, plant_height)
	CragFlora.meadow(root, Rect2(-X_END, -20.4, X_END * 2.0, 15.0), 0.0, 3.5, 6, skip, 0.2, plant_height)


## 树根用的地面高度：没有草土的地方按附近的台地算，不返回 NAN
static func _ground_y(q: Vector2) -> float:
	var y := plant_height(q)
	if not is_nan(y):
		return y
	return TOP if q.y < -20.5 else (2.6 if q.y < -16.0 else (1.2 if q.y < -12.5 else (0.0 if q.y < 1.0 else BANK)))


func _build_people() -> void:
	for i in range(PEOPLE.size()):
		add_idle_figure("Folk_%d" % i, PEOPLE[i][0], PEOPLE[i][1], PEOPLE[i][2])
	ambient = TownAmbient.new()
	ambient.specs = WALKERS
	add_child(ambient)
	ambient.setup(player)
	if ambient._leaf_particles != null: # 落叶范围原来按旧洛阳写的，这里以广场为中心
		ambient._leaf_particles.position = Vector3(0.0, 8.2, 2.0)
		ambient._leaf_particles.emission_box_extents = Vector3(31.5, 1.8, 18.0)


## 门窗的纸、灯笼的绸面换成能发光的材质，入夜亮起来
func _light_paper() -> void:
	var made := {}
	for mi: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or mi.material_override != null:
			continue
		for s in range(mi.mesh.get_surface_count()):
			var src := mi.get_active_material(s)
			if not src is ShaderMaterial:
				continue
			var key := src.resource_name
			var lantern := key.contains("lys_lantern")
			if not lantern and not PAPER.any(func(k: String) -> bool: return key.contains(k)):
				continue
			if not made.has(key):
				var m := StandardMaterial3D.new()
				m.resource_name = key + "_lit"
				m.albedo_texture = (src as ShaderMaterial).get_shader_parameter("albedo_tex")
				m.normal_enabled = true
				m.normal_texture = (src as ShaderMaterial).get_shader_parameter("normal_tex")
				m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				m.roughness = 0.9
				m.emission_enabled = true
				m.emission = Color.BLACK
				m.emission_operator = BaseMaterial3D.EMISSION_OP_ADD
				m.emission_texture = _paper_mask(m.albedo_texture, lantern)
				m.emission_energy_multiplier = 0.0
				made[key] = m
				_glow.append(m)
			mi.set_surface_override_material(s, made[key])


## 贴图里亮的部分是纸，只有它透光
static func _paper_mask(tex: Texture2D, all: bool) -> Texture2D:
	var img := tex.get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGB8)
	for y in range(img.get_height()):
		for x in range(img.get_width()):
			var c := img.get_pixel(x, y)
			var on := all or c.get_luminance() > 0.5
			img.set_pixel(x, y, Color(1.0, 0.36, 0.16) * c.get_luminance() * 2.2 if on and all else (Color(1.0, 0.70, 0.36) * c.get_luminance() if on else Color.BLACK))
	return ImageTexture.create_from_image(img)
