class_name GlbLoader
extends RefCounted

static var _scene_cache: Dictionary = {}
static var _mat_cache: Dictionary = {}


static func clear_caches() -> void:
	_scene_cache.clear()
	_mat_cache.clear()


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
					var mat := _get_or_clone_configured_mat(std_src)
					mi.set_surface_override_material(s, mat)

					var mname := mat.resource_name.to_lower()
					if _is_foliage_material(mname, mat):
						has_alpha_foliage = true
					if mname.contains("lattice_emissive") and not seen_lattice.has(mat):
						seen_lattice[mat] = true
						res["lattice_mats"].append(mat)
					elif mname.contains("lantern_emissive") and not seen_lantern.has(mat):
						seen_lantern[mat] = true
						res["lantern_mats"].append(mat)
					elif mname.contains("plaque_cuihu") and not seen_plaque.has(mat):
						seen_plaque[mat] = true
						res["plaque_mats"].append(mat)

			if has_alpha_foliage:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
			else:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

	for child in node.get_children():
		_walk_node(child, res, seen_lattice, seen_lantern, seen_plaque)


static func _get_or_clone_configured_mat(src: StandardMaterial3D) -> StandardMaterial3D:
	var key := src.get_instance_id()
	if _mat_cache.has(key):
		return _mat_cache[key]

	var mat := src.duplicate() as StandardMaterial3D
	mat.resource_name = src.resource_name
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST

	var mname := mat.resource_name.to_lower()
	if _is_foliage_material(mname, mat):
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mat.alpha_scissor_threshold = 0.45
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY

	if mname.contains("lattice_emissive") or mname.contains("lantern_emissive") or mname.contains("plaque_cuihu"):
		mat.emission_enabled = true

	_mat_cache[key] = mat
	return mat


static func _is_foliage_material(mname: String, mat: StandardMaterial3D) -> bool:
	if mname.contains("leaves") or mname.contains("foliage"):
		return true
	return (
		mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		or mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA
	)
