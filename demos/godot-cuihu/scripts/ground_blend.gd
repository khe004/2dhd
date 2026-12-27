class_name GroundBlend
extends RefCounted

## 草、土、石混合地面（任务 #40）。草地打底，土路用折线描述，边缘和土斑由 shaders/ground_blend.gdshader 生成。
## 用法：
##   var paths := [[Vector3(-9, 4, 0.9), Vector3(0, 1, 1.1), Vector3(9, -2, 0.8)]]  # 每点 = 世界 X、世界 Z、半宽（米）
##   var mat := GroundBlend.make_material(paths)          # 贴在平地的盒子或网格上，平铺按世界坐标走
##   GroundBlend.scatter_tufts(parent, rect, y, paths, 400, tuft_mat, skip)
##   GroundBlend.add_rock(mat, spots, 0.3)                # 可选：陡面变石头，spots（世界 X、世界 Z、半径）处露出石地
##   GroundBlend.make_ledge(outline, y0, y1, seed)        # 平顶岩台网格，顶上长草、侧面是石头
## 两种材质都收 season_weights / snow_amount / wetness，放进区域或棋盘的 world_materials 就跟着换季。

const MAX_POINTS := 48
const MAX_ROCK_SPOTS := 24
const OLIVE := Color(1.14, 0.90, 0.66) # 草皮原图偏翠，压成低饱和的橄榄绿
const ROOTS_META := "tuft_roots"
const TUFT_PX := Vector2(32.0, 16.0)


static func make_material(paths: Array, seed_v: float = 1.0, patch_amount: float = 0.5, edge_rough: float = 0.85) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/ground_blend.gdshader") as Shader
	m.resource_name = "ground_blend"
	m.set_shader_parameter("albedo_tex", TextureLoader.load_tex("grass_albedo.png"))
	m.set_shader_parameter("normal_tex", TextureLoader.load_tex("grass_normal.png"))
	m.set_shader_parameter("dirt_tex", TextureLoader.load_tex("dirt_albedo.png"))
	m.set_shader_parameter("dirt_normal_tex", TextureLoader.load_tex("dirt_normal.png"))
	m.set_shader_parameter("use_triplanar", 1.0)
	m.set_shader_parameter("uv1_scale", TextureLoader.pixel_uv_scale_for("grass"))
	m.set_shader_parameter("dirt_uv_scale", TextureLoader.pixel_uv_scale_for("dirt").x)
	var pts := PackedVector4Array()
	for path: Array in paths:
		for i in range(path.size()):
			var p: Vector3 = path[i]
			pts.append(Vector4(p.x, p.y, p.z, 1.0 if i > 0 else 0.0))
	if pts.size() > MAX_POINTS:
		push_error("GroundBlend: 土路折线点太多（%d > %d）" % [pts.size(), MAX_POINTS])
	var count := mini(pts.size(), MAX_POINTS)
	pts.resize(MAX_POINTS)
	m.set_shader_parameter("path_points", pts)
	m.set_shader_parameter("path_count", count)
	m.set_shader_parameter("grass_tint", Vector3(OLIVE.r, OLIVE.g, OLIVE.b))
	m.set_shader_parameter("seed", seed_v)
	m.set_shader_parameter("patch_amount", patch_amount)
	m.set_shader_parameter("edge_rough", edge_rough)
	return m


static func add_rock(m: ShaderMaterial, spots: Array, amount: float = 0.0) -> void:
	m.set_shader_parameter("rock_tex", TextureLoader.load_tex("rock_albedo.png"))
	m.set_shader_parameter("rock_normal_tex", TextureLoader.load_tex("rock_normal.png"))
	m.set_shader_parameter("rock_uv_scale", TextureLoader.pixel_uv_scale_for("rock").x)
	m.set_shader_parameter("rock_sides", 1.0)
	m.set_shader_parameter("rock_amount", amount)
	if spots.size() > MAX_ROCK_SPOTS:
		push_error("GroundBlend: 露石点太多（%d > %d）" % [spots.size(), MAX_ROCK_SPOTS])
	var arr := PackedVector4Array()
	for s: Vector3 in spots.slice(0, MAX_ROCK_SPOTS):
		arr.append(Vector4(s.x, s.y, s.z, 0.0))
	var count := arr.size()
	arr.resize(MAX_ROCK_SPOTS)
	m.set_shader_parameter("rock_spots", arr)
	m.set_shader_parameter("rock_spot_count", count)


## 平顶岩台：outline 是俯视轮廓（世界 XZ，凸凹都行），侧面按 0.5 m 左右一折，上窄下宽、分层错开。
## 顶面严格平在 y1，种在上面的东西直接用 y1
static func make_ledge(outline: PackedVector2Array, y0: float, y1: float, rng_seed: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var poly := outline
	if not Geometry2D.is_polygon_clockwise(poly):
		poly = poly.duplicate()
		poly.reverse()
	var rim := PackedVector2Array()
	var out_dir := PackedVector2Array()
	for i in range(poly.size()):
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		var steps := maxi(1, int(round(a.distance_to(b) / 0.55)))
		var side := (b - a).normalized()
		var nrm := Vector2(-side.y, side.x)
		if Geometry2D.is_point_in_polygon((a + b) * 0.5 + nrm * 0.01, poly):
			nrm = -nrm
		for k in range(steps):
			var t := (float(k) + (rng.randf_range(-0.28, 0.28) if k > 0 else 0.0)) / float(steps)
			rim.append(a.lerp(b, t) + nrm * rng.randf_range(-0.16, 0.14))
			out_dir.append(nrm)
	# 从上往下几圈：上沿、岩层错台、底脚
	var rows := maxi(2, int(ceil((y1 - y0) / 0.42)))
	var rings: Array[PackedVector3Array] = []
	for r in range(rows + 1):
		var f := float(r) / float(rows)
		var ring := PackedVector3Array()
		var shelf := rng.randf_range(0.0, 0.07)
		for i in range(rim.size()):
			var push := 0.0 if r == 0 else f * 0.20 + shelf + rng.randf_range(-0.07, 0.09)
			var y := lerpf(y1, y0, f)
			if r > 0 and r < rows:
				y += rng.randf_range(-0.09, 0.09)
			var p := rim[i] + out_dir[i] * push
			ring.append(Vector3(p.x, y, p.y))
		rings.append(ring)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in range(rows):
		for i in range(rim.size()):
			var j := (i + 1) % rim.size()
			var o3 := Vector3(out_dir[i].x, 0.0, out_dir[i].y)
			add_face(st, rings[r][i], rings[r][j], rings[r + 1][j], y1, o3)
			add_face(st, rings[r][i], rings[r + 1][j], rings[r + 1][i], y1, o3)
	var tris := Geometry2D.triangulate_polygon(rim)
	for i in range(0, tris.size(), 3):
		add_face(st, rings[0][tris[i]], rings[0][tris[i + 1]], rings[0][tris[i + 2]], y1, Vector3.UP)
	return st.commit()


## 平面着色的一个三角：按 facing 摆正绕序，UV2.y 记离上沿多深（草往下垂多长用）
static func add_face(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, rim_y: float, facing: Vector3) -> void:
	var n := (c - a).cross(b - a)
	if n.length_squared() < 1e-10:
		return
	n = n.normalized()
	if n.dot(facing) < 0.0:
		var t := b
		b = c
		c = t
		n = -n
	var tan := Vector3.RIGHT if absf(n.x) < 0.7 else Vector3.BACK
	tan = (tan - n * n.dot(tan)).normalized()
	for v: Vector3 in [a, b, c]:
		st.set_normal(n)
		st.set_tangent(Plane(tan, 1.0))
		st.set_uv(Vector2(v.x, v.z))
		st.set_uv2(Vector2(0.0, maxf(rim_y - v.y, 0.0)))
		st.add_vertex(v)


static func make_tuft_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/ground_tuft.gdshader") as Shader
	m.resource_name = "ground_tuft"
	m.set_shader_parameter("albedo_tex", TextureLoader.load_tex("grass_tuft.png"))
	return m


## 到最近土路边的距离（米），路里为负；不含着色器里的噪声
static func path_distance(p: Vector2, paths: Array) -> float:
	var best := INF
	for path: Array in paths:
		for i in range(1, path.size()):
			var a: Vector3 = path[i - 1]
			var b: Vector3 = path[i]
			var a2 := Vector2(a.x, a.y)
			var ab := Vector2(b.x, b.y) - a2
			var t := clampf((p - a2).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
			best = minf(best, p.distance_to(a2 + ab * t) - lerpf(a.z, b.z, t))
	return best


## 在 rect（世界 XZ）里撒矮草丛：成簇，避开土路，像素密度和精灵一致。flower_ratio 是带小野花的比例。
## flower_skip 里不出现野花（棋盘内保持素净）。height 给高低不平的地用：传世界 XZ，返回地面高度，返回 NAN 表示这里不长
static func scatter_tufts(parent: Node3D, rect: Rect2, y: float, paths: Array, count: int, mat: ShaderMaterial, rng_seed: int, flower_ratio: float = 0.0, flower_skip: Rect2 = Rect2(), height: Callable = Callable()) -> MultiMeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var spots: Array[Vector2] = []
	var ys := PackedFloat32Array()
	var guard := 0
	while spots.size() < count and guard < count * 8:
		guard += 1
		var c := Vector2(rng.randf_range(rect.position.x, rect.end.x), rng.randf_range(rect.position.y, rect.end.y))
		for i in range(rng.randi_range(2, 6)):
			var p := c + Vector2(rng.randfn(0.0, 0.62), rng.randfn(0.0, 0.16))
			if spots.size() < count and rect.has_point(p) and path_distance(p, paths) > 0.35:
				var gy: float = height.call(p) if height.is_valid() else y
				if not is_nan(gy):
					spots.append(p)
					ys.append(gy)
	var roots := PackedVector3Array()
	for i in range(spots.size()):
		roots.append(Vector3(spots[i].x, ys[i], spots[i].y))
	var quad := QuadMesh.new()
	quad.size = TUFT_PX * TextureLoader.WORLD_PIXEL_SIZE
	quad.center_offset = Vector3(0.0, quad.size.y * 0.5, 0.0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = quad
	mm.instance_count = spots.size()
	for i in range(spots.size()):
		var flower := rng.randf() < flower_ratio and not flower_skip.has_point(spots[i])
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf_range(-0.22, 0.22)), roots[i]))
		mm.set_instance_color(i, Color(float(rng.randi_range(0, 3)) / 4.0, rng.randf(), 1.0 if flower else 0.0))
	var mmi := MultiMeshInstance3D.new()
	mmi.set_meta(ROOTS_META, roots) # 无头模式读不回 MultiMesh 的变换，门禁看这里
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.layers = WaterSystem.LAYER_ABOVE_WATER
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)
	return mmi
