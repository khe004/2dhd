class_name GlbLoader
extends RefCounted

## 实例上记着来自哪个 GLB，植物贴地检查按它认植物
const SOURCE_META := "glb"

static var _scene_cache: Dictionary = {}
static var _mat_cache: Dictionary = {}
static var _veg_mats: Array[ShaderMaterial] = []
static var _world_mats: Array[ShaderMaterial] = []
static var _nature_shader: Shader = null
static var _world_shader: Shader = null


static func clear_caches() -> void:
	_scene_cache.clear()
	_mat_cache.clear()
	_veg_mats.clear()
	_world_mats.clear()


static func get_vegetation_materials() -> Array[ShaderMaterial]:
	return _veg_mats


static func get_world_materials() -> Array[ShaderMaterial]:
	return _world_mats


static func _get_nature_shader() -> Shader:
	if _nature_shader == null:
		_nature_shader = load("res://shaders/nature_wind_season.gdshader") as Shader
	return _nature_shader


static func _get_world_shader() -> Shader:
	if _world_shader == null:
		_world_shader = load("res://shaders/world_season_pbr.gdshader") as Shader
	return _world_shader


static func load_scene(glb_name: String) -> PackedScene:
	if _scene_cache.has(glb_name):
		return _scene_cache[glb_name]
	var path := "res://assets/models/" + glb_name
	var scene := ResourceLoader.load(path) as PackedScene
	if scene == null:
		push_error("GlbLoader: failed to load " + path)
		return null
	_scene_cache[glb_name] = scene
	return scene


static func instantiate_glb(
	glb_name: String,
	parent: Node3D,
	pos: Vector3,
	rot_deg: Vector3 = Vector3.ZERO,
	scl: Vector3 = Vector3.ONE,
	node_name: String = ""
) -> Dictionary:
	var out := {
		"node": null,
		"lattice_mats": [] as Array[StandardMaterial3D],
		"lantern_mats": [] as Array[StandardMaterial3D],
		"plaque_mats": [] as Array[StandardMaterial3D],
	}
	var scene := load_scene(glb_name)
	if scene == null:
		return out
	var inst := scene.instantiate() as Node3D
	if inst == null:
		push_error("GlbLoader: instantiated root is not Node3D for " + glb_name)
		return out
	if node_name != "":
		inst.name = node_name
	inst.position = pos
	inst.set_meta(SOURCE_META, glb_name)
	inst.rotation_degrees = rot_deg
	inst.scale = scl
	parent.add_child(inst)

	var mat_info := configure_materials(inst)
	out["node"] = inst
	out["lattice_mats"] = mat_info["lattice_mats"]
	out["lantern_mats"] = mat_info["lantern_mats"]
	out["plaque_mats"] = mat_info["plaque_mats"]
	return out


static func instantiate_kit_part(
	glb_name: String,
	part_name: String,
	parent: Node3D,
	pos: Vector3,
	rot_deg: Vector3 = Vector3.ZERO,
	scl: Vector3 = Vector3.ONE,
	node_name: String = ""
) -> Node3D:
	var scene := load_scene(glb_name)
	if scene == null:
		return null
	var kit := scene.instantiate() as Node3D
	if kit == null:
		return null
	var found := kit.find_child(part_name, true, false) as Node3D
	if found == null:
		push_error("GlbLoader: part '%s' not found in %s" % [part_name, glb_name])
		kit.free()
		return null

	var part := found.duplicate() as Node3D
	kit.free()
	if part == null:
		return null

	if node_name != "":
		part.name = node_name
	else:
		part.name = part_name
	part.position = pos
	part.set_meta(SOURCE_META, glb_name)
	part.rotation_degrees = rot_deg
	part.scale = scl
	parent.add_child(part)
	configure_materials(part)
	return part


static func configure_materials(root: Node) -> Dictionary:
	var res := {
		"lattice_mats": [] as Array[StandardMaterial3D],
		"lantern_mats": [] as Array[StandardMaterial3D],
		"plaque_mats": [] as Array[StandardMaterial3D],
	}
	var seen_lattice := {}
	var seen_lantern := {}
	var seen_plaque := {}
	_walk_node(root, res, seen_lattice, seen_lantern, seen_plaque)
	return res


static func _walk_node(
	node: Node,
	res: Dictionary,
	seen_lattice: Dictionary,
	seen_lantern: Dictionary,
	seen_plaque: Dictionary
) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			var sc := mi.mesh.get_surface_count()
			var has_alpha_foliage := false
			for s in range(sc):
				var src_mat := mi.get_active_material(s)
				if src_mat is StandardMaterial3D:
					var std_src := src_mat as StandardMaterial3D
					var mname := std_src.resource_name.to_lower()
					if _is_foliage_material(mname, std_src):
						has_alpha_foliage = true

					var mat := _get_or_upgrade_mat(std_src)
					mi.set_surface_override_material(s, mat)

					if mat is StandardMaterial3D:
						var smat := mat as StandardMaterial3D
						if mname.contains("lattice_emissive") and not seen_lattice.has(smat):
							seen_lattice[smat] = true
							res["lattice_mats"].append(smat)
						elif mname.contains("lantern_emissive") and not seen_lantern.has(smat):
							seen_lantern[smat] = true
							res["lantern_mats"].append(smat)
						elif mname.contains("plaque_cuihu") and not seen_plaque.has(smat):
							seen_plaque[smat] = true
							res["plaque_mats"].append(smat)

			if has_alpha_foliage:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
			else:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

	for child in node.get_children():
		_walk_node(child, res, seen_lattice, seen_lantern, seen_plaque)


static func _channel_to_mask(ch: int) -> Vector4:
	match ch:
		BaseMaterial3D.TEXTURE_CHANNEL_RED: return Vector4(1.0, 0.0, 0.0, 0.0)
		BaseMaterial3D.TEXTURE_CHANNEL_GREEN: return Vector4(0.0, 1.0, 0.0, 0.0)
		BaseMaterial3D.TEXTURE_CHANNEL_BLUE: return Vector4(0.0, 0.0, 1.0, 0.0)
		BaseMaterial3D.TEXTURE_CHANNEL_ALPHA: return Vector4(0.0, 0.0, 0.0, 1.0)
	return Vector4(0.0, 1.0, 0.0, 0.0)


static func _classify_vegetation_type(mname: String) -> int:
	if mname.contains("bamboo_stalk"):
		return 0
	if mname.contains("bamboo_leaves"):
		return 1
	if mname.contains("willow_bark"):
		return 2
	if mname.contains("willow_leaves"):
		return 3
	if mname.contains("fol_pine_needles") or mname.contains("fol_fir_needles"):
		return 5
	if mname.contains("fol_maple_leaves"):
		return 6
	if (
		mname.contains("fol_wildflower_")
		or mname.contains("fol_tallgrass_")
		or mname.contains("fol_fern_")
	):
		return 7
	if mname.contains("fol_pine_bark") or mname.contains("fol_fir_bark") or mname.contains("fol_maple_bark") or mname.contains("fol_shrub_bark"):
		return 8
	if mname.contains("shrub_leaves") or mname.contains("shrub_berry_leaves") or mname.contains("pine_leaves"):
		return 4
	return -1


static func _classify_world_role(mname: String) -> int:
	if mname.contains("cliff_moss") or mname.contains("grass"):
		return 1
	if mname.contains("roof_tile"):
		return 2
	if mname.contains("stone") or mname.contains("cobble"):
		return 3
	if mname.contains("wood") or mname.contains("dock") or mname.contains("boat") \
		or mname.contains("crate") or mname.contains("barrel") or mname.contains("fence") \
		or mname.contains("rope"):
		return 4
	if mname.contains("plaster"):
		return 5
	if mname.contains("iron") or mname.contains("metal"):
		return 6
	if mname.contains("cliff_rock") or mname.contains("shore_rock") or mname.contains("rock"):
		return 7
	return 0


static func _is_emissive_special(mname: String) -> bool:
	return (
		mname.contains("lattice_emissive")
		or mname.contains("lantern_emissive")
		or mname.contains("ember_emissive")
		or mname.contains("plaque_cuihu")
		or mname.contains("plaque_yuxu")
		or mname.contains("plaque_gate")
	)


static func _get_or_upgrade_mat(src: StandardMaterial3D) -> Material:
	var key := src.get_instance_id()
	if _mat_cache.has(key):
		return _mat_cache[key]

	var mname := src.resource_name.to_lower()

	# 1. Keep emissive glowing architecture/lantern/plaque materials as Nearest StandardMaterial3D
	if _is_emissive_special(mname):
		var mat := src.duplicate() as StandardMaterial3D
		mat.resource_name = src.resource_name
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		mat.emission_enabled = true
		_mat_cache[key] = mat
		return mat

	# 1b. Keep double-sided hanging Taoist banners readable from both sides with Nearest filter
	if mname.contains("wd_banner"):
		var bmat := src.duplicate() as StandardMaterial3D
		bmat.resource_name = src.resource_name
		bmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat_cache[key] = bmat
		return bmat

	# 2. Upgrade all GLB vegetation materials to nature_wind_season.gdshader (wind + 4 seasons + snow + wet)
	var veg_type := _classify_vegetation_type(mname)
	if veg_type >= 0:
		var sm := _build_nature_material(src, veg_type)
		_mat_cache[key] = sm
		if not _veg_mats.has(sm):
			_veg_mats.append(sm)
		return sm

	# 3. Upgrade all non-emissive architecture/bridge/cliff/rock/prop materials to world_season_pbr.gdshader
	var role := _classify_world_role(mname)
	var wm := upgrade_standard_to_world_season(src, role)
	_mat_cache[key] = wm
	return wm


static func _build_nature_material(src: StandardMaterial3D, veg_type: int) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.resource_name = src.resource_name
	sm.shader = _get_nature_shader()
	sm.set_shader_parameter("veg_type", veg_type)
	sm.set_shader_parameter("albedo_color", src.albedo_color)

	if src.albedo_texture != null:
		sm.set_shader_parameter("albedo_tex", src.albedo_texture)
		sm.set_shader_parameter("has_albedo_tex", 1.0)
	else:
		sm.set_shader_parameter("has_albedo_tex", 0.0)

	if src.normal_enabled and src.normal_texture != null:
		sm.set_shader_parameter("normal_tex", src.normal_texture)
		sm.set_shader_parameter("has_normal_tex", 1.0)
		sm.set_shader_parameter("normal_scale", src.normal_scale)
	else:
		sm.set_shader_parameter("has_normal_tex", 0.0)

	if src.roughness_texture != null:
		sm.set_shader_parameter("roughness_tex", src.roughness_texture)
		sm.set_shader_parameter("has_roughness_tex", 1.0)
		sm.set_shader_parameter("roughness_channel_mask", _channel_to_mask(src.roughness_texture_channel))
	else:
		sm.set_shader_parameter("has_roughness_tex", 0.0)

	sm.set_shader_parameter("roughness_val", src.roughness)
	sm.set_shader_parameter("metallic_val", src.metallic)

	var is_leaf := (veg_type == 1 or veg_type == 3 or veg_type == 4 or veg_type == 5 or veg_type == 6 or veg_type == 7)
	sm.set_shader_parameter("use_alpha_scissor", 1.0 if is_leaf else 0.0)
	sm.set_shader_parameter("alpha_scissor_threshold", 0.45)
	return sm


static func upgrade_standard_to_world_season(src: StandardMaterial3D, role: int) -> ShaderMaterial:
	var wm := ShaderMaterial.new()
	wm.resource_name = src.resource_name
	wm.shader = _get_world_shader()
	wm.set_shader_parameter("surface_role", role)
	wm.set_shader_parameter("albedo_color", src.albedo_color)

	if src.albedo_texture != null:
		wm.set_shader_parameter("albedo_tex", src.albedo_texture)
		wm.set_shader_parameter("has_albedo_tex", 1.0)
	else:
		wm.set_shader_parameter("has_albedo_tex", 0.0)

	if src.normal_enabled and src.normal_texture != null:
		wm.set_shader_parameter("normal_tex", src.normal_texture)
		wm.set_shader_parameter("has_normal_tex", 1.0)
		wm.set_shader_parameter("normal_scale", src.normal_scale)
	else:
		wm.set_shader_parameter("has_normal_tex", 0.0)

	if src.roughness_texture != null:
		wm.set_shader_parameter("roughness_tex", src.roughness_texture)
		wm.set_shader_parameter("has_roughness_tex", 1.0)
		wm.set_shader_parameter("roughness_channel_mask", _channel_to_mask(src.roughness_texture_channel))
	else:
		wm.set_shader_parameter("has_roughness_tex", 0.0)
	wm.set_shader_parameter("roughness_val", src.roughness)

	if src.metallic_texture != null:
		wm.set_shader_parameter("metallic_tex", src.metallic_texture)
		wm.set_shader_parameter("has_metallic_tex", 1.0)
		wm.set_shader_parameter("metallic_channel_mask", _channel_to_mask(src.metallic_texture_channel))
	else:
		wm.set_shader_parameter("has_metallic_tex", 0.0)
	wm.set_shader_parameter("metallic_val", src.metallic)

	wm.set_shader_parameter("use_triplanar", 1.0 if src.uv1_triplanar else 0.0)
	wm.set_shader_parameter("uv1_scale", src.uv1_scale)

	if not _world_mats.has(wm):
		_world_mats.append(wm)
	return wm


static func _is_foliage_material(mname: String, mat: StandardMaterial3D) -> bool:
	if (
		mname.contains("leaves")
		or mname.contains("foliage")
		or mname.contains("needles")
		or mname.contains("wildflower")
		or mname.contains("tallgrass")
		or mname.contains("fern")
	):
		return true
	return (
		mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		or mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA
	)
