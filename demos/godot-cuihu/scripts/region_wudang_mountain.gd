class_name RegionWudangMountain
extends MountainRegion

## 武当山第二张图：太极广场和玉虚宫（看板 #53）。南边石阶上来 → 广场 → 三道石阶上高台 → 大殿。
## 布局尺寸来自 assets_build/51_wudang_mountain/layout/layout_data.py（MAIN）；x 向东，z 向南（朝镜头）。
## 丹炉和蒲团暂时摆在高台两侧，后院（#54）做好后搬过去；月洞门在那之前关着。

const PLAZA_Y := 0.04
const TERRACE_Y := 1.8
const FLOOR_Y := 2.3
const SOUTH_Y := -2.1
const WALL_Z := -6.5
const EDGE_Z := 10.5
const UP := [Vector2(-2.6, 2.6), Vector2(-11.4, -8.4), Vector2(8.4, 11.4)] # 上高台的三道石阶（x 范围）
const UP_Z := Vector2(-1.2, -6.5)
const SOUTH_STAIR_Z := Vector2(16.5, 10.5)
const SOUTH_STAIR_Y := -2.0
const PORCH_STAIR_Z := Vector2(-10.6, -11.6)
const PORCH_STAIR_X := 2.2
const HALL_POS := Vector3(0.0, FLOOR_Y, -16.3)
const PORCH_WALL_Z := -14.4
const TERRACE_X := Vector2(-15.2, 14.4)
const TERRACE_NORTH := -13.8
const YARD := Rect2(-20.0, 1.6, 7.0, 3.4) # 弟子房前的小院
const DISC := Vector3(0.0, PLAZA_Y + 0.012, 3.0)
const DISC_R := 4.36
const DORM_POS := Vector3(-17.3, 0.0, -1.4)
const MOON_POS := Vector3(14.9, TERRACE_Y, -12.8)
const FURNACE_POS := Vector3(12.8, TERRACE_Y, -9.0)
const CUSHION_POS := Vector3(-12.6, TERRACE_Y, -10.0)
const CENSERS := [Vector3(-6.0, TERRACE_Y, -9.0), Vector3(6.0, TERRACE_Y, -9.0)]
const RACK_POS := Vector3(-10.4, PLAZA_Y, 8.9)
const STAKES_POS := Vector3(11.0, PLAZA_Y, 7.2)
## 朝南的挡土墙：x 起止、墙面 z、底、顶
const WALLS := [
	[-23.0, -11.86, WALL_Z, -0.1, TERRACE_Y], [-7.94, -3.06, WALL_Z, -0.1, TERRACE_Y], [3.06, 7.94, WALL_Z, -0.1, TERRACE_Y], [11.86, 23.0, WALL_Z, -0.1, TERRACE_Y],
	[-23.0, -3.06, EDGE_Z, SOUTH_Y - 0.1, 0.0], [3.06, 23.0, EDGE_Z, SOUTH_Y - 0.1, 0.0],
]
const LAMPS := [Vector3(-3.7, PLAZA_Y, 9.4), Vector3(3.7, PLAZA_Y, 9.4), Vector3(-3.7, PLAZA_Y, -1.4), Vector3(3.7, PLAZA_Y, -1.4), Vector3(-3.4, TERRACE_Y, -10.6), Vector3(3.4, TERRACE_Y, -10.6)]
const SHELTER_MIN := Vector3(-8.9, 2.2, -14.7)
const SHELTER_MAX := Vector3(8.9, 5.7, -12.3)

const PATHS := [
	# 广场底下的土，缺角处露出来
	[Vector3(-11.0, 9.0, 2.0), Vector3(11.0, 9.0, 2.0)],
	[Vector3(-11.0, 4.5, 2.6), Vector3(11.0, 4.5, 2.6)],
	[Vector3(-11.0, 0.0, 2.4), Vector3(11.0, 0.0, 2.4)],
	# 小院到弟子房
	[Vector3(-12.0, 3.0, 1.1), Vector3(-15.5, 3.2, 1.1), Vector3(-17.3, 2.0, 1.0)],
	# 高台：殿前、去月洞门、去松树下
	[Vector3(-9.5, -9.0, 2.0), Vector3(9.5, -9.0, 2.0)],
	[Vector3(9.0, -9.4, 1.1), Vector3(12.0, -11.2, 1.0), Vector3(16.5, -12.8, 1.0)],
	[Vector3(-9.0, -9.2, 1.0), Vector3(-12.6, -9.6, 1.1)],
	# 山下来路
	[Vector3(0.0, 16.0, 2.4), Vector3(0.4, 22.0, 1.8), Vector3(1.6, 34.0, 1.6)],
]
const CLIFFS := [ # 件、x、z、转角、缩放、埋深
	["WK_Cliff_B", -20.5, -20.0, 12.0, 1.15, 1.2], ["WK_Cliff_B", 21.5, -20.5, -14.0, 1.15, 1.2], ["WK_Cliff_A", -14.6, -22.6, 200.0, 1.2, 1.0], ["WK_Cliff_A", 15.6, -23.0, 20.0, 1.2, 1.0],
	["WK_Cliff_B", 21.0, -3.6, 200.0, 0.9, 1.4], ["WK_Cliff_A", 23.0, 4.0, 60.0, 1.0, 1.2], ["WK_Cliff_C", 17.2, -4.4, 40.0, 0.9, 0.8], ["WK_Cliff_A", -24.5, 2.5, 120.0, 1.0, 1.2],
	["WK_Boulder_A", 15.0, 5.4, 25.0, 1.2, 0.3], ["WK_Boulder_B", 14.6, 9.2, 80.0, 1.0, 0.2], ["WK_Boulder_A", -15.2, 8.6, -20.0, 1.25, 0.3], ["WK_Boulder_B", -13.6, -11.9, 40.0, 0.9, 0.2],
	["WK_Boulder_A", -7.0, 14.6, 10.0, 1.3, 0.3], ["WK_Boulder_B", 6.4, 13.4, 60.0, 1.1, 0.2], ["WK_Boulder_A", 11.6, 15.0, 140.0, 1.2, 0.3],
]
const TREES := [
	["fol_pine_gnarled", -14.4, -11.4], ["fol_fir_spire", -13.4, -18.4], ["fol_pine_tall", -18.4, -16.6], ["fol_fir_spire", 12.8, -18.8], ["fol_fir_spire", 18.4, -17.2], ["fol_pine_tall", 17.6, -10.0], ["fol_fir_slender", -18.6, -10.4], ["fol_fir_spire", -21.0, -12.6],
	["fol_pine_gnarled", 16.6, -1.2], ["fol_fir_spire", 18.8, 1.8], ["fol_maple_full", 16.8, 7.4], ["fol_fir_slender", 19.6, 9.0], ["fol_fir_spire", -19.6, 8.2], ["fol_pine_tall", -22.0, 5.4], ["fol_maple_full", -17.0, 9.4], ["fol_fir_slender", -21.6, -3.2],
	["fol_maple_sapling", -5.6, -5.4], ["fol_maple_sapling", 5.5, -5.5],
]
const DRILL_X := [6.2, 8.0]
const DRILL_Z := [2.6, 4.5, 6.4]
const OCCLUDERS := ["WT_Censer_*", "WT_Furnace", "WT_WeaponRack", "WT_Stakes", "WT_Lamp_*", "WDTree_*", "WDBanner_*", "SceneSign_*"]


static func up_y(z: float) -> float:
	return MountainKit.stairs_height(z, UP_Z.x, PLAZA_Y, UP_Z.y, TERRACE_Y)


static func sample_walkable_height(p: Vector2, _is_upper_layer: bool = false) -> float:
	if p.y > EDGE_Z:
		return MountainKit.stairs_height(p.y, SOUTH_STAIR_Z.x, SOUTH_STAIR_Y, SOUTH_STAIR_Z.y, PLAZA_Y) if absf(p.x) <= 2.7 and p.y <= SOUTH_STAIR_Z.x else -999.0
	if p.y > WALL_Z:
		for s: Vector2 in UP:
			if p.x >= s.x - 0.05 and p.x <= s.y + 0.05:
				return up_y(p.y)
		if absf(p.x) <= 13.0:
			return PLAZA_Y
		return 0.0 if YARD.grow(0.2).has_point(p) else -999.0
	if absf(p.x) <= PORCH_STAIR_X + 0.05 and p.y > PORCH_STAIR_Z.y and p.y <= PORCH_STAIR_Z.x:
		return MountainKit.stairs_height(p.y, PORCH_STAIR_Z.x, TERRACE_Y, PORCH_STAIR_Z.y, FLOOR_Y)
	if absf(p.x) <= 10.5 and p.y <= PORCH_STAIR_Z.y:
		return FLOOR_Y if p.y >= PORCH_WALL_Z else -999.0
	return TERRACE_Y if p.x >= TERRACE_X.x and p.x <= TERRACE_X.y and p.y >= TERRACE_NORTH else -999.0


# ---------------------------------------------------------------- 地形：高台、广场两侧、南边坡下，各一片

static func _wave(p: Vector2) -> float:
	return 0.35 * sin(p.x * 0.41 + 1.3) + 0.25 * sin(p.x * 0.93 + p.y * 0.37)


static func _upper(p: Vector2) -> float:
	var side := maxf(0.0, absf(p.x) - 17.0)
	var back := maxf(0.0, -21.0 - p.y)
	return TERRACE_Y + side * 0.34 + back * 0.42 + minf(side + back, 1.5) * 0.35 * _wave(p)


static func _middle(p: Vector2) -> float:
	var side := maxf(0.0, absf(p.x) - (21.0 if p.x < 0.0 else 16.0))
	return side * 0.42 + minf(side, 1.5) * 0.3 * _wave(p)


static func _lower(p: Vector2) -> float:
	var side := maxf(0.0, absf(p.x) - 12.0)
	return SOUTH_Y + side * 0.12 + minf(side, 1.5) * 0.2 * _wave(p)


## 植物脚下的真实高度
static func ground_mesh_height(p: Vector2) -> float:
	if p.y < WALL_Z:
		return patch_height(p, -46.0, WALL_Z, _upper)
	return patch_height(p, WALL_Z, EDGE_Z, _middle) if p.y < EDGE_Z else patch_height(p, EDGE_Z, 42.0, _lower)


func build() -> Dictionary:
	begin("Region_S05_WudangMountain", "RegionS05Collisions", OCCLUDERS)
	var ground := CragFlora.mountain_ground(GroundBlend.make_material(PATHS, 11.0, 1.1, 1.3))
	var spots: Array = []
	for r: Array in CLIFFS:
		spots.append(Vector3(r[1], r[2], 1.6 if String(r[0]).begins_with("WK_Cliff") else 0.9))
	GroundBlend.add_rock(ground, spots, 0.10)
	ground_patch("GroundUpper", ground, -46.0, WALL_Z, _upper)
	ground_patch("GroundMiddle", ground, WALL_Z, EDGE_Z, _middle)
	ground_patch("GroundLower", ground, EDGE_Z, 42.0, _lower)
	region_world_mats.append(ground)
	_build_stonework()
	_build_landmarks()
	_build_nature()
	for s: float in [-1.0, 1.0]:
		for i in range(DRILL_X.size()):
			for k in range(DRILL_Z.size()):
				add_idle_figure("WT_Drill_%s%d%d" % ["W" if s < 0.0 else "E", i, k], "npc_wudang_disciple", Vector3(s * float(DRILL_X[i]), PLAZA_Y, DRILL_Z[k]), 2 if s < 0.0 else 1)
	_build_collisions()
	var out := result()
	out["shelter_min"] = SHELTER_MIN
	out["shelter_max"] = SHELTER_MAX
	return out


func _build_stonework() -> void:
	var root := group("TaijiStonework")
	var kit := MountainKit.new(root, collision_root, 53)
	for s: Vector2 in UP:
		kit.stairs(s.x, s.y, UP_Z.x, PLAZA_Y, UP_Z.y, TERRACE_Y, s.x > -3.0 and s.x < 0.0)
	kit.stairs(-2.6, 2.6, SOUTH_STAIR_Z.x, SOUTH_STAIR_Y, SOUTH_STAIR_Z.y, PLAZA_Y)
	kit.stairs(-PORCH_STAIR_X, PORCH_STAIR_X, PORCH_STAIR_Z.x, TERRACE_Y, PORCH_STAIR_Z.y, FLOOR_Y, false, false)
	for w: Array in WALLS:
		kit.wall(w[0], w[1], w[2], w[3], w[4])
	for r: Array in [
		[Vector3(-7.75, TERRACE_Y, -6.72), Vector3(-3.25, TERRACE_Y, -6.72)], [Vector3(3.25, TERRACE_Y, -6.72), Vector3(7.75, TERRACE_Y, -6.72)],
		[Vector3(-20.8, TERRACE_Y, -6.72), Vector3(-12.05, TERRACE_Y, -6.72)], [Vector3(12.05, TERRACE_Y, -6.72), Vector3(20.8, TERRACE_Y, -6.72)],
		[Vector3(-13.0, 0.0, 10.28), Vector3(-3.25, 0.0, 10.28)], [Vector3(3.25, 0.0, 10.28), Vector3(13.0, 0.0, 10.28)],
		[Vector3(-13.0, 0.0, -6.2), Vector3(-13.0, 0.0, 1.4)], [Vector3(-13.0, 0.0, 5.2), Vector3(-13.0, 0.0, 10.28)], [Vector3(13.0, 0.0, -6.2), Vector3(13.0, 0.0, 10.28)],
	]:
		kit.rail(r[0], r[1])
	# 铺地：广场四周缺角长草，正中是石嵌太极图，南北甬道用条石
	var rng := RandomNumberGenerator.new()
	rng.seed = 531
	var slabs := ["WK_Slab_A", "WK_Slab_B", "WK_Slab_C"]
	var plaza := func(c: Vector2) -> bool:
		if Vector2(c.x - DISC.x, c.y - DISC.z).length() < DISC_R - 0.75 or (absf(c.x) < 2.6 and (c.y > 6.6 or c.y < -0.6)):
			return true
		if c.y < -1.4 and (absf(c.x) > 8.2 and absf(c.x) < 11.6):
			return true
		if c.y < -4.2 and absf(c.x) < 8.0: # 台脚花池
			return true
		var edge := minf(minf(12.6 - absf(c.x), 10.2 - c.y), c.y + 6.4)
		return rng.randf() < (0.55 if edge < 0.8 else (0.22 if edge < 2.0 else 0.035))
	kit.pave(-13.0, 13.0, -6.4, 10.2, PLAZA_Y, slabs, Vector2.ONE, plaza)
	kit.pave(-2.6, 2.6, 7.0, 10.6, PLAZA_Y + 0.02, ["WK_Bar_A", "WK_Bar_B"], Vector2(1.2, 0.42))
	var terrace := func(c: Vector2) -> bool:
		var edge := minf(10.6 - absf(c.x), minf(c.y + 11.5, -6.9 - c.y))
		return rng.randf() < (0.5 if absf(c.x) > 9.6 else (0.14 if edge < 0.8 and absf(c.x) > 3.0 else 0.03))
	kit.pave(-10.6, 10.6, -11.6, -6.9, TERRACE_Y + 0.02, slabs, Vector2.ONE, terrace)
	kit.pave(-10.4, 10.4, -14.5, -11.7, FLOOR_Y + 0.01, slabs, Vector2.ONE)
	kit.commit()
	var i := 0
	for w: Array in WALLS:
		_hang_vines(root, w, 5300 + i)
		i += 1
	for r: Array in CLIFFS:
		var k := float(r[4])
		var rock := kit.cliff(r[0], Vector3(r[1], ground_mesh_height(Vector2(r[1], r[2])) - float(r[5]), r[2]), r[3], Vector3(k, k, k))
		rock.name = "WT_Rock_%d" % rock.get_index()
		CragFlora.grow(rock, 560 + rock.get_index())
	_build_disc(root)


## 压顶石比墙面探出一截，垂草照着探出后的边沿长，不然全藏在压顶石下面
func _hang_vines(root: Node3D, w: Array, rng_seed: int) -> void:
	var guide := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(float(w[1]) - float(w[0]) - 0.3, float(w[4]) - float(w[3]), 0.12)
	guide.mesh = bm
	root.add_child(guide)
	guide.position = Vector3((float(w[0]) + float(w[1])) * 0.5, (float(w[3]) + float(w[4])) * 0.5 + 0.03, float(w[2]) + 0.05)
	var vines := CragFlora.grow(guide, rng_seed, 0.62)
	if vines != null:
		vines.reparent(root, true)
	root.remove_child(guide)
	guide.free()


func _build_disc(root: Node3D) -> void:
	var std := StandardMaterial3D.new()
	std.resource_name = "wt_taiji_disc"
	std.albedo_texture = TextureLoader.load_tex("wt_taiji_disc_albedo.png")
	std.normal_enabled = true
	std.normal_texture = TextureLoader.load_tex("wt_taiji_disc_normal.png")
	std.roughness = 0.88
	var mat := GlbLoader.upgrade_standard_to_world_season(std, 3)
	GlbLoader.get_world_materials().erase(mat)
	region_world_mats.append(mat)
	var span := 512.0 * PlayerController.PIXEL_SIZE
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(48):
		for a: float in [-1.0, float(i), float(i) + 1.0]:
			var v := Vector2.ZERO if a < 0.0 else Vector2.from_angle(TAU * a / 48.0) * DISC_R
			st.set_normal(Vector3.UP)
			st.set_tangent(Plane(1.0, 0.0, 0.0, 1.0))
			st.set_uv(v / span + Vector2(0.5, 0.5))
			st.add_vertex(Vector3(v.x, 0.0, v.y))
	var mi := MeshInstance3D.new()
	mi.name = "WT_TaijiDisc"
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.position = DISC
	mi.layers = WaterSystem.LAYER_ABOVE_WATER
	root.add_child(mi)


func _part(root: Node3D, part: String, pos: Vector3, yaw: float = 0.0, node_name: String = "") -> void:
	MountainKit.own_part(GlbLoader.instantiate_kit_part("wd_taiji.glb", part, root, pos, Vector3(0.0, yaw, 0.0), Vector3.ONE, part if node_name == "" else node_name))


func _build_landmarks() -> void:
	var root := group("WudangLandmarks")
	_part(root, "WT_Hall", HALL_POS)
	_part(root, "WT_Base", Vector3(0.0, TERRACE_Y, HALL_POS.z))
	SceneSign.board(root, "sign_yuxu", HALL_POS + Vector3(0.0, 5.92, 2.68), Vector3(8.0, 0.0, 0.0))
	_part(root, "WT_Dorm", DORM_POS)
	_part(root, "WT_MoonGate", MOON_POS, 90.0)
	_part(root, "WT_MoonDoor", MOON_POS, 90.0)
	for i in range(2):
		_part(root, "WT_Wall", Vector3(MOON_POS.x, TERRACE_Y, -10.05 + 2.1 * float(i)), 90.0, "WT_Wall_S%d" % i)
	for i in range(3):
		_part(root, "WT_Wall", Vector3(MOON_POS.x, TERRACE_Y, -15.55 - 2.1 * float(i)), 90.0, "WT_Wall_N%d" % i)
	for i in range(CENSERS.size()):
		_part(root, "WT_Censer", CENSERS[i], 0.0, "WT_Censer_%d" % i)
	_part(root, "WT_Furnace", FURNACE_POS)
	_part(root, "WT_Cushion", CUSHION_POS)
	_part(root, "WT_WeaponRack", RACK_POS)
	_part(root, "WT_Stakes", STAKES_POS)
	for s: float in [-1.0, 1.0]:
		MountainKit.own_part(GlbLoader.instantiate_kit_part("wd_pine_steps.glb", "WD_TaoBanner", root, Vector3(s * 7.6, TERRACE_Y, -10.9), Vector3.ZERO, Vector3.ONE, "WDBanner_%s" % ("W" if s < 0.0 else "E")), true)
		cyl_col(Vector3(s * 7.6, TERRACE_Y, -10.9), 0.28, 2.0)
	add_lamps(root, LAMPS, "WT_Lamp")
	for x: float in [-5.6, 0.0, 5.6]:
		add_light(root, Vector3(x, 4.6, -12.9), 6.0) # 廊下
	SceneSign.post(root, "sign_taiji", Vector3(8.6, PLAZA_Y, 9.5))
	SceneSign.post(root, "sign_wendao", Vector3(4.5, TERRACE_Y, -11.1))
	SceneSign.post(root, "sign_danfang", FURNACE_POS + Vector3(1.0, 0.0, 1.0))
	SceneSign.post(root, "sign_jingshi", CUSHION_POS + Vector3(1.3, 0.0, -1.0))


## 不许长东西的地方返回 NAN，其余返回地面高度
static func plant_height(p: Vector2) -> float:
	if p.y > EDGE_Z - 0.9 and p.y < EDGE_Z + 0.15 or p.y > WALL_Z - 0.75 and p.y < WALL_Z + 0.12:
		return NAN # 挡土墙和栏杆
	if absf(p.x) < 3.4 and p.y > 6.4 and p.y < 17.4:
		return NAN
	if p.y < EDGE_Z and p.y > WALL_Z:
		var in_pool := absf(p.x) > 3.4 and absf(p.x) < 7.7 and p.y < -4.4
		var rim := absf(p.x) > 12.05 and absf(p.x) < 12.75 and (p.x > 0.0 or p.y < 0.8 or p.y > 5.8)
		if absf(p.x) < 13.3 and not in_pool and not rim:
			return NAN
		if absf(p.x - DORM_POS.x) < 3.7 and p.y > DORM_POS.z - 2.6 and p.y < DORM_POS.z + 3.0:
			return NAN
	if p.y < WALL_Z:
		if absf(p.x) < 10.9 or absf(p.x - MOON_POS.x) < 0.75 and p.y > -21.0:
			return NAN
		for q: Vector3 in [FURNACE_POS, CUSHION_POS]:
			if p.distance_to(Vector2(q.x, q.z)) < 1.35:
				return NAN
	for r: Array in CLIFFS:
		if String(r[0]).begins_with("WK_Boulder") and p.distance_to(Vector2(r[1], r[2])) < 1.05 * float(r[4]):
			return NAN
	return NAN if absf(p.x) > 13.2 and GroundBlend.path_distance(p, PATHS) < 0.25 or p.y > EDGE_Z and GroundBlend.path_distance(p, PATHS) < 0.25 else ground_mesh_height(p)


func _build_nature() -> void:
	var root := group("TaijiNature")
	var n := 0
	for t: Array in TREES:
		plant_tree(root, t[0], Vector2(t[1], t[2]), float(n) * 73.0, 0.94 + 0.05 * float(n % 4), "WDTree_%02d" % n, ground_mesh_height)
		n += 1
	# 大殿背后和两侧的林子
	var rng := RandomNumberGenerator.new()
	rng.seed = 5303
	var spots: Array[Vector2] = []
	var kinds := ["fol_fir_spire", "fol_fir_slender", "fol_pine_tall", "fol_fir_spire", "fol_pine_young"]
	for _i in range(1400):
		if spots.size() >= 62:
			break
		var p := Vector2(rng.randf_range(-33.0, 33.0), rng.randf_range(-36.0, 6.0))
		if p.y > -22.5 and absf(p.x) < (22.5 if p.y > -7.5 else 19.5):
			continue
		var ok := absf(p.y - WALL_Z) > 1.2
		for q in spots:
			ok = ok and q.distance_to(p) > 3.0
		for r: Array in CLIFFS:
			ok = ok and Vector2(r[1], r[2]).distance_to(p) > 4.0
		for t: Array in TREES:
			ok = ok and Vector2(t[1], t[2]).distance_to(p) > 2.6
		if ok:
			plant_tree(root, kinds[rng.randi_range(0, kinds.size() - 1)], p, rng.randf_range(0.0, 360.0), rng.randf_range(0.85, 1.1), "WT_Forest_%02d" % spots.size(), ground_mesh_height)
			spots.append(p)
	add_mist(root, Vector3(-17.0, 6.0, -23.0), Vector2(22.0, 8.0), 1.2, 0.7)
	add_mist(root, Vector3(18.0, 6.2, -24.0), Vector2(22.0, 8.0), 1.2, 4.1)
	add_mist(root, Vector3(0.0, -0.7, 21.5), Vector2(44.0, 7.0), 1.1, 2.4, 0.30)
	_build_beds(root)
	var skip := func(p: Vector2) -> bool: return is_nan(plant_height(p)) or GroundBlend.path_distance(p, PATHS) < 0.15 and absf(p.x) > 13.2
	CragFlora.meadow(root, Rect2(-16.9, -20.8, 5.9, 13.4), TERRACE_Y, 3.6, 541, skip, 0.16)
	CragFlora.meadow(root, Rect2(11.0, -20.8, 5.9, 13.4), TERRACE_Y, 3.6, 542, skip, 0.16)
	CragFlora.meadow(root, Rect2(-20.9, -6.2, 7.8, 15.6), 0.0, 3.4, 543, skip, 0.16)
	CragFlora.meadow(root, Rect2(13.1, -6.2, 2.8, 15.6), 0.0, 4.2, 544, skip, 0.18)
	CragFlora.meadow(root, Rect2(-11.9, 10.7, 23.8, 9.0), SOUTH_Y, 3.2, 545, skip, 0.16)
	for s: float in [-1.0, 1.0]:
		CragFlora.meadow(root, Rect2(3.4 if s > 0.0 else -7.7, -6.3, 4.3, 1.9), 0.0, 9.0, 546 + int(s), skip, 0.35)
		CragFlora.meadow(root, Rect2(12.05 if s > 0.0 else -12.75, -6.2, 0.7, 15.6), 0.0, 5.0, 549 + int(s), skip, 0.3)
	var tuft := GroundBlend.make_tuft_material()
	region_veg_mats.append(tuft)
	# 石板缝和缺角里的矮草
	var joints := func(p: Vector2) -> float:
		if Vector2(p.x, p.y - DISC.z).length() < DISC_R + 0.1 or p.y < -4.2 or absf(p.x) < 2.8 and (p.y > 6.6 or p.y < -0.4) or absf(p.x) > 8.0 and absf(p.x) < 11.9 and p.y < -0.9:
			return NAN
		return 0.0
	GroundBlend.scatter_tufts(root, Rect2(-12.8, -4.0, 25.6, 14.0), 0.0, [], 420, tuft, 553, 0.12, Rect2(), joints).name = "TuftsPlaza"
	GroundBlend.scatter_tufts(root, Rect2(-34.0, -36.0, 68.0, 15.0), 0.0, [], 1300, tuft, 554, 0.1, Rect2(), ground_mesh_height).name = "TuftsHill"


func _build_beds(root: Node3D) -> void:
	var beds := PlantBeds.new(5304, plant_height)
	for s: float in [-1.0, 1.0]:
		beds.fill(Rect2(3.6 if s > 0.0 else -7.5, -6.2, 3.9, 1.6), 24, PlantBeds.MEADOW) # 台脚花池
		beds.along([Vector2(s * 12.4, -5.8), Vector2(s * 12.4, 9.4)], 0.2, 26, PlantBeds.MEADOW)
		beds.along([Vector2(s * 3.9, 11.1), Vector2(s * 20.0, 11.1)], 0.3, 34, PlantBeds.SHADE)
		beds.along([Vector2(s * 3.9, 11.6), Vector2(s * 3.9, 17.0)], 0.35, 14, PlantBeds.SHADE)
		beds.fill(Rect2(4.0 if s > 0.0 else -16.0, 12.0, 12.0, 6.5), 60, PlantBeds.SHRUB)
		beds.along([Vector2(s * 11.6, -7.6), Vector2(s * 11.6, -20.0)], 0.4, 22, PlantBeds.MEADOW)
		beds.along([Vector2(s * 13.0, -7.6), Vector2(s * 20.5, -7.6)], 0.3, 18, PlantBeds.SHRUB)
		beds.fill(Rect2(15.8 if s > 0.0 else -22.0, -20.0, 6.2, 12.0), 34, PlantBeds.SHADE)
		beds.along([Vector2(s * 14.0, -5.9), Vector2(s * 21.0, -5.9)], 0.35, 18, PlantBeds.SHADE)
	beds.along([Vector2(14.1, -5.0), Vector2(14.1, 9.6)], 0.5, 40, PlantBeds.SHRUB)
	beds.fill(Rect2(14.5, -5.0, 7.0, 15.0), 50, PlantBeds.SHADE)
	beds.along([Vector2(-14.0, 5.9), Vector2(-20.5, 5.9)], 0.4, 20, PlantBeds.SHRUB)
	beds.along([Vector2(-14.0, 7.6), Vector2(-14.0, 9.6)], 0.4, 8, PlantBeds.MEADOW)
	beds.fill(Rect2(-22.0, 6.0, 8.6, 3.6), 24, PlantBeds.SHADE)
	beds.along([Vector2(-13.7, -5.6), Vector2(-13.7, 0.8)], 0.25, 16, PlantBeds.MEADOW)
	beds.along([Vector2(14.0, -8.0), Vector2(14.0, -11.0)], 0.15, 8, PlantBeds.MEADOW)
	beds.fill(Rect2(-15.8, -13.8, 3.8, 3.2), 14, PlantBeds.SHADE)
	for r: Array in CLIFFS:
		var big := String(r[0]).begins_with("WK_Cliff")
		var rad := (3.0 if big else 1.35) * float(r[4])
		beds.along([Vector2(r[1] - rad, r[2] + rad * 0.95), Vector2(r[1] + rad, r[2] + rad * 0.95)], 0.3, 14 if big else 8, PlantBeds.SHADE if big else PlantBeds.MEADOW)
	beds.commit(root, collision_root)


func _build_collisions() -> void:
	cyl_col(Vector3(-13.6, TERRACE_Y, -11.9), 0.58 * 0.9, 2.0) # 蒲团北边的石头
	# 高台：台基边沿、殿墙、西北两边、月洞门和院墙
	for s: float in [-1.0, 1.0]:
		box_col(Vector3(s * 6.4, 2.6, -11.75), Vector3(8.35, 1.6, 0.3))
		box_col(Vector3(s * 10.45, 2.9, -14.0), Vector3(0.3, 2.2, 4.8))
		box_col(Vector3(s * 12.6, 2.9, TERRACE_NORTH - 0.3), Vector3(4.6, 2.2, 0.6))
	box_col(Vector3(0.0, 3.6, PORCH_WALL_Z - 0.3), Vector3(21.0, 3.0, 0.6))
	box_col(Vector3(MOON_POS.x, 3.2, -14.0), Vector3(0.7, 2.8, 14.4))
	box_col(Vector3(TERRACE_X.x - 0.3, 2.9, -10.4), Vector3(0.6, 2.2, 7.8))
	for x: float in [-8.8, -6.9, -4.4, -1.7, 1.7, 4.4, 6.9, 8.8]:
		cyl_col(Vector3(x, FLOOR_Y, HALL_POS.z + 3.2), 0.26, 2.0)
	for c: Vector3 in CENSERS:
		cyl_col(c, 0.78, 2.0)
	cyl_col(FURNACE_POS, 0.66, 1.6)
	cyl_col(Vector3(-14.4, TERRACE_Y, -11.4), 0.42, 2.4)
	# 广场
	box_col(RACK_POS + Vector3(0.0, 0.8, 0.0), Vector3(2.8, 1.6, 0.7))
	box_col(STAKES_POS + Vector3(0.0, 0.8, 0.0), Vector3(2.2, 1.6, 1.8))
	for s: float in [-1.0, 1.0]:
		cyl_col(Vector3(s * 5.55, 0.0, -5.45), 0.3, 2.0)
	# 南石阶下端、弟子房小院
	box_col(Vector3(0.0, -1.0, SOUTH_STAIR_Z.x + 0.3), Vector3(6.4, 3.0, 0.6))
	box_col(Vector3(DORM_POS.x, 1.2, DORM_POS.z + 0.4), Vector3(6.7, 2.6, 5.3))
	box_col(Vector3(-16.8, 1.0, 5.3), Vector3(8.0, 2.4, 0.5))
	box_col(Vector3(YARD.position.x - 0.2, 1.0, 3.2), Vector3(0.5, 2.4, 5.0))
	box_col(Vector3(-13.5, 1.0, 0.9), Vector3(1.3, 2.4, 0.9))
