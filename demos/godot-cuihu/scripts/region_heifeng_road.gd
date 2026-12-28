class_name RegionHeifengRoad
extends Node3D

## T02 黑风官道（野外官道原型）：草地打底的土路、高低岩台和石岸（GroundBlend，任务 #40）、
## 翻倒威远镖车遇险现场、劫镖路障（解耦对接 #3）、完整 3D 碰撞围栏、东返回门与西洛阳路碑。

const WALK_X_MIN := -16.5
const WALK_X_MAX := 16.5
const WALK_Z_MIN := -0.8
const WALK_Z_MAX := 4.2
const ROAD_Y := 0.65

const ROADBLOCK_POS := Vector3(0.60, 0.65, 1.90)
const WAGON_WRECK_POS := Vector3(-4.55, 0.65, 0.12)
const PORTAL_EAST_POS := Vector3(16.00, 0.65, 1.80)
const SIGNPOST_WEST_POS := Vector3(-16.00, 0.65, 1.50)

## 土路折线：世界 X、世界 Z、半宽。主路贯穿东西，绕过镖车、穿过路障；一条岔路进北边山沟，一条踩到河边的断栏杆
const ROAD_PATHS := [
	[Vector3(-38.0, 2.6, 1.2), Vector3(-20.0, 1.1, 1.25), Vector3(-15.6, 1.8, 1.45), Vector3(-12.4, 1.2, 0.85), Vector3(-9.4, 2.3, 1.20), Vector3(-6.6, 2.5, 0.80), Vector3(-4.0, 1.9, 1.40), Vector3(-1.2, 2.4, 0.95), Vector3(1.6, 1.7, 1.45), Vector3(4.6, 1.1, 0.85), Vector3(7.4, 1.9, 1.15), Vector3(10.2, 2.6, 0.75), Vector3(13.2, 1.8, 1.15), Vector3(16.6, 1.6, 1.45), Vector3(20.0, 2.4, 1.1), Vector3(38.0, 1.4, 1.2)],
	[Vector3(0.9, 1.2, 0.9), Vector3(0.3, -1.3, 0.55), Vector3(0.6, -3.8, 0.70), Vector3(-0.2, -10.0, 0.85)],
	[Vector3(-3.6, 3.0, 0.7), Vector3(-3.1, 5.2, 0.55)],
]

## 北侧岩台：俯视轮廓（世界 XZ）、顶面高度。高的一层叠在矮的一层上，中间留出两棵柳树和山沟口的位置
const LEDGES := [
	[[-40.0, -9.0, -40.0, -2.2, -31.0, -2.8, -24.0, -2.1, -18.6, -2.5, -15.4, -2.2, -13.7, -3.3, -13.9, -9.0], 1.35],
	[[-40.0, -9.0, -40.0, -4.4, -28.0, -4.9, -19.6, -4.0, -16.4, -4.6, -16.0, -9.0], 2.15],
	[[-8.9, -9.0, -8.7, -3.4, -7.0, -2.6, -4.4, -2.9, -2.0, -2.5, -1.2, -3.6, -1.6, -9.0], 1.20],
	[[-6.9, -9.0, -6.6, -4.7, -4.6, -4.3, -2.8, -5.0, -2.9, -9.0], 1.95],
	[[1.9, -9.0, 1.7, -3.5, 2.9, -2.5, 5.4, -2.8, 7.6, -2.3, 8.5, -3.4, 8.4, -9.0], 1.45],
	[[3.2, -9.0, 3.3, -4.6, 5.0, -4.2, 6.9, -4.8, 6.8, -9.0], 2.25],
	[[12.8, -9.0, 12.9, -3.2, 14.6, -2.3, 18.4, -2.6, 25.0, -2.1, 32.0, -2.8, 40.0, -2.3, 40.0, -9.0], 1.25],
	[[15.2, -9.0, 15.4, -4.6, 18.0, -4.1, 24.0, -4.8, 40.0, -4.3, 40.0, -9.0], 2.05],
	# 路边的矮石台
	[[-13.0, -1.35, -12.6, -2.2, -11.9, -2.1, -11.9, -1.3], 0.95],
	[[9.0, -1.5, 9.2, -2.3, 10.1, -2.2, 10.0, -1.35], 0.92],
]
## 对面山上的黑风寨，隔着一道云谷（镜头在路南边约 22 米，高约 6.6 米）
const VISTA := [
	["far", "far_karst_range", Vector3(0.0, -18.0, -84.0), {"dist": 108.0, "tiles": 2.0, "offset": 0.55, "haze": 0.42, "foot_haze": 0.5}],
	["far", "far_heifeng_fort", Vector3(6.0, -17.0, -56.0), {"dist": 80.0, "haze": 0.12, "foot_haze": 0.55}],
	["fire", "", Vector3(-12.4, 6.3, -55.5), {"size": 0.7}],
	["fire", "", Vector3(2.1, 3.9, -55.5), {"size": 0.55}],
	["far", "wd2_cloud_sea_a_albedo", Vector3(0.0, -9.0, -32.0), {"dist": 56.0, "tiles": 6.0, "offset": 0.2, "haze": 0.25, "foot_haze": 0.2, "drift": 0.002}],
	["front", "front_bamboo", Vector3(0.0, 1.42, 8.0), {"width": 1.3}],
	["front", "front_grass", Vector3(0.0, -2.35, 8.0), {"width": 1.32, "hang": false}],
]
const GROUND_X := 38.0
const GROUND_Z_BACK := -14.0

var region_world_mats: Array[ShaderMaterial] = []
var region_veg_mats: Array[ShaderMaterial] = []
var collision_root: StaticBody3D
var roadblock_visual_root: Node3D
var roadblock_col_shapes: Array[CollisionShape3D] = []
var roadblock_cleared: bool = false
var wagon := "wreck" # 镖车：wreck 翻在路边，gone 修好赶走了，remains 被劫匪拆剩的几样
var _wagon_parts: Dictionary = {} # wreck、remains -> {"root": Node3D, "cols": [CollisionShape3D]}
var _world_shader: Shader = null


static func sample_walkable_height(p: Vector2, _is_upper_layer: bool = false) -> float:
	if p.x >= WALK_X_MIN - 0.15 and p.x <= WALK_X_MAX + 0.15 and p.y >= WALK_Z_MIN - 0.15 and p.y <= WALK_Z_MAX + 0.15:
		return ROAD_Y
	return -999.0


func build() -> Dictionary:
	name = "Region_T02_HeifengRoad"
	_world_shader = load("res://shaders/world_season_pbr.gdshader") as Shader

	var mat_ground := GroundBlend.make_material(ROAD_PATHS, 5.0, 0.36, 1.0)
	GroundBlend.add_rock(mat_ground, _rock_spots(), 0.12)
	var mat_tuft := GroundBlend.make_tuft_material()
	var mat_under := _make_region_world_mat("cliff", 8, TextureLoader.pixel_uv_scale_for("cliff"), Color(0.32, 0.40, 0.35), 0.94)
	var mat_wood := _make_region_world_mat("wood_plank", 4, TextureLoader.pixel_uv_scale_for("wood_plank"), Color(0.82, 0.72, 0.58), 0.88)
	var mat_wood_red := _make_region_world_mat("wood_red", 4, TextureLoader.pixel_uv_scale_for("wood_red"), Color(0.86, 0.76, 0.68), 0.85)
	var mat_stone := _make_region_world_mat("stone_block", 3, TextureLoader.pixel_uv_scale_for("stone_block"), Color(0.76, 0.78, 0.76), 0.90)
	var mat_cloth := _make_region_world_mat("plaster", 5, TextureLoader.pixel_uv_scale_for("plaster"), Color(0.68, 0.34, 0.28), 0.92)

	region_world_mats = [mat_ground, mat_tuft, mat_under, mat_wood, mat_wood_red, mat_stone, mat_cloth]

	_build_terrain_and_riverbank(mat_ground, mat_under)
	_build_tufts(mat_tuft)
	_build_cliffs_and_vegetation()
	add_child(FarVista.create(VISTA, Rect2(WALK_X_MIN, WALK_Z_MIN - 1.0, WALK_X_MAX - WALK_X_MIN, 7.0)))
	_build_roadside_fences_and_rocks()
	_build_overturned_escort_wagon(mat_wood, mat_wood_red, mat_cloth)
	_build_bandit_roadblock(mat_wood)
	_build_portals_and_signposts()
	_build_collisions()

	# Gather vegetation materials from GlbLoader so AtmosphereSystem drives all wind/season uniforms
	region_veg_mats = GlbLoader.get_vegetation_materials().duplicate()

	return {
		"world_materials": region_world_mats,
		"veg_materials": region_veg_mats,
		"collision_body": collision_root,
	}


## 镖车现在是什么样，挡不挡路跟着变
func set_wagon(state: String) -> void:
	wagon = state
	for k: String in _wagon_parts:
		(_wagon_parts[k]["root"] as Node3D).visible = k == state
		for cs: CollisionShape3D in _wagon_parts[k]["cols"]:
			cs.disabled = k != state


func set_encounter_cleared(encounter_id: String, cleared: bool) -> void:
	if encounter_id != "enc_bandit_heifeng_squad":
		return
	roadblock_cleared = cleared
	if roadblock_visual_root != null:
		roadblock_visual_root.visible = not cleared
	for cs in roadblock_col_shapes:
		if cs != null:
			cs.disabled = cleared


func _make_region_world_mat(prefix: String, role: int, uv_scale: Vector3, tint: Color, roughness_v: float) -> ShaderMaterial:
	var wm := ShaderMaterial.new()
	wm.resource_name = "t02_" + prefix
	wm.shader = _world_shader
	wm.set_shader_parameter("surface_role", role)
	wm.set_shader_parameter("albedo_color", tint)
	var a_tex := TextureLoader.load_tex(prefix + "_albedo.png")
	if a_tex != null:
		wm.set_shader_parameter("albedo_tex", a_tex)
		wm.set_shader_parameter("has_albedo_tex", 1.0)
	else:
		wm.set_shader_parameter("has_albedo_tex", 0.0)
	var n_tex := TextureLoader.load_tex(prefix + "_normal.png")
	if n_tex != null:
		wm.set_shader_parameter("normal_tex", n_tex)
		wm.set_shader_parameter("has_normal_tex", 1.0)
		wm.set_shader_parameter("normal_scale", 0.85)
	else:
		wm.set_shader_parameter("has_normal_tex", 0.0)
	var r_tex := TextureLoader.load_tex(prefix + "_roughness.png")
	if r_tex != null:
		wm.set_shader_parameter("roughness_tex", r_tex)
		wm.set_shader_parameter("has_roughness_tex", 1.0)
		wm.set_shader_parameter("roughness_channel_mask", Vector4(1.0, 0.0, 0.0, 0.0))
	else:
		wm.set_shader_parameter("has_roughness_tex", 0.0)
	wm.set_shader_parameter("roughness_val", roughness_v)
	wm.set_shader_parameter("has_metallic_tex", 0.0)
	wm.set_shader_parameter("metallic_val", 0.0)
	wm.set_shader_parameter("use_triplanar", 1.0)
	wm.set_shader_parameter("uv1_scale", uv_scale)
	# Outdoor wild road: disable shelter exclusion box by placing it outside scene
	wm.set_shader_parameter("shelter_min", Vector3(999.0, 999.0, 999.0))
	wm.set_shader_parameter("shelter_max", Vector3(999.0, 999.0, 999.0))
	return wm


func _add_box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, node_name: String = "Box", layer_mask: int = WaterSystem.LAYER_ABOVE_WATER) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.layers = layer_mask
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if layer_mask == WaterSystem.LAYER_ABOVE_WATER else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _add_cyl(parent: Node3D, pos: Vector3, radius: float, height: float, mat: Material, rot_deg: Vector3 = Vector3.ZERO, node_name: String = "Cyl") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 12
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.layers = WaterSystem.LAYER_ABOVE_WATER
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi


## 地面高度（世界 XZ）：岩台顶、平地，河岸以外返回 NAN。植物和草丛都按它摆，不再各写各的高度
static func ground_height(p: Vector2) -> float:
	if p.y > bank_top_z(p.x) - 0.10:
		return NAN
	var y := ROAD_Y
	for l: Array in LEDGES:
		if float(l[1]) > y and Geometry2D.is_point_in_polygon(p, _outline(l[0])):
			y = float(l[1])
	return y


## 离岩台边沿太近的地方不长草，免得草根悬在外面或插进石头
static func _tuft_height(p: Vector2) -> float:
	var y := ground_height(p)
	for o: Vector2 in [Vector2(0.45, 0.0), Vector2(-0.45, 0.0), Vector2(0.0, 0.45), Vector2(0.0, -0.45)]:
		if ground_height(p + o) != y:
			return NAN
	return y


## 南岸上沿的 Z：不走直线，进进出出
static func bank_top_z(x: float) -> float:
	return 4.95 + 0.26 * sin(x * 0.83 + 0.6) + 0.17 * sin(x * 1.97 + 2.1) + 0.09 * sin(x * 4.3)


static func _outline(flat: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(0, flat.size(), 2):
		out.append(Vector2(flat[i], flat[i + 1]))
	return out


## 岩台、大石头脚下露出的石地
static func _rock_spots() -> Array:
	return [
		Vector3(-15.5, -1.5, 0.75), Vector3(-10.8, -1.6, 0.8), Vector3(-6.4, -1.5, 0.7), Vector3(-0.9, -1.8, 0.6), Vector3(5.2, -1.6, 0.8), Vector3(11.4, -1.5, 0.75),
		Vector3(-13.6, -2.7, 0.7), Vector3(-1.5, -3.0, 0.6), Vector3(8.4, -2.8, 0.7), Vector3(13.0, -2.6, 0.7), Vector3(-10.6, 4.4, 0.55), Vector3(1.3, 4.5, 0.6), Vector3(10.4, 4.5, 0.6),
	]


## 平地一整片，顶面 Y=0.65；南缘是不规则的石岸，一直斜到水下；北边叠几层岩台
func _build_terrain_and_riverbank(mat_ground: Material, mat_under: Material) -> void:
	var terrain := Node3D.new()
	terrain.name = "RoadTerrain"
	add_child(terrain)

	var rng := RandomNumberGenerator.new()
	rng.seed = 408
	# 岸坡的横断面：离上沿多远、多高。水面以上和以下分成两个网格，平面倒影只照水上的部分
	var profile := [Vector2(0.0, ROAD_Y), Vector2(0.10, 0.42), Vector2(0.34, 0.33), Vector2(0.44, 0.03), Vector2(0.95, -0.45), Vector2(1.7, -1.35)]
	const WATER_ROW := 3
	var cols: Array = []
	var x := -GROUND_X
	while x <= GROUND_X:
		var col: Array[Vector3] = []
		for r in range(profile.size()):
			var q: Vector2 = profile[r]
			var jz := 0.0 if r == 0 else rng.randf_range(-0.09, 0.16)
			var jy := rng.randf_range(-0.07, 0.07) if r in [1, 2] else 0.0
			col.append(Vector3(x, q.y + jy, bank_top_z(x) + q.x + jz))
		cols.append(col)
		x += 0.5
	var above := SurfaceTool.new()
	above.begin(Mesh.PRIMITIVE_TRIANGLES)
	var below := SurfaceTool.new()
	below.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(cols.size() - 1):
		var a: Array = cols[i]
		var b: Array = cols[i + 1]
		var back_a := Vector3(a[0].x, ROAD_Y, GROUND_Z_BACK)
		var back_b := Vector3(b[0].x, ROAD_Y, GROUND_Z_BACK)
		GroundBlend.add_face(above, back_a, back_b, b[0], ROAD_Y, Vector3.UP)
		GroundBlend.add_face(above, back_a, b[0], a[0], ROAD_Y, Vector3.UP)
		for r in range(profile.size() - 1):
			var st := above if r < WATER_ROW else below
			var facing := Vector3(0.0, 0.6, 1.0)
			GroundBlend.add_face(st, a[r], b[r], b[r + 1], ROAD_Y, facing)
			GroundBlend.add_face(st, a[r], b[r + 1], a[r + 1], ROAD_Y, facing)
	_add_mesh(terrain, above.commit(), mat_ground, "RoadGround", WaterSystem.LAYER_ABOVE_WATER)
	_add_mesh(terrain, below.commit(), mat_under, "RiverbankUnderwater", WaterSystem.LAYER_MAIN_ONLY)

	for i in range(LEDGES.size()):
		_add_mesh(terrain, GroundBlend.make_ledge(_outline(LEDGES[i][0]), ROAD_Y - 0.05, float(LEDGES[i][1]), 60 + i), mat_ground, "RockLedge_%02d" % i, WaterSystem.LAYER_ABOVE_WATER)


func _add_mesh(parent: Node3D, mesh: Mesh, mat: Material, node_name: String, layer_mask: int) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.layers = layer_mask
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if layer_mask == WaterSystem.LAYER_ABOVE_WATER else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func _build_tufts(mat_tuft: ShaderMaterial) -> void:
	var root := Node3D.new()
	root.name = "RoadTufts"
	add_child(root)
	var h := Callable(RegionHeifengRoad, "_tuft_height")
	GroundBlend.scatter_tufts(root, Rect2(-24.0, -7.0, 48.0, 6.4), ROAD_Y, ROAD_PATHS, 900, mat_tuft, 41, 0.22, Rect2(), h).name = "TuftsNorth"
	GroundBlend.scatter_tufts(root, Rect2(-24.0, -0.6, 48.0, 4.6), ROAD_Y, ROAD_PATHS, 260, mat_tuft, 42, 0.06, Rect2(), h).name = "TuftsRoadside"
	GroundBlend.scatter_tufts(root, Rect2(-24.0, 4.0, 48.0, 1.2), ROAD_Y, ROAD_PATHS, 420, mat_tuft, 43, 0.20, Rect2(), h).name = "TuftsBank"
	# 石头和岩台脚下成片的野花
	var beds := [Vector2(-14.6, -1.5), Vector2(-9.6, -1.7), Vector2(-7.4, -1.9), Vector2(-2.0, -1.8), Vector2(3.9, -1.7), Vector2(6.6, -1.6), Vector2(12.2, -1.8), Vector2(15.0, -1.6)]
	for i in range(beds.size()):
		var c: Vector2 = beds[i]
		GroundBlend.scatter_tufts(root, Rect2(c.x - 0.9, c.y - 0.45, 1.8, 0.9), ROAD_Y, ROAD_PATHS, 26, mat_tuft, 50 + i, 0.8, Rect2(), h).name = "Flowers_%d" % i


## 种在哪就取哪的地面高度，往下埋 2 cm
static func _on_ground(p: Vector3) -> Vector3:
	return Vector3(p.x, ground_height(Vector2(p.x, p.z)) - 0.02, p.z)


func _build_cliffs_and_vegetation() -> void:
	var nature := Node3D.new()
	nature.name = "CliffsAndBamboo"
	add_child(nature)

	# 1. Towering northern cliff ridge (reusing cliff_kit.glb: Cliff_Left, Cliff_Right, Cliff_Gorge)
	var cliff_specs := [
		# 路正北的崖壁压矮、拉开口子，看得见对面山上的黑风寨（看板 #127）
		["Cliff_Left", Vector3(-17.5, -0.25, -7.8), Vector3(0, 10, 0), Vector3(1.25, 0.80, 1.15)],
		["Cliff_Right", Vector3(-10.6, -0.25, -9.4), Vector3(0, -8, 0), Vector3(1.10, 0.52, 1.10)],
		["Cliff_Gorge", Vector3(-1.8, -0.20, -9.8), Vector3(0, 6, 0), Vector3(1.10, 0.34, 1.10)],
		["Cliff_Left", Vector3(6.8, -0.25, -9.4), Vector3(0, -12, 0), Vector3(1.20, 0.48, 1.10)],
		["Cliff_Right", Vector3(15.2, -0.25, -7.6), Vector3(0, 14, 0), Vector3(1.25, 0.86, 1.15)],
		["Cliff_Left", Vector3(-20.0, 0.90, -12.0), Vector3(0, 4, 0), Vector3(1.35, 1.15, 1.15)],
		["Cliff_Left", Vector3(19.8, 0.85, -11.8), Vector3(0, 10, 0), Vector3(1.32, 1.15, 1.15)],
		# 地面往两头延长后，崖壁也跟着接上，镜头到两端不再看见断口
		["Cliff_Right", Vector3(-26.0, -0.25, -8.2), Vector3(0, -6, 0), Vector3(1.30, 1.30, 1.18)],
		["Cliff_Gorge", Vector3(-34.5, -0.25, -8.0), Vector3(0, 8, 0), Vector3(1.28, 1.30, 1.18)],
		["Cliff_Left", Vector3(24.0, -0.25, -8.2), Vector3(0, -8, 0), Vector3(1.30, 1.30, 1.18)],
		["Cliff_Gorge", Vector3(32.6, -0.25, -8.0), Vector3(0, 6, 0), Vector3(1.28, 1.30, 1.18)],
	]
	for i in range(cliff_specs.size()):
		var c: Array = cliff_specs[i]
		GlbLoader.instantiate_kit_part("cliff_kit.glb", c[0], nature, c[1], c[2], c[3], "RoadCliff_%02d" % i)

	# 2. 竹丛种在岩台顶上和岩台之间，高度由 ground_height 定（Y 写 0）
	var bamboo_specs := [
		[Vector3(-16.9, 0.0, -3.5), Vector3(0, 22, 0), Vector3(1.06, 1.10, 1.06)],
		[Vector3(-15.2, 0.0, -3.4), Vector3(0, 108, 0), Vector3(1.00, 1.04, 1.00)],
		[Vector3(-12.6, 0.0, -4.6), Vector3(0, -36, 0), Vector3(0.96, 1.00, 0.96)],
		[Vector3(-18.8, 0.0, -5.6), Vector3(0, 74, 0), Vector3(1.06, 1.10, 1.06)],
		[Vector3(-7.4, 0.0, -3.9), Vector3(0, -112, 0), Vector3(0.98, 1.02, 0.98)],
		[Vector3(-9.9, 0.0, -5.2), Vector3(0, -68, 0), Vector3(1.00, 1.04, 1.00)],
		[Vector3(2.8, 0.0, -3.6), Vector3(0, 128, 0), Vector3(0.98, 1.02, 0.98)],
		[Vector3(9.6, 0.0, -5.4), Vector3(0, 62, 0), Vector3(1.04, 1.08, 1.04)],
		[Vector3(12.0, 0.0, -4.6), Vector3(0, -25, 0), Vector3(0.98, 1.02, 0.98)],
		[Vector3(14.3, 0.0, -3.6), Vector3(0, 145, 0), Vector3(1.05, 1.09, 1.05)],
		[Vector3(17.2, 0.0, -3.4), Vector3(0, -52, 0), Vector3(1.02, 1.06, 1.02)],
		[Vector3(18.2, 0.0, -5.7), Vector3(0, 30, 0), Vector3(1.05, 1.09, 1.05)],
		[Vector3(-22.5, 0.0, -3.4), Vector3(0, 60, 0), Vector3(1.04, 1.08, 1.04)],
		[Vector3(22.4, 0.0, -3.5), Vector3(0, 95, 0), Vector3(1.03, 1.07, 1.03)],
	]
	for i in range(bamboo_specs.size()):
		var b: Array = bamboo_specs[i]
		GlbLoader.instantiate_glb("bamboo_cluster.glb", nature, _on_ground(b[0]), b[1], b[2], "RoadBamboo_%02d" % i)

	# 3. Flanking wild willows along the misty river edge (reusing willow_left.glb & willow_right.glb)
	GlbLoader.instantiate_glb("willow_left.glb", nature, Vector3(-11.2, 0.62, -2.8), Vector3(0, 18, 0), Vector3(0.96, 0.96, 0.96), "RoadWillowWest")
	GlbLoader.instantiate_glb("willow_right.glb", nature, Vector3(10.8, 0.62, -2.6), Vector3(0, -22, 0), Vector3(0.98, 0.98, 0.98), "RoadWillowEast")

	# 4. Wild roadside shrubs (reusing shrub_kit.glb: Shrub_01..03)
	var shrub_names := ["Shrub_01", "Shrub_02", "Shrub_03"]
	var shrub_pts := [
		[Vector3(-14.6, 0.64, -1.25), Vector3(0, 24, 0), Vector3(1.10, 1.05, 1.10)],
		[Vector3(-8.8, 0.64, -1.35), Vector3(0, -48, 0), Vector3(1.15, 1.10, 1.15)],
		[Vector3(-6.2, 0.64, 4.55), Vector3(0, 72, 0), Vector3(1.05, 1.00, 1.05)],
		[Vector3(-1.4, 0.64, -1.30), Vector3(0, 118, 0), Vector3(1.12, 1.08, 1.12)],
		[Vector3(3.6, 0.64, -1.28), Vector3(0, -32, 0), Vector3(1.08, 1.04, 1.08)],
		[Vector3(6.8, 0.64, 4.55), Vector3(0, 95, 0), Vector3(1.10, 1.05, 1.10)],
		[Vector3(12.4, 0.64, -1.22), Vector3(0, 160, 0), Vector3(1.15, 1.12, 1.15)],
		[Vector3(15.4, 0.64, 4.74), Vector3(0, -65, 0), Vector3(1.05, 1.00, 1.05)],
	]
	for i in range(shrub_pts.size()):
		var s: Array = shrub_pts[i]
		GlbLoader.instantiate_kit_part("shrub_kit.glb", shrub_names[i % shrub_names.size()], nature, _on_ground(s[0]), s[1], s[2], "RoadShrub_%02d" % i)


func _build_roadside_fences_and_rocks() -> void:
	var props := Node3D.new()
	props.name = "RoadsideProps"
	add_child(props)

	# 1. South waterside wooden guardrail fences (reusing prop_fence_seg.glb, 断开几处，缺口用大石头补上)
	var fence_xs: Array[float] = [-15.2, -13.6, -12.0, -8.8, -7.2, -1.8, 3.2, 4.8, 6.4, 8.0, 12.4, 14.0]
	for i in range(fence_xs.size()):
		var fx := fence_xs[i]
		var yaw := [0.0, 4.0, -5.0, 2.0][i % 4] as float
		if absf(fx - (-7.2)) < 0.2:
			yaw = -14.0
		elif absf(fx - (-1.8)) < 0.2:
			yaw = 12.0
		GlbLoader.instantiate_glb("prop_fence_seg.glb", props, Vector3(fx, ROAD_Y, 4.35 + 0.06 * float(i % 3 - 1)), Vector3(0.0, yaw, 0.0), Vector3.ONE, "RoadFenceS_%02d" % i)

	# Broken fence segment knocked askew near overturned wagon
	GlbLoader.instantiate_glb("prop_fence_seg.glb", props, Vector3(-4.2, ROAD_Y - 0.04, 4.60), Vector3(24.0, -28.0, 12.0), Vector3.ONE, "RoadFenceBroken")

	# 2. Sculpted cliff-foot & south shoreline boulders (reusing shore_rock_kit.glb: ShoreRock_01..05)
	var rock_names := ["ShoreRock_01", "ShoreRock_02", "ShoreRock_03", "ShoreRock_04", "ShoreRock_05"]
	var rocks := [
		# North cliff-base boulders framing the road edge
		[Vector3(-15.5, 0.48, -1.65), Vector3(0, 20, 0), Vector3(1.15, 0.95, 1.10)],
		[Vector3(-10.8, 0.45, -1.75), Vector3(0, 85, 0), Vector3(1.22, 1.05, 1.15)],
		[Vector3(-6.4, 0.46, -1.60), Vector3(0, -40, 0), Vector3(1.18, 0.98, 1.12)],
		[Vector3(-0.6, 0.48, -1.68), Vector3(0, 130, 0), Vector3(1.15, 0.92, 1.08)],
		[Vector3(5.2, 0.46, -1.72), Vector3(0, 52, 0), Vector3(1.24, 1.04, 1.16)],
		[Vector3(11.4, 0.48, -1.65), Vector3(0, -95, 0), Vector3(1.18, 0.96, 1.12)],
		# 栏杆缺口处的大石头
		[Vector3(-10.4, 0.46, 4.62), Vector3(0, 28, 0), Vector3(1.05, 0.80, 0.95)],
		[Vector3(1.3, 0.44, 4.68), Vector3(0, -62, 0), Vector3(1.10, 0.78, 0.95)],
		[Vector3(10.2, 0.45, 4.66), Vector3(0, 100, 0), Vector3(1.12, 0.82, 0.95)],
		# South waterline rocks
		[Vector3(-14.2, -0.06, 5.25), Vector3(0, 35, 0), Vector3(1.15, 0.88, 1.10)],
		[Vector3(-9.5, -0.08, 5.30), Vector3(0, 115, 0), Vector3(1.22, 0.92, 1.15)],
		[Vector3(-5.0, -0.06, 5.20), Vector3(0, -55, 0), Vector3(1.10, 0.86, 1.05)],
		[Vector3(0.4, -0.08, 5.28), Vector3(0, 140, 0), Vector3(1.18, 0.90, 1.12)],
		[Vector3(6.2, -0.06, 5.22), Vector3(0, 22, 0), Vector3(1.15, 0.88, 1.08)],
		[Vector3(12.0, -0.08, 5.28), Vector3(0, -78, 0), Vector3(1.20, 0.92, 1.12)],
	]
	for i in range(rocks.size()):
		var r: Array = rocks[i]
		GlbLoader.instantiate_kit_part("shore_rock_kit.glb", rock_names[i % rock_names.size()], props, r[0], r[1], r[2], "RoadRock_%02d" % i)


func _build_overturned_escort_wagon(mat_wood: Material, mat_wood_red: Material, mat_cloth: Material) -> void:
	# Overturned Weiyuan Escort Wagon (翻倒威远镖车) beside Zhao Biaotou (-2.80, 0.65, 0.35)
	var wreck := Node3D.new()
	wreck.name = "OverturnedEscortWagon"
	wreck.position = WAGON_WRECK_POS
	add_child(wreck)

	# Tilted wooden escort cart bed resting on its flank (clear of Zhao at X=-2.80!)
	var cart := Node3D.new()
	cart.name = "WagonChassis"
	cart.position = Vector3(0.0, 0.36, 0.0)
	cart.rotation_degrees = Vector3(22.0, -14.0, -30.0)
	wreck.add_child(cart)

	# Slatted wooden flatbed + low timber side rails + arched cloth canopy ribs (reads clearly as ancient escort cart!)
	_add_box(cart, Vector3(0.0, 0.0, 0.0), Vector3(1.88, 0.11, 1.12), mat_wood, Vector3.ZERO, "CartBed")
	_add_box(cart, Vector3(0.0, 0.24, -0.52), Vector3(1.86, 0.36, 0.07), mat_wood_red, Vector3.ZERO, "CartSideN")
	_add_box(cart, Vector3(0.0, 0.24, 0.52), Vector3(1.86, 0.36, 0.07), mat_wood_red, Vector3.ZERO, "CartSideS")
	_add_box(cart, Vector3(-0.90, 0.24, 0.0), Vector3(0.07, 0.36, 1.10), mat_wood_red, Vector3.ZERO, "CartEndW")
	# Vertical wooden corner posts + arched canopy awning slats
	for px in [-0.84, 0.0, 0.72]:
		_add_box(cart, Vector3(px, 0.56, -0.50), Vector3(0.07, 0.56, 0.07), mat_wood, Vector3.ZERO, "CanopyPostN")
		_add_box(cart, Vector3(px, 0.56, 0.50), Vector3(0.07, 0.56, 0.07), mat_wood, Vector3.ZERO, "CanopyPostS")
	# Two-slope pitched cloth escort canopy (distinct classical 镖车 silhouette!)
	_add_box(cart, Vector3(-0.08, 0.86, -0.26), Vector3(1.66, 0.06, 0.62), mat_cloth, Vector3(-22, 0, 0), "CanopySlopeN")
	_add_box(cart, Vector3(-0.08, 0.86, 0.26), Vector3(1.66, 0.06, 0.62), mat_cloth, Vector3(22, 0, 0), "CanopySlopeS")
	# Snapped cart shafts pointing east-southeast
	_add_box(cart, Vector3(1.26, 0.04, -0.32), Vector3(0.88, 0.08, 0.08), mat_wood, Vector3(0, 6, -4), "ShaftL")
	_add_box(cart, Vector3(1.18, 0.00, 0.32), Vector3(0.68, 0.08, 0.08), mat_wood, Vector3(0, -12, -14), "ShaftR")
	# Spoked wooden wagon wheels (rim + hub + crossed spokes!)
	for wz in [0.60, -0.60]:
		_add_cyl(cart, Vector3(-0.12, -0.06, wz), 0.42, 0.08, mat_wood_red, Vector3(90, 0, 0), "WheelRim")
		_add_box(cart, Vector3(-0.12, -0.06, wz), Vector3(0.78, 0.07, 0.11), mat_wood, Vector3(0, 0, 0), "WheelSpokeH")
		_add_box(cart, Vector3(-0.12, -0.06, wz), Vector3(0.07, 0.78, 0.11), mat_wood, Vector3(0, 0, 0), "WheelSpokeV")
		_add_box(cart, Vector3(-0.12, -0.06, wz), Vector3(0.74, 0.06, 0.11), mat_wood, Vector3(0, 0, 45), "WheelSpokeD1")
		_add_box(cart, Vector3(-0.12, -0.06, wz), Vector3(0.74, 0.06, 0.11), mat_wood, Vector3(0, 0, -45), "WheelSpokeD2")

	# Escort pennant pole stuck crookedly beside the wreckage
	_add_cyl(wreck, Vector3(-0.85, 1.05, -0.55), 0.035, 2.10, mat_wood, Vector3(8, 0, -14), "EscortBannerPole")
	_add_box(wreck, Vector3(-0.48, 1.78, -0.55), Vector3(0.76, 0.44, 0.04), mat_cloth, Vector3(8, 6, -14), "EscortBannerFlag")

	# Spilled cargo crates & tumbled barrels (reusing prop_crate.glb & prop_barrel.glb)
	GlbLoader.instantiate_glb("prop_crate.glb", wreck, Vector3(1.05, 0.0, 0.68), Vector3(14, 28, -10), Vector3(0.96, 0.96, 0.96), "SpilledCrate_0")
	GlbLoader.instantiate_glb("prop_crate.glb", wreck, Vector3(-1.35, 0.0, 0.42), Vector3(-8, -36, 16), Vector3(0.88, 0.88, 0.88), "SpilledCrate_1")
	GlbLoader.instantiate_glb("prop_barrel.glb", wreck, Vector3(0.62, 0.22, 1.12), Vector3(84, 32, 18), Vector3(0.92, 0.92, 0.92), "SpilledBarrel_0")
	GlbLoader.instantiate_glb("prop_barrel.glb", wreck, Vector3(-1.12, 0.0, -0.68), Vector3(0, 15, 0), Vector3(0.95, 0.95, 0.95), "SpilledBarrel_1")
	_wagon_parts["wreck"] = {"root": wreck, "cols": []}

	# 没人来救时剩下的：一只掉下来的轮子、折断的车辕、踩扁的镖旗、一只空箱子
	var rest := Node3D.new()
	rest.name = "WagonRemains"
	rest.position = WAGON_WRECK_POS
	add_child(rest)
	var wheel := Node3D.new()
	wheel.position = Vector3(0.25, 0.10, -0.10)
	wheel.rotation_degrees = Vector3(9.0, 24.0, 5.0)
	rest.add_child(wheel)
	for i in range(8): # 平躺的轮圈
		var a := TAU * i / 8.0
		_add_box(wheel, Vector3(cos(a) * 0.40, 0.0, sin(a) * 0.40), Vector3(0.09, 0.09, 0.34), mat_wood_red, Vector3(0.0, -rad_to_deg(a), 0.0), "RestRim")
	for i in range(3):
		_add_box(wheel, Vector3.ZERO, Vector3(0.76, 0.05, 0.07), mat_wood, Vector3(0.0, 60.0 * i, 0.0), "RestSpoke")
	_add_box(rest, Vector3(-0.72, 0.06, 0.34), Vector3(1.10, 0.08, 0.09), mat_wood, Vector3(0.0, 28.0, 3.0), "RestShaft")
	_add_box(rest, Vector3(1.12, 0.05, 0.42), Vector3(0.72, 0.05, 0.24), mat_wood, Vector3(0.0, -36.0, 0.0), "RestPlank")
	_add_cyl(rest, Vector3(-0.60, 0.07, -0.52), 0.035, 1.50, mat_wood, Vector3(0.0, 14.0, 88.0), "RestBannerPole")
	_add_box(rest, Vector3(-0.98, 0.05, -0.30), Vector3(0.72, 0.03, 0.42), mat_cloth, Vector3(2.0, 20.0, 3.0), "RestBannerFlag")
	GlbLoader.instantiate_glb("prop_crate.glb", rest, Vector3(-1.45, 0.02, 0.10), Vector3(-4, -36, 82), Vector3(0.88, 0.88, 0.88), "RestCrate")
	rest.visible = false
	_wagon_parts["remains"] = {"root": rest, "cols": []}


func _build_bandit_roadblock(mat_wood: Material) -> void:
	# Bandit ambush roadblock at (0.60, 0.65, 1.90) — leaves northern flanking strip Z in [-0.6, 0.8] passable!
	roadblock_visual_root = Node3D.new()
	roadblock_visual_root.name = "BanditRoadblock"
	roadblock_visual_root.position = ROADBLOCK_POS
	add_child(roadblock_visual_root)

	# Crossed wooden barricade fences blocking central/south lane
	GlbLoader.instantiate_glb("prop_fence_seg.glb", roadblock_visual_root, Vector3(0.0, 0.0, 0.0), Vector3(0, 78, 0), Vector3.ONE, "BarricadeFence_0")
	GlbLoader.instantiate_glb("prop_fence_seg.glb", roadblock_visual_root, Vector3(0.18, 0.0, 1.15), Vector3(0, 102, 0), Vector3.ONE, "BarricadeFence_1")
	GlbLoader.instantiate_glb("prop_crate.glb", roadblock_visual_root, Vector3(0.45, 0.0, -0.35), Vector3(0, 22, 0), Vector3(1.02, 1.02, 1.02), "BarricadeCrate_0")
	GlbLoader.instantiate_glb("prop_crate.glb", roadblock_visual_root, Vector3(0.42, 0.50, -0.32), Vector3(0, -14, 0), Vector3(0.78, 0.78, 0.78), "BarricadeCrate_1")
	GlbLoader.instantiate_glb("prop_barrel.glb", roadblock_visual_root, Vector3(-0.36, 0.0, 0.62), Vector3(0, 12, 0), Vector3(0.98, 0.98, 0.98), "BarricadeBarrel_0")

	# Heifeng Bandit crimson flag pole marking the encounter choke point
	_add_cyl(roadblock_visual_root, Vector3(0.28, 1.15, 0.25), 0.035, 2.30, mat_wood, Vector3(4, 0, -6), "BanditFlagPole")
	# 旗面就是牌子：写明是谁的路障，跟着路障一起消失
	SceneSign.board(roadblock_visual_root, "sign_heifeng_flag", Vector3(0.86, 1.94, 0.28), Vector3(4, 8, -6))


func _build_portals_and_signposts() -> void:
	var markers := Node3D.new()
	markers.name = "RoadMarkers"
	add_child(markers)

	SceneSign.post(markers, "sign_cuihu_station", PORTAL_EAST_POS + Vector3(-0.10, 0.0, -1.10))
	SceneSign.stele(markers, "sign_luoyang", SIGNPOST_WEST_POS + Vector3(-0.25, 0.0, -0.95))


func _build_collisions() -> void:
	collision_root = StaticBody3D.new()
	collision_root.name = "RegionT02Collisions"
	collision_root.collision_layer = CollisionBuilder.LAYER_LOWER
	collision_root.collision_mask = 0
	add_child(collision_root)

	# 1. Perimeter walkable boundary walls (X in [-16.5, 16.5], Z in [-0.8, 4.2])
	_add_box_col(Vector3(0.0, 1.40, WALK_Z_MIN - 0.15), Vector3(34.0, 2.0, 0.30), 0.0, "RoadWallNorth")
	_add_box_col(Vector3(0.0, 1.40, WALK_Z_MAX + 0.15), Vector3(34.0, 2.0, 0.30), 0.0, "RoadWallSouth")
	_add_box_col(Vector3(WALK_X_MAX + 0.15, 1.40, 1.70), Vector3(0.30, 2.0, 5.80), 0.0, "RoadCapEast")
	_add_box_col(Vector3(WALK_X_MIN - 0.15, 1.40, 1.70), Vector3(0.30, 2.0, 5.80), 0.0, "RoadCapWest")

	# 2. Overturned Escort Wagon & Spilled Crates collision (strictly clear of Zhao at (-2.80, 0.35))
	(_wagon_parts["wreck"]["cols"] as Array).append(_add_box_col(WAGON_WRECK_POS + Vector3(-0.15, 0.60, 0.05), Vector3(2.15, 1.40, 1.35), -16.0, "WagonChassisCol"))
	(_wagon_parts["wreck"]["cols"] as Array).append(_add_box_col(WAGON_WRECK_POS + Vector3(1.05, 0.55, 0.68), Vector3(0.54, 1.10, 0.54), 28.0, "SpilledCrate0Col"))
	(_wagon_parts["wreck"]["cols"] as Array).append(_add_box_col(WAGON_WRECK_POS + Vector3(-1.35, 0.55, 0.42), Vector3(0.50, 1.10, 0.50), -36.0, "SpilledCrate1Col"))
	(_wagon_parts["remains"]["cols"] as Array).append(_add_box_col(WAGON_WRECK_POS + Vector3(-1.45, 0.45, 0.10), Vector3(0.60, 0.90, 0.60), -36.0, "RestCrateCol"))
	set_wagon(wagon)

	# 3. Bandit Roadblock barricade collision (disabled once encounter cleared; leaves north path Z in [-0.6, 0.8] open)
	var rb_main := _add_box_col(ROADBLOCK_POS + Vector3(0.15, 0.65, 0.50), Vector3(0.95, 1.30, 2.35), 6.0, "RoadblockMainCol")
	roadblock_col_shapes.append(rb_main)


func _add_box_col(center: Vector3, size: Vector3, rot_deg_y: float, col_name: String) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	cs.name = col_name
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	cs.position = center
	cs.rotation_degrees = Vector3(0.0, rot_deg_y, 0.0)
	collision_root.add_child(cs)
	return cs
