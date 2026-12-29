class_name RegionLuoyangNorthStreet
extends LuoyangBlock

## 洛阳北街（看板 #63）：织锦布庄、回春药铺、威远镖局、六扇门、百炼铁匠铺一字排开，正中一条巷子通北邙门。
## 挂在 region_luoyang_city.gd 下面，本文件用自己的坐标，AT 是在整张洛阳图里的位置。布局来自 assets_build/60_luoyang_layout/layout_data.py 的 NORTH。
## 西边一段街高出三级，布庄和药铺在上面。
## 西半段是错落布局的样板：药铺退在月洞门小院里，镖局抬在石台上，房子之间留空，空当里看得见高一截的后街。

const NORTH_GLB := "lyn_street.glb"
const COURT_GLB := "lyn_court.glb"
const AT := Vector3(0.0, 4.0, -25.5)
const X_END := 52.0
const HIGH := 0.45 # 西边那段街
const STEP_X := Vector2(-16.4, -17.4) # 三级台阶：低的一头、高的一头
const STEP_Z := Vector2(-2.6, 3.4)
const WALK_X := Vector2(-38.2, 30.4)
const EDGE_Z := 4.86 # 南边石栏
const YARD_Z := -5.45
const WALL_Z := -13.4
const LANE_X := 2.8
const LANE_END := -12.5
## 药铺小院：西墙、东墙的 x，院门正中 x，南墙中线 z，院里能走到的最北 z
const COURT := Rect2(-28.7, -10.2, 9.4, 4.1)
const MOON_X := -25.4
const COURT_WALL_Z := -6.1
## 镖局前的石台：x0、x1、北沿 z、南沿 z；踏步正中 x、半宽
const PODIUM := Rect2(-15.6, -8.6, 10.9, 3.1)
const PODIUM_Y := 0.9
const PODIUM_BACK := -16.1 # 石台一直垫到镖局后墙底下
const PODIUM_STAIR := Vector2(-10.1, 2.2)
## 后街：挡土墙 z、街面高、城墙 z、最西头
const BACK_Z := -17.6
const BACK_Y := 1.6
const BACK_WALL_Z := -31.0
const BACK_END := -60.0
const GATE_W := -4.9 # 城门西边
const GATE_E := 4.9 # 城门东边。两边的城墙都退到 BACK_WALL_Z，只有城门还在 WALL_Z
const BACK_EAST := 77.5 # 东头一直铺到东市城门边的城墙底下

## 铺面：部件、正中 x、墙面 z、台基顶高、台基宽、踏步半宽、半面宽、进深、门前街面高
const SHOPS := [
	["LYN_Cloth", -34.0, -5.6, 0.75, 1.0, 1.6, 3.7, 5.0, HIGH],
	["LYN_Apothecary", -23.8, -11.2, 0.75, 1.0, 1.5, 3.6, 5.0, HIGH],
	["LYN_Escort", -10.1, -9.8, PODIUM_Y + 0.45, 1.2, 2.2, 5.3, 6.0, PODIUM_Y],
	["LYN_Yamen", 11.0, -11.4, 1.2, 1.8, 2.4, 6.0, 6.0, 0.0],
	["LYN_Smith", 24.4, -5.6, 0.3, 1.0, 1.6, 4.2, 5.0, 0.0],
]
## 门前院子：x0、x1、北沿、南沿、高度。六扇门的照壁院、铁匠铺东边的料场
const COURTS := [[4.9, 17.1, -9.7, YARD_Z, 0.0], [29.0, 34.4, -9.6, YARD_Z, 0.0]]
const PLANTERS := [
	[-23.2, -20.6, -5.4, -4.7, HIGH], [-28.6, -27.5, -5.4, -4.7, HIGH], [-14.9, -12.9, -5.0, -4.2, 0.0], [-7.3, -5.4, -5.0, -4.2, 0.0], [-4.3, -3.6, -7.6, -5.6, 0.0], [3.6, 4.3, -7.6, -5.8, 0.0], [17.8, 19.4, -6.4, -5.5, 0.0], [5.4, 7.2, -9.3, -8.3, 0.0], [14.8, 16.6, -9.3, -8.3, 0.0],
	[-27.4, -23.4, 3.7, 4.5, HIGH], [-13.2, -11.8, 3.7, 4.5, 0.0], [-7.4, -4.8, 3.7, 4.5, 0.0], [4.8, 8.2, 3.7, 4.5, 0.0], [13.6, 15.4, 3.7, 4.5, 0.0], [17.4, 21.2, 3.7, 4.5, 0.0],
]
const TREES := [
	["fol_pine_gnarled", -20.6, -7.6], ["fol_maple_sapling", -29.7, -8.6], ["fol_maple_full", -17.0, -13.4], ["fol_maple_lean", -29.9, -14.6], ["fol_maple_full", -40.4, -13.6], ["bamboo_cluster", -4.2, -10.6],
	["fol_maple_full", -33.4, -23.4], ["fol_pine_young", -19.6, -22.8], ["fol_maple_lean", -12.6, -21.4], ["fol_maple_full", -43.5, -24.6], ["fol_maple_full", -8.0, -25.0], ["fol_maple_full", -20.3, -29.0], ["fol_maple_full", -37.6, -29.0], ["fol_maple_full", -52.5, -28.8], ["fol_pine_gnarled", 18.9, -9.2], ["fol_maple_lean", 35.6, -8.4], ["fol_maple_full", 41.0, -9.4], ["fol_maple_full", 20.6, -13.6], ["bamboo_cluster", 28.4, -13.4],
	["fol_pine_young", 5.8, -20.8], ["fol_maple_full", 18.0, -22.0], ["fol_maple_full", 26.4, -24.6], ["fol_maple_lean", 34.4, -21.8], ["fol_maple_full", 45.6, -23.6],
]
const LAMPS := [Vector3(-33.0, HIGH, 4.3), Vector3(-20.4, HIGH, 4.3), Vector3(-10.8, 0.0, 4.3), Vector3(-3.4, 0.0, 4.2), Vector3(3.4, 0.0, 4.2), Vector3(16.4, 0.0, 4.3), Vector3(27.0, 0.0, 4.3), Vector3(-2.6, 0.0, -11.4), Vector3(2.6, 0.0, -11.4)]
## 站着的人：贴图、位置、朝向（0 朝镜头 1 左 2 右 3 背面）
const PEOPLE := [
	["npc_ly_townswoman", Vector3(-35.0, HIGH, -3.3), 3], ["npc_ly_elder_man", Vector3(-22.9, HIGH, -8.5), 3], ["npc_civ_03", Vector3(-26.7, HIGH, -8.0), 2], ["npc_civ_01", Vector3(-6.4, 0.0, -2.0), 1],
	["npc_ly_constable", Vector3(8.0, 0.0, -5.0), 0], ["npc_ly_constable", Vector3(14.0, 0.0, -5.0), 0], ["npc_ly_guard", Vector3(-1.5, 0.0, -11.9), 0], ["npc_ly_guard", Vector3(1.5, 0.0, -11.9), 0], ["npc_ly_smith", Vector3(23.6, 0.3, -5.1), 0], ["npc_ly_xu", Vector3(11.0, 1.2, -10.3), 0], ["npc_ly_martial_wanderer", Vector3(26.4, 0.0, -2.6), 3],
]
const WALKERS := [
	{"id": "n_woman", "sheet": "npc_ly_townswoman_sheet.png", "normal": "npc_ly_townswoman_normal.png", "speed": 1.05, "waypoints": [Vector3(-14.0, 0.0, 1.2), Vector3(29.0, 0.0, 1.2), Vector3(29.0, 0.0, 0.4), Vector3(-14.0, 0.0, 0.4)]},
	{"id": "n_elder", "sheet": "npc_ly_elder_man_sheet.png", "normal": "npc_ly_elder_man_normal.png", "speed": 0.7, "waypoints": [Vector3(4.0, 0.0, -1.0), Vector3(20.0, 0.0, -1.0), Vector3(20.0, 0.0, -0.6), Vector3(4.0, 0.0, -0.6)]},
	{"id": "n_youth", "sheet": "npc_civ_05_sheet.png", "normal": "npc_civ_05_normal.png", "speed": 1.4, "waypoints": [Vector3(20.0, 0.0, 2.4), Vector3(-13.0, 0.0, 2.4), Vector3(-13.0, 0.0, 2.0), Vector3(20.0, 0.0, 2.0)]},
	{"id": "n_back", "sheet": "npc_civ_04_sheet.png", "normal": "npc_civ_04_normal.png", "speed": 0.9, "waypoints": [Vector3(-44.0, BACK_Y, -19.4), Vector3(-7.0, BACK_Y, -19.4), Vector3(-7.0, BACK_Y, -20.2), Vector3(-44.0, BACK_Y, -20.2)]},
]
const OCCLUDERS := ["LYNTree_*", "LYS_FlagPole*", "LYS_Lamp_*", "SceneSign_lys_flag_*", "LYN_Drum", "LYN_ClothRack", "SceneSign_lys_plaque_*", "LYNCourt*", "LYC_*"]

var ambient: TownAmbient


static func street_y(x: float) -> float:
	return clampf(((STEP_X.x - x) / ((STEP_X.x - STEP_X.y) / 3.0) + 0.5) * HIGH / 3.0, 0.0, HIGH) if x < STEP_X.x + 0.1667 else 0.0


static func sample_walkable_height(p: Vector2, _is_upper_layer: bool = false) -> float:
	if absf(p.x) <= LANE_X and p.y < -4.4:
		return 0.0 if p.y >= LANE_END else -999.0
	if absf(p.x - PODIUM_STAIR.x) <= PODIUM_STAIR.y - 0.1 and p.y > PODIUM.end.y and p.y <= podium_front():
		return MountainKit.stairs_height(p.y, podium_front(), 0.0, PODIUM.end.y, PODIUM_Y)
	for s: Array in SHOPS:
		var zf := float(s[2]) + float(s[4])
		var dx := absf(p.x - float(s[1]))
		if dx <= float(s[5]) - 0.1 and p.y <= step_front(s) and p.y > zf:
			return MountainKit.stairs_height(p.y, step_front(s), s[8], zf, s[3])
		if dx <= float(s[6]) + 0.2 and p.y <= zf:
			return float(s[3]) if p.y >= float(s[2]) + 0.25 else -999.0
	if PODIUM.grow_individual(-0.35, 0.0, -0.35, -0.3).has_point(p) or (absf(p.x - PODIUM_STAIR.x) <= PODIUM_STAIR.y - 0.1 and p.y <= PODIUM.end.y and p.y > PODIUM.position.y):
		return PODIUM_Y
	if COURT.grow_individual(-0.5, 0.0, -0.5, -0.35).has_point(p) or (absf(p.x - MOON_X) < 0.7 and p.y > COURT.position.y and p.y < YARD_Z + 0.2):
		return HIGH
	if p.y < YARD_Z + 0.16:
		var yard := court_height(COURTS, p)
		if yard > -900.0:
			return yard
	if p.y < YARD_Z + 0.15 or p.x < WALK_X.x or p.x > WALK_X.y or (p.y > EDGE_Z - 0.3 and absf(p.x) > 2.4):
		return -999.0
	if p.x < STEP_X.x and p.x > STEP_X.y - 0.1 and (p.y < STEP_Z.x or p.y > STEP_Z.y):
		return -999.0
	return street_y(p.x)


static func podium_front() -> float:
	return PODIUM.end.y + PODIUM_Y * 2.1


## 种花草的地方有多高；铺了石板的地方返回 NAN
static func plant_height(p: Vector2) -> float:
	for r: Array in PLANTERS:
		if p.x > float(r[0]) + 0.1 and p.x < float(r[1]) - 0.1 and p.y > float(r[2]) + 0.05 and p.y < float(r[3]) - 0.05:
			return float(r[4]) + 0.34
	if p.x < GATE_W:
		return _west_plant_height(p)
	if p.y > YARD_Z - 0.05 or p.y < BACK_WALL_Z + 0.2 or p.x > BACK_EAST - 1.4 or absf(p.x) < 3.5 or in_court(COURTS, p):
		return NAN
	if p.x < GATE_E + 0.5 and p.y < WALL_Z + 0.6:
		return NAN # 城门和拐角的城墙脚下
	if p.y < BACK_Z - 0.6:
		if p.y > -19.6:
			return NAN
		for h: Array in EAST_BACK:
			if absf(p.x - float(h[1])) < float(h[4]) and p.y > float(h[2]) - float(h[5]) and p.y < float(h[2]) + 1.2:
				return NAN
		return BACK_Y
	if p.y < BACK_Z + 0.2 or (absf(p.x - SMITH_SHED.x) < 2.3 and p.y < SMITH_SHED.z + 0.9 and p.y > SMITH_SHED.z - 3.0):
		return NAN
	for s: Array in SHOPS:
		if absf(p.x - float(s[1])) < float(s[6]) + 0.55 and p.y > float(s[2]) - float(s[7]) - 0.4:
			return NAN
	return 0.0


static func _west_plant_height(p: Vector2) -> float:
	if p.y > YARD_Z - 0.05 or p.y < BACK_WALL_Z + 0.2 or PODIUM.grow_individual(0.3, 2.0, 0.3, 0.4).has_point(p):
		return NAN
	if p.y < BACK_Z - 0.6:
		if p.y > -21.5: # 后街的路面
			return NAN
		for h: Array in BACK_HOUSES:
			if absf(p.x - float(h[1])) < float(h[4]) and p.y > float(h[2]) - float(h[5]) and p.y < float(h[2]) + 1.2:
				return NAN
		return BACK_Y
	if p.y < BACK_Z + 0.2 or p.x < -X_END + 0.3: # 街面的地只铺到 -X_END，后街才更长
		return NAN
	if p.y > COURT_WALL_Z - 0.45 and p.y < COURT_WALL_Z + 0.6 and p.x > COURT.position.x - 0.3 and p.x < COURT.end.x + 0.3:
		return NAN
	if p.x > COURT.position.x + 1.3 and p.x < COURT.end.x - 1.9 and p.y > -10.4 and p.y < COURT_WALL_Z:
		return NAN # 院里的石板
	for x: float in [COURT.position.x, COURT.end.x]:
		if absf(p.x - x) < 0.45 and p.y > -12.8:
			return NAN
	if absf(p.x - SHED.x) < 2.0 and p.y < SHED.z + 0.6 and p.y > SHED.z - 2.8:
		return NAN
	if absf(p.x - COTTAGE.x) < 2.8 and p.y > COTTAGE.z - 4.2:
		return NAN
	for s: Array in SHOPS:
		if absf(p.x - float(s[1])) < float(s[6]) + 0.55 and p.y > float(s[2]) - float(s[7]) - 0.4 and p.y < float(s[2]) + float(s[4]) + 0.2:
			return NAN
	if p.x > STEP_X.y - 0.2 and p.x < -15.6 and p.y > -9.5: # 草料棚脚下垫高的那块
		return HIGH if p.y < YARD_Z - 0.6 else NAN
	return HIGH if p.x < STEP_X.y - 0.2 else (0.0 if p.x > STEP_X.y + 0.1 else NAN)


func build() -> Dictionary:
	begin("Region_C01_LuoyangNorth", "RegionC01NorthCollisions", OCCLUDERS)
	tree_prefixes = ["LYNTree"]
	_build_ground()
	_build_shops()
	_build_props()
	_build_plants()
	for i in range(PEOPLE.size()):
		add_idle_figure("NorthFolk_%d" % i, PEOPLE[i][0], PEOPLE[i][1], PEOPLE[i][2])
	ambient = TownAmbient.new()
	ambient.specs = WALKERS
	ambient.leaves = false # 落叶全城共用一份，见 region_luoyang_city.gd
	add_child(ambient)
	ambient.setup(player)
	_light_paper()
	return result()


func _build_ground() -> void:
	var g := group("NorthGround")
	var kit := MountainKit.new(g, collision_root, 63)
	var road := street_mat("lys_road", 0.54)
	var side := street_mat("lys_road_side", 0.42)
	var turf := CragFlora.mountain_ground(GroundBlend.make_material([], 5.0, 0.35))
	region_world_mats.append(turf)
	for part: Array in [[-X_END, STEP_X.y, HIGH], [STEP_X.y, BACK_EAST, 0.0]]:
		_slab(g, "NorthRoad", part[0], part[1], -2.6, 2.4, part[2], road, 0.7)
		_slab(g, "NorthSide", part[0], part[1], YARD_Z, -2.84, part[2], side, 0.7)
		_slab(g, "NorthSouthSide", part[0], part[1], 2.64, 5.0, part[2], side, 0.7)
		kit.edging([Vector2(part[0], -2.72), Vector2(part[1], -2.72)], part[2])
		kit.edging([Vector2(part[0], 2.52), Vector2(part[1], 2.52)], part[2])
	for y: Array in [[-X_END, STEP_X.y, BACK_Z, HIGH], [STEP_X.y, GATE_W, BACK_Z, 0.0], [GATE_W, GATE_E, WALL_Z - 0.2, 0.0], [GATE_E, BACK_EAST, BACK_Z, 0.0]]:
		_slab(g, "NorthYard", y[0], y[1], y[2], YARD_Z, float(y[3]) - 0.01, turf)
	_build_west_ground(g, kit, side, turf)
	_pave_courts(g, kit, COURTS, side)
	kit.wall(GATE_E, BACK_EAST, BACK_Z, -0.1, BACK_Y, 0.34)
	_slab(g, "BackRoadEast", GATE_E, BACK_EAST, -19.6, BACK_Z - 0.3, BACK_Y, side, 0.5)
	_slab(g, "BackYardEast", GATE_E, BACK_EAST, BACK_WALL_Z - 0.2, -19.6, BACK_Y - 0.01, turf, 0.5)
	# 三级台阶：东西向，用石条叠
	for i in range(3):
		var x := STEP_X.x - float(i) * 0.3333
		for k in range(6): # 每级分六条，石缝对着石缝
			_slab(g, "WestStep", STEP_X.y, x, STEP_Z.x + float(k), STEP_Z.x + float(k) + 0.985, HIGH * float(i + 1) / 3.0, MountainKit.world_material("wk_stone", 3, Color.WHITE) if ResourceLoader.exists("res://assets/textures/wk_stone_albedo.png") else MountainKit.world_material("stone_block", 3, Color(0.86, 0.85, 0.80)), 0.16)
	for z: Vector2 in [Vector2(YARD_Z, STEP_Z.x), Vector2(STEP_Z.y, 5.0)]: # 台阶两边的矮坎
		kit.cope_line(Vector3(STEP_X.y + 0.16, HIGH - 0.12, z.x), Vector3(STEP_X.y + 0.16, HIGH - 0.12, z.y))
		box_col(Vector3(STEP_X.y + 0.5, 0.7, (z.x + z.y) * 0.5), Vector3(1.0, 1.6, z.y - z.x))
	_slab(g, "WestBank", STEP_X.y, STEP_X.y + 0.34, YARD_Z, STEP_Z.x, HIGH - 0.02, side, 0.6)
	_slab(g, "WestBankSouth", STEP_X.y, STEP_X.y + 0.34, STEP_Z.y, 5.0, HIGH - 0.02, side, 0.6)
	# 南边石栏，正中留出下坡的口子
	kit.wall(-X_END, STEP_X.y, 5.0, -0.1, HIGH, 0.34)
	kit.rail(Vector3(-X_END + 6.0, HIGH + 0.02, EDGE_Z), Vector3(STEP_X.y, HIGH + 0.02, EDGE_Z))
	kit.rail(Vector3(STEP_X.y + 0.6, 0.02, EDGE_Z), Vector3(-3.2, 0.02, EDGE_Z))
	kit.rail(Vector3(3.2, 0.02, EDGE_Z), Vector3(BACK_EAST - 0.4, 0.02, EDGE_Z))
	for x: float in [WALK_X.x - 0.3, WALK_X.y + 0.3]: # 两头接别的街区之前先拦住
		box_col(Vector3(x, 1.0, 0.0), Vector3(0.4, 2.4, 11.0))
	# 去北邙门的巷子
	_slab(g, "GateLane", -3.16, 3.16, WALL_Z - 1.6, YARD_Z, 0.0, road)
	for e: float in [-1.0, 1.0]:
		kit.edging([Vector2(e * 3.28, WALL_Z), Vector2(e * 3.28, YARD_Z)], 0.0)
		box_col(Vector3(e * 3.15, 0.8, -9.4), Vector3(0.3, 1.6, 7.8))
	box_col(Vector3(0.0, 1.0, LANE_END - 0.3), Vector3(6.4, 2.4, 0.4))
	for s: Array in SHOPS:
		kit.stairs(float(s[1]) - float(s[5]), float(s[1]) + float(s[5]), step_front(s), s[8], float(s[2]) + float(s[4]), s[3])
	kit.commit()


## 西半段的石台、院子、后街
func _build_west_ground(g: Node3D, kit: MountainKit, side: Material, turf: Material) -> void:
	var stone := MountainKit.world_material("stone_block", 3, Color(0.86, 0.85, 0.80))
	# 镖局的石台：正面石墙加石栏，正中六级踏步
	var a := PODIUM.position
	var b := PODIUM.end
	_slab(g, "Podium", a.x, b.x, PODIUM_BACK, b.y - 0.3, PODIUM_Y, side, 0.5)
	for e: float in [-1.0, 1.0]:
		var inner := PODIUM_STAIR.x + e * (PODIUM_STAIR.y + MountainKit.CHEEK_W)
		var outer := a.x if e < 0.0 else b.x
		kit.wall(minf(inner, outer), maxf(inner, outer), b.y, -0.1, PODIUM_Y, 0.34)
		kit.rail(Vector3(minf(inner, outer) + 0.13, PODIUM_Y + 0.02, b.y - 0.16), Vector3(maxf(inner, outer) - 0.13, PODIUM_Y + 0.02, b.y - 0.16))
		_slab(g, "PodiumSide", outer - 0.17, outer + 0.17, PODIUM_BACK, b.y, PODIUM_Y + 0.05, stone, 1.2)
		box_col(Vector3((inner + outer) * 0.5, 0.9, b.y - 0.1), Vector3(absf(outer - inner), 2.0, 0.4))
		box_col(Vector3(outer, 0.9, (a.y - 1.0 + b.y) * 0.5), Vector3(0.4, 2.0, PODIUM.size.y + 1.0))
	kit.stairs(PODIUM_STAIR.x - PODIUM_STAIR.y, PODIUM_STAIR.x + PODIUM_STAIR.y, podium_front(), 0.0, b.y, PODIUM_Y)
	_slab(g, "PodiumHead", PODIUM_STAIR.x - PODIUM_STAIR.y - 0.4, PODIUM_STAIR.x + PODIUM_STAIR.y + 0.4, b.y - 0.32, b.y, PODIUM_Y, side, 0.4)
	_slab(g, "ShedYard", STEP_X.y, -15.5, -9.6, YARD_Z - 0.1, HIGH - 0.01, turf, 0.7) # 草料棚跨在高低街面中间，把脚下垫平
	kit.wall(STEP_X.y + 0.34, -15.77, YARD_Z, -0.1, HIGH, 0.34)
	# 药铺小院的石板
	_slab(g, "CourtPave", COURT.position.x + 1.3, COURT.end.x - 1.9, -10.4, YARD_Z, HIGH + 0.01, side, 0.4)
	# 后街：高一截，挡土墙上一道石栏
	kit.wall(BACK_END, GATE_W, BACK_Z, -0.1, BACK_Y, 0.34)
	kit.rail(Vector3(-46.0, BACK_Y + 0.02, BACK_Z - 0.16), Vector3(GATE_W - 0.4, BACK_Y + 0.02, BACK_Z - 0.16))
	_slab(g, "BackRoad", BACK_END, GATE_W, -21.4, BACK_Z - 0.3, BACK_Y, side, 0.5)
	_slab(g, "BackYard", BACK_END, GATE_W, BACK_WALL_Z - 0.2, -21.4, BACK_Y - 0.01, turf, 0.5)


## 后街一排房子，只当街景：零件、x、墙面 z、朝向、占地半宽、进深、哪个文件
const BACK_HOUSES := [
	["LYS_Inn", -27.0, -23.4, 0.0, 6.4, 6.4, GLB], ["LYC_CottageB", -40.0, -22.4, 0.0, 2.8, 4.4, COURT_GLB], ["LYS_HouseB", -48.4, -24.0, 0.0, 4.4, 4.6, GLB], ["LYC_CottageA", -16.2, -22.6, 0.0, 2.8, 4.4, COURT_GLB], ["LYS_HouseA", -56.6, -23.0, 0.0, 4.6, 4.6, GLB],
]
## 城门东边后头的房子：六扇门的后堂压在正中轴上，再往东是民居
const EAST_BACK := [
	["LYS_Wuguan", 11.0, -24.6, 0.0, 6.4, 6.4, GLB], ["LYC_CottageA", 22.6, -21.4, 0.0, 2.8, 4.4, COURT_GLB], ["LYS_HouseB", 31.4, -24.4, 0.0, 4.4, 4.6, GLB], ["LYC_CottageB", 39.8, -21.6, 0.0, 2.8, 4.4, COURT_GLB], ["LYS_HouseA", 51.0, -23.6, 0.0, 4.6, 4.6, GLB],
]
const SMITH_SHED := Vector3(31.8, 0.0, -9.4) # 铁匠铺料场的草棚
const SHED := Vector3(-17.3, HIGH, -7.2)
const COTTAGE := Vector3(-41.6, HIGH, -6.6)


## 西半段房子之外的那些：院墙、月洞门、草料棚、民居、后街
func _build_west(root: Node3D) -> void:
	# 小院：南墙开月洞门，两边墙往北接到药铺山墙
	var court := func(part: String, pos: Vector3, yaw: float, scl: Vector3 = Vector3.ONE) -> void:
		_part(root, part, pos, "LYNCourt_%d" % root.get_child_count(), yaw, scl, COURT_GLB)
	MountainKit.own_part(GlbLoader.instantiate_kit_part("wd_taiji.glb", "WT_MoonGate", root, Vector3(MOON_X, HIGH, COURT_WALL_Z), Vector3.ZERO, Vector3.ONE, "LYNCourtGate"))
	var l := MOON_X - 1.7 - COURT.position.x
	var r := COURT.end.x - MOON_X - 1.7
	court.call("LYC_Wall", Vector3(COURT.position.x + l * 0.5, HIGH, COURT_WALL_Z), 0.0, Vector3(l / 3.0, 1.0, 1.0))
	for i in range(2):
		court.call("LYC_Wall", Vector3(MOON_X + 1.7 + r * (0.25 + 0.5 * i), HIGH, COURT_WALL_Z), 0.0, Vector3(r / 6.0, 1.0, 1.0))
	for x: float in [COURT.position.x, COURT.end.x]:
		for z: float in [-7.6, -10.6]:
			court.call("LYC_Wall", Vector3(x, HIGH, z), 90.0)
		box_col(Vector3(x, 1.4, -9.0), Vector3(0.6, 2.4, 6.4))
	box_col(Vector3((COURT.position.x + MOON_X - 0.95) * 0.5, 1.4, COURT_WALL_Z), Vector3(MOON_X - 0.95 - COURT.position.x, 2.4, 0.6))
	box_col(Vector3((COURT.end.x + MOON_X + 0.95) * 0.5, 1.4, COURT_WALL_Z), Vector3(COURT.end.x - MOON_X - 0.95, 2.4, 0.6))
	for x: float in [-28.0, -19.9]: # 药铺两边空出来的缝
		box_col(Vector3(x, 1.4, -10.7), Vector3(1.4, 2.4, 0.4))
	court.call("LYC_CottageA", COTTAGE, 0.0)
	# 台阶旁边的草料棚，前面一道木栅栏
	court.call("LYC_Shed", SHED, 0.0)
	for h: Array in BACK_HOUSES:
		_part(root, h[0], Vector3(h[1], BACK_Y + (0.02 if h[0] == "LYC_CottageB" else 0.35), h[2]), "LYNBack_%d" % root.get_child_count(), h[3], Vector3.ONE, h[6]) # CottageB 的檐柱要落地
	for q: Array in [[-34.4, -18.4], [-20.6, -18.4], [-43.8, -18.4]]:
		_part(root, "LYC_LanternPole", Vector3(q[0], BACK_Y, q[1]), "LYNBackLamp_%d" % int(q[0]), 0.0, Vector3.ONE, COURT_GLB)
		add_light(root, Vector3(q[0], BACK_Y + 2.4, float(q[1]) + 0.4), 7.0)
	# 城墙退到后街后面，在城门西边拐个角
	for i in range(7):
		_part(root, "LYN_Wall", Vector3(GATE_W - 3.8 - 8.0 * float(i), BACK_Y, BACK_WALL_Z), "LYNWall_%dW" % i, 0.0, Vector3.ONE, NORTH_GLB)
	for z: float in [-17.4, -25.4, -29.015]:
		_part(root, "LYN_Wall", Vector3(GATE_W + (0.2 if z > -28.0 else 0.215), 0.0 if z > -28.0 else -0.02, z), "LYNWall_R%d" % int(-z), -90.0, Vector3.ONE, NORTH_GLB)


## 东半段：六扇门退到院子后面，临街两道矮墙；铁匠铺贴着街，东边留一块料场
func _build_east(root: Node3D) -> void:
	for h: Array in EAST_BACK:
		_part(root, h[0], Vector3(h[1], BACK_Y + (0.02 if h[0] == "LYC_CottageB" else 0.35), h[2]), "LYNBack_%d" % root.get_child_count(), h[3], Vector3.ONE, h[6])
	for i in range(9):
		_part(root, "LYN_Wall", Vector3(GATE_E + 3.8 + 8.0 * float(i), BACK_Y, BACK_WALL_Z), "LYNWall_%dE" % i, 0.0, Vector3.ONE, NORTH_GLB)
	for z: float in [-17.4, -25.4, -29.015]:
		_part(root, "LYN_Wall", Vector3(GATE_E - (0.2 if z > -28.0 else 0.215), 0.0 if z > -28.0 else -0.02, z), "LYNWall_RE%d" % int(-z), 90.0, Vector3.ONE, NORTH_GLB)
	_run(root, "LYC_Wall", Vector3(4.9, 0.0, -5.8), Vector3(7.0, 0.0, -5.8))
	_run(root, "LYC_Wall", Vector3(15.0, 0.0, -5.8), Vector3(17.1, 0.0, -5.8))
	for x: float in [4.9, 17.1]:
		_run(root, "LYC_Wall", Vector3(x, 0.0, -6.0), Vector3(x, 0.0, -11.6))
	_part(root, "LYC_Shed", SMITH_SHED, "LYC_ShedSmith", 0.0, Vector3.ONE, COURT_GLB)
	box_col(Vector3(31.8, 1.2, -9.9), Vector3(3.7, 2.4, 1.6))
	_run(root, "LYC_Fence", Vector3(34.4, 0.0, -5.6), Vector3(34.4, 0.0, -9.6))
	_run(root, "LYC_Fence", Vector3(30.6, 0.0, -5.6), Vector3(34.4, 0.0, -5.6))
	_wd(root, "wd_back.glb", "WB_Firewood", Vector3(33.2, 0.0, -7.2), Vector3(1.8, 1.0, 0.7))
	_wd(root, "wd_back.glb", "WB_Jar", Vector3(29.6, 0.0, -8.6), Vector3(0.9, 1.0, 0.9))


func _build_shops() -> void:
	var root := group("Shops")
	_build_west(root)
	_build_east(root)
	for s: Array in SHOPS:
		_shop(root, s, NORTH_GLB)
	for x: float in [5.2, 6.8, 8.4, 13.6, 15.2, 16.8]: # 六扇门前廊的柱子
		cyl_col(Vector3(x, 1.2, -10.1), 0.24, 2.0)
	_part(root, "LYN_Gate", Vector3(0.0, 0.0, WALL_Z + 0.3), "", 0.0, Vector3.ONE, NORTH_GLB)
	const TILT := Vector3(-6.0, 0.0, 0.0)
	SceneSign.board(root, "lys_plaque_cloth", Vector3(-34.0, 0.75 + 2.62, -4.42), TILT)
	SceneSign.board(root, "lys_plaque_apothecary", Vector3(-23.8, 0.75 + 2.72, -10.16), TILT)
	SceneSign.board(root, "lys_plaque_escort", Vector3(-10.1, PODIUM_Y + 0.45 + 3.02, -9.3), TILT)
	SceneSign.board(root, "lys_plaque_yamen", Vector3(11.0, 1.2 + 2.86, -9.82), TILT)
	SceneSign.board(root, "lys_plaque_smith", Vector3(24.4, 0.3 + 2.72, -4.56), TILT)
	SceneSign.board(root, "lys_plaque_north", Vector3(0.0, 4.46, WALL_Z + 0.42), Vector3.ZERO)
	for l: Array in [[-36.5, 3.0, -4.5], [-31.5, 3.0, -4.5], [-26.4, 3.1, -10.2], [-21.2, 3.1, -10.2], [-26.9, 2.75, -5.35], [-23.9, 2.75, -5.35], [-13.0, 4.4, -8.9], [-7.2, 4.4, -8.9], [7.4, 4.1, -9.7], [14.6, 4.1, -9.7], [21.4, 2.7, -4.6], [27.4, 2.7, -4.6]]:
		_part(root, "LYS_Lantern", Vector3(l[0], l[1], l[2]), "LYN_Lantern_%d" % int(l[0] * 10.0))
	for s: Array in SHOPS:
		add_light(root, Vector3(s[1], float(s[3]) + 2.1, float(s[2]) + 2.2), 8.0)
	add_light(root, Vector3(0.0, 2.8, -10.8), 8.0)
	# 炉火：白天也亮
	var ember := StandardMaterial3D.new()
	ember.albedo_color = Color(0.55, 0.16, 0.06)
	ember.emission_enabled = true
	ember.emission = Color(1.0, 0.36, 0.08)
	ember.emission_energy_multiplier = 1.8
	var at := Vector3(24.4 - 2.7, 0.3 + 1.14, -5.6 - 1.82)
	_slab(root, "Ember", at.x - 0.42, at.x + 0.42, at.z - 0.26, at.z + 0.26, at.y + 0.03, ember, 0.05)
	var fire := OmniLight3D.new()
	fire.name = "ForgeLight"
	fire.light_color = Color(1.0, 0.52, 0.22)
	fire.light_energy = 1.6
	fire.omni_range = 4.5
	fire.position = at + Vector3(0.0, 0.7, 0.4)
	root.add_child(fire)
	root.add_child(puff("ForgeSparks", at, 10, 1.1, 0.035, Color(1.0, 0.62, 0.22, 0.9), 0.9, Vector3(0.3, 0.02, 0.2)))


func _build_props() -> void:
	var root := group("Props")
	var north := func(part: String, pos: Vector3, box: Vector3, yaw: float = 0.0) -> void:
		_part(root, part, pos, "", yaw, Vector3.ONE, NORTH_GLB)
		box_col(pos + Vector3(0.0, box.y * 0.5, 0.0), box, yaw)
	north.call("LYN_ClothRack", Vector3(-30.6, HIGH, -4.3), Vector3(2.7, 1.8, 0.6))
	north.call("LYN_Drum", Vector3(6.0, 0.0, -7.2), Vector3(1.5, 1.8, 0.8))
	north.call("LYN_Anvil", Vector3(21.4, 0.0, -3.9), Vector3(0.9, 1.0, 0.7))
	north.call("LYN_Trough", Vector3(11.0, 0.0, 3.9), Vector3(2.3, 0.9, 0.9))
	north.call("LYN_Hitch", Vector3(-9.6, 0.0, 4.0), Vector3(3.3, 1.2, 0.3))
	north.call("LYN_Chests", Vector3(-13.9, PODIUM_Y, -7.8), Vector3(2.1, 1.2, 0.8))
	box_col(Vector3(-6.2, 1.5, -7.9), Vector3(2.0, 1.4, 0.6))
	for x: float in [-14.7, -5.5]: # 石台两角的灯杆
		_part(root, "LYC_LanternPole", Vector3(x, PODIUM_Y, -6.3), "LYC_LanternPole_%d" % int(-x), 0.0, Vector3.ONE, COURT_GLB)
		cyl_col(Vector3(x, PODIUM_Y, -6.3), 0.4, 2.0)
		add_light(root, Vector3(x, PODIUM_Y + 2.3, -5.7), 6.0)
	for x: float in [-18.3, -16.3]: # 草料棚前的栅栏
		_part(root, "LYC_Fence", Vector3(x, HIGH, -5.85), "LYC_Fence_%d" % int(-x), 0.0, Vector3(0.88, 1.0, 1.0), COURT_GLB)
	# 药铺院里：晒药的架子、竹匾、药缸、假山石
	for q: Array in [["WB_DryRack", -27.2, -9.3, 0.0, Vector3(2.4, 1.4, 0.7)], ["WB_HerbFrame", -20.95, -9.6, 0.0, Vector3(2.4, 0.8, 1.0)], ["WB_Jar", -22.0, -7.0, 0.0, Vector3(0.9, 1.2, 0.9)]]:
		MountainKit.own_part(GlbLoader.instantiate_kit_part("wd_back.glb", q[0], root, Vector3(q[1], HIGH, q[2]), Vector3(0.0, q[3], 0.0), Vector3.ONE, "LYNCourtYard_%s" % q[0]), true)
		box_col(Vector3(q[1], HIGH + 0.6, q[2]), q[4])
	for q: Array in [["WK_Boulder_A", -20.3, -6.9, 30.0, Vector3(0.76, 1.2, 0.76)], ["WK_Boulder_B", -21.2, -7.3, 80.0, Vector3(0.78, 0.9, 0.78)], ["WK_Boulder_B", -28.1, -7.0, 10.0, Vector3(0.76, 1.0, 0.76)]]:
		MountainKit.own_part(GlbLoader.instantiate_kit_part("wd_kit.glb", q[0], root, Vector3(q[1], HIGH + 0.2, q[2]), Vector3(0.0, q[3], 0.0), q[4], "LYNCourtRock_%d" % root.get_child_count()))
	box_col(Vector3(-20.5, HIGH + 0.6, -7.2), Vector3(1.9, 1.4, 1.2))
	box_col(Vector3(-28.1, HIGH + 0.6, -7.0), Vector3(1.1, 1.2, 1.0))
	for q: Array in [[Vector3(-6.2, PODIUM_Y, -7.9), "LYN_Rack"], [Vector3(28.0, 0.0, -4.3), "LYN_RackSmith"]]:
		MountainKit.own_part(GlbLoader.instantiate_kit_part("wd_taiji.glb", "WT_WeaponRack", root, q[0], Vector3.ZERO, Vector3(0.78, 0.86, 0.8), q[1]), true)
	box_col(Vector3(28.0, 0.7, -4.3), Vector3(2.0, 1.4, 0.6))
	for c: Array in [[-5.4, -3.5, 0.0], [-16.0 + 1.0, 1.9 + 2.0, 180.0], [24.0, 4.0, 0.0]]:
		_part(root, "LYS_Cart", Vector3(c[0], 0.0, c[1]), "LYN_Cart_%d" % int(float(c[0]) * 10.0), c[2])
		box_col(Vector3(c[0], 0.6, c[1]), Vector3(2.6, 1.2, 1.1), c[2])
	_part(root, "LYS_Crates", Vector3(-28.9, HIGH, 4.0), "LYN_Crates")
	box_col(Vector3(-28.9, HIGH + 0.6, 4.0), Vector3(1.5, 1.2, 0.8))
	_part(root, "LYS_Jars", Vector3(-18.6, HIGH, 4.0), "LYN_Jars")
	cyl_col(Vector3(-18.6, HIGH, 4.15), 0.62, 0.9)
	var lion := _sprite_mat("lys_lion")
	for q: Array in [[7.5, 0], [14.5, 1]]:
		_cell(root, lion, q[1], Vector3(q[0], 0.0, -5.7), 2, Vector2(64.0, 96.0))
		box_col(Vector3(q[0], 0.8, -5.8), Vector3(0.9, 1.6, 0.6))
	var goods := _sprite_mat("lys_north_goods")
	for q: Array in [[-19.7, 0, HIGH, -4.5], [-32.0, 2, HIGH, -4.2], [22.6, 3, 0.0, -4.1]]:
		_cell(root, goods, q[1], Vector3(q[0], q[2], q[3]))
		box_col(Vector3(q[0], float(q[2]) + 0.5, float(q[3]) - 0.1), Vector3(1.0, 1.0, 0.4))
	_cell(root, _sprite_mat("lys_sundries"), 3, Vector3(20.2, 0.0, -4.5))
	for f: Array in [[-29.0, "lys_flag_cloth", -4.6, HIGH], [-23.6, "lys_flag_medicine", -4.9, HIGH], [-4.5, "lys_flag_escort", -4.6, 0.0], [4.6, "lys_flag_yamen", -4.7, 0.0], [19.3, "lys_flag_smith", -4.6, 0.0]]:
		_part(root, "LYS_FlagPole", Vector3(f[0], f[3], f[2]), "LYS_FlagPoleN_%d" % int(f[0]))
		SceneSign.board(root, f[1], Vector3(float(f[0]) + 0.42, float(f[3]) + (2.18 if f[1] == "lys_flag_escort" else 2.40), f[2]))
		cyl_col(Vector3(f[0], f[3], f[2]), 0.22, 2.0)
	add_lamps(root, LAMPS, "LYS_Lamp")


func _build_plants() -> void:
	var root := group("Plants")
	_planters(root, PLANTERS)
	for i in range(TREES.size()):
		var t: Array = TREES[i]
		var x := float(t[1])
		plant_tree(root, t[0], Vector2(x, t[2]), fposmod(x * 53.0, 360.0), 0.85 if t[0] == "bamboo_cluster" else (0.76 if t[0] == "fol_pine_gnarled" else 0.9), "LYNTree_%d" % i, func(q: Vector2) -> float: return BACK_Y if q.y < BACK_Z else (HIGH if q.x < STEP_X.y else 0.0))
	var beds := PlantBeds.new(63, plant_height)
	for r: Array in PLANTERS:
		beds.fill(Rect2(r[0], r[2], float(r[1]) - float(r[0]), float(r[3]) - float(r[2])), 9, PlantBeds.SHRUB)
	beds.fill(Rect2(-44.0, WALL_Z, 88.0, 7.8), 130, PlantBeds.SHADE + PlantBeds.SHRUB)
	beds.fill(Rect2(-X_END, BACK_Z, GATE_W + X_END, 12.0), 104, PlantBeds.SHADE + PlantBeds.SHRUB)
	beds.fill(Rect2(COURT.position.x + 0.4, COURT.position.y, COURT.size.x - 0.8, 3.7), 40, PlantBeds.SHRUB)
	beds.fill(Rect2(GATE_E, BACK_Z, 40.0, 12.0), 110, PlantBeds.SHADE + PlantBeds.SHRUB)
	beds.fill(Rect2(GATE_E, -24.0, 45.0, 4.2), 90, PlantBeds.SHRUB + PlantBeds.MEADOW)
	beds.fill(Rect2(BACK_END, -24.0, 55.0, 2.4), 90, PlantBeds.SHRUB + PlantBeds.MEADOW)
	beds.commit(root)
	var skip := func(q: Vector2) -> bool: return is_nan(plant_height(q)) or in_planter(PLANTERS, q)
	CragFlora.meadow(root, Rect2(-44.0, WALL_Z, 88.0, 8.0), 0.0, 4.0, 63, skip, 0.2, plant_height)
	CragFlora.meadow(root, Rect2(GATE_E, -31.0, 44.0, 17.4), 0.0, 3.0, 67, skip, 0.2, plant_height)
	CragFlora.meadow(root, Rect2(-52.0, -31.0, 47.0, 17.4), 0.0, 3.0, 64, skip, 0.2, plant_height)
