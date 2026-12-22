class_name GroundBlend
extends RefCounted

## 草土混合地面（任务 #40 第一版）。草地打底，土路用折线描述，边缘和土斑由 shaders/ground_blend.gdshader 生成。
## 用法：
##   var paths := [[Vector3(-9, 4, 0.9), Vector3(0, 1, 1.1), Vector3(9, -2, 0.8)]]  # 每点 = 世界 X、世界 Z、半宽（米）
##   var mat := GroundBlend.make_material(paths)          # 贴在平地的盒子或网格上，平铺按世界坐标走
##   GroundBlend.scatter_tufts(parent, rect, y, paths, 400, tuft_mat, skip)
## 两种材质都收 season_weights / snow_amount / wetness，放进区域或棋盘的 world_materials 就跟着换季。

const MAX_POINTS := 32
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
## flower_skip 里不出现野花（棋盘内保持素净）
static func scatter_tufts(parent: Node3D, rect: Rect2, y: float, paths: Array, count: int, mat: ShaderMaterial, rng_seed: int, flower_ratio: float = 0.0, flower_skip: Rect2 = Rect2()) -> MultiMeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var spots: Array[Vector2] = []
	var guard := 0
	while spots.size() < count and guard < count * 8:
		guard += 1
		var c := Vector2(rng.randf_range(rect.position.x, rect.end.x), rng.randf_range(rect.position.y, rect.end.y))
		for i in range(rng.randi_range(2, 6)):
			var p := c + Vector2(rng.randfn(0.0, 0.62), rng.randfn(0.0, 0.16))
			if spots.size() < count and rect.has_point(p) and path_distance(p, paths) > 0.35:
				spots.append(p)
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
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf_range(-0.22, 0.22)), Vector3(spots[i].x, y, spots[i].y)))
		mm.set_instance_color(i, Color(float(rng.randi_range(0, 3)) / 4.0, rng.randf(), 1.0 if flower else 0.0))
	var roots := PackedVector3Array()
	for p in spots:
		roots.append(Vector3(p.x, y, p.y))
	var mmi := MultiMeshInstance3D.new()
	mmi.set_meta(ROOTS_META, roots) # 无头模式读不回 MultiMesh 的变换，门禁看这里
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.layers = WaterSystem.LAYER_ABOVE_WATER
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)
	return mmi
