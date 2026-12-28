class_name RegionLuoyangNorthStreet
extends LuoyangBlock

## 洛阳北街（看板 #63）：织锦布庄、回春药铺、威远镖局、六扇门、百炼铁匠铺一字排开，正中一条巷子通北邙门。
## 挂在 region_luoyang_city.gd 下面，本文件用自己的坐标，AT 是在整张洛阳图里的位置。布局来自 assets_build/60_luoyang_layout/layout_data.py 的 NORTH。
## 西边一段街高出三级，布庄和药铺在上面。

const NORTH_GLB := "lyn_street.glb"
const AT := Vector3(0.0, 4.0, -25.5)
const X_END := 52.0
const HIGH := 0.45 # 西边那段街
const STEP_X := Vector2(-16.4, -17.4) # 三级台阶：低的一头、高的一头
const STEP_Z := Vector2(-2.6, 3.4)
const WALK_X := Vector2(-35.2, 30.4)
const EDGE_Z := 4.86 # 南边石栏
const YARD_Z := -5.45
const WALL_Z := -13.4
const LANE_X := 2.8
const LANE_END := -12.5

## 铺面：部件、正中 x、墙面 z、台基顶高、台基宽、踏步半宽、半面宽、进深、门前街面高
const SHOPS := [
	["LYN_Cloth", -30.9, -5.6, 0.75, 1.0, 1.6, 3.7, 5.0, HIGH],
	["LYN_Apothecary", -21.6, -5.6, 0.75, 1.0, 1.5, 3.6, 5.0, HIGH],
	["LYN_Escort", -10.1, -5.8, 0.45, 1.2, 2.2, 5.3, 6.0, 0.0],
	["LYN_Yamen", 11.0, -7.0, 1.2, 1.8, 2.4, 6.0, 6.0, 0.0],
	["LYN_Smith", 24.4, -5.6, 0.3, 1.0, 1.6, 4.2, 5.0, 0.0],
]
const PLANTERS := [
	[-26.7, -25.7, -5.6, -4.8, HIGH], [-4.3, -3.6, -7.6, -5.6, 0.0], [3.6, 4.4, -7.6, -5.6, 0.0], [17.7, 19.4, -6.4, -5.5, 0.0], [29.2, 30.4, -5.6, -4.8, 0.0],
	[-27.4, -23.4, 3.7, 4.5, HIGH], [-13.2, -11.8, 3.7, 4.5, 0.0], [-7.4, -4.8, 3.7, 4.5, 0.0], [4.8, 8.2, 3.7, 4.5, 0.0], [13.6, 15.4, 3.7, 4.5, 0.0], [17.4, 21.2, 3.7, 4.5, 0.0],
]
const TREES := [
	["fol_maple_lean", -26.2, -9.4], ["fol_maple_full", -16.7, -9.6], ["bamboo_cluster", -4.2, -10.6], ["bamboo_cluster", 4.3, -10.4], ["fol_maple_full", 18.9, -9.8], ["fol_maple_lean", 30.6, -8.8], ["fol_maple_full", -36.6, -9.0], ["fol_maple_full", 40.0, -9.4],
]
const LAMPS := [Vector3(-33.0, HIGH, 4.3), Vector3(-20.4, HIGH, 4.3), Vector3(-10.8, 0.0, 4.3), Vector3(-3.4, 0.0, 4.2), Vector3(3.4, 0.0, 4.2), Vector3(16.4, 0.0, 4.3), Vector3(27.0, 0.0, 4.3), Vector3(-2.6, 0.0, -11.4), Vector3(2.6, 0.0, -11.4)]
## 站着的人：贴图、位置、朝向（0 朝镜头 1 左 2 右 3 背面）
const PEOPLE := [
	["npc_ly_townswoman", Vector3(-32.0, HIGH, -3.3), 3], ["npc_ly_elder_man", Vector3(-21.0, HIGH, -3.2), 3], ["npc_civ_03", Vector3(-19.6, HIGH, -2.4), 1], ["npc_zhao", Vector3(-10.1, 0.0, -2.9), 0], ["npc_civ_01", Vector3(-6.4, 0.0, -2.0), 1],
	["npc_ly_constable", Vector3(7.8, 0.0, -3.6), 0], ["npc_ly_constable", Vector3(14.2, 0.0, -3.6), 0], ["npc_ly_guard", Vector3(-1.5, 0.0, -11.9), 0], ["npc_ly_guard", Vector3(1.5, 0.0, -11.9), 0], ["npc_ly_smith", Vector3(23.6, 0.3, -5.1), 0], ["npc_ly_xu", Vector3(11.0, 1.2, -5.9), 0], ["npc_ly_martial_wanderer", Vector3(26.4, 0.0, -2.6), 3],
]
const WALKERS := [
	{"id": "n_woman", "sheet": "npc_ly_townswoman_sheet.png", "normal": "npc_ly_townswoman_normal.png", "speed": 1.05, "waypoints": [Vector3(-14.0, 0.0, 1.2), Vector3(29.0, 0.0, 1.2), Vector3(29.0, 0.0, 0.4), Vector3(-14.0, 0.0, 0.4)]},
	{"id": "n_elder", "sheet": "npc_ly_elder_man_sheet.png", "normal": "npc_ly_elder_man_normal.png", "speed": 0.7, "waypoints": [Vector3(4.0, 0.0, -1.0), Vector3(20.0, 0.0, -1.0), Vector3(20.0, 0.0, -0.6), Vector3(4.0, 0.0, -0.6)]},
	{"id": "n_youth", "sheet": "npc_civ_05_sheet.png", "normal": "npc_civ_05_normal.png", "speed": 1.4, "waypoints": [Vector3(20.0, 0.0, 2.4), Vector3(-13.0, 0.0, 2.4), Vector3(-13.0, 0.0, 2.0), Vector3(20.0, 0.0, 2.0)]},
]
const OCCLUDERS := ["LYNTree_*", "LYS_FlagPole*", "LYS_Lamp_*", "SceneSign_lys_flag_*", "LYN_Drum", "LYN_ClothRack", "SceneSign_lys_plaque_*"]

var ambient: TownAmbient


static func street_y(x: float) -> float:
	return clampf(((STEP_X.x - x) / ((STEP_X.x - STEP_X.y) / 3.0) + 0.5) * HIGH / 3.0, 0.0, HIGH) if x < STEP_X.x + 0.1667 else 0.0


static func sample_walkable_height(p: Vector2, _is_upper_layer: bool = false) -> float:
	if absf(p.x) <= LANE_X and p.y < -4.4:
		return 0.0 if p.y >= LANE_END else -999.0
	for s: Array in SHOPS:
		var zf := float(s[2]) + float(s[4])
		var dx := absf(p.x - float(s[1]))
		if dx <= float(s[5]) - 0.1 and p.y <= step_front(s) and p.y > zf:
			return MountainKit.stairs_height(p.y, step_front(s), s[8], zf, s[3])
		if dx <= float(s[6]) + 0.2 and p.y <= zf:
			return float(s[3]) if p.y >= float(s[2]) + 0.25 else -999.0
	if p.y < YARD_Z + 0.15 or p.x < WALK_X.x or p.x > WALK_X.y or (p.y > EDGE_Z - 0.3 and absf(p.x) > 2.4):
		return -999.0
	if p.x < STEP_X.x and p.x > STEP_X.y - 0.1 and (p.y < STEP_Z.x or p.y > STEP_Z.y):
		return -999.0
	return street_y(p.x)


## 种花草的地方有多高；铺了石板的地方返回 NAN
static func plant_height(p: Vector2) -> float:
	for r: Array in PLANTERS:
		if p.x > float(r[0]) + 0.1 and p.x < float(r[1]) - 0.1 and p.y > float(r[2]) + 0.05 and p.y < float(r[3]) - 0.05:
			return float(r[4]) + 0.34
	if p.y > YARD_Z - 0.05 or p.y < WALL_Z + 0.1 or absf(p.x) < 3.5:
		return NAN
	if absf(p.x) < 5.0 and p.y < WALL_Z + 0.6:
		return NAN
	for s: Array in SHOPS:
		if absf(p.x - float(s[1])) < float(s[6]) + 0.55 and p.y > float(s[2]) - float(s[7]) - 0.4:
			return NAN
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
	var road := MountainKit.world_material("lys_road", 3, Color.WHITE)
	var side := MountainKit.world_material("lys_road_side", 3, Color.WHITE)
	var turf := CragFlora.mountain_ground(GroundBlend.make_material([], 5.0, 0.35))
	region_world_mats.append(turf)
	for part: Array in [[-X_END, STEP_X.y, HIGH], [STEP_X.y, X_END, 0.0]]:
		_slab(g, "NorthRoad", part[0], part[1], -2.6, 2.4, part[2], road, 0.7)
		_slab(g, "NorthSide", part[0], part[1], YARD_Z, -2.84, part[2], side, 0.7)
		_slab(g, "NorthSouthSide", part[0], part[1], 2.64, 5.0, part[2], side, 0.7)
		_slab(g, "NorthYard", part[0], part[1], WALL_Z - 0.2, YARD_Z, float(part[2]) - 0.01, turf)
		kit.edging([Vector2(part[0], -2.72), Vector2(part[1], -2.72)], part[2])
		kit.edging([Vector2(part[0], 2.52), Vector2(part[1], 2.52)], part[2])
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
	kit.rail(Vector3(3.2, 0.02, EDGE_Z), Vector3(X_END - 6.0, 0.02, EDGE_Z))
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


func _build_shops() -> void:
	var root := group("Shops")
	for s: Array in SHOPS:
		_shop(root, s, NORTH_GLB)
	for x: float in [5.2, 6.8, 8.4, 13.6, 15.2, 16.8]: # 六扇门前廊的柱子
		cyl_col(Vector3(x, 1.2, -5.7), 0.24, 2.0)
	_part(root, "LYN_Gate", Vector3(0.0, 0.0, WALL_Z + 0.3), "", 0.0, Vector3.ONE, NORTH_GLB)
	for i in range(6):
		for e: float in [-1.0, 1.0]:
			_part(root, "LYN_Wall", Vector3(e * (8.7 + 8.0 * float(i)), 0.0, WALL_Z), "LYNWall_%d%s" % [i, "W" if e < 0.0 else "E"], 0.0, Vector3.ONE, NORTH_GLB)
	const TILT := Vector3(-6.0, 0.0, 0.0)
	SceneSign.board(root, "lys_plaque_cloth", Vector3(-30.9, 0.75 + 2.62, -4.42), TILT)
	SceneSign.board(root, "lys_plaque_apothecary", Vector3(-21.6, 0.75 + 2.72, -4.56), TILT)
	SceneSign.board(root, "lys_plaque_escort", Vector3(-10.1, 0.45 + 3.02, -5.3), TILT)
	SceneSign.board(root, "lys_plaque_yamen", Vector3(11.0, 1.2 + 2.86, -5.42), TILT)
	SceneSign.board(root, "lys_plaque_smith", Vector3(24.4, 0.3 + 2.72, -4.56), TILT)
	SceneSign.board(root, "lys_plaque_north", Vector3(0.0, 4.46, WALL_Z + 0.42), Vector3.ZERO)
	for l: Array in [[-33.4, 3.0, -4.5], [-28.4, 3.0, -4.5], [-24.2, 3.1, -4.6], [-19.0, 3.1, -4.6], [-13.0, 3.5, -4.9], [-7.2, 3.5, -4.9], [7.4, 4.1, -5.3], [14.6, 4.1, -5.3], [21.4, 2.7, -4.6], [27.4, 2.7, -4.6]]:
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
	north.call("LYN_ClothRack", Vector3(-34.0, HIGH, -4.1), Vector3(2.7, 1.8, 0.6))
	north.call("LYN_Drum", Vector3(17.9, 0.0, -4.4), Vector3(1.5, 1.8, 0.8))
	north.call("LYN_Anvil", Vector3(21.4, 0.0, -3.9), Vector3(0.9, 1.0, 0.7))
	north.call("LYN_Trough", Vector3(11.0, 0.0, 3.9), Vector3(2.3, 0.9, 0.9))
	north.call("LYN_Hitch", Vector3(-9.6, 0.0, 4.0), Vector3(3.3, 1.2, 0.3))
	north.call("LYN_Chests", Vector3(-14.4, 0.0, -4.0), Vector3(2.1, 1.2, 0.8))
	for q: Array in [[Vector3(-6.4, 0.45, -5.25), "LYN_Rack"], [Vector3(28.0, 0.0, -4.3), "LYN_RackSmith"]]:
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
	for q: Array in [[7.0, 0], [15.0, 1]]:
		_cell(root, lion, q[1], Vector3(q[0], 0.0, -4.6), 2, Vector2(64.0, 96.0))
		box_col(Vector3(q[0], 0.8, -4.7), Vector3(0.9, 1.6, 0.6))
	var goods := _sprite_mat("lys_north_goods")
	for q: Array in [[-24.6, 0, HIGH, -4.1], [-18.6, 0, HIGH, -4.1], [-28.2, 2, HIGH, -4.2], [22.6, 3, 0.0, -4.1]]:
		_cell(root, goods, q[1], Vector3(q[0], q[2], q[3]))
		box_col(Vector3(q[0], float(q[2]) + 0.5, float(q[3]) - 0.1), Vector3(1.0, 1.0, 0.4))
	_cell(root, _sprite_mat("lys_sundries"), 3, Vector3(20.2, 0.0, -4.5))
	for f: Array in [[-26.2, "lys_flag_cloth", -4.3, HIGH], [-17.9, "lys_flag_medicine", -4.6, HIGH], [-4.5, "lys_flag_escort", -4.6, 0.0], [4.6, "lys_flag_yamen", -4.7, 0.0], [19.3, "lys_flag_smith", -4.6, 0.0]]:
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
		plant_tree(root, t[0], Vector2(x, t[2]), fposmod(x * 53.0, 360.0), 0.85 if t[0] == "bamboo_cluster" else 0.9, "LYNTree_%d" % i, func(q: Vector2) -> float: return HIGH if q.x < STEP_X.y else 0.0)
	var beds := PlantBeds.new(63, plant_height)
	for r: Array in PLANTERS:
		beds.fill(Rect2(r[0], r[2], float(r[1]) - float(r[0]), float(r[3]) - float(r[2])), 9, PlantBeds.SHRUB)
	beds.fill(Rect2(-44.0, WALL_Z, 88.0, 7.8), 130, PlantBeds.SHADE + PlantBeds.SHRUB)
	beds.commit(root)
	var skip := func(q: Vector2) -> bool: return is_nan(plant_height(q)) or in_planter(PLANTERS, q)
	CragFlora.meadow(root, Rect2(-44.0, WALL_Z, 88.0, 8.0), 0.0, 4.0, 63, skip, 0.2, plant_height)
