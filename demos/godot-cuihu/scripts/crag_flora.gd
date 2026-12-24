class_name CragFlora
extends RefCounted

## 山地草木（任务 #72）：顺着崖壁网格自动长草，岩顶长草丛和小花，崖缘挂垂草，石缝里冒草簇。
## 用法：
##   var cliff := kit.cliff("WK_Cliff_B", Vector3(-9.5, 1.8, -13.5), 10.0)
##   CragFlora.grow(cliff, 11)                              # 草挂在崖壁节点下面，跟着一起移动
##   CragFlora.meadow(parent, rect, 1.8, 6.0, 5, skip)      # 平地成簇的草和花，skip(Vector2) -> bool 为真的地方不长
##   CragFlora.mountain_ground(GroundBlend.make_material(paths, 3.0, 0.7))  # 换成山地草皮和土路
## 一处崖壁或一片草地就是一次绘制。镜头固定朝 -Z，背对镜头的崖面不长草。材质要登记给 AtmosphereSystem（world_materials）。

const CELL_M := 64.0 * 0.0175 # 图集一格 64 px
const ROOTS_META := "flora_roots"
const UP_GRASS := [0, 1, 2, 3]
const UP_FLOWERS := [4, 5, 6, 7] # 黄花高草、白花、红花、蕨
const HANG := [0, 1, 2, 3]
const CRACK := [4, 5, 6, 7]

static var _mat: ShaderMaterial = null
static var _quad: QuadMesh = null


static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/crag_plants.gdshader") as Shader
		_mat.resource_name = "crag_plants"
		_mat.set_shader_parameter("albedo_tex", TextureLoader.load_tex("wd2_crag_plants.png"))
	return _mat


static func world_materials() -> Array[ShaderMaterial]:
	return [material()]


static func mountain_ground(m: ShaderMaterial) -> ShaderMaterial:
	m.set_shader_parameter("albedo_tex", TextureLoader.load_tex("wd2_turf_albedo.png"))
	m.set_shader_parameter("normal_tex", TextureLoader.load_tex("wd2_turf_normal.png"))
	m.set_shader_parameter("dirt_tex", TextureLoader.load_tex("wd2_trail_albedo.png"))
	m.set_shader_parameter("dirt_normal_tex", TextureLoader.load_tex("wd2_trail_normal.png"))
	m.set_shader_parameter("uv1_scale", TextureLoader.pixel_uv_scale_for("wd2_turf"))
	m.set_shader_parameter("dirt_uv_scale", TextureLoader.pixel_uv_scale_for("wd2_trail").x)
	m.set_shader_parameter("grass_tint", Vector3.ONE)
	return m


## 顺着一块崖壁或大石头长草。density 是整体疏密，1 为标准
static func grow(rock: Node3D, rng_seed: int, density: float = 1.0) -> MultiMeshInstance3D:
	var mi := rock as MeshInstance3D
	if mi == null or mi.mesh == null:
		push_error("CragFlora: 要给崖壁的 MeshInstance3D")
		return null
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var basis := mi.global_transform.basis if mi.is_inside_tree() else mi.transform.basis
	var solid := mi.mesh.generate_triangle_mesh()
	var items: Array[Dictionary] = []
	var edges := {} # 边 -> [{法线, 面心}]
	for s in range(mi.mesh.get_surface_count()):
		var arr := mi.mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		for t in range(0, idx.size(), 3):
			var a := v[idx[t]]
			var b := v[idx[t + 1]]
			var c := v[idx[t + 2]]
			var cr := (basis * (c - a)).cross(basis * (b - a)) # Godot 正面是顺时针
			var area := cr.length() * 0.5
			if area < 1e-5:
				continue
			var n := cr.normalized()
			var mid := (a + b + c) / 3.0
			for e: Array in [[a, b], [b, c], [c, a]]:
				var ka := (e[0] as Vector3).snapped(Vector3.ONE * 0.002)
				var kb := (e[1] as Vector3).snapped(Vector3.ONE * 0.002)
				var key := [ka, kb] if ka < kb else [kb, ka]
				if not edges.has(key):
					edges[key] = []
				(edges[key] as Array).append({"n": n, "mid": mid})
			var per_m2 := 0.0
			var kind := ""
			if n.y > 0.75:
				per_m2 = 9.0
				kind = "top"
			elif absf(n.y) < 0.55 and n.z > -0.15:
				per_m2 = 0.9
				kind = "crack"
			var want := area * per_m2 * density
			var count := int(want) + (1 if rng.randf() < want - floorf(want) else 0)
			for _i in range(count):
				var r1 := sqrt(rng.randf())
				var r2 := rng.randf()
				items.append({"p": a * (1.0 - r1) + b * (r1 * (1.0 - r2)) + c * (r1 * r2), "n": n, "kind": kind})
	# 崖缘：一边朝上、一边朝外的棱
	for key: Array in edges:
		var up := {}
		var side := {}
		for f: Dictionary in edges[key]:
			if (f["n"] as Vector3).y > 0.6:
				up = f
			elif absf((f["n"] as Vector3).y) < 0.55:
				side = f
		if up.is_empty() or side.is_empty() or (side["n"] as Vector3).z < -0.15:
			continue
		var a: Vector3 = key[0]
		var b: Vector3 = key[1]
		if (side["mid"] as Vector3).y > minf(a.y, b.y): # 面在棱的上方是墙根，不是崖缘
			continue
		var steps := maxi(1, int(round((basis * (b - a)).length() / 0.42)))
		for i in range(steps):
			if rng.randf() < 0.72 * density:
				items.append({"p": a.lerp(b, (float(i) + rng.randf_range(0.2, 0.8)) / float(steps)), "n": side["n"], "kind": "hang"})
	var xfs: Array[Transform3D] = []
	var cols: Array[Color] = []
	var inv := basis.inverse()
	for it: Dictionary in items:
		var n: Vector3 = it["n"]
		var p: Vector3 = it["p"]
		# 崖壁是一堆互相穿插的岩柱：头顶还有石头，说明这一点埋在里面
		if not solid.intersect_ray(p + inv * (n * 0.05 + Vector3(0.0, 0.01, 0.0)), (inv * Vector3.UP).normalized()).is_empty():
			continue
		var yaw := rng.randf_range(-0.3, 0.3)
		var kind: String = it["kind"]
		var cell := 0
		var off := Vector3.ZERO
		if kind == "top":
			cell = UP_GRASS[rng.randi_range(0, 3)] if rng.randf() < 0.68 else UP_FLOWERS[rng.randi_range(0, 3)]
			off = Vector3(0.0, -0.03, 0.0)
		else:
			yaw = clampf(atan2(n.x, n.z), -0.95, 0.95) + rng.randf_range(-0.15, 0.15)
			cell = (HANG if kind == "hang" else CRACK)[rng.randi_range(0, 3)]
			off = n * 0.05 + Vector3(0.0, 0.05 - CELL_M if kind == "hang" else -CELL_M * 0.5, 0.0)
		xfs.append(Transform3D(inv * Basis(Vector3.UP, yaw), p + inv * off))
		cols.append(Color(float(cell) / 8.0, rng.randf(), 0.0 if kind == "top" else 1.0, float(rng.randi_range(0, 1))))
	return _commit(mi, "CragFlora", xfs, cols)


## 平地上成簇的草和花。per_m2 是每平方米几丛；地面有起伏时传 height(Vector2)，y 就不用了
static func meadow(parent: Node3D, rect: Rect2, y: float, per_m2: float, rng_seed: int, skip: Callable = Callable(), flower_ratio: float = 0.25, height: Callable = Callable()) -> MultiMeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var xfs: Array[Transform3D] = []
	var cols: Array[Color] = []
	var want := int(rect.get_area() * per_m2)
	var guard := 0
	while xfs.size() < want and guard < want * 4:
		guard += 1
		var c := Vector2(rng.randf_range(rect.position.x, rect.end.x), rng.randf_range(rect.position.y, rect.end.y))
		var flowers := rng.randf() < flower_ratio
		var kind: int = UP_FLOWERS[rng.randi_range(0, 3)]
		for _i in range(rng.randi_range(3, 9)): # 一簇里同一种花，草随意
			var p := c + Vector2(rng.randfn(0.0, 0.55), rng.randfn(0.0, 0.3))
			if xfs.size() >= want or not rect.has_point(p) or (skip.is_valid() and skip.call(p)):
				continue
			var cell: int = kind if flowers and rng.randf() < 0.6 else UP_GRASS[rng.randi_range(0, 3)]
			xfs.append(Transform3D(Basis(Vector3.UP, rng.randf_range(-0.3, 0.3)), Vector3(p.x, (float(height.call(p)) if height.is_valid() else y) - 0.03, p.y)))
			cols.append(Color(float(cell) / 8.0, rng.randf(), 0.0, float(rng.randi_range(0, 1))))
	return _commit(parent, "CragMeadow", xfs, cols)


static func _commit(parent: Node3D, node_name: String, xfs: Array[Transform3D], cols: Array[Color]) -> MultiMeshInstance3D:
	if _quad == null:
		_quad = QuadMesh.new()
		_quad.size = Vector2.ONE * CELL_M
		_quad.center_offset = Vector3(0.0, CELL_M * 0.5, 0.0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _quad
	mm.instance_count = xfs.size()
	var roots := PackedVector3Array()
	for i in range(xfs.size()):
		mm.set_instance_transform(i, xfs[i])
		mm.set_instance_color(i, cols[i])
		roots.append(xfs[i].origin)
	var out := MultiMeshInstance3D.new()
	out.name = node_name
	out.multimesh = mm
	out.material_override = material()
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.layers = WaterSystem.LAYER_ABOVE_WATER
	out.set_meta(ROOTS_META, roots) # 无头模式读不回 MultiMesh 的变换，门禁看这里
	parent.add_child(out)
	return out
