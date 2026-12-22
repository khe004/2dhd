class_name RegionWudangBack
extends MountainRegion

## 武当山第三张图：后院（看板 #54）。西边月洞门进来 → 石板院子、厢房、药圃 → 北边石阶上丹房 → 东边崖路到悬崖静室。
## 布局尺寸来自 assets_build/51_wudang_mountain/layout/layout_data.py（BACK）；x 向东，z 向南（朝镜头）。

const YARD_Y := 0.04
const TERRACE_Y := 2.2
const FLOOR_Y := 2.6
const CRAG_Y := 0.2
const PAVILION_Y := 0.34
const DEEP := -7.0
const WALL_Z := -8.6
const YARD := Rect2(-15.6, -8.4, 28.8, 17.2)
const UP_X := Vector2(-1.0, 3.0)
const UP_Z := Vector2(-2.4, -8.6)
const PORCH_X := Vector2(6.4, 9.6)
const PORCH_Z := Vector2(-11.8, -12.6)
const ALCHEMY_POS := Vector3(8.0, FLOOR_Y, -16.2)
const WING_POS := Vector3(-9.0, 0.0, -5.6)
const MOON_POS := Vector3(-16.1, 0.0, 3.4)
const PATH_RECT := Rect2(13.2, -0.6, 5.4, 2.6)
const CRAG := Rect2(18.6, -4.4, 7.4, 8.8)
const PAVILION_POS := Vector3(22.4, CRAG_Y, -0.8)
const DINGS := [Vector3(5.6, TERRACE_Y, -11.3), Vector3(10.4, TERRACE_Y, -11.3)]
const CUSHION_POS := Vector3(22.4, PAVILION_Y, -1.2)
const WELL_POS := Vector3(-9.5, YARD_Y, 5.6)
const JARS := [Vector3(-14.0, YARD_Y, -2.2), Vector3(-13.0, YARD_Y, -2.0), Vector3(12.4, TERRACE_Y, -11.6)]
const FIREWOOD := [Vector3(-3.0, YARD_Y, -4.6), Vector3(4.2, TERRACE_Y, -11.6)]
const FRAMES := [Vector3(7.0, 0.0, 4.1), Vector3(10.4, 0.0, 4.1), Vector3(7.0, 0.0, 5.7), Vector3(10.4, 0.0, 5.7), Vector3(7.0, 0.0, 7.3), Vector3(10.4, 0.0, 7.3)]
const RACKS := [Vector3(-3.6, YARD_Y, 6.8), Vector3(11.6, YARD_Y, -6.6)]
const WALLS := [[-23.0, -1.46, WALL_Z, -0.1, TERRACE_Y], [3.46, 14.2, WALL_Z, -0.1, TERRACE_Y]]
const LAMPS := [Vector3(-13.4, YARD_Y, 1.6), Vector3(-2.1, YARD_Y, -1.6), Vector3(4.1, YARD_Y, -1.6), Vector3(2.6, TERRACE_Y, -11.7), Vector3(12.6, TERRACE_Y, -9.3), Vector3(12.4, YARD_Y, 2.8), Vector3(19.5, CRAG_Y, -3.5)]
const SHELTER_MIN := Vector3(3.6, 2.5, -15.0)
const SHELTER_MAX := Vector3(12.4, 5.8, -13.5)

const PATHS := [
	[Vector3(-16.5, 3.4, 1.4), Vector3(-8.0, 3.4, 2.2), Vector3(1.0, 3.0, 2.4), Vector3(12.0, 1.0, 1.6), Vector3(15.0, 0.7, 0.7)],
	[Vector3(-24.0, 3.4, 1.0), Vector3(-16.5, 3.4, 1.2)],
	[Vector3(-14.0, -1.0, 1.8), Vector3(11.0, -1.0, 2.2)],
	[Vector3(-1.0, -10.2, 1.4), Vector3(12.0, -10.4, 1.4)],
	[Vector3(5.6, 4.1, 0.7), Vector3(11.8, 4.1, 0.7)], [Vector3(5.6, 5.7, 0.7), Vector3(11.8, 5.7, 0.7)], [Vector3(5.6, 7.3, 0.7), Vector3(11.8, 7.3, 0.7)],
]
## 件、x、z、顶面高度（NAN 表示放在地面上，用埋深）、转角、缩放、埋深
const CLIFFS := [
	["WK_Cliff_B", -11.5, -15.6, NAN, 10.0, Vector3(1.0, 0.9, 1.0), 1.0], ["WK_Cliff_A", -6.0, -13.4, NAN, 200.0, Vector3(0.9, 0.8, 0.9), 0.8], ["WK_Cliff_B", -19.5, -10.8, NAN, 40.0, Vector3(0.9, 0.9, 0.9), 1.2],
	["WK_Boulder_A", -12.0, -10.4, NAN, 30.0, Vector3(1.1, 1.1, 1.1), 0.3], ["WK_Boulder_B", -3.6, -10.0, NAN, 80.0, Vector3.ONE, 0.2], ["WK_Boulder_A", -14.4, 8.0, NAN, -20.0, Vector3(1.0, 1.0, 1.0), 0.3], ["WK_Boulder_B", 3.6, 8.4, NAN, 60.0, Vector3(1.1, 1.1, 1.1), 0.2],
	# 崖路和静室脚下的石崖，顶面压在石板下面
	["WK_Cliff_A", 16.0, 3.7, -0.35, 10.0, Vector3(0.95, 1.8, 0.7), 0.0], ["WK_Cliff_A", 20.4, 5.3, -0.1, -8.0, Vector3(0.95, 1.8, 0.75), 0.0], ["WK_Cliff_A", 24.6, 5.2, -0.25, 12.0, Vector3(0.95, 1.8, 0.8), 0.0], ["WK_Cliff_A", 27.2, 0.6, -0.2, 95.0, Vector3(1.2, 1.8, 0.8), 0.0], ["WK_Cliff_C", 18.2, 5.6, -2.2, 30.0, Vector3(1.0, 2.2, 1.0), 0.0], ["WK_Cliff_C", 22.6, 7.0, -2.8, 70.0, Vector3(1.0, 2.0, 1.0), 0.0],
	["WK_Cliff_A", 16.0, -9.3, 1.7, 80.0, Vector3(0.6, 1.9, 0.85), 0.0], # 台地和院子交界的崖角
	["WK_Boulder_A", 14.0, 4.6, NAN, 20.0, Vector3(1.4, 1.4, 1.4), 0.3], ["WK_Boulder_A", 13.9, -3.2, NAN, 70.0, Vector3(1.3, 1.3, 1.3), 0.3], ["WK_Boulder_B", 13.8, 7.8, NAN, 10.0, Vector3(1.3, 1.3, 1.3), 0.3],
	# 瀑布后面的高崖
	["WK_Cliff_B", 19.6, -18.4, 7.4, 4.0, Vector3(1.35, 2.0, 1.2), 0.0], ["WK_Cliff_B", 28.0, -17.0, 5.4, 160.0, Vector3(1.2, 1.7, 1.2), 0.0], ["WK_Cliff_B", 35.0, -11.0, 2.0, 60.0, Vector3(1.2, 1.4, 1.2), 0.0],
]
const PART_TOP := {"WK_Cliff_A": 3.9, "WK_Cliff_B": 6.74, "WK_Cliff_C": 2.32}
const TREES := [
	["fol_fir_spire", -16.8, -12.6], ["fol_fir_slender", -9.0, -10.4], ["fol_pine_gnarled", -2.0, -12.2], ["fol_fir_spire", 0.4, -18.8], ["fol_pine_tall", -4.6, -18.6], ["fol_fir_spire", 11.4, -22.0],
	["fol_maple_full", -12.8, 7.4], ["fol_fir_slender", -18.4, 9.8], ["fol_pine_tall", -20.4, -1.0], ["fol_fir_spire", -21.4, 6.4],
	["fol_maple_sapling", 1.2, 8.0], ["fol_maple_sapling", 4.6, -5.6],
]
const OCCLUDERS := ["WB_Pavilion", "WB_Well", "WB_DryRack_*", "WB_Ding_*", "WB_Lamp_*", "WBTree_*", "SceneSign_*"]


static func sample_walkable_height(p: Vector2, _is_upper_layer: bool = false) -> float:
	if p.y <= WALL_Z:
		if p.x >= PORCH_X.x - 0.05 and p.x <= PORCH_X.y + 0.05 and p.y > PORCH_Z.y and p.y <= PORCH_Z.x:
			return MountainKit.stairs_height(p.y, PORCH_Z.x, TERRACE_Y, PORCH_Z.y, FLOOR_Y)
		if absf(p.x - ALCHEMY_POS.x) <= 5.4 and p.y <= PORCH_Z.y:
			return FLOOR_Y if p.y >= ALCHEMY_POS.z + 1.2 else -999.0
		return TERRACE_Y if p.x >= -2.9 and p.x <= 13.8 and p.y >= -13.4 else -999.0
	if p.x >= UP_X.x - 0.05 and p.x <= UP_X.y + 0.05 and p.y < UP_Z.x:
		return MountainKit.stairs_height(p.y, UP_Z.x, YARD_Y, UP_Z.y, TERRACE_Y)
	if YARD.has_point(p):
		return YARD_Y
	if p.x < YARD.position.x:
		return YARD_Y if p.x > -17.6 and absf(p.y - MOON_POS.z) < 1.0 else -999.0
	if CRAG.has_point(p):
		var d := Vector2(absf(p.x - PAVILION_POS.x), absf(p.y - PAVILION_POS.z))
		return PAVILION_Y if maxf(d.x, d.y) <= 2.8 else CRAG_Y
	if PATH_RECT.grow(0.05).has_point(p):
		return lerpf(YARD_Y, CRAG_Y, smoothstep(18.3, 18.6, p.x))
	return -999.0


# ---------------------------------------------------------------- 地形：院子、丹房台地，东边一路跌进云海

static func _wave(p: Vector2) -> float:
	return 0.35 * sin(p.x * 0.41 + 1.3) + 0.25 * sin(p.x * 0.93 + p.y * 0.37)


## 到崖边的距离：崖上为 0，往外为正
static func _off_edge(p: Vector2, east: float) -> float:
	var d := maxf(0.0, p.x - east)
	for r: Rect2 in [PATH_RECT.grow(0.35), CRAG.grow(0.1)]:
		d = minf(d, Vector2(maxf(maxf(r.position.x - p.x, p.x - r.end.x), 0.0), maxf(maxf(r.position.y - p.y, p.y - r.end.y), 0.0)).length())
	return d


## 崖底：近处沉在云里，北边和东边远处再升成山脊，把天际线挡住
static func _abyss(p: Vector2) -> float:
	return DEEP + clampf((-19.0 - p.y) * 0.56, 0.0, 17.0) + clampf((p.x - 31.0) * 1.3, 0.0, 11.0)


static func _upper(p: Vector2) -> float:
	var west := maxf(0.0, -14.0 - p.x)
	var back := maxf(0.0, -20.5 - p.y)
	var y := TERRACE_Y + west * 0.34 + back * 0.40 + minf(west + back, 1.5) * 0.35 * _wave(p)
	return lerpf(y, _abyss(p), smoothstep(0.0, 1.8, _off_edge(p, 14.4)))


static func _lower(p: Vector2) -> float:
	var west := maxf(0.0, -17.6 - p.x)
	var south := maxf(0.0, p.y - 9.6)
	var y := west * 0.30 - south * 0.10 + minf(west + south, 1.5) * 0.22 * _wave(p)
	return lerpf(y, _abyss(p), smoothstep(0.0, 1.8, _off_edge(p, 14.0)))


static func ground_mesh_height(p: Vector2) -> float:
	return patch_height(p, -46.0, WALL_Z, _upper) if p.y < WALL_Z else patch_height(p, WALL_Z, 42.0, _lower)


func build() -> Dictionary:
	begin("Region_S05_WudangBack", "RegionS05BackCollisions", OCCLUDERS)
	var ground := CragFlora.mountain_ground(GroundBlend.make_material(PATHS, 11.0, 1.1, 1.3))
	var spots: Array = []
	for r: Array in CLIFFS:
		if is_nan(r[3]):
			spots.append(Vector3(r[1], r[2], 1.6 if String(r[0]).begins_with("WK_Cliff") else 0.9))
	GroundBlend.add_rock(ground, spots, 0.10)
	ground_patch("GroundUpper", ground, -46.0, WALL_Z, _upper)
	ground_patch("GroundLower", ground, WALL_Z, 42.0, _lower)
	_build_seam(ground)
	region_world_mats.append(ground)
	_build_stonework()
	_build_landmarks()
	_build_waterfall()
	_build_nature()
	add_idle_figure("WB_Disciple_0", "npc_wudang_disciple", Vector3(-6.4, YARD_Y, -1.4), 0)
	add_idle_figure("WB_Disciple_1", "npc_wudang_disciple", Vector3(4.8, YARD_Y, 5.0), 2)
	_build_collisions()
	var out := result()
	out["shelter_min"] = SHELTER_MIN
	out["shelter_max"] = SHELTER_MAX
	return out


## 崖外两片地在 WALL_Z 处不一样高，竖着补一条，不然从缝里看得见天
func _build_seam(mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(13, int(X_HALF)):
		var a := Vector3(i, _upper(Vector2(i, WALL_Z)), WALL_Z)
		var b := Vector3(i + 1, _upper(Vector2(i + 1, WALL_Z)), WALL_Z)
		var c := Vector3(i + 1, _lower(Vector2(i + 1, WALL_Z)), WALL_Z)
		var d := Vector3(i, _lower(Vector2(i, WALL_Z)), WALL_Z)
		GroundBlend.add_face(st, a, b, c, a.y, Vector3.BACK)
		GroundBlend.add_face(st, a, c, d, a.y, Vector3.BACK)
	var mi := MeshInstance3D.new()
	mi.name = "GroundSeam"
	mi.mesh = st.commit()
	mi.material_override = mat
	add_child(mi)


func _build_stonework() -> void:
	var root := group("BackStonework")
	var kit := MountainKit.new(root, collision_root, 54)
	kit.stairs(UP_X.x, UP_X.y, UP_Z.x, YARD_Y, UP_Z.y, TERRACE_Y, true)
	kit.stairs(PORCH_X.x, PORCH_X.y, PORCH_Z.x, TERRACE_Y, PORCH_Z.y, FLOOR_Y, false, false)
	for w: Array in WALLS:
		kit.wall(w[0], w[1], w[2], w[3], w[4])
	for r: Array in [
		[Vector3(-13.6, TERRACE_Y, -8.82), Vector3(-1.65, TERRACE_Y, -8.82)], [Vector3(3.65, TERRACE_Y, -8.82), Vector3(14.0, TERRACE_Y, -8.82)], [Vector3(14.0, TERRACE_Y, -8.82), Vector3(14.0, TERRACE_Y, -13.2)],
		[Vector3(13.9, 0.0, -0.95), Vector3(18.5, CRAG_Y - 0.1, -0.95)], [Vector3(13.9, 0.0, 2.35), Vector3(18.5, CRAG_Y - 0.1, 2.35)],
		[Vector3(18.8, CRAG_Y, 4.2), Vector3(25.8, CRAG_Y, 4.2)], [Vector3(25.8, CRAG_Y, 4.2), Vector3(25.8, CRAG_Y, -4.2)], [Vector3(18.8, CRAG_Y, -4.2), Vector3(25.8, CRAG_Y, -4.2)],
	]:
		kit.rail(r[0], r[1])
	var rng := RandomNumberGenerator.new()
	rng.seed = 541
	var slabs := ["WK_Slab_A", "WK_Slab_B", "WK_Slab_C"]
	# 院子不铺满：主路和房前铺石板，药圃、树下、墙根都露着土和草
	var yard := func(c: Vector2) -> bool:
		if c.x > UP_X.x - 0.6 and c.x < UP_X.y + 0.6 and c.y < UP_Z.x + 0.4 or c.x > 4.4 and c.y > 3.0 or c.x < -3.0 and c.y < -3.2:
			return true
		if c.y < -4.4 and c.x > 3.4 or c.y > 5.4 and c.x > -8.0 or Vector2(c.x + 12.8, c.y - 7.4).length() < 2.6:
			return true
		var edge := minf(c.x + 15.6, 9.0 - c.y)
		return rng.randf() < (0.6 if edge < 1.2 else (0.10 if absf(c.y - 2.6) < 1.8 else 0.24))
	kit.pave_brick(-15.4, 13.6, -8.4, 8.6, YARD_Y, yard)
	var terrace := func(c: Vector2) -> bool:
		return rng.randf() < (0.55 if c.x < -1.6 or c.x > 12.6 or c.y < -11.8 and absf(c.x - 8.0) > 4.6 else 0.08)
	kit.pave_brick(-2.8, 13.6, -12.4, -9.0, TERRACE_Y + 0.02, terrace)
	kit.pave(13.6, 18.6, -0.5, 1.9, YARD_Y, slabs, Vector2.ONE, func(_c: Vector2) -> bool: return rng.randf() < 0.42)
	kit.pave(18.7, 25.9, -4.3, 4.3, CRAG_Y, slabs, Vector2.ONE, func(c: Vector2) -> bool: return (absf(c.x - PAVILION_POS.x) > 3.0 or absf(c.y - PAVILION_POS.z) > 3.0) and rng.randf() < 0.26)
	kit.commit()
	var i := 0
	for w: Array in WALLS:
		hang_vines(root, w, 5400 + i)
		i += 1
	for r: Array in CLIFFS:
		var k: Vector3 = r[5]
		var y := ground_mesh_height(Vector2(r[1], r[2])) - float(r[6]) if is_nan(r[3]) else float(r[3]) - float(PART_TOP[r[0]]) * k.y
		var rock := kit.cliff(r[0], Vector3(r[1], y, r[2]), r[4], k)
		rock.name = "WB_Rock_%d" % i
		CragFlora.grow(rock, 5410 + i, 1.0 if is_nan(r[3]) or float(r[3]) > 1.0 else 0.8)
		i += 1


func _part(root: Node3D, glb: String, part: String, pos: Vector3, yaw: float = 0.0, node_name: String = "") -> void:
	MountainKit.own_part(GlbLoader.instantiate_kit_part(glb, part, root, pos, Vector3(0.0, yaw, 0.0), Vector3.ONE, part if node_name == "" else node_name))


func _build_landmarks() -> void:
	var root := group("WudangBackLandmarks")
	_part(root, "wd_back.glb", "WB_Alchemy", ALCHEMY_POS)
	_part(root, "wd_back.glb", "WB_Wing", WING_POS)
	_part(root, "wd_back.glb", "WB_Pavilion", PAVILION_POS)
	_part(root, "wd_back.glb", "WB_Well", WELL_POS)
	for i in range(JARS.size()):
		_part(root, "wd_back.glb", "WB_Jar", JARS[i], 0.0, "WB_Jar_%d" % i)
	for i in range(FIREWOOD.size()):
		_part(root, "wd_back.glb", "WB_Firewood", FIREWOOD[i], 0.0, "WB_Firewood_%d" % i)
	for i in range(FRAMES.size()):
		_part(root, "wd_back.glb", "WB_HerbFrame", FRAMES[i], 0.0, "WB_HerbFrame_%d" % i)
	for i in range(RACKS.size()):
		_part(root, "wd_back.glb", "WB_DryRack", RACKS[i], 0.0, "WB_DryRack_%d" % i)
	for i in range(DINGS.size()):
		_part(root, "wd_back.glb", "WB_Ding", DINGS[i], 0.0, "WB_Ding_%d" % i)
	root.add_child(puff("AlchemySmoke", ALCHEMY_POS + Vector3(0.0, 9.5, 0.7), 30, 6.0, 0.30, Color(0.80, 0.82, 0.82, 0.34), 0.55, Vector3(0.7, 0.1, 0.1)))
	_part(root, "wd_taiji.glb", "WT_Cushion", CUSHION_POS, 0.0, "WB_Cushion")
	_part(root, "wd_taiji.glb", "WT_MoonGate", MOON_POS, 90.0, "WB_MoonGate")
	for z: float in [6.15, 8.25, 10.35, 0.65, -1.45, -3.55, -5.65, -7.75]:
		_part(root, "wd_taiji.glb", "WT_Wall", Vector3(MOON_POS.x, 0.0, z), 90.0, "WB_Wall_%d" % root.get_child_count())
	add_lamps(root, LAMPS, "WB_Lamp")
	add_light(root, Vector3(8.0, 4.6, -13.9), 6.0)
	add_light(root, Vector3(-9.0, 2.4, -3.4), 5.0)
	add_light(root, PAVILION_POS + Vector3(0.0, 2.4, 0.0), 5.5)
	SceneSign.post(root, "sign_danfang", Vector3(4.6, TERRACE_Y, -9.7))
	SceneSign.post(root, "sign_jingshi", Vector3(19.6, CRAG_Y, -2.3))


## 瀑布和云海都在崖下，院子里看不到水面
func _build_waterfall() -> void:
	var root := group("BackAbyss")
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/waterfall.gdshader") as Shader
	var mi := MeshInstance3D.new()
	mi.name = "WB_Waterfall"
	var q := QuadMesh.new()
	q.size = Vector2(2.4, 12.4)
	mi.mesh = q
	mi.material_override = mat
	mi.position = Vector3(19.4, 0.8, -14.7)
	mi.rotation_degrees.x = -4.0
	mi.layers = WaterSystem.LAYER_MAIN_ONLY
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	for m: Array in [
		[Vector3(28.0, -4.6, 9.0), Vector2(34.0, 20.0), 1.1, 0.5, 0.55], [Vector3(24.0, -3.6, 11.0), Vector2(26.0, 16.0), 1.4, 2.1, 0.42], [Vector3(31.0, -3.2, -6.0), Vector2(22.0, 20.0), 1.2, 3.4, 0.5],
		[Vector3(20.0, -4.2, -9.0), Vector2(14.0, 12.0), 1.3, 4.6, 0.6], [Vector3(34.0, -2.4, 3.0), Vector2(18.0, 26.0), 1.0, 5.5, 0.4],
	]:
		add_mist(root, m[0], m[1], m[2], m[3], m[4])
		(root.get_child(root.get_child_count() - 1) as Node3D).rotation_degrees.x = -88.0
	add_mist(root, Vector3(20.0, -2.4, -13.4), Vector2(7.0, 5.0), 1.6, 1.2, 0.55)


# ---------------------------------------------------------------- 草木

## 不许长东西的地方返回 NAN，其余返回地面高度
static func plant_height(p: Vector2) -> float:
	if p.y > WALL_Z - 0.75 and p.y < WALL_Z + 0.12 or _off_edge(p, 13.9) > 0.1:
		return NAN
	if p.y < WALL_Z:
		if p.x > -2.9 and p.x < 13.7 and p.y > -12.3 or absf(p.x - ALCHEMY_POS.x) < 5.7 and p.y > -20.2 and p.y < -11.0:
			return NAN
	else:
		if p.x > UP_X.x - 0.7 and p.x < UP_X.y + 0.7 and p.y < UP_Z.x + 0.6 or absf(p.x - WING_POS.x) < 5.9 and p.y > WING_POS.z - 2.4 and p.y < WING_POS.z + 2.8:
			return NAN
		if absf(p.x - MOON_POS.x) < 0.75 or p.x > 13.2 and p.y > -1.3 and p.y < 2.7:
			return NAN
		if p.x > -15.4 and p.x < 13.2 and p.y > -3.0 and p.y < 5.2 and not (p.x > 4.6 and p.y > 3.2):
			return NAN
		if p.x > 4.9 and p.x < 12.4 and p.y > 3.4 and p.y < 9.9:
			return NAN # 药圃另外种
		for q: Vector3 in [Vector3(4.8, 0.0, 5.0), WELL_POS, RACKS[0], RACKS[1], FIREWOOD[0]]:
			if p.distance_to(Vector2(q.x, q.z)) < 1.4:
				return NAN
	for r: Array in CLIFFS:
		if String(r[0]).begins_with("WK_Boulder") and p.distance_to(Vector2(r[1], r[2])) < 1.05 * (r[5] as Vector3).x:
			return NAN
	return NAN if p.x < -16.0 and GroundBlend.path_distance(p, PATHS) < 0.25 else ground_mesh_height(p)


func _build_nature() -> void:
	var root := group("BackNature")
	var n := 0
	for t: Array in TREES:
		plant_tree(root, t[0], Vector2(t[1], t[2]), float(n) * 73.0, 0.94 + 0.05 * float(n % 4), "WBTree_%02d" % n, ground_mesh_height)
		n += 1
	var rng := RandomNumberGenerator.new()
	rng.seed = 5403
	var spots: Array[Vector2] = []
	var kinds := ["fol_fir_spire", "fol_fir_slender", "fol_pine_tall", "fol_fir_spire", "fol_pine_young"]
	for _i in range(2200):
		if spots.size() >= 70:
			break
		var p := Vector2(rng.randf_range(-33.0, 38.0), rng.randf_range(-36.0, 8.0))
		if p.x > 30.0 or p.x > -19.0 and p.y > -21.5 or p.x > 12.0 and p.y > -26.0 or p.x < -16.0 and absf(p.y - MOON_POS.z) < 2.5:
			continue
		var ok := absf(p.y - WALL_Z) > 1.2 and (_off_edge(p, 12.6) < 0.05 or p.x > 17.0 and p.y < -26.0)
		for q in spots:
			ok = ok and q.distance_to(p) > 3.0
		for r: Array in CLIFFS:
			ok = ok and Vector2(r[1], r[2]).distance_to(p) > 4.0
		for t: Array in TREES:
			ok = ok and Vector2(t[1], t[2]).distance_to(p) > 2.6
		if ok:
			plant_tree(root, kinds[rng.randi_range(0, kinds.size() - 1)], p, rng.randf_range(0.0, 360.0), rng.randf_range(0.85, 1.1), "WB_Forest_%02d" % spots.size(), ground_mesh_height)
			spots.append(p)
	add_mist(root, Vector3(-14.0, 6.0, -23.0), Vector2(24.0, 8.0), 1.2, 0.7)
	add_mist(root, Vector3(6.0, 6.4, -25.0), Vector2(22.0, 8.0), 1.2, 4.1)
	var beds := PlantBeds.new(5404, plant_height)
	beds.along([Vector2(-15.2, 5.2), Vector2(-15.2, 9.2)], 0.4, 14, PlantBeds.MEADOW)
	beds.fill(Rect2(-15.3, 5.4, 5.2, 4.0), 34, PlantBeds.SHRUB)
	beds.fill(Rect2(-8.0, 5.8, 12.4, 3.6), 56, PlantBeds.MEADOW)
	beds.along([Vector2(-15.6, 9.6), Vector2(13.6, 9.6)], 0.5, 80, PlantBeds.SHRUB)
	beds.fill(Rect2(-16.0, 9.8, 29.0, 6.0), 110, PlantBeds.SHADE)
	beds.fill(Rect2(3.8, -8.3, 9.6, 4.8), 50, PlantBeds.MEADOW)
	beds.along([Vector2(-15.0, -7.9), Vector2(-15.0, -3.2)], 0.4, 10, PlantBeds.SHADE)
	beds.along([Vector2(-3.0, -8.0), Vector2(-3.0, -3.4)], 0.6, 16, PlantBeds.MEADOW)
	beds.along([Vector2(13.4, 3.2), Vector2(13.4, 9.0)], 0.4, 18, PlantBeds.MEADOW)
	beds.along([Vector2(13.4, -8.0), Vector2(13.4, -1.6)], 0.4, 18, PlantBeds.MEADOW)
	beds.along([Vector2(-14.0, -9.9), Vector2(-3.2, -9.9)], 0.5, 40, PlantBeds.SHRUB)
	beds.fill(Rect2(-22.0, -20.0, 19.0, 9.6), 60, PlantBeds.SHADE)
	beds.fill(Rect2(-3.0, -20.0, 5.0, 7.4), 26, PlantBeds.SHADE)
	beds.fill(Rect2(-24.0, -8.0, 7.2, 20.0), 60, PlantBeds.SHADE)
	beds.commit(root, collision_root)
	# 药圃：一畦一种，比野地里整齐
	var soil := func(p: Vector2) -> float: return ground_mesh_height(p) + 0.05
	var herbs := PlantBeds.new(5405, soil)
	var crop := ["fol_fern_small", "fol_wildflower_gold", "fol_wildflower_white", "fol_fern_small", "fol_wildflower_white", "fol_tallgrass_clump"]
	for i in range(FRAMES.size()):
		for x: float in [-0.92, -0.46, 0.0, 0.46, 0.92]:
			for z: float in [-0.22, 0.22]:
				herbs.try_plant(crop[i], Vector2(FRAMES[i].x + x, FRAMES[i].z + z))
	herbs.commit(root)
	var skip := func(p: Vector2) -> bool: return is_nan(plant_height(p)) or ground_mesh_height(p) < -0.6
	CragFlora.meadow(root, Rect2(-15.4, 5.2, 28.8, 4.2), 0.0, 4.0, 5431, skip, 0.2)
	CragFlora.meadow(root, Rect2(3.6, -8.4, 10.0, 5.4), 0.0, 4.0, 5432, skip, 0.2)
	CragFlora.meadow(root, Rect2(-15.4, -8.4, 14.0, 5.4), 0.0, 4.0, 5433, skip, 0.15)
	CragFlora.meadow(root, Rect2(-14.0, -20.4, 11.0, 11.4), TERRACE_Y, 3.6, 5434, skip, 0.16)
	CragFlora.meadow(root, Rect2(-3.0, -20.4, 17.0, 11.4), TERRACE_Y, 3.6, 5435, skip, 0.16)
	var tuft := GroundBlend.make_tuft_material()
	region_veg_mats.append(tuft)
	# 石板缝里的矮草
	var joints := func(p: Vector2) -> float:
		return NAN if p.x > UP_X.x - 0.6 and p.x < UP_X.y + 0.6 and p.y < UP_Z.x + 0.4 or p.x < -3.0 and p.y < -2.8 or p.x > 4.9 and p.y > 3.6 else 0.0
	GroundBlend.scatter_tufts(root, Rect2(-15.2, -4.0, 28.4, 10.0), 0.0, [], 420, tuft, 5441, 0.12, Rect2(), joints).name = "TuftsYard"
	GroundBlend.scatter_tufts(root, Rect2(-2.6, -12.2, 16.0, 3.2), TERRACE_Y, [], 90, tuft, 5442, 0.12).name = "TuftsTerrace"
	GroundBlend.scatter_tufts(root, Rect2(18.9, -4.0, 6.8, 8.0), CRAG_Y - 0.02, [], 70, tuft, 5443, 0.12, Rect2(19.5, -3.7, 5.8, 5.8)).name = "TuftsCrag"
	GroundBlend.scatter_tufts(root, Rect2(-34.0, -36.0, 46.0, 15.0), 0.0, [], 1000, tuft, 5444, 0.1, Rect2(), ground_mesh_height).name = "TuftsHill"


func _build_collisions() -> void:
	# 院墙和月洞门：洞口留 1.9 米
	box_col(Vector3(MOON_POS.x, 1.4, -3.1), Vector3(0.7, 3.0, 11.0))
	box_col(Vector3(MOON_POS.x, 1.4, 7.0), Vector3(0.7, 3.0, 5.2))
	for s: float in [-1.0, 1.0]:
		box_col(Vector3(-17.4, 1.2, MOON_POS.z + s * 1.25), Vector3(2.0, 2.6, 0.5))
	box_col(Vector3(-18.1, 1.2, MOON_POS.z), Vector3(0.6, 2.6, 3.0))
	# 院子南、东两边
	box_col(Vector3(-1.2, 1.0, 9.1), Vector3(30.0, 2.6, 0.5))
	box_col(Vector3(13.7, 1.0, 5.8), Vector3(0.6, 2.6, 6.9))
	box_col(Vector3(13.7, 1.0, -4.8), Vector3(0.6, 2.6, 7.7))
	box_col(Vector3(WING_POS.x, 1.2, WING_POS.z + 0.1), Vector3(11.3, 2.6, 5.2))
	# 丹房台地
	box_col(Vector3(-3.2, 3.2, -11.0), Vector3(0.6, 2.4, 5.0))
	for x: float in [-0.3, 13.8]:
		box_col(Vector3(x, 3.2, -13.0), Vector3(5.8 if x < 0.0 else 0.8, 2.4, 0.6))
	for s: float in [-1.0, 1.0]:
		box_col(Vector3(ALCHEMY_POS.x + s * 3.55, 3.0, -12.68), Vector3(3.8, 1.6, 0.24))
		box_col(Vector3(ALCHEMY_POS.x + s * 5.4, 3.4, -14.4), Vector3(0.3, 2.4, 3.6))
	box_col(Vector3(ALCHEMY_POS.x, 3.9, ALCHEMY_POS.z + 0.9), Vector3(11.0, 3.0, 0.6))
	for x: float in [-4.4, -2.7, -0.95, 0.95, 2.7, 4.4]:
		cyl_col(ALCHEMY_POS + Vector3(x, 0.0, 2.5), 0.24, 2.0)
	# 崖路两侧由石栏挡住，静室西边缺口在崖路口
	for z: Vector2 in [Vector2(-4.4, -0.9), Vector2(2.3, 4.4)]:
		box_col(Vector3(18.5, 1.2, (z.x + z.y) * 0.5), Vector3(0.3, 2.4, z.y - z.x))
	for x: float in [-2.15, 2.15]:
		for z: float in [-2.15, 2.15]:
			cyl_col(PAVILION_POS + Vector3(x, 0.0, z), 0.24, 2.4)
	box_col(PAVILION_POS + Vector3(0.0, 0.8, -2.15), Vector3(4.3, 1.4, 0.5))
	box_col(PAVILION_POS + Vector3(2.15, 0.8, 0.0), Vector3(0.5, 1.4, 4.3))
	# 摆设
	for d: Vector3 in DINGS:
		cyl_col(d, 0.62, 1.6)
	cyl_col(WELL_POS, 1.0, 2.0)
	for j: Vector3 in JARS:
		cyl_col(j, 0.5, 1.2)
	for f: Vector3 in FIREWOOD:
		box_col(f + Vector3(0.0, 0.6, 0.0), Vector3(1.9, 1.3, 0.8))
	for f: Vector3 in FRAMES:
		box_col(f + Vector3(0.0, 0.6, 0.0), Vector3(2.6, 1.3, 1.1))
	for r: Vector3 in RACKS:
		box_col(r + Vector3(0.0, 0.7, 0.0), Vector3(2.4, 1.5, 0.8))
	cyl_col(Vector3(-12.8, 0.0, 7.4), 0.42, 2.4)
	for t: Array in [[-14.4, 8.0, 0.95], [3.6, 8.4, 0.62], [1.2, 8.0, 0.24], [4.6, -5.6, 0.24]]: # 院里两块石头、两株小枫
		cyl_col(Vector3(t[0], 0.0, t[1]), t[2], 2.0)
