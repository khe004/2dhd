class_name EnvironmentBuilder
extends RefCounted


static func build(parent: Node3D) -> Dictionary:
	var env_root := Node3D.new()
	env_root.name = "Environment"
	parent.add_child(env_root)

	var mat_grass := TextureLoader.make_pixel_pbr("grass", true, Vector3(0.55, 0.55, 0.55))
	var mat_cobble := TextureLoader.make_pixel_pbr("cobble", true, Vector3(0.75, 0.75, 0.75))
	var mat_cliff := TextureLoader.make_pixel_pbr("cliff", true, Vector3(0.32, 0.32, 0.32))

	var water_mat := _build_water_and_bed(env_root)
	_build_banks_and_paths(env_root, mat_grass, mat_cobble)
	_build_cliffs_and_waterfall(env_root)
	_build_ink_mountains(env_root)
	_build_bamboo_forest(env_root)
	_build_weeping_willows(env_root)
	_build_lotus_pond(env_root)
	_build_foreground_foliage(env_root)
	var god_rays := _build_god_rays_and_dust(env_root)

	return {"god_rays": god_rays, "water_mat": water_mat}


static func _add_box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, name: String = "Box") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name
	var m := BoxMesh.new()
	m.size = size
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


static func _build_water_and_bed(parent: Node3D) -> ShaderMaterial:
	# Dark teal pond floor
	var bed_mat := StandardMaterial3D.new()
	bed_mat.albedo_color = Color(0.03, 0.10, 0.09)
	bed_mat.roughness = 0.95
	var bed := MeshInstance3D.new()
	bed.name = "PondBed"
	var bed_m := PlaneMesh.new()
	bed_m.size = Vector2(56, 44)
	bed.mesh = bed_m
	bed.material_override = bed_mat
	bed.position = Vector3(0.0, -1.35, -1.0)
	parent.add_child(bed)

	# Emerald water surface at Y = 0.0
	var water_shader := load("res://shaders/cuihu_water.gdshader") as Shader
	var water_mat := ShaderMaterial.new()
	water_mat.shader = water_shader
	# Align golden shimmer columns with exact GLB lantern positions
	water_mat.set_shader_parameter("light_pos_0", Vector3(1.25, 3.39, 0.55))
	water_mat.set_shader_parameter("light_pos_1", Vector3(1.98, 3.25, 0.65))
	water_mat.set_shader_parameter("light_pos_2", Vector3(6.38, 3.25, 0.65))
	water_mat.set_shader_parameter("light_pos_3", Vector3(5.96, 0.96, 5.14))
	water_mat.set_shader_parameter("light_pos_4", Vector3(4.20, 2.20, 0.30))

	var water := MeshInstance3D.new()
	water.name = "CuihuWater"
	var wm := PlaneMesh.new()
	wm.size = Vector2(52, 40)
	wm.subdivide_width = 72
	wm.subdivide_depth = 56
	water.mesh = wm
	water.material_override = water_mat
	water.position = Vector3(0.0, 0.0, -1.0)
	parent.add_child(water)
	return water_mat


static func _build_banks_and_paths(parent: Node3D, mat_grass: Material, mat_cobble: Material) -> void:
	var terrain := Node3D.new()
	terrain.name = "TerrainBanks"
	parent.add_child(terrain)

	# 1. Left Bank Plateau: X in [-15.5, -5.5], Z in [-5.5, 6.2], top Y = 0.65
	_add_box(terrain, Vector3(-10.5, -0.15, 0.35), Vector3(10.0, 1.60, 11.7), mat_grass, Vector3.ZERO, "LeftBankMain")
	_add_box(terrain, Vector3(-11.2, -0.18, 6.6), Vector3(7.6, 1.50, 3.6), mat_grass, Vector3(0, -24, 0), "LeftBankFG")

	# Curving Left Bank Cobblestone Path (top Y = 0.67)
	var path_pts := [
		Vector3(-12.2, 0.67, 4.8), Vector3(-10.6, 0.67, 4.0), Vector3(-9.0, 0.67, 3.2),
		Vector3(-7.4, 0.67, 2.3), Vector3(-6.1, 0.67, 1.75)
	]
	for i in range(path_pts.size()):
		var p0: Vector3 = path_pts[i]
		var yaw := -24.0 if i < 3 else -18.0
		_add_box(terrain, p0 - Vector3(0, 0.04, 0), Vector3(2.2, 0.08, 1.85), mat_cobble, Vector3(0, yaw, 0), "LeftPath_%d" % i)

	# 2. Central Island: X in [-0.95, 8.8], Z in [-4.5, 2.28] (recessed behind front deck rim), top Y = 0.71
	_add_box(terrain, Vector3(3.92, -0.10, -1.11), Vector3(9.75, 1.62, 6.78), mat_grass, Vector3.ZERO, "CentralIsland")
	_add_box(terrain, Vector3(9.6, -0.15, -0.8), Vector3(4.2, 1.50, 5.6), mat_grass, Vector3(0, 12, 0), "RightBankExtension")

	# Cobblestone plaza on island connecting bridge east landing (-0.6, 1.6) to deck & stairs (top Y = 0.72)
	_add_box(terrain, Vector3(0.45, 0.68, 1.55), Vector3(2.35, 0.08, 2.05), mat_cobble, Vector3.ZERO, "IslandCobblePlaza")
	_add_box(terrain, Vector3(0.15, 0.68, 0.70), Vector3(1.6, 0.08, 1.4), mat_cobble, Vector3(0, 15, 0), "IslandCobblePlaza2")

	# 3. Sculpted Shoreline Boulders from shore_rock_kit.glb (ShoreRock_01..05)
	var rock_names := ["ShoreRock_01", "ShoreRock_02", "ShoreRock_03", "ShoreRock_04", "ShoreRock_05"]
	var shore_rocks := [
		# Left bank shoreline & front corner softening
		[Vector3(-5.55, -0.08, 3.40), Vector3(0, 20, 0), Vector3(1.05, 0.92, 1.05)],
		[Vector3(-5.45, -0.06, 2.55), Vector3(0, 75, 0), Vector3(0.95, 0.85, 0.95)],
		[Vector3(-5.55, -0.06, 0.65), Vector3(0, -35, 0), Vector3(1.00, 0.88, 1.00)],
		[Vector3(-5.80, -0.05, -0.60), Vector3(0, 115, 0), Vector3(1.10, 0.95, 1.05)],
		[Vector3(-6.20, -0.04, -2.00), Vector3(0, 160, 0), Vector3(1.15, 1.02, 1.10)],
		[Vector3(-6.55, -0.04, -3.50), Vector3(0, 45, 0), Vector3(1.20, 1.05, 1.15)],
		[Vector3(-6.75, -0.10, 4.25), Vector3(0, -60, 0), Vector3(1.10, 0.85, 1.05)],
		[Vector3(-7.45, -0.08, 5.25), Vector3(0, 95, 0), Vector3(1.22, 0.88, 1.15)],
		[Vector3(-8.35, -0.08, 6.20), Vector3(0, 140, 0), Vector3(1.28, 0.90, 1.20)],
		[Vector3(-9.50, -0.08, 6.85), Vector3(0, 25, 0), Vector3(1.25, 0.86, 1.15)],
		# Central island & right bank shoreline
		[Vector3(-0.98, -0.06, 0.45), Vector3(0, 30, 0), Vector3(0.98, 0.85, 0.95)],
		[Vector3(-1.05, -0.06, 2.25), Vector3(0, -50, 0), Vector3(1.05, 0.88, 1.00)],
		[Vector3(-0.20, -0.08, 2.48), Vector3(0, 110, 0), Vector3(1.00, 0.82, 0.92)],
		[Vector3(0.65, -0.10, 2.52), Vector3(0, 15, 0), Vector3(0.92, 0.78, 0.88)],
		[Vector3(1.28, -0.10, 2.45), Vector3(0, -85, 0), Vector3(0.92, 0.78, 0.88)],
		[Vector3(8.30, -0.06, 1.85), Vector3(0, 55, 0), Vector3(1.08, 0.88, 1.02)],
		[Vector3(9.40, -0.08, 1.40), Vector3(0, 125, 0), Vector3(1.15, 0.92, 1.05)],
		[Vector3(10.60, -0.06, 0.80), Vector3(0, -25, 0), Vector3(1.20, 0.96, 1.10)],
	]
	for idx in range(shore_rocks.size()):
		var cfg: Array = shore_rocks[idx]
		var rname: String = rock_names[idx % rock_names.size()]
		GlbLoader.instantiate_kit_part(
			"shore_rock_kit.glb",
			rname,
			terrain,
			cfg[0],
			cfg[1],
			cfg[2],
			"ShoreRock_%02d" % idx
		)

	# 4. Organic Leaf-Card Shrubs from shrub_kit.glb (Shrub_01..03)
	var shrub_names := ["Shrub_01", "Shrub_02", "Shrub_03"]
	var shrubs := [
		# Left bank shrubs
		[Vector3(-6.40, 0.64, 0.75), Vector3(0, 15, 0), Vector3(1.05, 1.05, 1.05)],
		[Vector3(-7.45, 0.64, 3.85), Vector3(0, -40, 0), Vector3(1.15, 1.10, 1.15)],
		[Vector3(-10.10, 0.64, 5.20), Vector3(0, 75, 0), Vector3(1.10, 1.00, 1.10)],
		[Vector3(-7.20, 0.64, -1.80), Vector3(0, 130, 0), Vector3(1.20, 1.15, 1.20)],
		# Central island shrubs (near bridge landing, beside left willow, near right willow)
		[Vector3(-0.98, 0.70, -0.35), Vector3(0, 25, 0), Vector3(1.05, 1.05, 1.05)],
		[Vector3(-0.35, 0.70, 2.38), Vector3(0, -55, 0), Vector3(0.95, 0.95, 0.95)],
		[Vector3(1.05, 0.70, -2.50), Vector3(0, 95, 0), Vector3(1.12, 1.08, 1.12)],
		[Vector3(8.45, 0.70, 0.85), Vector3(0, -20, 0), Vector3(1.15, 1.12, 1.15)],
		[Vector3(9.65, 0.70, -0.30), Vector3(0, 145, 0), Vector3(1.20, 1.15, 1.20)],
	]
	for idx in range(shrubs.size()):
		var cfg: Array = shrubs[idx]
		var sname: String = shrub_names[idx % shrub_names.size()]
		GlbLoader.instantiate_kit_part(
			"shrub_kit.glb",
			sname,
			terrain,
			cfg[0],
			cfg[1],
			cfg[2],
			"Shrub_%02d" % idx
		)


static func _build_cliffs_and_waterfall(parent: Node3D) -> void:
	var wf := Node3D.new()
	wf.name = "CliffsAndWaterfall"
	parent.add_child(wf)

	# 1. Sculpted Cliffs from cliff_kit.glb (Cliff_Gorge, Cliff_Left, Cliff_Right)
	var gorge := GlbLoader.instantiate_kit_part(
		"cliff_kit.glb",
		"Cliff_Gorge",
		wf,
		Vector3(-5.25, -0.20, -8.35),
		Vector3(0, 14, 0),
		Vector3(1.22, 1.32, 1.22),
		"CliffGorge"
	)

	GlbLoader.instantiate_kit_part(
		"cliff_kit.glb",
		"Cliff_Left",
		wf,
		Vector3(-12.20, -0.20, -10.35),
		Vector3(0, 14, 0),
		Vector3(1.25, 1.25, 1.25),
		"CliffLeft"
	)

	GlbLoader.instantiate_kit_part(
		"cliff_kit.glb",
		"Cliff_Right",
		wf,
		Vector3(12.60, -0.20, -9.20),
		Vector3(0, -16, 0),
		Vector3(1.22, 1.22, 1.22),
		"CliffRight"
	)

	# Extra flanking cliff backdrop behind the gorge so sky never peeks directly behind waterfall crest
	GlbLoader.instantiate_kit_part(
		"cliff_kit.glb",
		"Cliff_Left",
		wf,
		Vector3(-6.20, 1.20, -12.60),
		Vector3(0, 6, 0),
		Vector3(1.30, 1.35, 1.15),
		"CliffBackdropGorge"
	)

	# 2. Animated waterfall ribbon pouring cleanly down Cliff_Gorge's central chute
	var wf_shader := load("res://shaders/waterfall.gdshader") as Shader
	var wf_mat := ShaderMaterial.new()
	wf_mat.shader = wf_shader

	var wf_mesh := MeshInstance3D.new()
	wf_mesh.name = "WaterfallRibbon"
	var q := QuadMesh.new()
	q.size = Vector2(2.05, 5.4)
	wf_mesh.mesh = q
	wf_mesh.material_override = wf_mat
	wf_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Gorge local recess sits at x ~ +0.15, z ~ +0.29..0.66, crest y ~ 6.2
	if gorge != null:
		wf_mesh.position = Vector3(0.15, 2.70, 0.88)
		wf_mesh.rotation_degrees = Vector3(-9.0, 0.0, 0.0)
		gorge.add_child(wf_mesh)
	else:
		wf_mesh.position = Vector3(-5.0, 2.65, -7.2)
		wf_mesh.rotation_degrees = Vector3(-9.0, 14.0, 0.0)
		wf.add_child(wf_mesh)

	# 3. Waterfall plunge mist GPUParticles3D
	var mist := GPUParticles3D.new()
	mist.name = "WaterfallMist"
	mist.amount = 32
	mist.lifetime = 2.4
	var p_mat := ParticleProcessMaterial.new()
	p_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	p_mat.emission_box_extents = Vector3(1.25, 0.25, 0.75)
	p_mat.direction = Vector3(0.15, 1.0, 0.35)
	p_mat.spread = 35.0
	p_mat.initial_velocity_min = 0.25
	p_mat.initial_velocity_max = 0.65
	p_mat.gravity = Vector3(0, -0.08, 0)
	p_mat.scale_min = 0.8
	p_mat.scale_max = 1.8
	mist.process_material = p_mat

	var mist_quad := QuadMesh.new()
	mist_quad.size = Vector2(1.15, 1.15)
	var mist_mat := StandardMaterial3D.new()
	mist_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mist_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mist_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mist_mat.albedo_texture = TextureLoader.load_tex("dust_mote.png")
	mist_mat.albedo_color = Color(0.84, 0.94, 0.92, 0.28)
	mist_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mist_quad.material = mist_mat
	mist.draw_pass_1 = mist_quad

	if gorge != null:
		mist.position = Vector3(0.20, 0.45, 1.85)
		gorge.add_child(mist)
	else:
		mist.position = Vector3(-4.8, 0.35, -5.8)
		wf.add_child(mist)


static func _build_ink_mountains(parent: Node3D) -> void:
	var bg := Node3D.new()
	bg.name = "DistantInkMountains"
	parent.add_child(bg)

	# Distant Layered Ink-Wash Mountain Silhouettes (水墨远山)
	var ink_layers := [
		[-12.0, -21.0, 17.0, 13.5, Color(0.28, 0.37, 0.34)],
		[1.0, -24.0, 20.0, 15.5, Color(0.36, 0.46, 0.43)],
		[13.0, -22.0, 17.0, 14.0, Color(0.30, 0.39, 0.36)],
		[-2.5, -32.0, 28.0, 20.5, Color(0.50, 0.60, 0.57)],
		[9.5, -35.0, 26.0, 19.0, Color(0.56, 0.65, 0.62)],
	]
	for idx in range(ink_layers.size()):
		var info: Array = ink_layers[idx]
		var mat_ink := StandardMaterial3D.new()
		mat_ink.albedo_color = info[4]
		mat_ink.roughness = 0.96
		mat_ink.metallic = 0.0
		var m := PrismMesh.new()
		m.size = Vector3(info[2], info[3], 6.0)
		m.left_to_right = 0.45 if idx % 2 == 0 else 0.58
		var mi := MeshInstance3D.new()
		mi.name = "InkMountain_%d" % idx
		mi.mesh = m
		mi.material_override = mat_ink
		mi.position = Vector3(info[0], info[3] * 0.45 - 0.5, info[1])
		bg.add_child(mi)


static func _build_bamboo_forest(parent: Node3D) -> void:
	var bam := Node3D.new()
	bam.name = "BambooForest"
	parent.add_child(bam)

	# Dense bamboo groves using multiple varied instances of bamboo_cluster.glb
	var clusters := [
		# Left bank lush bamboo grove (framing left edge & stream bank)
		[Vector3(-12.6, 0.65, 0.2), Vector3(0, 15, 0), Vector3(1.05, 1.08, 1.05)],
		[Vector3(-11.4, 0.65, -0.8), Vector3(0, 82, 0), Vector3(0.95, 1.02, 0.95)],
		[Vector3(-10.2, 0.65, 0.1), Vector3(0, -45, 0), Vector3(1.00, 0.96, 1.00)],
		[Vector3(-8.8, 0.65, -0.6), Vector3(0, 140, 0), Vector3(0.92, 0.94, 0.92)],
		[Vector3(-7.4, 0.65, -0.2), Vector3(0, 35, 0), Vector3(0.88, 0.90, 0.88)],
		[Vector3(-12.0, 0.65, -2.5), Vector3(0, -110, 0), Vector3(1.08, 1.12, 1.08)],
		[Vector3(-10.4, 0.65, -3.2), Vector3(0, 62, 0), Vector3(1.00, 1.04, 1.00)],
		[Vector3(-8.6, 0.65, -2.8), Vector3(0, -18, 0), Vector3(0.96, 0.98, 0.96)],
		[Vector3(-7.1, 0.65, -3.6), Vector3(0, 195, 0), Vector3(0.90, 0.95, 0.90)],
		[Vector3(-11.2, 0.65, -4.6), Vector3(0, 28, 0), Vector3(1.04, 1.06, 1.04)],
		[Vector3(-9.2, 0.65, -4.8), Vector3(0, -75, 0), Vector3(0.98, 1.00, 0.98)],
		# Behind teahouse & right background grove
		[Vector3(-1.4, 0.68, -4.8), Vector3(0, 24, 0), Vector3(0.95, 0.96, 0.95)],
		[Vector3(0.4, 0.68, -5.2), Vector3(0, 118, 0), Vector3(1.02, 1.04, 1.02)],
		[Vector3(2.2, 0.68, -5.6), Vector3(0, -52, 0), Vector3(1.05, 1.08, 1.05)],
		[Vector3(4.2, 0.68, -5.8), Vector3(0, 74, 0), Vector3(1.08, 1.10, 1.08)],
		[Vector3(6.2, 0.68, -5.4), Vector3(0, 165, 0), Vector3(1.04, 1.06, 1.04)],
		[Vector3(7.9, 0.68, -4.8), Vector3(0, -25, 0), Vector3(0.98, 1.00, 0.98)],
		[Vector3(9.4, 0.68, -4.1), Vector3(0, 48, 0), Vector3(0.96, 0.98, 0.96)],
		[Vector3(10.6, 0.68, -2.6), Vector3(0, -90, 0), Vector3(1.02, 1.04, 1.02)],
		[Vector3(10.8, 0.68, -4.8), Vector3(0, 132, 0), Vector3(1.06, 1.10, 1.06)],
	]
	for idx in range(clusters.size()):
		var cfg: Array = clusters[idx]
		GlbLoader.instantiate_glb(
			"bamboo_cluster.glb",
			bam,
			cfg[0],
			cfg[1],
			cfg[2],
			"BambooCluster_%02d" % idx
		)


static func _build_weeping_willows(parent: Node3D) -> void:
	var willows := Node3D.new()
	willows.name = "WeepingWillows"
	parent.add_child(willows)

	GlbLoader.instantiate_glb(
		"willow_left.glb",
		willows,
		Vector3(-1.35, 0.68, -2.05),
		Vector3.ZERO,
		Vector3.ONE,
		"LeftWillow"
	)

	GlbLoader.instantiate_glb(
		"willow_right.glb",
		willows,
		Vector3(8.75, 0.68, -1.25),
		Vector3.ZERO,
		Vector3.ONE,
		"RightWillow"
	)


static func _build_lotus_pond(parent: Node3D) -> void:
	var lotus := Node3D.new()
	lotus.name = "LotusPond"
	parent.add_child(lotus)

	var mat_pad := TextureLoader.make_foliage_mat("lotus_pad.png", 0.025, 1.1, 0.0, Color(0.96, 1.0, 0.90))
	var mat_flower := TextureLoader.make_foliage_mat("lotus_flower.png", 0.03, 1.2, 0.8, Color(1.0, 0.98, 0.98))
	var mat_bud := TextureLoader.make_foliage_mat("lotus_bud.png", 0.035, 1.3, 1.7, Color(1.0, 0.98, 0.98))

	var pad_coords := [
		# Front-left cluster (near bank & lower-left pond)
		Vector3(-4.6, 0.03, 5.2), Vector3(-3.8, 0.03, 5.8), Vector3(-5.1, 0.03, 6.4),
		Vector3(-3.1, 0.03, 4.9), Vector3(-2.3, 0.03, 6.1), Vector3(-3.9, 0.03, 6.8),
		Vector3(-5.8, 0.03, 5.7), Vector3(-4.5, 0.03, 7.2),
		# Mid island-edge cluster
		Vector3(-0.1, 0.03, 3.1), Vector3(0.55, 0.03, 3.45), Vector3(1.15, 0.03, 2.95),
		Vector3(1.75, 0.03, 3.40),
		# Front-right cluster
		Vector3(6.4, 0.03, 5.8), Vector3(7.1, 0.03, 5.2), Vector3(7.8, 0.03, 5.9),
		Vector3(8.4, 0.03, 4.7), Vector3(6.9, 0.03, 4.5), Vector3(8.9, 0.03, 3.9),
		Vector3(6.8, 0.03, 6.7), Vector3(7.9, 0.03, 6.8), Vector3(9.1, 0.03, 6.1),
	]

	var rng := RandomNumberGenerator.new()
	rng.seed = 4422
	for idx in range(pad_coords.size()):
		var p: Vector3 = pad_coords[idx]
		var sz := rng.randf_range(0.68, 1.08)
		var pad := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(sz, sz)
		pad.mesh = qm
		pad.material_override = mat_pad
		pad.position = p
		pad.rotation_degrees = Vector3(-90, rng.randf_range(0, 360), 0)
		lotus.add_child(pad)

	# Blooming pink lotus flowers (crossed upright quads)
	var flower_coords := [
		Vector3(-4.5, 0.23, 5.4), Vector3(-3.3, 0.22, 6.0), Vector3(-5.2, 0.22, 6.5),
		Vector3(0.95, 0.21, 3.05),
		Vector3(6.7, 0.23, 5.55), Vector3(7.7, 0.23, 5.65), Vector3(8.6, 0.22, 4.25),
		Vector3(7.4, 0.23, 6.6),
	]
	for fp in flower_coords:
		for ang in [-25.0, 45.0]:
			var fl := MeshInstance3D.new()
			var qm := QuadMesh.new()
			qm.size = Vector2(0.54, 0.54)
			fl.mesh = qm
			fl.material_override = mat_flower
			fl.position = fp
			fl.rotation_degrees = Vector3(0, ang, 0)
			lotus.add_child(fl)

	# Pink lotus buds (lotus_bud.png 96x128 -> 0.75 aspect)
	var bud_coords := [
		Vector3(-4.1, 0.21, 6.55), Vector3(-2.65, 0.20, 5.85),
		Vector3(0.15, 0.20, 3.25), Vector3(1.45, 0.20, 3.30),
		Vector3(6.35, 0.21, 6.20), Vector3(8.35, 0.21, 5.95), Vector3(8.95, 0.20, 6.35),
	]
	for bp in bud_coords:
		for ang in [-20.0, 50.0]:
			var bd := MeshInstance3D.new()
			var qm := QuadMesh.new()
			qm.size = Vector2(0.36, 0.48)
			bd.mesh = qm
			bd.material_override = mat_bud
			bd.position = bp
			bd.rotation_degrees = Vector3(0, ang, 0)
			lotus.add_child(bd)


static func _build_foreground_foliage(parent: Node3D) -> void:
	# Dark silhouetted bushes inside bottom-left & bottom-right camera frustum for DoF tilt-shift framing
	var fg := Node3D.new()
	fg.name = "ForegroundFoliage"
	parent.add_child(fg)

	var mat_fg := TextureLoader.make_foliage_mat("bush_fg.png", 0.03, 1.0, 0.0, Color(0.28, 0.36, 0.25))

	# Main camera at (-1.85, 8.35, 22.80) looking at (0.45, 2.55, -0.35):
	# At Z=15.4, screen center is (-1.12, 6.50), bottom edge Y ~ 4.55, left edge X ~ -4.55, right edge X ~ +2.30
	var fg_cards := [
		[Vector3(-3.85, 4.45, 15.4), Vector2(2.6, 1.95), Vector3(-18, 12, 0)],
		[Vector3(-2.85, 4.18, 15.6), Vector2(2.1, 1.58), Vector3(-16, -10, 0)],
		[Vector3(-4.45, 4.82, 15.2), Vector2(2.2, 1.65), Vector3(-16, 18, 0)],
		[Vector3(2.35, 4.12, 15.6), Vector2(1.9, 1.42), Vector3(-16, -18, 0)],
	]
	for item in fg_cards:
		var mi := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = item[1]
		mi.mesh = qm
		mi.material_override = mat_fg
		mi.position = item[0]
		mi.rotation_degrees = item[2]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fg.add_child(mi)


static func _build_god_rays_and_dust(parent: Node3D) -> Node3D:
	var fx := Node3D.new()
	fx.name = "AtmosphereFX"
	parent.add_child(fx)

	# 1. Diagonal Tyndall Sunbeams streaming from upper-left (-X, +Y) toward bridge & teahouse
	var ray_group := Node3D.new()
	ray_group.name = "GodRays"
	fx.add_child(ray_group)

	var ray_shader := load("res://shaders/god_ray.gdshader") as Shader
	var ray_mat := ShaderMaterial.new()
	ray_mat.shader = ray_shader
	ray_mat.set_shader_parameter("ray_color", Vector3(1.0, 0.90, 0.62))
	ray_mat.set_shader_parameter("intensity", 0.30)

	var beam_configs := [
		[Vector3(-6.8, 5.4, -0.8), Vector2(3.8, 15.0), Vector3(10, 14, -38)],
		[Vector3(-4.2, 5.8, 0.6), Vector2(3.2, 14.5), Vector3(12, 8, -38)],
		[Vector3(-1.8, 6.2, -1.2), Vector2(2.8, 14.0), Vector3(8, 16, -38)],
	]
	for cfg in beam_configs:
		var mi := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = cfg[1]
		mi.mesh = qm
		mi.material_override = ray_mat
		mi.position = cfg[0]
		mi.rotation_degrees = cfg[2]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ray_group.add_child(mi)

	# 2. Floating Golden Light Motes / Fireflies (GPUParticles3D)
	var motes := GPUParticles3D.new()
	motes.name = "GoldenDustMotes"
	motes.position = Vector3(1.0, 2.5, 0.5)
	motes.amount = 65
	motes.lifetime = 5.5
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(8.5, 2.6, 5.5)
	pm.direction = Vector3(0.15, 0.35, 0.05)
	pm.spread = 55.0
	pm.initial_velocity_min = 0.08
	pm.initial_velocity_max = 0.24
	pm.gravity = Vector3(0, 0.02, 0)
	pm.scale_min = 0.55
	pm.scale_max = 1.25
	motes.process_material = pm

	var m_quad := QuadMesh.new()
	m_quad.size = Vector2(0.14, 0.14)
	var m_mat := StandardMaterial3D.new()
	m_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m_mat.albedo_texture = TextureLoader.load_tex("dust_mote.png")
	m_mat.albedo_color = Color(1.0, 0.88, 0.52, 0.85)
	m_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m_quad.material = m_mat
	motes.draw_pass_1 = m_quad
	fx.add_child(motes)

	return ray_group
