class_name RegionLuoyangCity
extends LuoyangBlock

## 洛阳城（区域 C01_luoyang_city）：这个文件搭中央广场、南大街和去北街的长坡（看板 #62），坐标和 assets_build/60_luoyang_layout 的大图一致，原点是广场街面正中。
## 北街、东市、西坊是挂在下面的分块（region_luoyang_north_street.gd、region_luoyang_east_market.gd、region_luoyang_west_ward.gd）。
## 街上能按 E 的地方和说的话在 luoyang_points.gd；出生点、出城口、三扇能进的门在 data/world_regions.json。
## 南大街 -1.05 → 广场 -0.45 → 街面 0 → 铺面台基 0.3 到 0.9 → 长坡 → 北街 4.0。

signal interaction_triggered(point_id: String)
signal enter_interior_requested(region_id: String, spawn_id: String)

const STREET := 0.0
const SQUARE := -0.45
const SOUTH := -1.05
const BANK := -1.25 # 广场两边和南边的草坡
const TOP := 4.0
const X_END := 29.0 # 东头接东市，西头接西坊
const TERRACE_WEST := -42.0 # 再往西是西坊的院子
const TERRACE_EAST := 77.5 # 北边的台地一直铺到东市城门边的城墙底下
const WALK_X := 28.4
const ROAD_Z := Vector2(-3.6, 1.0)

## 铺面：部件、正中 x、墙面 z、台基高、台基宽、踏步半宽、半面宽、进深
const SHOPS := [
	["LYS_Inn", -20.0, -6.4, 0.45, 1.0, 1.6, 5.5, 5.4],
	["LYS_Academy", -9.0, -10.2, 0.9, 1.6, 1.4, 3.6, 5.0],
	["LYS_Wuguan", 13.2, -10.8, 0.6, 1.4, 2.0, 5.0, 5.2],
	["LYS_Tavern", 24.0, -6.2, 0.3, 1.0, 1.6, 3.6, 5.0],
]
## 门前院子：x0、x1、北沿、南沿、高度。书院的竹院、武馆的练武场；客栈和酒肆贴着街，一前一后错开
const COURTS := [[-12.9, -5.1, -8.6, -5.45, STREET], [7.9, 18.5, -9.4, -5.45, STREET]]
const SQUARE_STAIRS := [Vector2(-13.0, 1.8), Vector2(0.0, 3.2), Vector2(13.0, 1.8)] # 正中 x、半宽
const SOUTH_STAIR := Vector2(10.2, 8.8)
const SLOPE_X := 2.6
## 去北街的三段台阶：低的一头 z、高的一头 z、低处高度、高处高度
const SLOPE := [[-5.9, -9.5, 0.0, 1.3], [-11.5, -15.1, 1.3, 2.6], [-17.1, -20.7, 2.6, 4.0]]
const SLOPE_END := -20.7 # 再往北归北街那一块
## 坡两边的台地：南沿 z、北沿 z、高度
const TERRACES := [[-12.5, -16.0, 1.2], [-16.0, -20.5, 2.6]]

## 坡下靠着台地的民居：从北街往南看，屋顶压在画面底边。都用矮的，不挡街上的人。零件、x、墙面 z、哪个文件
const SLOPE_HOUSES := [["LYC_CottageA", -28.0, -13.6, "lyn_court.glb"], ["LYC_CottageA", -17.6, -13.4, "lyn_court.glb"]]
const SLOPE_HOUSE_Y := 1.4

const LAMPS := [
	Vector3(-24.0, 0.0, 0.3), Vector3(24.0, 0.0, 0.3), Vector3(-4.2, SQUARE, 2.6), Vector3(4.2, SQUARE, 2.6), Vector3(-18.8, SQUARE, 2.6), Vector3(18.8, SQUARE, 2.6),
	Vector3(-4.2, SQUARE, 7.6), Vector3(4.2, SQUARE, 7.6), Vector3(-4.2, SOUTH, 12.6), Vector3(4.2, SOUTH, 12.6), Vector3(-4.2, SOUTH, 18.4), Vector3(4.2, SOUTH, 18.4),
]
const TREES := [
	["fol_maple_full", -13.6, -11.0], ["fol_maple_sapling", 5.6, -10.6], ["fol_maple_lean", 20.8, -13.6], ["fol_maple_full", -28.4, -9.8], ["fol_maple_sapling", -4.3, -10.8], ["bamboo_cluster", -4.6, -8.4], 
	["fol_maple_sapling", -39.4, -14.2], ["fol_maple_lean", -24.6, -14.4], ["fol_maple_sapling", 6.5, -14.4], ["fol_maple_lean", 26.6, -14.4],
	["fol_maple_full", -17.0, -18.4], ["fol_pine_young", -9.4, -18.6], ["fol_maple_full", 10.0, -18.4], ["fol_pine_young", 19.0, -18.6], ["fol_maple_full", 31.0, -18.4], ["fol_maple_full", -30.0, -18.4], ["fol_maple_full", 42.0, -18.0], ["fol_maple_full", 52.4, -18.2], ["fol_maple_lean", 40.9, -14.4], ["fol_maple_full", 59.4, -13.6], ["fol_maple_lean", 66.4, -14.4], ["fol_maple_full", 63.0, -18.2], ["fol_maple_full", 72.6, -18.2], ["bamboo_cluster", -12.1, -7.9], ["bamboo_cluster", -5.9, -7.9], ["fol_maple_full", -39.0, -18.0],
	["fol_willow_weeping", -25.0, 13.4], ["fol_willow_weeping", 25.0, 13.4], ["fol_maple_sapling", -22.4, 3.0], ["fol_maple_sapling", 22.4, 3.0], ["fol_maple_sapling", -27.4, 4.6], ["fol_maple_sapling", 27.4, 4.6], ["fol_maple_sapling", -19.4, 14.4], ["fol_maple_sapling", 19.4, 14.4],
]
## 街面上的石花坛：x0、x1、z0、z1、脚下高度。靠墙根，不挡路
const PLANTERS := [
	[-14.2, -12.9, -6.0, -5.3, STREET], [-5.1, -3.6, -6.6, -5.6, STREET], [6.9, 7.9, -6.6, -5.5, STREET], [18.7, 19.9, -6.4, -5.4, STREET],
	[-12.7, -11.4, -8.5, -7.3, STREET], [-6.6, -5.3, -8.5, -7.3, STREET],
	[-18.0, -15.6, 7.6, 8.3, SQUARE], [-12.6, -10.2, 7.6, 8.3, SQUARE], [6.0, 8.4, 7.6, 8.3, SQUARE], [15.2, 17.6, 7.6, 8.3, SQUARE],
]
## 站着的人：贴图、位置、朝向（0 朝镜头 1 左 2 右 3 背面）
const PEOPLE := [
	["npc_ly_elder_woman", Vector3(-9.0, SQUARE, 5.5), 1], ["npc_ly_martial_wanderer", Vector3(-16.6, 0.0, -2.8), 0], ["npc_ly_gu", Vector3(-6.6, 0.0, -3.4), 1], ["npc_ly_pei", Vector3(-7.9, 0.0, -3.4), 2], ["npc_ly_elder_man", Vector3(5.0, 0.0, -3.4), 3],
	["npc_ly_townswoman", Vector3(-5.6, SQUARE, 3.9), 3], ["npc_ly_traveling_merchant", Vector3(10.4, SQUARE, 6.0), 0], ["npc_civ_05", Vector3(15.6, 0.0, -2.9), 1], ["npc_civ_01", Vector3(14.7, 0.0, -7.0), 1], ["npc_civ_04", Vector3(24.5, 0.0, -3.7), 2],
	["npc_ly_vendor_fruit", Vector3(-6.5, SQUARE, 2.02), 0], ["npc_ly_vendor_snack", Vector3(7.0, SQUARE, 2.02), 0], ["npc_ly_vendor_silk", Vector3(-28.6, 0.1, -5.0), 0], ["npc_civ_03", Vector3(8.0, SQUARE, 3.9), 3],
]
## 走来走去的人，都在街面上（高度 0）
const WALKERS := [
	{"id": "porter", "sheet": "npc_civ_01_sheet.png", "normal": "npc_civ_01_normal.png", "speed": 1.3, "waypoints": [Vector3(-26.0, 0.0, -0.6), Vector3(26.0, 0.0, -0.6), Vector3(26.0, 0.0, -1.4), Vector3(-26.0, 0.0, -1.4)]},
	{"id": "constable", "sheet": "npc_ly_constable_sheet.png", "normal": "npc_ly_constable_normal.png", "speed": 1.15, "waypoints": [Vector3(20.0, 0.0, -2.2), Vector3(-24.0, 0.0, -2.2), Vector3(-24.0, 0.0, -1.8), Vector3(20.0, 0.0, -1.8)]},
	{"id": "scholar", "sheet": "npc_ly_scholar_walker_sheet.png", "normal": "npc_ly_scholar_walker_normal.png", "speed": 0.95, "waypoints": [Vector3(-3.0, 0.0, 0.2), Vector3(18.0, 0.0, 0.2), Vector3(18.0, 0.0, -0.2), Vector3(-3.0, 0.0, -0.2)]},
]
const OCCLUDERS := ["LYSTree_*", "LYS_Paifang*", "LYS_FlagPole*", "LYS_Well*", "LYSHouse_*", "LYS_Lamp_*", "LYC_*", "SceneSign_lys_flag_*", "SceneSign_lys_plaque_inn", "SceneSign_lys_plaque_shuyuan", "SceneSign_lys_plaque_wuguan"] # 洛阳匾跟着牌坊淡，不能单独再登记
const COUNTER_K := 0.8 # 柜台压矮一点，露出后面的摊主


var ambient: TownAmbient
var _dusk := -1
## 挂在下面的街区
var parts: Array[LuoyangBlock] = []
var points: LuoyangPoints


static func slope_height(z: float) -> float:
	for s: Array in SLOPE:
		if z > float(s[0]):
			return float(s[2])
		if z >= float(s[1]):
			return MountainKit.stairs_height(z, s[0], s[2], s[1], s[3])
	return TOP


static func sample_walkable_height(p: Vector2, _is_upper_layer: bool = false) -> float:
	if p.x < -40.0 or (p.x < -WALK_X and p.y > -12.0): # 先判西坊：窄巷比北街南沿还靠北
		return RegionLuoyangWestWard.sample_walkable_height(p - Vector2(RegionLuoyangWestWard.AT.x, RegionLuoyangWestWard.AT.z))
	if p.y < SLOPE_END:
		var y := RegionLuoyangNorthStreet.sample_walkable_height(p - Vector2(RegionLuoyangNorthStreet.AT.x, RegionLuoyangNorthStreet.AT.z))
		return y + RegionLuoyangNorthStreet.AT.y if y > -900.0 else y
	if p.x > WALK_X:
		return RegionLuoyangEastMarket.sample_walkable_height(p - Vector2(RegionLuoyangEastMarket.AT.x, RegionLuoyangEastMarket.AT.z))
	if absf(p.x) <= SLOPE_X - 0.2 and p.y < -5.2:
		return slope_height(p.y)
	for s: Array in SHOPS:
		var zf := float(s[2]) + float(s[4])
		if absf(p.x - float(s[1])) <= float(s[5]) - 0.1 and p.y <= step_front(s) and p.y > zf:
			return MountainKit.stairs_height(p.y, step_front(s), 0.0, zf, s[3])
		if absf(p.x - float(s[1])) <= float(s[6]) + 0.2 and p.y <= zf:
			return float(s[3]) if p.y >= float(s[2]) + 0.25 else -999.0
	var yard := court_height(COURTS, p) if p.y < -5.0 else -999.0
	if yard > -900.0:
		return yard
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
	if (absf(p.x) > X_END - 0.4 and p.y > -12.45) or p.x < TERRACE_WEST + 0.3:
		return NAN # 东市和西坊自己种
	for r: Array in PLANTERS:
		if p.x > float(r[0]) + 0.1 and p.x < float(r[1]) - 0.1 and p.y > float(r[2]) + 0.05 and p.y < float(r[3]) - 0.05:
			return float(r[4]) + 0.34
	if p.y > 31.5:
		return NAN # 草地南沿在 32，留出灌木的半径
	if p.y > 8.75:
		return BANK if absf(p.x) > 5.4 or (p.y < 10.1 and absf(p.x) > 3.8) else NAN
	if p.y > 1.05:
		return -0.55 if absf(p.x) > 20.3 else NAN
	if p.y > -5.4 or absf(p.x) < SLOPE_X + 0.5 or in_court(COURTS, p):
		return NAN
	for block: Array in [[RegionLuoyangEastMarket.SHOPS, RegionLuoyangEastMarket.AT], [RegionLuoyangWestWard.SHOPS, RegionLuoyangWestWard.AT]]:
		for s: Array in block[0]: # 往后退的铺面，后墙压到台地上
			if absf(p.x - block[1].x - float(s[1])) < float(s[6]) + 0.7 and p.y > block[1].z + float(s[2]) - float(s[7]) - 1.0:
				return NAN
	for h: Array in RegionLuoyangEastMarket.HOUSES:
		var c := Vector2(h[1], h[2]) + Vector2(RegionLuoyangEastMarket.AT.x, RegionLuoyangEastMarket.AT.z)
		if absf(p.x - c.x) < float(h[3]) + 0.3 and p.y > c.y - 5.4:
			return NAN
	for s: Array in SHOPS:
		if absf(p.x - float(s[1])) < float(s[6]) + 0.55 and p.y > float(s[2]) - float(s[7]) - 0.4:
			return NAN
	if p.x > -30.6 and p.x < -26.0 and p.y > -7.6:
		return NAN # 布摊后面留空，别从摊主头上冒出一丛
	for h: Array in SLOPE_HOUSES:
		if absf(p.x - float(h[1])) < 4.7 and p.y < float(h[2]) + 0.6 and p.y > float(h[2]) - 4.4:
			return NAN
	for t: Array in TERRACES:
		if p.y < float(t[0]) - 0.55 and p.y > float(t[1]) + 0.02:
			return float(t[2])
	return 0.0 if p.y > -12.45 else NAN


## 洛阳城里的光，顺序是春夏秋冬。石板、台阶占了大半个画面，全游戏那套秋光会把它们染成土黄、把白墙染黄，
## 春光又偏青。这里整年都往翠湖的夏天靠：太阳暖、影子不发青也不发黄
const SEASON_PALETTE := {
	"sun": [Color(1.00, 0.90, 0.75), Color(1.00, 0.89, 0.72), Color(1.00, 0.89, 0.74), Color(0.96, 0.95, 0.95)],
	"ambient": [Color(0.54, 0.54, 0.50), Color(0.51, 0.53, 0.49), Color(0.53, 0.53, 0.50), Color(0.55, 0.59, 0.66)],
	"night_sun": [Color(0.62, 0.66, 0.92), Color(0.56, 0.62, 0.88), Color(0.58, 0.62, 0.90), Color(0.52, 0.66, 0.96)],
	"sky_top": [Color(0.46, 0.55, 0.58), Color(0.43, 0.53, 0.54), Color(0.40, 0.46, 0.53), Color(0.46, 0.55, 0.68)],
	"sky_horizon": [Color(0.80, 0.80, 0.74), Color(0.76, 0.78, 0.72), Color(0.82, 0.77, 0.68), Color(0.80, 0.85, 0.90)],
	"fog": [Color(0.72, 0.73, 0.67), Color(0.67, 0.70, 0.64), Color(0.73, 0.69, 0.62), Color(0.73, 0.79, 0.86)],
}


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
	for part: LuoyangBlock in [RegionLuoyangNorthStreet.new(), RegionLuoyangEastMarket.new(), RegionLuoyangWestWard.new()]:
		part.player = player
		part.position = part.get("AT")
		add_child(part)
		var ctx: Dictionary = part.call("build")
		parts.append(part)
		_add_new(region_world_mats, ctx["world_materials"])
		_add_new(region_veg_mats, ctx["veg_materials"])
	points = LuoyangPoints.new()
	add_child(points)
	points.triggered.connect(interaction_triggered.emit)
	points.enter_requested.connect(enter_interior_requested.emit)
	return result()


func _exit_tree() -> void:
	_set_market_level(0.0)


# ---------------------------------------------------------------- 交互点（对话管理器经 WorldRouter 调用）、集市声

func get_nearby_point(p: Vector3) -> Dictionary:
	return points.nearby(p)


func interact_point(point_id: String) -> bool:
	points.interact(point_id)
	return true


## 集市的人声：广场上听得见一点，越往东市越响；上了北街、进了西坊只剩远远的一点
static func market_level(p: Vector3) -> float:
	if p.x < 0.0 or p.z < SLOPE_END:
		return 0.30
	return lerpf(0.30, 0.85, clampf((p.x - 14.0) / 20.0, 0.0, 1.0))


func _set_market_level(level: float, immediate: bool = false) -> void:
	var am := get_parent().get_node_or_null("AudioManager") as AudioManager
	if am != null:
		am.set_city_market_level(level, immediate)


func owns(n: Node) -> bool:
	return not parts.any(func(part: Node) -> bool: return part.is_ancestor_of(n))


func restore_occluders() -> void:
	get_occluder_fader().restore_all()
	for part in parts:
		part.get_occluder_fader().restore_all()


func sync_camera_occlusion(cam_pos: Vector3, hero_pos: Vector3, immediate: bool = true) -> Array[String]:
	var out := super.sync_camera_occlusion(cam_pos, hero_pos, immediate)
	if immediate: # 每帧的那次各块自己算
		for part in parts:
			out.append_array(part.sync_camera_occlusion(cam_pos, hero_pos, true))
	return out


# ---------------------------------------------------------------- 地面

func _build_ground() -> void:
	var g := group("Ground")
	var kit := MountainKit.new(g, collision_root, 23)
	var road := street_mat("lys_road", 0.54)
	var side := street_mat("lys_road_side", 0.42)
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
	for b: Array in [[1.0, 8.75, -0.5], [8.75, 32.0, BANK + 0.05]]: # 草坡东头是漕渠的石岸
		_slab(g, "CanalBank", X_END - 0.3, X_END, b[0], b[1], b[2], MountainKit.world_material("stone_block", 3, Color(0.86, 0.85, 0.80)), 2.4)
	# 去北街的长坡
	for i in range(SLOPE.size()):
		var s: Array = SLOPE[i]
		kit.stairs(-SLOPE_X, SLOPE_X, s[0], s[2], s[1], s[3], true)
		if i > 0:
			_slab(g, "Landing", -SLOPE_X - 0.46, SLOPE_X + 0.46, s[0], SLOPE[i - 1][1], s[2], road, 2.8)
			for e: float in [-1.0, 1.0]:
				kit.rail(Vector3(e * (SLOPE_X + 0.23), s[2], s[0]), Vector3(e * (SLOPE_X + 0.23), s[2], SLOPE[i - 1][1]))
	var low := 0.0
	for t: Array in TERRACES + [[-20.5, -21.0, TOP]]: # 最后一道是北街南边的挡土墙，街面由北街那一块铺
		for e: float in [-1.0, 1.0]:
			var a := minf(e * (SLOPE_X + 0.46), TERRACE_WEST if e < 0.0 else TERRACE_EAST)
			var b := maxf(e * (SLOPE_X + 0.46), TERRACE_WEST if e < 0.0 else TERRACE_EAST)
			kit.wall(a, b, float(t[0]), low - 0.1, t[2])
			if float(t[2]) < TOP:
				_slab(g, "Terrace", a, b, float(t[1]), float(t[0]) - 0.5, float(t[2]) - 0.01, turf)
		low = float(t[2])
	for t: Array in [[-12.3, -16.2, 1.2], [-16.0, -20.7, 2.6]]: # 台地西头的挡土墙
		_slab(g, "TerraceEnd", TERRACE_WEST - 0.3, TERRACE_WEST, float(t[1]), float(t[0]), float(t[2]) + 0.05, MountainKit.world_material("stone_block", 3, Color(0.86, 0.85, 0.80)), float(t[2]) + 0.2)
	_slab(g, "SlopeHead", -SLOPE_X - 0.46, SLOPE_X + 0.46, -23.2, -20.7, TOP - 0.004, road, 0.6)
	_pave_courts(g, kit, COURTS, side)
	# 铺面的踏步
	for s: Array in SHOPS:
		kit.stairs(float(s[1]) - float(s[5]), float(s[1]) + float(s[5]), step_front(s), STREET, float(s[2]) + float(s[4]), s[3])
	kit.commit()


# ---------------------------------------------------------------- 铺面和街上的东西

func _build_shops() -> void:
	var root := group("Shops")
	for s: Array in SHOPS:
		_shop(root, s)
	for x: float in [-10.3, -7.7]: # 书院前廊的柱子
		cyl_col(Vector3(x, 0.9, -9.05), 0.22, 2.0)
	# 匾额挂在檐口外面
	SceneSign.board(root, "lys_plaque_inn", Vector3(-20.0, 0.45 + 2.72, -5.2), Vector3(-6.0, 0.0, 0.0))
	SceneSign.board(root, "lys_plaque_shuyuan", Vector3(-9.0, 0.9 + 2.62, -8.72), Vector3(-6.0, 0.0, 0.0))
	SceneSign.board(root, "lys_plaque_wuguan", Vector3(13.2, 0.6 + 3.1, -10.3), Vector3(-6.0, 0.0, 0.0))
	# 匾挂在牌坊下面，跟着一起淡出
	SceneSign.board(_part(root, "LYS_Paifang", Vector3(0.0, 0.0, -5.4)), "lys_plaque_luoyang", Vector3(0.0, 4.27, 0.14))
	for px: float in [-3.75, -1.95, 1.95, 3.75]:
		box_col(Vector3(px, 1.0, -5.4), Vector3(0.68, 2.0, 1.0))
	# 南边和两头的民居，都只当街景
	var houses := [["LYS_HouseA", -12.0, 19.6, SOUTH], ["LYS_HouseB", 12.0, 19.6, SOUTH]]
	for h: Array in SLOPE_HOUSES:
		houses.append([h[0], h[1], h[2], SLOPE_HOUSE_Y, h[3]])
	for i in range(houses.size()):
		_part(root, houses[i][0], Vector3(houses[i][1], houses[i][3], houses[i][2]), "LYSHouse_%d" % i, 0.0, Vector3.ONE, houses[i][4] if houses[i].size() > 4 else GLB)


## 书院门口半截木栅栏，武馆临街两段矮墙，场子里摆石锁和木桩
func _build_courts(root: Node3D) -> void:
	for x: Vector2 in [Vector2(-12.9, -11.0), Vector2(-7.0, -5.1)]:
		_run(root, "LYC_Fence", Vector3(x.x, 0.0, -5.7), Vector3(x.y, 0.0, -5.7))
	for x: Vector2 in [Vector2(7.9, 10.2), Vector2(16.2, 18.5)]:
		_run(root, "LYC_Wall", Vector3(x.x, 0.0, -5.8), Vector3(x.y, 0.0, -5.8))
	for x: float in [7.9, 18.5]:
		_run(root, "LYC_Wall", Vector3(x, 0.0, -6.0), Vector3(x, 0.0, -11.0))
	for q: Array in [[10.1, -7.3], [16.9, -7.0]]: # 模型往左偏 0.29
		_wd(root, "cv_village.glb", "CV_Training", Vector3(q[0], 0.0, q[1]), Vector3.ZERO)
		box_col(Vector3(float(q[0]) - 0.29, 0.35, q[1]), Vector3(2.84, 0.7, 0.84))


func _build_props() -> void:
	var root := group("Props")
	_build_courts(root)
	_part(root, "LYS_Notice", Vector3(5.7, 0.0, -5.0))
	box_col(Vector3(5.7, 1.0, -5.0), Vector3(2.8, 2.0, 0.6))
	_part(root, "LYS_Well", Vector3(-10.4, SQUARE, 5.3))
	cyl_col(Vector3(-10.4, SQUARE, 5.3), 1.0, 1.2)
	MountainKit.own_part(GlbLoader.instantiate_kit_part("wd_taiji.glb", "WT_WeaponRack", root, Vector3(9.5, 0.6, -10.25), Vector3.ZERO, Vector3(0.78, 0.86, 0.8), "LYS_Rack"), true)
	for x: float in [10.55, 15.85]:
		_part(root, "LYS_DrumStone", Vector3(x, 0.0, -5.6), "LYS_DrumStone_%d" % int(x))
		box_col(Vector3(x, 0.6, -5.6), Vector3(0.7, 1.2, 0.9))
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
	_no_shadow(_part(root, "LYS_StallBlue", Vector3(-28.6, 0.0, -4.4)))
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
	for q: Array in [[-29.78, 1], [-27.42, 1]]:
		_cell(root, goods, q[1], Vector3(q[0], 0.79, -4.1))
	for q: Array in [[-9.1, 1, 2.3, SQUARE], [9.6, 1, 2.3, SQUARE], [19.0, 3, -4.9, 0.0], [-13.55, 2, -4.95, 0.0], [21.9, 0, -4.85, 0.0]]:
		_cell(root, sundries, q[1], Vector3(q[0], q[3], q[2]))
	# 布棚、灯笼、酒旗
	_part(root, "LYS_AwningOchre", Vector3(-16.9, 0.45, -6.4), "LYS_AwningInn").scale = Vector3(0.9, 0.92, 0.7)
	_part(root, "LYS_AwningBlue", Vector3(21.7, 0.3, -6.2), "LYS_AwningTavern").scale = Vector3(0.75, 0.9, 0.75)
	for l: Array in [[-22.4, 3.0, -5.15], [-17.6, 3.0, -5.15], [-11.3, 3.75, -8.4], [-6.7, 3.75, -8.4], [10.4, 3.9, -9.9], [16.0, 3.9, -9.9], [22.6, 3.0, -5.4], [25.4, 3.0, -5.4], [-3.0, 3.0, -5.25], [3.0, 3.0, -5.25]]:
		_part(root, "LYS_Lantern", Vector3(l[0], l[1], l[2]), "LYS_Lantern_%d" % int(l[0] * 10.0))
	for q: Vector2 in [Vector2(-20.0, -4.2), Vector2(-9.0, -7.2), Vector2(13.2, -8.2), Vector2(24.0, -4.2)]:
		add_light(root, Vector3(q.x, 2.5, q.y), 8.0)
	add_light(root, Vector3(0.0, 2.6, -4.0), 9.0)
	add_light(root, Vector3(0.0, 3.6, -10.4), 9.0)
	add_light(root, Vector3(5.7, 2.0, -3.6), 5.0)
	for f: Array in [[-13.6, "lys_flag_inn", -4.7], [20.0, "lys_flag_wine", -4.8]]:
		_part(root, "LYS_FlagPole", Vector3(f[0], 0.0, f[2]), "LYS_FlagPole_%d" % int(f[0]))
		SceneSign.board(root, f[1], Vector3(float(f[0]) + 0.42, 2.40, f[2]))
		cyl_col(Vector3(f[0], 0.0, f[2]), 0.22, 2.0)
	add_lamps(root, LAMPS, "LYS_Lamp")


# ---------------------------------------------------------------- 花木、人、灯光

func _build_plants() -> void:
	var root := group("Plants")
	_planters(root, PLANTERS)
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
			beds.fill(Rect2(-41.6 if e < 0.0 else 3.2, float(t[1]) + 0.2, 38.4 if e < 0.0 else 72.0, float(t[0]) - float(t[1]) - 0.9), 90 if e < 0.0 else 158, PlantBeds.SHRUB)
	for e: float in [-1.0, 1.0]:
		beds.fill(Rect2(minf(e * 20.6, e * 40.0), 1.5, 19.4, 7.0), 130, PlantBeds.MEADOW + PlantBeds.SHRUB)
		beds.fill(Rect2(minf(e * 5.6, e * 34.0), 9.2, 28.4, 6.6), 110, PlantBeds.SHRUB)
		beds.fill(Rect2(minf(e * 5.6, e * 26.0), 20.4, 20.4, 11.0), 120, PlantBeds.MEADOW + PlantBeds.SHRUB) # 从南头进城，脚边就是这一片
	beds.fill(Rect2(-40.0, -12.2, 80.0, 6.2), 90, PlantBeds.SHADE)
	beds.commit(root)
	var skip := func(q: Vector2) -> bool: return is_nan(plant_height(q)) or in_planter(PLANTERS, q)
	CragFlora.meadow(root, Rect2(-X_END, 1.2, 8.6, 7.4), 0.0, 5.0, 3, skip, 0.2, plant_height)
	CragFlora.meadow(root, Rect2(20.4, 1.2, 8.6, 7.4), 0.0, 5.0, 4, skip, 0.2, plant_height)
	CragFlora.meadow(root, Rect2(-36.0, 9.0, 72.0, 22.5), 0.0, 4.0, 5, skip, 0.25, plant_height)
	CragFlora.meadow(root, Rect2(TERRACE_WEST, -20.4, TERRACE_EAST - TERRACE_WEST, 15.0), 0.0, 3.5, 6, skip, 0.2, plant_height)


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
	ambient._leaf_particles.emission_box_extents = Vector3(28.0, 1.8, 15.0)


## 每帧：集市声、对白、落叶
func _process(delta: float) -> void:
	super._process(delta)
	if ambient == null or player == null:
		return
	_set_market_level(market_level(player.position))
	points.follow(player.position, _dusk == 1, season_now())
	if points.is_busy():
		points.close()
	follow_leaves(ambient)


## 昼夜一变，分块当场跟着变，不等它们自己的下一帧
func set_dusk(dusk: bool) -> void:
	super.set_dusk(dusk)
	if _dusk == int(dusk):
		return
	_dusk = int(dusk)
	if points != null and player != null:
		points.follow(player.position, dusk, season_now())
	for part in parts:
		part.set_dusk(dusk)
