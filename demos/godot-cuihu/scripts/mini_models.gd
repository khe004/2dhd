class_name MiniModels
extends RefCounted

## 大地图上缩小的房子和树（看板 #67）。模型缩到三成，贴图颗粒也跟着缩小，会比人细一大截；
## 这里把贴图按同样的倍数收小一份，缩完一个像素还是 0.0175 米左右，和人、地面一样粗。
## 用法：
##   var mini := MiniModels.new()
##   mini.put("ly_house_a", Vector3(1, 0, 2), 90.0, 0.23)      # GLB 名、位置、朝向（度）、缩放
##   mini.commit(parent, "City")                                # 同一种模型合成一批画
##   mats.append_array(MiniModels.materials())                  # 登记成区域材质，换季、落雪才跟得上

static var _mats: Dictionary = {} # "原材质 id/倍数" -> Material
static var _tex: Dictionary = {}
static var _parts: Dictionary = {} # "模型/倍数" -> [[Mesh, Transform3D, 会投影], …]

static var pixel_sizes: Dictionary = {} # "模型/部件/倍数/材质" -> 一个贴图像素多少米（按放的平均大小），门禁看这里

var batches: Dictionary = {} # "模型/倍数" -> Array[Transform3D]


static func shrink_of(scl: float) -> int:
	return 4 if scl < 0.36 else 2 if scl < 0.72 else 1


func put(glb: String, at: Vector3, yaw_deg: float, scl: float, part: String = "") -> void:
	put_xf(glb, Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)).scaled(Vector3.ONE * scl), at), scl, part)


func put_xf(glb: String, xf: Transform3D, scl: float, part: String = "") -> void:
	var key := "%s/%s/%d" % [glb, part, shrink_of(scl)]
	if not batches.has(key):
		batches[key] = [] as Array[Transform3D]
	(batches[key] as Array).append(xf)


## cell > 0 时按这么多米见方分堆，看不见的整堆不画
func commit(parent: Node3D, node_name: String, shadows: bool = true, cell: float = 0.0) -> Node3D:
	var root := Node3D.new()
	root.name = node_name
	parent.add_child(root)
	for key: String in batches:
		var piles: Dictionary = {}
		for xf: Transform3D in batches[key]:
			var c := Vector2i(floori(xf.origin.x / cell), floori(xf.origin.z / cell)) if cell > 0.0 else Vector2i.ZERO
			if not piles.has(c):
				piles[c] = [] as Array[Transform3D]
			(piles[c] as Array).append(xf)
		for c: Vector2i in piles:
			for p: Array in _parts_of(key):
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = p[0]
				var xfs: Array = piles[c]
				mm.instance_count = xfs.size()
				for i in range(xfs.size()):
					mm.set_instance_transform(i, (xfs[i] as Transform3D) * (p[1] as Transform3D))
				var mmi := MultiMeshInstance3D.new()
				mmi.name = "Mini_%s_%d_%d" % [key.replace("/", "_"), c.x, c.y]
				mmi.multimesh = mm
				mmi.layers = WaterSystem.LAYER_ABOVE_WATER
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				root.add_child(mmi)
		var sizes: Array = batches[key]
		var avg := 0.0
		for xf: Transform3D in sizes:
			avg += xf.basis.get_scale().x / sizes.size()
		for p: Array in _parts_of(key):
			_measure(key, p[0], (p[1] as Transform3D).basis.get_scale().x * avg)
	return root


static func _measure(key: String, mesh: Mesh, scl: float) -> void:
	for s in range(mesh.get_surface_count()):
		var mat := mesh.surface_get_material(s)
		var name_key := "%s/%s" % [key, mat.resource_name]
		if pixel_sizes.has(name_key):
			continue
		var acc: Dictionary = {}
		PixelDensityAudit._accumulate(mesh, s, mat, Transform3D(Basis().scaled(Vector3.ONE * scl)), acc)
		for e: Dictionary in acc.values():
			if not e["triplanar"] and not (e["samples"] as Array).is_empty():
				pixel_sizes[name_key] = PixelDensityAudit._weighted_median(e["samples"])


static func materials() -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = []
	for m: Material in _mats.values():
		if m is ShaderMaterial:
			out.append(m)
	return out


static func is_plant(m: ShaderMaterial) -> bool:
	return m.shader.resource_path.ends_with("nature_wind_season.gdshader")


static func _parts_of(key: String) -> Array:
	if _parts.has(key):
		return _parts[key]
	var glb := key.get_slice("/", 0)
	var part := key.get_slice("/", 1)
	var shrink := int(key.get_slice("/", 2))
	var holder := Node3D.new()
	var src: Node3D
	if part == "":
		src = GlbLoader.instantiate_glb(glb + ".glb", holder, Vector3.ZERO)["node"]
	else:
		src = GlbLoader.instantiate_kit_part(glb + ".glb", part, holder, Vector3.ZERO)
	var out: Array = []
	var list := src.find_children("*", "MeshInstance3D", true, false)
	if src is MeshInstance3D:
		list.append(src)
	for mi: MeshInstance3D in list:
		var local := mi.transform
		var up := mi.get_parent()
		while mi != src and up != holder and up is Node3D:
			local = (up as Node3D).transform * local
			up = up.get_parent()
		var mesh := mi.mesh.duplicate() as Mesh
		for s in range(mesh.get_surface_count()):
			mesh.surface_set_material(s, _material(mi.get_active_material(s), shrink))
		out.append([mesh, local])
	holder.free()
	_parts[key] = out
	return out


static func _material(src: Material, shrink: int) -> Material:
	var key := "%d/%d" % [src.get_instance_id(), shrink]
	if _mats.has(key):
		return _mats[key]
	var m := src.duplicate() as Material
	m.resource_name = "mini_" + src.resource_name
	if m is ShaderMaterial:
		var sm := m as ShaderMaterial
		sm.set_shader_parameter("shelter_min", Vector3(999.0, 999.0, 999.0))
		sm.set_shader_parameter("shelter_max", Vector3(999.0, 999.0, 999.0))
		var tri: Variant = sm.get_shader_parameter("use_triplanar")
		if tri == null or float(tri) < 0.5: # 三平面的本来就按世界坐标铺，不用收
			for p: String in ["albedo_tex", "normal_tex", "roughness_tex", "metallic_tex"]:
				var t: Variant = sm.get_shader_parameter(p)
				if t is Texture2D:
					sm.set_shader_parameter(p, _shrunk(t, shrink))
		if is_plant(sm) and shrink > 1: # 叶子收小以后边上半透明的多了，门槛放低一点才不秃
			sm.set_shader_parameter("alpha_scissor_threshold", 0.30)
	elif m is StandardMaterial3D:
		var st := m as StandardMaterial3D
		if not st.uv1_triplanar:
			st.albedo_texture = _shrunk(st.albedo_texture, shrink)
			st.emission_texture = _shrunk(st.emission_texture, shrink)
			st.normal_texture = _shrunk(st.normal_texture, shrink)
	_mats[key] = m
	return m


static func _shrunk(t: Texture2D, shrink: int) -> Texture2D:
	if t == null or shrink <= 1 or mini(t.get_width(), t.get_height()) < shrink * 4:
		return t
	var key := "%d/%d" % [t.get_instance_id(), shrink]
	if not _tex.has(key):
		var img := t.get_image().duplicate() as Image # 无头模式给的是原图本身，不能就地改
		if img.is_compressed():
			img.decompress()
		img.clear_mipmaps()
		if img.detect_alpha() != Image.ALPHA_NONE:
			img.fix_alpha_edges() # 透明处带上边缘的颜色，收小时不会混进黑边
		var k := shrink
		while k > 1:
			img.shrink_x2()
			k /= 2
		_tex[key] = ImageTexture.create_from_image(img)
	return _tex[key]
