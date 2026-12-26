class_name RegionWudangMountain
extends MountainRegion

## 整张武当山（看板 #80）。本文件管太极广场和玉虚宫（#53）：南边石阶上来 → 广场 → 三道石阶上高台 → 大殿；
## 山门（region_wudang_gate.gd）、后院（region_wudang_back.gd）、半山平台和林间小路（region_wudang_links.gd）是挂在下面的分块。
## 整张图用本文件的坐标，分块各有 AT 偏移。
## 布局尺寸来自 assets_build/51_wudang_mountain/layout/layout_data.py（MAIN）；x 向东，z 向南（朝镜头）。
## 高台东边的院墙和月洞门归后院那一块。

const PLAZA_Y := 0.04
const TERRACE_Y := 1.8
const FLOOR_Y := 2.3
const SOUTH_Y := -2.1
const WALL_Z := -6.5
const EDGE_Z := 10.5
const LOWER_END := 26.0 # 山门石阶顶
const EAST_X := 15.0 # 高台上这条线以东归后院
const FAR_X := 75.0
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
const CENSERS := [Vector3(-6.0, TERRACE_Y, -9.0), Vector3(6.0, TERRACE_Y, -9.0)]
const RACK_POS := Vector3(-10.4, PLAZA_Y, 8.9)
const STAKES_POS := Vector3(11.0, PLAZA_Y, 7.2)
## 朝南的挡土墙：x 起止、墙面 z、底、顶
const WALLS := [
	[-23.0, -11.86, WALL_Z, -0.1, TERRACE_Y], [-7.94, -3.06, WALL_Z, -0.1, TERRACE_Y], [3.06, 7.94, WALL_Z, -0.1, TERRACE_Y], [11.86, 23.04, WALL_Z, -0.1, TERRACE_Y], [26.16, 46.0, WALL_Z, -0.1, TERRACE_Y],
	[-11.0, -3.06, EDGE_Z, SOUTH_Y - 0.1, 0.0], [3.06, 11.0, EDGE_Z, SOUTH_Y - 0.1, 0.0],
	[-23.0, -11.0, EDGE_Z, -8.8, 0.0], [11.0, 28.0, EDGE_Z, -8.8, 0.0], # 两头底下是山谷，墙脚砌到谷底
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
	[Vector3(9.0, -9.4, 1.1), Vector3(12.0, -11.6, 1.2), Vector3(19.0, -12.8, 1.2)],
	[Vector3(-9.0, -9.2, 1.0), Vector3(-12.6, -9.6, 1.1)],
	# 广场东边的林间小路，接后院南边的石阶
	[Vector3(11.0, 4.6, 1.0), Vector3(16.0, 4.8, 1.0), Vector3(20.6, 3.6, 1.0), Vector3(23.8, 0.8, 1.0), Vector3(24.6, -3.0, 1.1)],
]
const CLIFFS := [ # 件、x、z、转角、缩放、埋深
	["WK_Cliff_B", -20.5, -20.0, 12.0, 1.15, 1.2], ["WK_Cliff_A", -14.6, -22.6, 200.0, 1.2, 1.0],
	["WK_Cliff_B", 31.5, -3.0, 200.0, 0.8, 1.6], ["WK_Cliff_C", 28.6, 1.6, 60.0, 1.0, 0.8], ["WK_Cliff_C", 18.4, -3.6, 40.0, 1.0, 0.8], ["WK_Cliff_A", -24.5, 2.5, 120.0, 1.0, 1.2],
	["WK_Boulder_A", 18.4, 7.4, 25.0, 1.2, 0.3], ["WK_Boulder_B", 14.6, 9.2, 80.0, 1.0, 0.2], ["WK_Boulder_A", -15.2, 8.6, -20.0, 1.25, 0.3], ["WK_Boulder_B", -13.6, -11.9, 40.0, 0.9, 0.2],
	["WK_Boulder_A", -7.0, 14.6, 10.0, 1.3, 0.3], ["WK_Boulder_B", 6.4, 13.4, 60.0, 1.1, 0.2], ["WK_Boulder_A", 11.6, 15.0, 140.0, 1.2, 0.3],
]
const TREES := [
	["fol_pine_gnarled", -14.4, -11.4], ["fol_fir_spire", -13.4, -18.4], ["fol_pine_tall", -18.4, -16.6], ["fol_fir_spire", 12.8, -18.8], ["fol_fir_slender", -18.6, -10.4], ["fol_fir_spire", -21.0, -12.6],
	["fol_pine_gnarled", 16.6, 0.4], ["fol_fir_spire", 20.8, -1.4], ["fol_maple_full", 16.0, 8.2], ["fol_fir_slender", 22.6, 8.4], ["fol_pine_tall", 28.0, -3.8], ["fol_maple_full", 28.2, 5.2], ["fol_fir_spire", -19.6, 8.2], ["fol_pine_tall", -22.0, 5.4], ["fol_maple_full", -17.0, 9.4], ["fol_fir_slender", -21.6, -3.2],
	["fol_maple_sapling", -5.6, -5.4], ["fol_maple_sapling", 5.5, -5.5],
]
const DRILL_X := [6.2, 8.0]
const DRILL_Z := [2.6, 4.5, 6.4]
const OCCLUDERS := ["WT_Censer_*", "WT_WeaponRack", "WT_Stakes", "WT_Lamp_*", "WDTree_*", "WDBanner_*", "SceneSign_*"]


## 山门、后院、半山平台和小路
var parts: Array[Node3D] = []


static func in_back(p: Vector3) -> bool:
	return p.x > MOON_POS.x and p.z < WALL_Z


## 防雪范围只有一个：人在后院时给丹房廊下，其余时候给大殿廊下。进图和读档落位后由 WorldRouter 再调一次
func sync_shelter() -> void:
	var atmo: Variant = host_of(self).get("atmosphere_system")
	if player == null or not atmo is AtmosphereSystem:
		return
	if in_back(player.position):
		(atmo as AtmosphereSystem).set_region_shelter(RegionWudangBack.SHELTER_MIN + RegionWudangBack.AT, RegionWudangBack.SHELTER_MAX + RegionWudangBack.AT)
	else:
		(atmo as AtmosphereSystem).set_region_shelter(SHELTER_MIN, SHELTER_MAX)


func _process(delta: float) -> void:
	super._process(delta)
	if is_visible_in_tree():
		sync_shelter()


func owns(n: Node) -> bool:
	return not parts.any(func(part: Node) -> bool: return part.is_ancestor_of(n))


func sync_camera_occlusion(cam_pos: Vector3, hero_pos: Vector3, immediate: bool = true) -> Array[String]:
	var out := super.sync_camera_occlusion(cam_pos, hero_pos, immediate)
	if immediate: # 每帧的那次各块自己算
		for part in parts:
			out.append_array(part.call("sync_camera_occlusion", cam_pos, hero_pos, true))
	return out


func restore_occluders() -> void:
	get_occluder_fader().restore_all()
	for part in parts:
		(part.call("get_occluder_fader") as OccluderFader).restore_all()


static func up_y(z: float) -> float:
	return MountainKit.stairs_height(z, UP_Z.x, PLAZA_Y, UP_Z.y, TERRACE_Y)


## 整张图的脚下高度：先看落在哪一块，再问那一块
static func sample_walkable_height(p: Vector2, is_upper_layer: bool = false) -> float:
	var y := RegionWudangLinks.sample_walkable_height(p, is_upper_layer)
	if y > -900.0:
		return y
	if p.y >= RegionWudangGate.AT.z + float(RegionWudangGate.STAIR["z1"]):
		return RegionWudangGate.sample_walkable_height(p - Vector2(RegionWudangGate.AT.x, RegionWudangGate.AT.z), is_upper_layer) + RegionWudangGate.AT.y
	if p.x > MOON_POS.x and p.y < WALL_Z:
		return RegionWudangBack.sample_walkable_height(p - Vector2(RegionWudangBack.AT.x, RegionWudangBack.AT.z), is_upper_layer) + RegionWudangBack.AT.y
	return plaza_height(p)


static func plaza_height(p: Vector2) -> float:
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
	if p.x > TERRACE_X.y and p.x <= MOON_POS.x and absf(p.y - MOON_POS.z) < 1.0: # 月洞门
		return TERRACE_Y
	return TERRACE_Y if p.x >= TERRACE_X.x and p.x <= TERRACE_X.y and p.y >= TERRACE_NORTH else -999.0


# ---------------------------------------------------------------- 地形：高台、广场两侧、南边坡下，各一片

static func _wave(p: Vector2) -> float:
	return 0.35 * sin(p.x * 0.41 + 1.3) + 0.25 * sin(p.x * 0.93 + p.y * 0.37)


static func _upper(p: Vector2) -> float:
	var side := maxf(0.0, absf(p.x) - 17.0)
	var back := maxf(0.0, -21.0 - p.y)
	return TERRACE_Y + side * 0.34 + back * 0.42 + minf(side + back, 1.5) * 0.35 * _wave(p)


static func _middle(p: Vector2) -> float:
	if p.x < 0.0:
		var side := maxf(0.0, -p.x - 21.0)
		return side * 0.42 + minf(side, 1.5) * 0.3 * _wave(p)
	# 东边：小路这一段平着，再往东落进山谷，过了后院就是崖底
	var y := lerpf(0.0, _lower(Vector2(p.x, EDGE_Z)), smoothstep(27.0, 34.0, p.x) * smoothstep(-5.0, EDGE_Z, p.y))
	y = lerpf(y, RegionWudangBack.AT.y + RegionWudangBack.DEEP, smoothstep(45.0, 49.0, p.x))
	return y + east_ridge(p.x) * (1.0 - smoothstep(WALL_Z, 5.0, p.y)) # 后院东边那道山脊往南慢慢收掉


## 深谷东边的山脊，挡住天际线
static func east_ridge(x: float) -> float:
	return clampf((x - RegionWudangBack.AT.x - 27.0) * 0.36, 0.0, 11.0)


## 广场南边一直到山门石阶顶：和山门那块同一道山脊
static func _lower(p: Vector2) -> float:
	return RegionWudangGate.ground_height(p - Vector2(RegionWudangGate.AT.x, RegionWudangGate.AT.z)) + RegionWudangGate.AT.y


## 植物脚下的真实高度
static func ground_mesh_height(p: Vector2) -> float:
	if p.y < WALL_Z:
		return patch_height(p, -46.0, WALL_Z, _upper)
	return patch_height(p, WALL_Z, EDGE_Z, _middle) if p.y < EDGE_Z else patch_height(p, EDGE_Z, LOWER_END, _lower)


func build() -> Dictionary:
	begin("Region_S05_WudangMountain", "RegionS05Collisions", OCCLUDERS)
	var ground := CragFlora.mountain_ground(GroundBlend.make_material(PATHS, 11.0, 1.1, 1.3))
	var spots: Array = []
	for r: Array in CLIFFS:
		spots.append(Vector3(r[1], r[2], 1.6 if String(r[0]).begins_with("WK_Cliff") else 0.9))
	GroundBlend.add_rock(ground, spots, 0.10)
	ground_patch("GroundUpper", ground, -46.0, WALL_Z, _upper, -X_HALF, EAST_X)
	ground_patch("GroundMiddle", ground, WALL_Z, EDGE_Z, _middle, -X_HALF, FAR_X)
	ground_patch("GroundLower", ground, EDGE_Z, LOWER_END, _lower, -X_HALF, FAR_X)
	var back := func(p: Vector2) -> float:
		var q := p - Vector2(RegionWudangBack.AT.x, RegionWudangBack.AT.z)
		return RegionWudangBack.AT.y + (RegionWudangBack._upper(q) if q.y < RegionWudangBack.WALL_Z else RegionWudangBack._lower(q))
	ground_seam("GroundSeamWest", ground, Vector2(-X_HALF, EDGE_Z), Vector2(-21.0, EDGE_Z), _middle, _lower)
	ground_seam("GroundSeamEast", ground, Vector2(26.0, EDGE_Z), Vector2(FAR_X, EDGE_Z), _middle, _lower)
	ground_seam("GroundSeamYard", ground, Vector2(44.0, WALL_Z), Vector2(FAR_X, WALL_Z), _middle, back)
	ground_seam("GroundSeamHall", ground, Vector2(EAST_X, -46.0), Vector2(EAST_X, WALL_Z), _upper, back)
	region_world_mats.append(ground)
	_build_stonework()
	_build_landmarks()
	_build_nature()
	for s: float in [-1.0, 1.0]:
		for i in range(DRILL_X.size()):
			for k in range(DRILL_Z.size()):
				add_idle_figure("WT_Drill_%s%d%d" % ["W" if s < 0.0 else "E", i, k], "npc_wudang_sword", Vector3(s * float(DRILL_X[i]), PLAZA_Y, DRILL_Z[k]), 0 if s < 0.0 else 1)
	_build_collisions()
	cyl_col(Vector3(4.5, -2.0, 24.4), 0.28, 1.6) # 进香的杜大娘
	cyl_col(Vector3(-10.6, 1.8, -9.6), 0.28, 1.6) # 老田
	for part: Node3D in [RegionWudangLinks.new(), RegionWudangGate.new(), RegionWudangBack.new()]:
		part.set("player", player)
		part.position = part.get("AT")
		add_child(part)
		var ctx: Dictionary = part.call("build")
		parts.append(part)
		_add_new(region_world_mats, ctx["world_materials"])
		_add_new(region_veg_mats, ctx["veg_materials"])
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
		[Vector3(-20.8, TERRACE_Y, -6.72), Vector3(-12.05, TERRACE_Y, -6.72)], [Vector3(12.05, TERRACE_Y, -6.72), Vector3(23.2, TERRACE_Y, -6.72)], [Vector3(26.0, TERRACE_Y, -6.72), Vector3(44.6, TERRACE_Y, -6.72)],
		[Vector3(-13.0, 0.0, 10.28), Vector3(-3.25, 0.0, 10.28)], [Vector3(3.25, 0.0, 10.28), Vector3(13.0, 0.0, 10.28)],
		[Vector3(-13.0, 0.0, -6.2), Vector3(-13.0, 0.0, 1.4)], [Vector3(-13.0, 0.0, 5.2), Vector3(-13.0, 0.0, 10.28)], [Vector3(13.0, 0.0, -6.2), Vector3(13.0, 0.0, 3.4)], [Vector3(13.0, 0.0, 5.8), Vector3(13.0, 0.0, 10.28)],
	]:
		kit.rail(r[0], r[1])
	# 铺地：整块铺满、收边，不缺角；正中是石嵌太极图，南北甬道用条石。两侧栏杆脚下各留一条花池
	var slabs := ["WK_Slab_A", "WK_Slab_B", "WK_Slab_C"]
	var plaza := func(c: Vector2) -> bool:
		if Vector2(c.x - DISC.x, c.y - DISC.z).length() < DISC_R - 0.75 or (absf(c.x) < 2.6 and c.y < -1.6):
			return true
		if c.y < -1.4 and (absf(c.x) > 8.2 and absf(c.x) < 11.6):
			return true
		if c.y < -4.2 and absf(c.x) < 8.0: # 台脚花池
			return true
		return false
	kit.bedding(-12.0, 12.0, -4.2, 10.4, PLAZA_Y)
	for i in range(-43, 43): # 太极图圆盘按条登记成铺地
		var half := sqrt(DISC_R * DISC_R - pow((float(i) + 0.5) * 0.1, 2.0))
		kit.mark_paved(Rect2(DISC.x - half, DISC.z + float(i) * 0.1, half * 2.0, 0.1), PLAZA_Y)
	kit.pave(-12.0, -2.6, -6.4, 10.2, PLAZA_Y, slabs, Vector2.ONE, plaza)
	kit.pave(-2.6, 2.6, -6.4, 7.0, PLAZA_Y, slabs, Vector2.ONE, plaza)
	kit.pave(2.6, 12.0, -6.4, 10.2, PLAZA_Y, slabs, Vector2.ONE, plaza)
	kit.pave(-2.6, 2.6, 7.0, 10.6, PLAZA_Y + 0.02, ["WK_Bar_A", "WK_Bar_B"], Vector2(1.2, 0.42))
	kit.pave_brick(-10.9, 10.9, -11.6, -6.9, TERRACE_Y + 0.02)
	for s: Vector2 in UP: # 石阶口接到台面
		kit.pave_brick(s.x, s.y, -7.6 if absf(s.x) > 3.0 else -6.9, WALL_Z, TERRACE_Y + 0.02 if absf(s.x) < 3.0 else TERRACE_Y + 0.015)
	kit.pave(12.0, 13.2, 3.6, 5.6, PLAZA_Y, slabs) # 栏杆缺口，出去是林间小路
	kit.pave_brick(10.9, 15.2, -13.3, -12.1, TERRACE_Y + 0.02) # 通月洞门的小路
	kit.pave_brick(-10.4, 10.4, -14.5, -11.7, FLOOR_Y + 0.01)
	kit.commit()
	var i := 0
	for w: Array in WALLS:
		hang_vines(root, w, 5300 + i)
		i += 1
	for r: Array in CLIFFS:
		var k := float(r[4])
		var rock := kit.cliff(r[0], Vector3(r[1], ground_mesh_height(Vector2(r[1], r[2])) - float(r[5]), r[2]), r[3], Vector3(k, k, k))
		rock.name = "WT_Rock_%d" % rock.get_index()
		CragFlora.grow(rock, 560 + rock.get_index())
	_build_disc(root)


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
	for i in range(CENSERS.size()):
		_part(root, "WT_Censer", CENSERS[i], 0.0, "WT_Censer_%d" % i)
	_part(root, "WT_WeaponRack", RACK_POS)
	_part(root, "WT_Stakes", STAKES_POS)
	for s: float in [-1.0, 1.0]:
		MountainKit.own_part(GlbLoader.instantiate_kit_part("wd_pine_steps.glb", "WD_TaoBanner", root, Vector3(s * 7.6, TERRACE_Y, -10.9), Vector3.ZERO, Vector3.ONE, "WDBanner_%s" % ("W" if s < 0.0 else "E")), true)
		cyl_col(Vector3(s * 7.6, TERRACE_Y, -10.9), 0.28, 2.0)
	add_lamps(root, LAMPS, "WT_Lamp")
	for x: float in [-5.6, 0.0, 5.6]:
		add_light(root, Vector3(x, 4.6, -12.9), 6.0) # 廊下
	SceneSign.post(root, "sign_taiji", Vector3(8.6, PLAZA_Y, 9.5))
	SceneSign.post(root, "sign_houyuan", Vector3(14.0, TERRACE_Y, -13.9))


## 不许长东西的地方返回 NAN，其余返回地面高度
static func plant_height(p: Vector2) -> float:
	if p.y > EDGE_Z - 0.9 and p.y < EDGE_Z + 0.15 or p.y > WALL_Z - 0.75 and p.y < WALL_Z + 0.12:
		return NAN # 挡土墙和栏杆
	if absf(p.x) < 3.4 and p.y > 6.4 or p.y > 16.2 and absf(p.x) < 12.4 or p.x > EAST_X - 0.8 and p.y < WALL_Z:
		return NAN # 南石阶、半山平台、后院
	if p.x > 11.8 and p.x < 13.6 and p.y > 3.2 and p.y < 6.0:
		return NAN # 栏杆缺口
	if p.x > RegionWudangLinks.SIDE_X.x - 0.6 and p.x < RegionWudangLinks.SIDE_X.y + 0.6 and p.y < RegionWudangLinks.SIDE_Z.x + 0.3 and p.y > WALL_Z:
		return NAN # 通后院的石阶
	for l: Vector3 in RegionWudangLinks.LAMPS:
		if p.distance_to(Vector2(l.x, l.z)) < 0.75:
			return NAN
	if p.y < EDGE_Z and p.y > WALL_Z:
		var in_pool := absf(p.x) > 3.4 and absf(p.x) < 7.7 and p.y < -4.4
		var rim := absf(p.x) > 12.05 and absf(p.x) < 12.75 and (p.x > 0.0 or p.y < 0.8 or p.y > 5.8)
		if absf(p.x) < 13.3 and not in_pool and not rim:
			return NAN
		if absf(p.x - DORM_POS.x) < 3.7 and p.y > DORM_POS.z - 2.6 and p.y < DORM_POS.z + 3.0:
			return NAN
	if p.y < WALL_Z:
		if p.x > 10.5 and p.x < 17.0 and p.y > -14.2 and p.y < -11.8:
			return NAN # 通月洞门的小路
		if absf(p.x) < 11.0 or absf(p.x) > 8.3 and absf(p.x) < 11.5 and p.y > -7.7 or absf(p.x - MOON_POS.x) < 0.75 and p.y > -21.0:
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
		var p := Vector2(rng.randf_range(-33.0, 14.0), rng.randf_range(-36.0, 6.0))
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
	_build_beds(root)
	var skip := func(p: Vector2) -> bool: return is_nan(plant_height(p)) or GroundBlend.path_distance(p, PATHS) < 0.15 and absf(p.x) > 13.2
	CragFlora.meadow(root, Rect2(-16.9, -20.8, 5.9, 13.4), TERRACE_Y, 3.6, 541, skip, 0.16)
	CragFlora.meadow(root, Rect2(11.0, -20.8, 3.2, 13.4), TERRACE_Y, 3.6, 542, skip, 0.16)
	CragFlora.meadow(root, Rect2(-20.9, -6.2, 7.8, 15.6), 0.0, 3.4, 543, skip, 0.16)
	CragFlora.meadow(root, Rect2(13.1, -6.2, 14.4, 15.6), 0.0, 4.0, 544, skip, 0.18)
	CragFlora.meadow(root, Rect2(-11.9, 10.7, 23.8, 5.4), SOUTH_Y, 3.2, 545, skip, 0.16)
	for s: float in [-1.0, 1.0]:
		CragFlora.meadow(root, Rect2(3.4 if s > 0.0 else -7.7, -6.3, 4.3, 1.9), 0.0, 9.0, 546 + int(s), skip, 0.35)
		CragFlora.meadow(root, Rect2(12.05 if s > 0.0 else -12.75, -6.2, 0.7, 15.6), 0.0, 5.0, 549 + int(s), skip, 0.3)
	var tuft := GroundBlend.make_tuft_material()
	region_veg_mats.append(tuft)
	GroundBlend.scatter_tufts(root, Rect2(-34.0, -36.0, 48.0, 15.0), 0.0, [], 950, tuft, 554, 0.1, Rect2(), ground_mesh_height).name = "TuftsHill"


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
	box_col(Vector3(TERRACE_X.x - 0.3, 2.9, -10.4), Vector3(0.6, 2.2, 7.8))
	for x: float in [-8.8, -6.9, -4.4, -1.7, 1.7, 4.4, 6.9, 8.8]:
		cyl_col(Vector3(x, FLOOR_Y, HALL_POS.z + 3.2), 0.26, 2.0)
	for c: Vector3 in CENSERS:
		cyl_col(c, 0.78, 2.0)
	cyl_col(Vector3(-14.4, TERRACE_Y, -11.4), 0.42, 2.4)
	# 广场
	box_col(RACK_POS + Vector3(0.0, 0.8, 0.0), Vector3(2.8, 1.6, 0.7))
	box_col(STAKES_POS + Vector3(0.0, 0.8, 0.0), Vector3(2.2, 1.6, 1.8))
	for s: float in [-1.0, 1.0]:
		cyl_col(Vector3(s * 5.55, 0.0, -5.45), 0.3, 2.0)
	# 弟子房小院
	box_col(Vector3(DORM_POS.x, 1.2, DORM_POS.z + 0.4), Vector3(6.7, 2.6, 5.3))
	box_col(Vector3(-16.8, 1.0, 5.3), Vector3(8.0, 2.4, 0.5))
	box_col(Vector3(YARD.position.x - 0.2, 1.0, 3.2), Vector3(0.5, 2.4, 5.0))
	box_col(Vector3(-13.5, 1.0, 0.9), Vector3(1.3, 2.4, 0.9))
