class_name EnvironmentBuilder
extends RefCounted


static func build(parent: Node3D) -> Dictionary:
	var env_root := Node3D.new()
	env_root.name = "Environment"
	parent.add_child(env_root)

	var std_cobble := TextureLoader.make_pixel_pbr("cobble", true, TextureLoader.pixel_uv_scale_for("cobble"))
	std_cobble.resource_name = "mat_terrain_cobble"
	var mat_cobble := GlbLoader.upgrade_standard_to_world_season(std_cobble, 3)

	var water_info := _build_water_and_bed(env_root)
	_build_plaza(env_root, mat_cobble)
	var mtn_info := _build_ink_mountains(env_root)
	var lotus_info := _build_lotus_pond(env_root)
	var fx_info := _build_god_rays_and_dust(env_root)

	return {
		"god_rays": fx_info["god_rays"],
		"god_ray_mat": fx_info["god_ray_mat"],
		"golden_motes": fx_info["golden_motes"],
		"golden_motes_mat": fx_info["golden_motes_mat"],
		"water_mat": water_info["water_mat"],
		"mist_mats": water_info["mist_mats"],
		"ink_mountain_mats": mtn_info["mats"],
		"ink_mountain_base_colors": mtn_info["base_colors"],
		"lotus_root": lotus_info["root"],
		"lotus_pads_group": lotus_info["pads_group"],
		"lotus_flowers_group": lotus_info["flowers_group"],
		"lotus_buds_group": lotus_info["buds_group"],
		"lotus_pad_mat": lotus_info["pad_mat"],
		"lotus_flower_mat": lotus_info["flower_mat"],
		"lotus_bud_mat": lotus_info["bud_mat"],
	}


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


static func _sd_box2d(px: float, pz: float, cx: float, cz: float, hx: float, hz: float, yaw_deg: float = 0.0) -> float:
	var dx := px - cx
	var dz := pz - cz
	if absf(yaw_deg) > 0.01:
		var rad := deg_to_rad(yaw_deg)
		var ca := cos(rad)
		var sa := sin(rad)
		var lx := dx * ca - dz * sa
		var lz := dx * sa + dz * ca
		dx = lx
		dz = lz
	var qx := absf(dx) - hx
	var qz := absf(dz) - hz
	var out_len := Vector2(maxf(qx, 0.0), maxf(qz, 0.0)).length()
	var in_d := minf(maxf(qx, qz), 0.0)
	return out_len + in_d


static func _sample_pond_bed(x: float, z: float) -> Vector2:
	# Returns Vector2(bed_y, ao_factor) with natural shallow shelves, pebble stream & deep jade basin
	var d_left := _sd_box2d(x, z, -10.5, 0.35, 5.0, 5.85, 0.0)
	var d_left_fg := _sd_box2d(x, z, -11.2, 6.6, 3.8, 1.8, -24.0)
	var d_island := _sd_box2d(x, z, 3.92, -1.11, 4.875, 3.39, 0.0)
	var d_right := _sd_box2d(x, z, 9.6, -0.8, 2.1, 2.8, 12.0)
	var d_cliff := maxf(0.0, z - (-7.2))
	var d_shore := minf(minf(d_left, d_left_fg), minf(minf(d_island, d_right), d_cliff))

	# Smooth underwater slope: -0.14m right at bank/rock shoreline -> -1.32m in open deep pond
	var shore_t := clampf(d_shore / 2.65, 0.0, 1.0)
	shore_t = shore_t * shore_t * (3.0 - 2.0 * shore_t)
	var bed_y := lerpf(-0.14, -1.34, shore_t)

	# Stream channel from waterfall (-5.1, -6.3) under Stone Arch Bridge (-3.2, 1.6)
	var stream_t := clampf((z - (-6.8)) / 8.4, 0.0, 1.0)
	var stream_cx := lerpf(-5.05, -3.15, stream_t) + maxf(0.0, z - 1.6) * 0.18
	var stream_dist := absf(x - stream_cx)
	var stream_lat := 1.0 - clampf((stream_dist - 0.5) / 2.2, 0.0, 1.0)
	var stream_lon := clampf((z - (-8.5)) / 2.5, 0.0, 1.0) * (1.0 - clampf((z - 1.6) / 4.2, 0.0, 1.0))
	var stream_w := stream_lat * stream_lon
	var stream_target_y := lerpf(-0.32, -0.58, stream_t)
	bed_y = lerpf(bed_y, maxf(bed_y, stream_target_y), stream_w * 0.85)

	# Gentle natural river-pebble undulations across lakebed
	var undul := sin(x * 0.85 + z * 0.60) * 0.065 + cos(x * 1.95 - z * 1.45) * 0.040 + sin(x * 3.4 + z * 2.8) * 0.020
	bed_y = clampf(bed_y + undul * clampf(shore_t + 0.25, 0.0, 1.0), -1.52, -0.06)

	# Subtle vertex Contact AO darkening beneath bridge, deck overhang, pier & shoreline ledges
	var ao := 1.0
	var d_bridge := _sd_box2d(x, z, -3.20, 1.60, 2.60, 1.05, 0.0)
	if d_bridge < 0.9:
		ao = minf(ao, lerpf(0.46, 1.0, clampf((d_bridge + 0.2) / 1.1, 0.0, 1.0)))
	var d_deck := _sd_box2d(x, z, 4.40, 2.15, 3.30, 0.55, 0.0)
	if d_deck < 0.8:
		ao = minf(ao, lerpf(0.45, 1.0, clampf((d_deck + 0.15) / 0.95, 0.0, 1.0)))
	var d_pier := _sd_box2d(x, z, 5.42, 3.88, 0.85, 1.52, 0.0)
	if d_pier < 0.7:
		ao = minf(ao, lerpf(0.48, 1.0, clampf((d_pier + 0.15) / 0.85, 0.0, 1.0)))
	if d_shore < 0.45:
		ao = minf(ao, lerpf(0.62, 1.0, clampf(d_shore / 0.45, 0.0, 1.0)))

	return Vector2(bed_y, ao)


static func _build_sculpted_pond_bed_mesh() -> ArrayMesh:
	var cols := 96
	var rows := 72
	var x_min := -24.0
	var x_max := 24.0
	var z_min := -18.0
	var z_max := 20.0

	var heights := PackedFloat32Array()
	var aos := PackedFloat32Array()
	heights.resize((cols + 1) * (rows + 1))
	aos.resize((cols + 1) * (rows + 1))

	for r in range(rows + 1):
		var vz := lerpf(z_min, z_max, float(r) / float(rows))
		for c in range(cols + 1):
			var vx := lerpf(x_min, x_max, float(c) / float(cols))
			var sample := _sample_pond_bed(vx, vz)
			var idx := r * (cols + 1) + c
			heights[idx] = sample.x
			aos[idx] = sample.y

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var dx := (x_max - x_min) / float(cols)
	var dz := (z_max - z_min) / float(rows)

	for r in range(rows):
		for c in range(cols):
			var i00 := r * (cols + 1) + c
			var i10 := i00 + 1
			var i01 := (r + 1) * (cols + 1) + c
			var i11 := i01 + 1

			var x0 := x_min + float(c) * dx
			var x1 := x0 + dx
			var z0 := z_min + float(r) * dz
			var z1 := z0 + dz

			var v00 := Vector3(x0, heights[i00], z0)
			var v10 := Vector3(x1, heights[i10], z0)
			var v01 := Vector3(x0, heights[i01], z1)
			var v11 := Vector3(x1, heights[i11], z1)

			var uv00 := Vector2(float(c) / float(cols), float(r) / float(rows))
			var uv10 := Vector2(float(c + 1) / float(cols), float(r) / float(rows))
			var uv01 := Vector2(float(c) / float(cols), float(r + 1) / float(rows))
			var uv11 := Vector2(float(c + 1) / float(cols), float(r + 1) / float(rows))

			var c00 := Color(aos[i00], aos[i00], aos[i00], 1.0)
			var c10 := Color(aos[i10], aos[i10], aos[i10], 1.0)
			var c01 := Color(aos[i01], aos[i01], aos[i01], 1.0)
			var c11 := Color(aos[i11], aos[i11], aos[i11], 1.0)

			# Upward-facing winding (+Y normal in Godot right-handed coords: v00 -> v10 -> v11, v00 -> v11 -> v01)
			st.set_color(c00); st.set_uv(uv00); st.add_vertex(v00)
			st.set_color(c10); st.set_uv(uv10); st.add_vertex(v10)
			st.set_color(c11); st.set_uv(uv11); st.add_vertex(v11)

			st.set_color(c00); st.set_uv(uv00); st.add_vertex(v00)
			st.set_color(c11); st.set_uv(uv11); st.add_vertex(v11)
			st.set_color(c01); st.set_uv(uv01); st.add_vertex(v01)

	st.generate_normals()
	st.generate_tangents()
	return st.commit()


static func _build_water_and_bed(parent: Node3D) -> Dictionary:
	# 1. Sculpted dark-pebble undulating PondBed on Layer 2 (main camera only -> crisp refraction, zero reflection occlusion)
	var bed_shader := load("res://shaders/pond_bed.gdshader") as Shader
	var bed_mat := ShaderMaterial.new()
	bed_mat.shader = bed_shader
	bed_mat.set_shader_parameter("pebble_albedo", TextureLoader.load_tex("cobble_albedo.png"))
	bed_mat.set_shader_parameter("pebble_normal", TextureLoader.load_tex("cobble_normal.png"))

	var bed := MeshInstance3D.new()
	bed.name = "PondBed"
	bed.mesh = _build_sculpted_pond_bed_mesh()
	bed.material_override = bed_mat
	bed.layers = WaterSystem.LAYER_MAIN_ONLY
	bed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(bed)

	# 2. Commercial HD-2D Cuihu Water Surface at Y = 0.0 (Layer 2: main camera only)
	var water_shader := load("res://shaders/cuihu_water.gdshader") as Shader
	var water_mat := ShaderMaterial.new()
	water_mat.shader = water_shader
	water_mat.render_priority = 0

	var water := MeshInstance3D.new()
	water.name = "CuihuWater"
	var wm := PlaneMesh.new()
	wm.size = Vector2(52, 40)
	wm.subdivide_width = 96
	wm.subdivide_depth = 72
	water.mesh = wm
	water.material_override = water_mat
	water.position = Vector3(0.0, 0.0, -1.0)
	water.layers = WaterSystem.LAYER_MAIN_ONLY
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(water)

	# 3. Low-lying translucent water surface mist ribbons (Layer 2: main camera only)
	var mist_group := Node3D.new()
	mist_group.name = "WaterSurfaceMist"
	parent.add_child(mist_group)

	var mist_shader := load("res://shaders/water_mist.gdshader") as Shader
	var mist_mats: Array[ShaderMaterial] = []
	# [pos, size, rot_deg, opacity_scale, flow_dir, phase_seed]
	var mist_patches := [
		# Waterfall plunge pool & upper gorge stream mist
		[Vector3(-4.85, 0.28, -5.45), Vector2(6.8, 5.2), Vector3(-76, 12, 0), 1.15, Vector2(0.18, 0.92), 0.3],
		# Mid-stream drifting haze heading toward stone arch bridge
		[Vector3(-3.80, 0.14, -1.70), Vector2(5.4, 4.4), Vector3(-88, 6, 0), 0.85, Vector2(0.24, 0.86), 1.7],
		# Subtle cool mist emerging beneath stone bridge arch
		[Vector3(-2.75, 0.12, 2.55), Vector2(5.0, 3.8), Vector3(-88, -8, 0), 0.72, Vector2(0.32, 0.75), 3.1],
		# Whisper-thin lake mist near deck pilings & moored boat
		[Vector3(1.85, 0.13, 3.35), Vector2(4.6, 3.4), Vector3(-88, 10, 0), 0.78, Vector2(0.45, 0.35), 4.6],
		# Delicate mist drifting around right-bank lotus & willow water edge
		[Vector3(7.65, 0.15, 3.55), Vector2(5.6, 4.0), Vector3(-88, -14, 0), 0.80, Vector2(-0.35, 0.40), 6.2],
	]
	for idx in range(mist_patches.size()):
		var cfg: Array = mist_patches[idx]
		var mm := ShaderMaterial.new()
		mm.shader = mist_shader
		mm.render_priority = 1
		mm.set_shader_parameter("mist_color", Color(0.84, 0.94, 0.91))
		mm.set_shader_parameter("mist_opacity", 0.24)
		mm.set_shader_parameter("density_scale", float(cfg[3]))
		mm.set_shader_parameter("flow_dir", cfg[4])
		mm.set_shader_parameter("phase_seed", float(cfg[5]))
		mist_mats.append(mm)

		var mi := MeshInstance3D.new()
		mi.name = "WaterMist_%d" % idx
		var qm := QuadMesh.new()
		qm.size = cfg[1]
		mi.mesh = qm
		mi.material_override = mm
		mi.position = cfg[0]
		mi.rotation_degrees = cfg[2]
		mi.layers = WaterSystem.LAYER_MAIN_ONLY
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mist_group.add_child(mi)

	return {"water_mat": water_mat, "mist_mats": mist_mats}


## 石拱桥东头到茶楼之间的石板地。其余的地、岸、草木在 village_land.gd
static func _build_plaza(parent: Node3D, mat_cobble: Material) -> void:
	var terrain := Node3D.new()
	terrain.name = "TerrainBanks"
	parent.add_child(terrain)
	_add_box(terrain, Vector3(0.265, 0.60, 1.46), Vector3(1.77, 0.24, 1.54), mat_cobble, Vector3.ZERO, "IslandCobblePlaza")
	_add_box(terrain, Vector3(0.18, 0.599, 0.42), Vector3(1.40, 0.24, 0.54), mat_cobble, Vector3.ZERO, "IslandCobblePlaza2")


static func _build_ink_mountains(parent: Node3D) -> Dictionary:
	var bg := Node3D.new()
	bg.name = "DistantInkMountains"
	parent.add_child(bg)

	var mats: Array[StandardMaterial3D] = []
	var base_colors: Array[Color] = []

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
		mats.append(mat_ink)
		base_colors.append(info[4])
		var m := PrismMesh.new()
		m.size = Vector3(info[2], info[3], 6.0)
		m.left_to_right = 0.45 if idx % 2 == 0 else 0.58
		var mi := MeshInstance3D.new()
		mi.name = "InkMountain_%d" % idx
		mi.mesh = m
		mi.material_override = mat_ink
		mi.position = Vector3(info[0], info[3] * 0.45 - 0.5, info[1])
		bg.add_child(mi)

	return {"mats": mats, "base_colors": base_colors}


static func _build_lotus_pond(parent: Node3D) -> Dictionary:
	var lotus := Node3D.new()
	lotus.name = "LotusPond"
	parent.add_child(lotus)

	var pads_group := Node3D.new()
	pads_group.name = "LotusPads"
	lotus.add_child(pads_group)

	var flowers_group := Node3D.new()
	flowers_group.name = "LotusFlowers"
	lotus.add_child(flowers_group)

	var buds_group := Node3D.new()
	buds_group.name = "LotusBuds"
	lotus.add_child(buds_group)

	var mat_pad := TextureLoader.make_foliage_mat("lotus_pad.png", 0.025, 1.1, 0.0, Color(0.96, 1.0, 0.90), 0)
	var mat_flower := TextureLoader.make_foliage_mat("lotus_flower.png", 0.032, 1.2, 0.8, Color(1.0, 0.98, 0.98), 1)
	var mat_bud := TextureLoader.make_foliage_mat("lotus_bud.png", 0.036, 1.3, 1.7, Color(1.0, 0.98, 0.98), 1)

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
		pads_group.add_child(pad)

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
			flowers_group.add_child(fl)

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
			buds_group.add_child(bd)

	return {
		"root": lotus,
		"pads_group": pads_group,
		"flowers_group": flowers_group,
		"buds_group": buds_group,
		"pad_mat": mat_pad,
		"flower_mat": mat_flower,
		"bud_mat": mat_bud,
	}


static func _build_god_rays_and_dust(parent: Node3D) -> Dictionary:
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
		mi.layers = WaterSystem.LAYER_MAIN_ONLY
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ray_group.add_child(mi)

	# 2. Floating Golden Light Motes / Fireflies (GPUParticles3D, Layer 2 main camera only)
	var motes := GPUParticles3D.new()
	motes.name = "GoldenDustMotes"
	motes.layers = WaterSystem.LAYER_MAIN_ONLY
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

	return {
		"god_rays": ray_group,
		"god_ray_mat": ray_mat,
		"golden_motes": motes,
		"golden_motes_mat": m_mat,
	}
