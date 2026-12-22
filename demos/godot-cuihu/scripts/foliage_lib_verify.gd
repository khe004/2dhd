class_name FoliageLibVerify
extends RefCounted

## 看板 #41 共用植物库无头门禁与独立展台实拍器：
##   --verify-foliage-lib
##   --dump-foliage-density=<json>
##   --capture-foliage-lib=<png>,{overview,trees,groundcover,slope}
##
## 严禁修改现有地图摆放：所有验证与展台拍摄均在临时独立节点上进行。

const CATALOG_PATH := "res://data/foliage_catalog.json"
const MODELS_DIR := "res://assets/models/"
const EXPECTED_COUNT := 19
const EXPECTED_IDS := [
	"fol_pine_tall", "fol_pine_gnarled", "fol_pine_young",
	"fol_fir_spire", "fol_fir_slender",
	"fol_maple_full", "fol_maple_lean", "fol_maple_sapling",
	"fol_willow_weeping", "fol_willow_bank",
	"fol_bush_round", "fol_bush_sprawl", "fol_bush_berry",
	"fol_wildflower_white", "fol_wildflower_gold",
	"fol_tallgrass_clump", "fol_tallgrass_reed",
	"fol_fern_broad", "fol_fern_small",
]
const TARGET_M_PER_PX := 0.0175


static func load_catalog() -> Dictionary:
	var f := FileAccess.open(CATALOG_PATH, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	return parsed as Dictionary if parsed is Dictionary else {}


static func _measure_bounds(root: Node3D) -> Dictionary:
	var min_p := Vector3(1e9, 1e9, 1e9)
	var max_p := Vector3(-1e9, -1e9, -1e9)
	var max_r := 0.0
	var tri_count := 0
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(root, meshes)
	for mi in meshes:
		if mi.mesh == null:
			continue
		var xf := mi.transform
		var p := mi.get_parent()
		while p != null and p != root:
			if p is Node3D:
				xf = (p as Node3D).transform * xf
			p = p.get_parent()
		for s in range(mi.mesh.get_surface_count()):
			var arr := mi.mesh.surface_get_arrays(s)
			if arr.is_empty():
				continue
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx_v: Variant = arr[Mesh.ARRAY_INDEX]
			if idx_v != null and (idx_v as PackedInt32Array).size() > 0:
				tri_count += (idx_v as PackedInt32Array).size() / 3
			else:
				tri_count += verts.size() / 3
			for v in verts:
				var wp := xf * v
				min_p.x = minf(min_p.x, wp.x)
				min_p.y = minf(min_p.y, wp.y)
				min_p.z = minf(min_p.z, wp.z)
				max_p.x = maxf(max_p.x, wp.x)
				max_p.y = maxf(max_p.y, wp.y)
				max_p.z = maxf(max_p.z, wp.z)
				var r := Vector2(wp.x, wp.z).length()
				if r > max_r:
					max_r = r
	return {"min": min_p, "max": max_p, "radius": max_r, "tris": tri_count, "meshes": meshes}


static func _collect_meshes(n: Node, out: Array[MeshInstance3D]) -> void:
	if n is MeshInstance3D:
		out.append(n as MeshInstance3D)
	for c in n.get_children():
		_collect_meshes(c, out)


static func _build_showcase_stage(root_owner: Node3D, slope_mode: bool = false) -> Node3D:
	var stage := Node3D.new()
	stage.name = "FoliageShowcaseStage"
	root_owner.add_child(stage)

	# Neutral crisp studio ground (offset far below map so nothing ever overlaps Cuihu)
	stage.position = Vector3(0.0, 220.0, 0.0)

	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.36, 0.42, 0.31) if slope_mode else Color(0.56, 0.58, 0.53)
	floor_mat.roughness = 0.94
	floor_mat.metallic = 0.0

	if not slope_mode:
		var floor_mesh := BoxMesh.new()
		floor_mesh.size = Vector3(68.0, 0.4, 30.0)
		var floor_mi := MeshInstance3D.new()
		floor_mi.mesh = floor_mesh
		floor_mi.material_override = floor_mat
		floor_mi.position = Vector3(0.0, -0.2, 0.0)
		stage.add_child(floor_mi)

		# Subtle grid reference lines along X to highlight ground contact y=0
		var line_mat := StandardMaterial3D.new()
		line_mat.albedo_color = Color(0.45, 0.47, 0.42)
		line_mat.roughness = 0.98
		for z_line in [-5.0, 0.0, 5.0]:
			var lmesh := BoxMesh.new()
			lmesh.size = Vector3(66.0, 0.015, 0.06)
			var lmi := MeshInstance3D.new()
			lmi.mesh = lmesh
			lmi.material_override = line_mat
			lmi.position = Vector3(0.0, 0.008, z_line)
			stage.add_child(lmi)

		# Back row (Z = -4.2): 10 trees
		var tree_layout := [
			["fol_pine_tall.glb", -21.5],
			["fol_pine_gnarled.glb", -16.2],
			["fol_pine_young.glb", -11.4],
			["fol_fir_spire.glb", -7.2],
			["fol_fir_slender.glb", -3.4],
			["fol_maple_full.glb", 1.8],
			["fol_maple_lean.glb", 7.4],
			["fol_maple_sapling.glb", 11.8],
			["fol_willow_weeping.glb", 16.5],
			["fol_willow_bank.glb", 22.0],
		]
		for entry in tree_layout:
			GlbLoader.instantiate_glb(str(entry[0]), stage, Vector3(float(entry[1]), 0.0, -4.2), Vector3.ZERO, Vector3.ONE, str(entry[0]).replace(".glb", ""))

		# Front row (Z = +4.6): 9 groundcover assets
		var gc_layout := [
			["fol_bush_round.glb", -9.6],
			["fol_bush_sprawl.glb", -7.0],
			["fol_bush_berry.glb", -4.4],
			["fol_wildflower_white.glb", -2.2],
			["fol_wildflower_gold.glb", -0.4],
			["fol_tallgrass_clump.glb", 1.6],
			["fol_tallgrass_reed.glb", 3.6],
			["fol_fern_broad.glb", 6.2],
			["fol_fern_small.glb", 8.6],
		]
		for entry in gc_layout:
			GlbLoader.instantiate_glb(str(entry[0]), stage, Vector3(float(entry[1]), 0.0, 4.6), Vector3.ZERO, Vector3.ONE, str(entry[0]).replace(".glb", ""))
	else:
		# 18° grassy hillside ramp proving zero floating roots on real slopes!
		var slope_deg := 18.0
		var slope_tan := tan(deg_to_rad(slope_deg))
		var ramp_mesh := BoxMesh.new()
		ramp_mesh.size = Vector3(28.0, 1.0, 18.0)
		var ramp_mi := MeshInstance3D.new()
		ramp_mi.mesh = ramp_mesh
		ramp_mi.material_override = floor_mat
		ramp_mi.rotation_degrees = Vector3(0.0, 0.0, slope_deg)
		# Shift down along local normal so top surface passes through (0, 0, 0)
		var nrm := Vector3(-sin(deg_to_rad(slope_deg)), cos(deg_to_rad(slope_deg)), 0.0)
		ramp_mi.position = -nrm * 0.5
		stage.add_child(ramp_mi)

		# Place representative trees & groundcover strictly at exact terrain height y = x * tan(18°)
		var slope_items := [
			["fol_pine_gnarled.glb", -7.0, -1.6],
			["fol_fir_slender.glb", -2.4, -2.0],
			["fol_maple_lean.glb", 2.6, -1.5],
			["fol_willow_bank.glb", 7.4, -1.8],
			["fol_bush_round.glb", -5.2, 2.2],
			["fol_bush_sprawl.glb", -3.2, 2.4],
			["fol_bush_berry.glb", -1.1, 2.2],
			["fol_wildflower_white.glb", 0.6, 2.5],
			["fol_wildflower_gold.glb", 1.9, 2.4],
			["fol_tallgrass_clump.glb", 3.3, 2.3],
			["fol_tallgrass_reed.glb", 4.8, 2.1],
			["fol_fern_broad.glb", 6.5, 2.4],
			["fol_fern_small.glb", 8.1, 2.3],
		]
		for entry in slope_items:
			var sx := float(entry[1])
			var sz := float(entry[2])
			var sy := sx * slope_tan
			GlbLoader.instantiate_glb(str(entry[0]), stage, Vector3(sx, sy, sz), Vector3.ZERO, Vector3.ONE, "slope_" + str(entry[0]).replace(".glb", ""))

	return stage


static func dump_density(main_node: Node3D, out_path: String) -> void:
	var tree := main_node.get_tree()
	var stage := _build_showcase_stage(main_node, false)
	await tree.process_frame
	var report := PixelDensityAudit.collect(stage)
	# Keep only fol_* textures so pixel_unify.py stays cleanly scoped to our library
	var fol_only: Dictionary = {}
	for k in report.keys():
		if str(k).begins_with("fol_"):
			fol_only[k] = report[k]
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	if f == null:
		push_error("FoliageLibVerify: failed to write " + out_path)
		stage.queue_free()
		tree.quit(2)
		return
	f.store_string(PixelDensityAudit.to_json(fol_only))
	f.close()
	print("[FOLIAGE_DENSITY_DUMP] Wrote %d entries to %s" % [fol_only.size(), out_path])
	stage.queue_free()
	tree.quit(0)


static func run(main_node: Node3D) -> void:
	var tree := main_node.get_tree()
	await tree.process_frame

	var failures: Array[String] = []
	var stats := {"passed": 0}
	var check := func(cond: bool, label: String, detail: String = "") -> void:
		if cond:
			stats["passed"] = int(stats["passed"]) + 1
			print("[FOLIAGE_LIB_OK] %s %s" % [label, detail])
		else:
			var msg := "%s FAILED %s" % [label, detail]
			print("[FOLIAGE_LIB_FAIL] " + msg)
			failures.append(msg)

	# 1. Catalog integrity
	var cat := load_catalog()
	check.call(not cat.is_empty(), "catalog_json_loaded", CATALOG_PATH)
	var assets: Array = cat.get("assets", [])
	check.call(assets.size() == EXPECTED_COUNT, "catalog_has_19_assets", "count=%d" % assets.size())

	var seen_ids := {}
	var by_id := {}
	for a_var in assets:
		var a := a_var as Dictionary
		var aid := str(a.get("id", ""))
		seen_ids[aid] = true
		by_id[aid] = a
		var req_keys := ["id", "category", "species", "biome_tags", "height_m", "canopy_radius_m", "trunk_radius_m", "embed_depth_m", "glb"]
		var all_present := true
		for rk in req_keys:
			if not a.has(rk):
				all_present = false
		check.call(all_present, "catalog_fields_" + aid)

	var all_expected_present := true
	for eid in EXPECTED_IDS:
		if not seen_ids.has(eid):
			all_expected_present = false
	check.call(all_expected_present, "all_19_expected_ids_present")

	# 2. Instantiate every GLB cleanly & check grounding, shaders, shadows, dimensions, UV lock
	var stage := Node3D.new()
	stage.name = "FoliageVerifyStage"
	main_node.add_child(stage)
	stage.position = Vector3(0.0, 260.0, 0.0)

	var foliage_shader_ok := true
	var leaf_shadow_ok := true
	var veg_types_seen := {}
	var grounding_ok := true
	var dims_ok := true
	var willow_uv_ok := true

	for a_var in assets:
		var a := a_var as Dictionary
		var aid := str(a["id"])
		var glb_name := str(a["glb"])
		var category := str(a["category"])
		var is_tree := (category == "tree")

		var res := GlbLoader.instantiate_glb(glb_name, stage, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, aid)
		var inst := res.get("node") as Node3D
		check.call(inst != null, "glb_loaded_" + aid, glb_name)
		if inst == null:
			continue

		var bounds := _measure_bounds(inst)
		var min_y: float = (bounds["min"] as Vector3).y
		var max_y: float = (bounds["max"] as Vector3).y
		var rad: float = float(bounds["radius"])

		if is_tree:
			if min_y < -0.10 or min_y > -0.01:
				grounding_ok = false
				check.call(false, "grounding_" + aid, "tree min_y=%.4f outside [-0.10, -0.01]" % min_y)
			else:
				check.call(true, "grounding_" + aid, "min_y=%.4f" % min_y)
		else:
			if min_y < -0.04 or min_y > 0.00:
				grounding_ok = false
				check.call(false, "grounding_" + aid, "gc min_y=%.4f outside [-0.04, 0.00]" % min_y)
			else:
				check.call(true, "grounding_" + aid, "min_y=%.4f" % min_y)

		var cat_h := float(a["height_m"])
		var cat_r := float(a["canopy_radius_m"])
		var cat_embed := float(a["embed_depth_m"])
		if absf(max_y - cat_h) > 0.06 or absf(rad - cat_r) > 0.06 or absf(maxf(0.0, -min_y) - cat_embed) > 0.01:
			dims_ok = false
			check.call(false, "dims_" + aid, "got h=%.3f r=%.3f emb=%.4f vs cat h=%.3f r=%.3f emb=%.4f" % [max_y, rad, maxf(0.0, -min_y), cat_h, cat_r, cat_embed])

		var meshes: Array[MeshInstance3D] = bounds["meshes"]
		for mi in meshes:
			if mi.mesh == null:
				continue
			for s in range(mi.mesh.get_surface_count()):
				var mat := mi.get_active_material(s)
				if mat is ShaderMaterial and (mat as ShaderMaterial).shader != null and (mat as ShaderMaterial).shader.resource_path.ends_with("nature_wind_season.gdshader"):
					var sm := mat as ShaderMaterial
					var vt := int(sm.get_shader_parameter("veg_type"))
					veg_types_seen[vt] = true
					if vt in [3, 4, 5, 6, 7]:
						var thr := float(sm.get_shader_parameter("alpha_scissor_threshold"))
						if absf(thr - 0.45) > 0.01 or mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED:
							leaf_shadow_ok = false
					# Verify weeping willow hanging curtain UV.y=0 locked at top branch hang point, UV.y=1 at drooping tip!
					if vt == 3 and aid.begins_with("fol_willow") and mi.name.ends_with("_leaves"):
						var arr := mi.mesh.surface_get_arrays(s)
						var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
						var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
						var y_top_sum := 0.0; var y_top_n := 0
						var y_bot_sum := 0.0; var y_bot_n := 0
						for i in range(verts.size()):
							if uvs[i].y < 0.05:
								y_top_sum += verts[i].y; y_top_n += 1
							elif uvs[i].y > 0.95:
								y_bot_sum += verts[i].y; y_bot_n += 1
						if y_top_n == 0 or y_bot_n == 0 or (y_top_sum / y_top_n) <= (y_bot_sum / y_bot_n) + 0.5:
							willow_uv_ok = false
				else:
					foliage_shader_ok = false

	check.call(grounding_ok, "all_19_grounding_contract_pass")
	check.call(dims_ok, "catalog_dimensions_match_glb")
	check.call(foliage_shader_ok, "all_surfaces_use_nature_wind_season_shader")
	check.call(leaf_shadow_ok, "all_leaf_cards_alpha_scissor_double_sided_shadow")
	check.call(willow_uv_ok, "willow_curtain_uv_y0_top_locked")
	check.call(veg_types_seen.size() >= 6, "multiple_veg_types_registered", "types=%s" % str(veg_types_seen.keys()))

	# 3. Pixel density check across all fol_* surfaces (strictly within 0.70x..1.45x of 0.0175 m/px!)
	await tree.process_frame
	var report := PixelDensityAudit.collect(stage)
	var fol_tex_count := 0
	var density_ok := true
	var bad_density: Array[String] = []
	for k in report.keys():
		if not str(k).begins_with("fol_"):
			continue
		fol_tex_count += 1
		var e: Dictionary = report[k]
		var ratio := float(e["m_per_px"]) / TARGET_M_PER_PX
		if ratio < PixelDensityAudit.MIN_RATIO or ratio > PixelDensityAudit.MAX_RATIO:
			density_ok = false
			bad_density.append("%s=%.4f(%.2fx)" % [k, float(e["m_per_px"]), ratio])
	check.call(fol_tex_count >= 14 and density_ok, "foliage_pixel_density_00175", "count=%d bad=%s" % [fol_tex_count, str(bad_density)])

	# 4. Verify lossless, mipmap-free .import settings for all fol_*.png
	var import_ok := true
	var import_count := 0
	var bad_imports: Array[String] = []
	var d := DirAccess.open(MODELS_DIR)
	if d != null:
		d.list_dir_begin()
		var fn := d.get_next()
		while fn != "":
			if fn.begins_with("fol_") and fn.ends_with(".png.import"):
				import_count += 1
				var txt := FileAccess.get_file_as_string(MODELS_DIR + fn)
				if not txt.contains("compress/mode=0") or not txt.contains("mipmaps/generate=false"):
					import_ok = false
					bad_imports.append(fn)
			fn = d.get_next()
		d.list_dir_end()
	check.call(import_count >= 18 and import_ok, "foliage_imports_lossless_no_mipmap", "count=%d bad=%s" % [import_count, str(bad_imports)])

	# 5. Verify binary alpha (0/255) & low-saturation (<= 0.62) directly on extracted fol_*_albedo.png
	var tex_ok := true
	var albedo_checked := 0
	var bad_tex: Array[String] = []
	if d != null:
		d.list_dir_begin()
		var fn := d.get_next()
		while fn != "":
			if fn.begins_with("fol_") and fn.ends_with("_albedo.png"):
				albedo_checked += 1
				var abs_p := ProjectSettings.globalize_path(MODELS_DIR + fn)
				var img := Image.load_from_file(abs_p)
				if img == null:
					tex_ok = false
					bad_tex.append(fn + ":load_fail")
				else:
					var max_s := 0.0
					var non_bin := 0
					for y in range(img.get_height()):
						for x in range(img.get_width()):
							var c := img.get_pixel(x, y)
							if img.detect_alpha() != Image.ALPHA_NONE:
								if c.a > 0.02 and c.a < 0.98:
									non_bin += 1
								if c.a < 0.5:
									continue
							if c.s > max_s:
								max_s = c.s
					if non_bin > 0 or max_s > 0.625:
						tex_ok = false
						bad_tex.append("%s(nonbin=%d,sat=%.3f)" % [fn, non_bin, max_s])
			fn = d.get_next()
		d.list_dir_end()
	check.call(albedo_checked >= 15 and tex_ok, "foliage_textures_binary_alpha_and_sat", "checked=%d bad=%s" % [albedo_checked, str(bad_tex)])

	stage.queue_free()

	if failures.is_empty():
		print("[FOLIAGE_LIB_VERIFY_PASS] All %d checks passed!" % int(stats["passed"]))
		tree.quit(0)
	else:
		print("[FOLIAGE_LIB_VERIFY_FAIL] %d failed: %s" % [failures.size(), str(failures)])
		tree.quit(1)


static func capture_showcase(main_node: Node3D, out_path: String, view_name: String) -> void:
	var tree := main_node.get_tree()
	var is_slope := (view_name == "slope")
	var stage := _build_showcase_stage(main_node, is_slope)

	# Hide ALL UI CanvasLayers (HUD, quest tracker, sect/save overlays) for clean studio catalog renders
	for c in main_node.get_children():
		if c is CanvasLayer:
			(c as CanvasLayer).visible = false
		for sc in c.get_children():
			if sc is CanvasLayer:
				(sc as CanvasLayer).visible = false
	var atmo: AtmosphereSystem = main_node.get("atmosphere_system") as AtmosphereSystem
	if atmo != null:
		atmo.set_season(AtmosphereSystem.Season.SUMMER, true)
		atmo.set_weather(AtmosphereSystem.Weather.CLEAR, true)
		atmo.set_dusk(false, true)

	var sun: DirectionalLight3D = main_node.get("sun_light") as DirectionalLight3D
	if sun != null:
		sun.rotation_degrees = Vector3(-42.0, 28.0, 0.0)
		sun.light_energy = 1.65
		sun.light_color = Color(1.0, 0.97, 0.90)

	var world_env: WorldEnvironment = main_node.get("world_env") as WorldEnvironment
	if world_env != null and world_env.environment != null:
		world_env.environment.fog_enabled = false
		world_env.environment.background_mode = Environment.BG_COLOR
		world_env.environment.background_color = Color(0.78, 0.84, 0.88)
		world_env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		world_env.environment.ambient_light_color = Color(0.80, 0.84, 0.88)
		world_env.environment.ambient_light_energy = 0.65

	var cam: Camera3D = main_node.get("camera") as Camera3D
	if cam != null:
		var attrs := cam.attributes as CameraAttributesPractical
		if attrs != null:
			attrs.dof_blur_far_enabled = false
			attrs.dof_blur_near_enabled = false
		var y0 := stage.position.y
		match view_name:
			"trees":
				# Hide front groundcover row so trees view cleanly highlights all 10 tree silhouettes & roots
				for c in stage.get_children():
					if c is Node3D and (c as Node3D).position.z > 2.0:
						(c as Node3D).visible = false
				cam.fov = 33.0
				cam.global_position = Vector3(0.0, y0 + 6.4, 44.5)
				cam.look_at(Vector3(0.2, y0 + 3.0, -4.2), Vector3.UP)
			"groundcover":
				cam.fov = 29.0
				cam.global_position = Vector3(-0.4, y0 + 3.8, 28.5)
				cam.look_at(Vector3(-0.4, y0 + 0.52, 4.6), Vector3.UP)
			"slope":
				cam.fov = 31.0
				cam.global_position = Vector3(0.4, y0 + 5.2, 24.5)
				cam.look_at(Vector3(0.4, y0 + 1.8, -0.4), Vector3.UP)
			_:  # overview
				cam.fov = 32.0
				cam.global_position = Vector3(0.0, y0 + 15.5, 48.0)
				cam.look_at(Vector3(0.2, y0 + 2.5, -0.4), Vector3.UP)

	for _i in range(18):
		await tree.process_frame
	await RenderingServer.frame_post_draw

	var img := main_node.get_viewport().get_texture().get_image()
	var err := img.save_png(out_path)
	if err != OK:
		push_error("FoliageLibVerify: failed to save screenshot to " + out_path)
		tree.quit(1)
		return
	print("[FOLIAGE_CAPTURE_OK] view=%s saved=%s (%dx%d)" % [view_name, out_path, img.get_width(), img.get_height()])
	tree.quit(0)
