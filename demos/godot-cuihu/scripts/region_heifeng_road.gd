class_name RegionHeifengRoad
extends Node3D

## T02 黑风官道（野外官道原型）：高复用既有 9 个统一像素 GLB + 0.0175 m/px 三平面地形、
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

var region_world_mats: Array[ShaderMaterial] = []
var region_veg_mats: Array[ShaderMaterial] = []
var collision_root: StaticBody3D
var roadblock_visual_root: Node3D
var roadblock_col_shapes: Array[CollisionShape3D] = []
var roadblock_cleared: bool = false
var _world_shader: Shader = null


static func sample_walkable_height(p: Vector2, _is_upper_layer: bool = false) -> float:
	if p.x >= WALK_X_MIN - 0.15 and p.x <= WALK_X_MAX + 0.15 and p.y >= WALK_Z_MIN - 0.15 and p.y <= WALK_Z_MAX + 0.15:
		return ROAD_Y
	return -999.0


func build() -> Dictionary:
	name = "Region_T02_HeifengRoad"
	_world_shader = load("res://shaders/world_season_pbr.gdshader") as Shader

	var mat_road := _make_region_world_mat("cobble", 3, TextureLoader.pixel_uv_scale_for("cobble"), Color(0.84, 0.76, 0.64), 0.92)
	var mat_grass := _make_region_world_mat("grass", 1, TextureLoader.pixel_uv_scale_for("grass"), Color(0.92, 0.89, 0.78), 0.92)
	var mat_under := _make_region_world_mat("cliff", 8, TextureLoader.pixel_uv_scale_for("cliff"), Color(0.32, 0.40, 0.35), 0.94)
	var mat_wood := _make_region_world_mat("wood_plank", 4, TextureLoader.pixel_uv_scale_for("wood_plank"), Color(0.82, 0.72, 0.58), 0.88)
	var mat_wood_red := _make_region_world_mat("wood_red", 4, TextureLoader.pixel_uv_scale_for("wood_red"), Color(0.86, 0.76, 0.68), 0.85)
	var mat_stone := _make_region_world_mat("stone_block", 3, TextureLoader.pixel_uv_scale_for("stone_block"), Color(0.76, 0.78, 0.76), 0.90)
	var mat_cloth := _make_region_world_mat("plaster", 5, TextureLoader.pixel_uv_scale_for("plaster"), Color(0.68, 0.34, 0.28), 0.92)

	region_world_mats = [mat_road, mat_grass, mat_under, mat_wood, mat_wood_red, mat_stone, mat_cloth]

	_build_terrain_and_riverbank(mat_road, mat_grass, mat_under)
	_build_cliffs_and_vegetation()
	_build_roadside_fences_and_rocks()
	_build_overturned_escort_wagon(mat_wood, mat_wood_red, mat_cloth)
	_build_bandit_roadblock(mat_wood, mat_cloth)
	_build_portals_and_signposts(mat_wood, mat_stone, mat_wood_red)
	_build_collisions()

	# Gather vegetation materials from GlbLoader so AtmosphereSystem drives all wind/season uniforms
	region_veg_mats = GlbLoader.get_vegetation_materials().duplicate()

	return {
		"world_materials": region_world_mats,
		"veg_materials": region_veg_mats,
		"collision_body": collision_root,
	}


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


func _build_terrain_and_riverbank(mat_road: Material, mat_grass: Material, mat_under: Material) -> void:
	var terrain := Node3D.new()
	terrain.name = "RoadTerrain"
	add_child(terrain)

	# 1. Main wild post road corridor (top Y = 0.65, width 38m x depth 4.1m)
	_add_box(terrain, Vector3(0.0, 0.405, 1.65), Vector3(38.0, 0.49, 4.10), mat_road, Vector3.ZERO, "HeifengMainRoad")
	# Subtle worn stone road border strips along north & south edges
	_add_box(terrain, Vector3(0.0, 0.39, -3.50), Vector3(42.0, 0.52, 6.40), mat_grass, Vector3.ZERO, "NorthCliffVerge")
	_add_box(terrain, Vector3(0.0, 0.38, 4.40), Vector3(40.0, 0.46, 1.70), mat_grass, Vector3.ZERO, "SouthRiverVerge")

	# 2. Split waterline collar (Y in [0.02, 0.16] Layer 1) + underwater embankment (Layer 2) for clean planar reflection!
	_add_box(terrain, Vector3(0.0, 0.09, 2.30), Vector3(40.2, 0.14, 6.20), mat_under, Vector3.ZERO, "RiverbankWetTrim", WaterSystem.LAYER_ABOVE_WATER)
	_add_box(terrain, Vector3(0.0, -0.665, 2.30), Vector3(40.6, 1.37, 6.60), mat_under, Vector3.ZERO, "RiverbankUnderBase", WaterSystem.LAYER_MAIN_ONLY)


func _build_cliffs_and_vegetation() -> void:
	var nature := Node3D.new()
	nature.name = "CliffsAndBamboo"
	add_child(nature)

	# 1. Towering northern cliff ridge (reusing cliff_kit.glb: Cliff_Left, Cliff_Right, Cliff_Gorge)
	var cliff_specs := [
		["Cliff_Left", Vector3(-17.5, -0.25, -7.8), Vector3(0, 10, 0), Vector3(1.25, 1.28, 1.15)],
		["Cliff_Right", Vector3(-9.8, -0.25, -8.4), Vector3(0, -8, 0), Vector3(1.28, 1.35, 1.18)],
		["Cliff_Gorge", Vector3(-1.8, -0.20, -8.6), Vector3(0, 6, 0), Vector3(1.25, 1.32, 1.20)],
		["Cliff_Left", Vector3(6.8, -0.25, -8.2), Vector3(0, -12, 0), Vector3(1.30, 1.30, 1.18)],
		["Cliff_Right", Vector3(15.2, -0.25, -7.6), Vector3(0, 14, 0), Vector3(1.25, 1.26, 1.15)],
		["Cliff_Left", Vector3(-14.0, 0.90, -12.0), Vector3(0, 4, 0), Vector3(1.35, 1.35, 1.15)],
		["Cliff_Right", Vector3(2.4, 0.95, -12.4), Vector3(0, -6, 0), Vector3(1.38, 1.38, 1.15)],
		["Cliff_Left", Vector3(12.8, 0.85, -11.8), Vector3(0, 10, 0), Vector3(1.32, 1.32, 1.15)],
	]
	for i in range(cliff_specs.size()):
		var c: Array = cliff_specs[i]
		GlbLoader.instantiate_kit_part("cliff_kit.glb", c[0], nature, c[1], c[2], c[3], "RoadCliff_%02d" % i)

	# 2. Dense mountain bamboo groves along the northern cliff wall (reusing bamboo_cluster.glb)
	var bamboo_specs := [
		[Vector3(-16.8, 0.64, -2.4), Vector3(0, 22, 0), Vector3(1.06, 1.12, 1.06)],
		[Vector3(-14.4, 0.64, -3.2), Vector3(0, 108, 0), Vector3(1.00, 1.05, 1.00)],
		[Vector3(-12.2, 0.64, -2.0), Vector3(0, -36, 0), Vector3(0.96, 1.02, 0.96)],
		[Vector3(-9.6, 0.64, -3.4), Vector3(0, 74, 0), Vector3(1.04, 1.08, 1.04)],
		[Vector3(-7.4, 0.64, -2.2), Vector3(0, -112, 0), Vector3(0.98, 1.00, 0.98)],
		[Vector3(-5.0, 0.64, -3.6), Vector3(0, 155, 0), Vector3(1.06, 1.10, 1.06)],
		[Vector3(-2.6, 0.64, -2.5), Vector3(0, 42, 0), Vector3(0.96, 0.98, 0.96)],
		[Vector3(-0.2, 0.64, -3.3), Vector3(0, -68, 0), Vector3(1.05, 1.08, 1.05)],
		[Vector3(2.4, 0.64, -2.2), Vector3(0, 128, 0), Vector3(0.98, 1.02, 0.98)],
		[Vector3(4.8, 0.64, -3.5), Vector3(0, 16, 0), Vector3(1.06, 1.10, 1.06)],
		[Vector3(7.2, 0.64, -2.3), Vector3(0, -84, 0), Vector3(1.00, 1.04, 1.00)],
		[Vector3(9.8, 0.64, -3.2), Vector3(0, 62, 0), Vector3(1.04, 1.06, 1.04)],
		[Vector3(12.2, 0.64, -2.1), Vector3(0, -25, 0), Vector3(0.98, 1.00, 0.98)],
		[Vector3(14.8, 0.64, -3.0), Vector3(0, 145, 0), Vector3(1.05, 1.08, 1.05)],
		[Vector3(17.2, 0.64, -2.2), Vector3(0, -52, 0), Vector3(1.02, 1.06, 1.02)],
	]
	for i in range(bamboo_specs.size()):
		var b: Array = bamboo_specs[i]
		GlbLoader.instantiate_glb("bamboo_cluster.glb", nature, b[0], b[1], b[2], "RoadBamboo_%02d" % i)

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
		[Vector3(14.6, 0.64, 4.50), Vector3(0, -65, 0), Vector3(1.05, 1.00, 1.05)],
	]
	for i in range(shrub_pts.size()):
		var s: Array = shrub_pts[i]
		GlbLoader.instantiate_kit_part("shrub_kit.glb", shrub_names[i % shrub_names.size()], nature, s[0], s[1], s[2], "RoadShrub_%02d" % i)


func _build_roadside_fences_and_rocks() -> void:
	var props := Node3D.new()
	props.name = "RoadsideProps"
	add_child(props)

	# 1. South waterside wooden guardrail fences (reusing prop_fence_seg.glb, dramatic broken gap near ambush!)
	var fence_xs: Array[float] = [-15.2, -13.6, -12.0, -10.4, -8.8, -7.2, -1.8, 2.8, 4.4, 6.0, 7.6, 9.2, 10.8, 12.4, 14.0]
	for i in range(fence_xs.size()):
		var fx := fence_xs[i]
		var yaw := 0.0
		if absf(fx - (-7.2)) < 0.2:
			yaw = -14.0
		elif absf(fx - (-1.8)) < 0.2:
			yaw = 12.0
		GlbLoader.instantiate_glb("prop_fence_seg.glb", props, Vector3(fx, ROAD_Y, 4.35), Vector3(0.0, yaw, 0.0), Vector3.ONE, "RoadFenceS_%02d" % i)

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


func _build_bandit_roadblock(mat_wood: Material, mat_cloth: Material) -> void:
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
	_add_box(roadblock_visual_root, Vector3(0.64, 1.92, 0.25), Vector3(0.72, 0.46, 0.04), mat_cloth, Vector3(4, 8, -6), "BanditFlagCloth")

	# World-space warning label (Layer 2 main camera only, clear of flagpole and well below HUD tracker card)
	var lbl := Label3D.new()
	lbl.name = "RoadblockLabel"
	lbl.text = "黑风寨劫镖路障"
	lbl.position = Vector3(-0.18, 1.54, 0.55)
	lbl.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	lbl.font_size = 20
	lbl.pixel_size = 0.0052
	lbl.modulate = Color(0.98, 0.76, 0.44, 0.96)
	lbl.outline_modulate = Color(0.10, 0.06, 0.05, 0.96)
	lbl.outline_size = 7
	lbl.layers = WaterSystem.LAYER_MAIN_ONLY
	roadblock_visual_root.add_child(lbl)


func _build_portals_and_signposts(mat_wood: Material, mat_stone: Material, mat_wood_red: Material) -> void:
	var markers := Node3D.new()
	markers.name = "RoadMarkers"
	add_child(markers)

	# 1. East return portal wooden milepost (toward T01 水乡驿站)
	var east_post := Node3D.new()
	east_post.name = "EastReturnMilepost"
	east_post.position = PORTAL_EAST_POS + Vector3(0.25, 0.0, -1.10)
	markers.add_child(east_post)
	_add_box(east_post, Vector3(0.0, 0.22, 0.0), Vector3(0.46, 0.44, 0.46), mat_stone, Vector3.ZERO, "EastBase")
	_add_cyl(east_post, Vector3(0.0, 1.05, 0.0), 0.06, 1.65, mat_wood_red, Vector3.ZERO, "EastPost")
	_add_box(east_post, Vector3(-0.22, 1.56, 0.0), Vector3(0.72, 0.26, 0.07), mat_wood, Vector3(0, 8, 0), "EastSignBoard")

	var east_lbl := Label3D.new()
	east_lbl.text = "东返 · 翠湖驿站"
	east_lbl.position = Vector3(0.0, 1.98, 0.0)
	east_lbl.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	east_lbl.font_size = 20
	east_lbl.pixel_size = 0.0055
	east_lbl.modulate = Color(0.95, 0.89, 0.62, 0.95)
	east_lbl.outline_modulate = Color(0.06, 0.10, 0.09, 0.95)
	east_lbl.outline_size = 7
	east_lbl.layers = WaterSystem.LAYER_MAIN_ONLY
	east_post.add_child(east_lbl)

	# 2. West Luoyang City stone stele & signpost (Phase 3A 洛阳城预留)
	var west_post := Node3D.new()
	west_post.name = "WestLuoyangSignpost"
	west_post.position = SIGNPOST_WEST_POS + Vector3(-0.25, 0.0, -0.95)
	markers.add_child(west_post)
	_add_box(west_post, Vector3(0.0, 0.24, 0.0), Vector3(0.62, 0.48, 0.48), mat_stone, Vector3.ZERO, "SteleBase")
	_add_box(west_post, Vector3(0.0, 1.08, 0.0), Vector3(0.42, 1.24, 0.18), mat_stone, Vector3(0, 10, 0), "SteleBody")
	_add_box(west_post, Vector3(0.0, 1.74, 0.0), Vector3(0.56, 0.14, 0.30), mat_wood_red, Vector3(0, 10, 0), "SteleCap")

	var west_lbl := Label3D.new()
	west_lbl.text = "西去 · 洛阳城"
	west_lbl.position = Vector3(0.0, 2.02, 0.0)
	west_lbl.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	west_lbl.font_size = 20
	west_lbl.pixel_size = 0.0055
	west_lbl.modulate = Color(0.92, 0.86, 0.64, 0.95)
	west_lbl.outline_modulate = Color(0.08, 0.09, 0.09, 0.95)
	west_lbl.outline_size = 7
	west_lbl.layers = WaterSystem.LAYER_MAIN_ONLY
	west_post.add_child(west_lbl)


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
	_add_box_col(WAGON_WRECK_POS + Vector3(-0.15, 0.60, 0.05), Vector3(2.15, 1.40, 1.35), -16.0, "WagonChassisCol")
	_add_box_col(WAGON_WRECK_POS + Vector3(1.05, 0.55, 0.68), Vector3(0.54, 1.10, 0.54), 28.0, "SpilledCrate0Col")
	_add_box_col(WAGON_WRECK_POS + Vector3(-1.35, 0.55, 0.42), Vector3(0.50, 1.10, 0.50), -36.0, "SpilledCrate1Col")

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
