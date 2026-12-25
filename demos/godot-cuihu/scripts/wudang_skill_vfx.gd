class_name WudangSkillVFX
extends Node3D

## 武当武功的出招特效（任务 #89）。每门武功有自己的颜色，不跟心法走。
## 只管画面，伤害和时序在 BattleManager 里。所有网格都在 Layer 1（可被水面倒映）。

const INK := Color(0.05, 0.055, 0.075)
const PAPER := Color(0.95, 0.96, 0.93)
const DISC_SIZE := 7.2
const HALF_RADIUS := 2.12 # 约三人高
const HALF_QUAD := 7.0
const DISC_SHADER := preload("res://shaders/taiji_disc.gdshader")
const HALF_SHADER := preload("res://shaders/taiji_half.gdshader")
const HALF_GLOW_SHADER := preload("res://shaders/taiji_half_glow.gdshader")
const STROKE_SHADER := preload("res://shaders/sword_stroke.gdshader")
const FLOWER_SHADER := preload("res://shaders/sword_flower.gdshader")
const TAIYI := Color(0.30, 0.84, 0.80) # 浅青
const LIUYUN := Color(0.20, 0.56, 0.96) # 天青
const LIANGYI_RED := Color(0.92, 0.10, 0.05)
const LIANGYI_BLUE := Color(0.06, 0.28, 0.98)
const RING_SHADER := preload("res://shaders/ink_sword_ring.gdshader")

var _tweens: Array[Tween] = []
var _halves: Array[Node3D] = []
var is_paused: bool = false
var speed: float = 1.0 # 战斗倍速；时长一律按一倍速写，中途切倍速也跟得上


func clear_all() -> void:
	is_paused = false
	for tw in _tweens:
		if tw != null and tw.is_valid():
			tw.kill()
	_tweens.clear()
	_halves.clear()
	for c in get_children():
		c.queue_free()


## 顿帧：特效跟着人一起停
func set_paused(paused: bool) -> void:
	is_paused = paused
	_apply_speed()


func set_speed(mult: float) -> void:
	speed = mult
	_apply_speed()


func _apply_speed() -> void:
	var k := _time_scale()
	for tw in _tweens:
		if tw != null and tw.is_valid():
			tw.set_speed_scale(k)
	for p: CPUParticles3D in find_children("*", "CPUParticles3D", true, false):
		p.speed_scale = k


func _time_scale() -> float:
	return speed * (0.04 if is_paused else 1.0)


func _tween(n: Node) -> Tween:
	_tweens = _tweens.filter(func(t: Tween) -> bool: return t != null and t.is_valid())
	var tw := n.create_tween()
	tw.set_speed_scale(_time_scale())
	_tweens.append(tw)
	return tw


func _add_mesh(parent: Node3D, mesh: Mesh, mat: Material, node_name: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.layers = WaterSystem.LAYER_ABOVE_WATER
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## 太极图：在脚下沿圆周画开，铺满周身一圈，life 秒时散去
func spawn_taiji_disc(origin: Vector3, open_sec: float, life_sec: float) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = "TaijiDisc"
	pivot.position = Vector3(origin.x, BattleStage.GRID_Y + 0.06, origin.z)
	add_child(pivot)
	var mat := ShaderMaterial.new()
	mat.shader = DISC_SHADER
	mat.render_priority = 2
	mat.set_shader_parameter("disc_size", DISC_SIZE)
	mat.set_shader_parameter("reveal", 0.0)
	mat.set_shader_parameter("spin", 0.0) # 没设过的参数补间动不了
	mat.set_shader_parameter("alpha_scale", 1.0)
	var q := QuadMesh.new()
	q.size = Vector2(DISC_SIZE, DISC_SIZE)
	var disc := _add_mesh(pivot, q, mat, "Disc")
	disc.rotation_degrees.x = -90.0

	var tw := _tween(pivot)
	tw.set_parallel(true)
	tw.tween_property(mat, "shader_parameter/reveal", 1.0, open_sec).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(mat, "shader_parameter/spin", -TAU * 0.9, life_sec)
	tw.tween_property(mat, "shader_parameter/alpha_scale", 0.0, life_sec * 0.18).set_delay(life_sec * 0.82)
	tw.chain().tween_callback(pivot.queue_free)
	return pivot


## 半边太极剑气，立在人身后。yang 是亮白的阳鱼，转着扫出来；阴鱼是墨色，从外面合上来。
## enter 秒到位，然后一直立着，等 release_taiji_halves 一起炸开
func spawn_taiji_half(origin: Vector3, yang: bool, enter_sec: float) -> Node3D:
	var root := Node3D.new()
	root.name = "TaijiYang" if yang else "TaijiYin"
	# 站到身后一格的敌人后面，不挡人
	root.position = Vector3(origin.x, BattleStage.GRID_Y + HALF_RADIUS * 0.93, origin.z - BattleStage.CELL_SIZE - (0.45 if yang else 0.42))
	add_child(root)
	var q := QuadMesh.new()
	q.size = Vector2(HALF_QUAD, HALF_QUAD)
	var rest := 0.0 if yang else PI
	var from := rest + (TAU * 0.80 if yang else PI)
	var mat := ShaderMaterial.new()
	mat.shader = HALF_SHADER
	mat.render_priority = 1
	for kv: Array in [["quad_size", HALF_QUAD], ["radius", HALF_RADIUS], ["spin", from], ["sweep", 0.0 if yang else 1.0], ["alpha_scale", 1.0],
			["body_color", Color.WHITE if yang else INK], ["rim_color", Color(0.62, 0.74, 1.0) if yang else Color(0.30, 0.36, 0.52)],
			["energy", 1.7 if yang else 1.0], ["strokes", 1.0 if yang else 0.8]]:
		mat.set_shader_parameter(kv[0], kv[1])
	_add_mesh(root, q, mat, "Half")
	var tw := _tween(root)
	tw.set_parallel(true)
	tw.tween_property(mat, "shader_parameter/spin", rest, enter_sec).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	root.scale = Vector3.ONE * (0.55 if yang else 1.7)
	tw.tween_property(root, "scale", Vector3.ONE, enter_sec).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT if yang else Tween.EASE_IN)
	if yang:
		tw.tween_property(mat, "shader_parameter/sweep", 1.0, enter_sec * 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		var gm := ShaderMaterial.new()
		gm.shader = HALF_GLOW_SHADER
		gm.set_shader_parameter("quad_size", HALF_QUAD)
		gm.set_shader_parameter("radius", HALF_RADIUS)
		gm.set_shader_parameter("spin", from)
		gm.set_shader_parameter("strength", 0.0)
		var glow := _add_mesh(root, q, gm, "Glow")
		glow.position.z = -0.03
		tw.tween_property(gm, "shader_parameter/spin", rest, enter_sec).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(gm, "shader_parameter/strength", 1.0, enter_sec)
		# 剑气照亮人和地面
		var light := OmniLight3D.new()
		light.light_color = Color(0.78, 0.85, 1.0)
		light.light_energy = 0.0
		light.omni_range = 7.5
		light.position = Vector3(0.0, -0.4, 0.9)
		root.add_child(light)
		tw.tween_property(light, "light_energy", 2.4, enter_sec)
		root.set_meta("glow_mat", gm)
		root.set_meta("light", light)
	root.set_meta("mat", mat)
	root.set_meta("rest", rest)
	root.set_meta("enter_tween", tw)
	_halves.append(root)
	return root


## 两半一起往外炸开散掉
func release_taiji_halves(sec: float) -> void:
	for root in _halves:
		if not is_instance_valid(root) or root.is_queued_for_deletion():
			continue
		var enter: Tween = root.get_meta("enter_tween")
		if enter != null and enter.is_valid():
			enter.kill()
		var spin_to := float(root.get_meta("rest")) - 0.9
		var mat: ShaderMaterial = root.get_meta("mat")
		var tw := _tween(root)
		tw.set_parallel(true)
		tw.tween_property(root, "scale", Vector3.ONE * 1.55, sec).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.tween_property(mat, "shader_parameter/spin", spin_to, sec)
		tw.tween_property(mat, "shader_parameter/alpha_scale", 0.0, sec)
		if root.has_meta("glow_mat"):
			tw.tween_property(root.get_meta("glow_mat"), "shader_parameter/spin", spin_to, sec)
			tw.tween_property(root.get_meta("glow_mat"), "shader_parameter/strength", 0.0, sec * 0.6)
			tw.tween_property(root.get_meta("light"), "light_energy", 0.0, sec)
		tw.chain().tween_callback(root.queue_free)
	_halves.clear()


## 剑圈：几笔黑白弧绕着人转，先往里收（inward）或往外放
func spawn_sword_rings(origin: Vector3, sec: float, inward: bool, size: float = 1.0) -> Node3D:
	var root := Node3D.new()
	root.name = "TaijiSwordRings"
	root.position = Vector3(origin.x, BattleStage.GRID_Y, origin.z)
	add_child(root)
	var tw := _tween(root)
	tw.set_parallel(true)
	var specs: Array[Array] = [ # 半径、高、倾斜、起始角、黑笔还是白笔
		[1.30, 0.28, Vector3(5, 0, 4), 0.0, true],
		[1.10, 0.52, Vector3(-6, 0, 5), 180.0, false],
		[1.45, 0.70, Vector3(7, 0, -6), 90.0, true],
		[0.85, 1.72, Vector3(-6, 0, -7), 270.0, false],
	]
	for i in range(specs.size()):
		var sp: Array = specs[i]
		var dark: bool = sp[4]
		var mat := ShaderMaterial.new()
		mat.shader = RING_SHADER
		mat.render_priority = 5
		mat.set_shader_parameter("stroke_color", INK if dark else PAPER)
		mat.set_shader_parameter("edge_color", PAPER if dark else Color(0.66, 0.74, 0.80))
		mat.set_shader_parameter("seed", float(i) * 5.3)
		mat.set_shader_parameter("head", 0.0)
		mat.set_shader_parameter("alpha_scale", 1.0)
		var ring := _add_mesh(root, _band_mesh(float(sp[0]), 0.17), mat, "Ring%d" % i)
		ring.position.y = float(sp[1])
		var tilt: Vector3 = sp[2]
		ring.rotation_degrees = Vector3(tilt.x, float(sp[3]), tilt.z)
		var s0 := (1.75 if inward else 0.75) * size
		var s1 := 0.70 if inward else 2.10 * size
		ring.scale = Vector3.ONE * s0
		var d := float(i) * sec * 0.08
		var span := sec - d
		tw.tween_property(ring, "scale", Vector3(s1, 1.0, s1), span).set_delay(d).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN if inward else Tween.EASE_OUT)
		tw.tween_property(ring, "rotation_degrees:y", float(sp[3]) + (220.0 if dark else -220.0), span).set_delay(d)
		tw.tween_property(mat, "shader_parameter/head", 1.35, span).set_delay(d)
		tw.tween_property(mat, "shader_parameter/alpha_scale", 0.0, span * 0.25).set_delay(d + span * 0.75)
	tw.chain().tween_callback(root.queue_free)
	return root


## 一放：贴地的墨浪往外推，墨点和白光点溅开
func spawn_release_burst(origin: Vector3, sec: float) -> Node3D:
	var root := Node3D.new()
	root.name = "TaijiRelease"
	root.position = Vector3(origin.x, BattleStage.GRID_Y + 0.10, origin.z)
	add_child(root)
	var tw := _tween(root)
	tw.set_parallel(true)
	for i in range(2):
		var mat := ShaderMaterial.new()
		mat.shader = RING_SHADER
		mat.render_priority = 6
		mat.set_shader_parameter("stroke_color", INK if i == 0 else PAPER)
		mat.set_shader_parameter("edge_color", PAPER)
		mat.set_shader_parameter("tail_len", 1.08)
		mat.set_shader_parameter("head", 1.06)
		mat.set_shader_parameter("alpha_scale", 1.0)
		mat.set_shader_parameter("seed", 11.0 + i * 7.0)
		var wave := _add_mesh(root, _band_mesh(1.0, 0.44 - 0.24 * i), mat, "Wave%d" % i)
		wave.position.y = 0.20 + 0.16 * i
		wave.rotation_degrees.y = 180.0 - 40.0 * i # 起笔的接缝藏到人背后
		wave.scale = Vector3(0.5, 1.0, 0.5)
		var r := 5.2 - 0.9 * i
		tw.tween_property(wave, "scale", Vector3(r, 0.55, r), sec).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.tween_property(mat, "shader_parameter/alpha_scale", 0.0, sec * 0.5).set_delay(sec * 0.5)
	root.add_child(_drops(INK, 130, sec, BaseMaterial3D.BLEND_MODE_MIX))
	root.add_child(_drops(PAPER, 110, sec, BaseMaterial3D.BLEND_MODE_ADD))
	_apply_speed()
	var light := OmniLight3D.new()
	light.light_color = Color(0.90, 0.95, 1.0)
	light.light_energy = 4.2
	light.omni_range = 9.0
	light.position.y = 1.0
	root.add_child(light)
	tw.tween_property(light, "light_energy", 0.0, sec * 0.7)
	tw.chain().tween_callback(root.queue_free)
	return root


## 一笔剑光。points 是剑路（相对 parent），笔头从头走到尾，尾巴跟着散掉
func _add_stroke(parent: Node3D, tw: Tween, points: PackedVector3Array, width: float, col: Color, cloud: float, delay: float, sec: float, seed_v: float) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = STROKE_SHADER
	mat.render_priority = 5
	for kv: Array in [["mid_color", col], ["core_color", col.lerp(Color.WHITE, 0.55)], ["energy", 1.35], ["cloud", cloud], ["seed", seed_v], ["head", 0.0], ["alpha_scale", 1.0], ["tail_len", 1.0]]:
		mat.set_shader_parameter(kv[0], kv[1])
	_add_mesh(parent, _ribbon_mesh(points, width), mat, "Stroke")
	tw.tween_property(mat, "shader_parameter/head", 1.0, sec * 0.4).set_delay(delay).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "shader_parameter/head", 2.0, sec * 0.6).set_delay(delay + sec * 0.4)
	tw.tween_property(mat, "shader_parameter/alpha_scale", 0.0, sec * 0.35).set_delay(delay + sec * 0.65)


func _fx_root(node_name: String, pos: Vector3) -> Node3D:
	var root := Node3D.new()
	root.name = node_name
	root.position = pos
	add_child(root)
	return root


## 太乙剑（普攻）：剑尖一点，绽开一朵小剑花
func spawn_taiyi_flower(origin: Vector3, fwd: Vector3, sec: float) -> Node3D:
	var root := _fx_root("TaiyiFlower", origin)
	var tw := _tween(root)
	tw.set_parallel(true)
	_add_stroke(root, tw, PackedVector3Array([fwd * 0.25 + Vector3.UP * 0.80, fwd * 0.75 + Vector3.UP * 0.86, fwd * 1.35 + Vector3.UP * 0.92]), 0.16, TAIYI, 0.0, 0.0, sec * 0.7, 1.0)
	var mat := ShaderMaterial.new()
	mat.shader = FLOWER_SHADER
	mat.render_priority = 6
	for kv: Array in [["mid_color", TAIYI], ["bloom", 0.0], ["spin", 0.3], ["alpha_scale", 1.0]]:
		mat.set_shader_parameter(kv[0], kv[1])
	var q := QuadMesh.new()
	q.size = Vector2(1.25, 1.25)
	var flower := _add_mesh(root, q, mat, "Flower")
	flower.position = fwd * 1.15 + Vector3(0.0, 0.95, 0.30)
	flower.rotation_degrees.x = -30.0
	tw.tween_property(mat, "shader_parameter/bloom", 1.0, sec * 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "shader_parameter/spin", 1.3, sec)
	tw.tween_property(mat, "shader_parameter/alpha_scale", 0.0, sec * 0.35).set_delay(sec * 0.65)
	tw.chain().tween_callback(root.queue_free)
	return root


## 流云剑（二式）：几缕流云拧着往前穿过两格，过了敌人再散开
func spawn_liuyun_cloud(origin: Vector3, fwd: Vector3, sec: float) -> Node3D:
	var root := _fx_root("LiuyunCloud", origin)
	var tw := _tween(root)
	tw.set_parallel(true)
	var side := Vector3(-fwd.z, 0.0, fwd.x)
	var reach := BattleStage.CELL_SIZE * 2.0 + 0.7
	for i in range(4):
		var pts := PackedVector3Array()
		for k in range(25):
			var u := k / 24.0
			var a: float = u * TAU * [0.62, 0.95, 0.74][i % 3] + [0.4, 2.6, 4.4][i % 3] # 三缕云各走各的，不拧成麻花
			var amp: float = (0.08 + [0.50, 0.34, 0.42][i % 3] * sin(u * PI * 0.80)) if i < 3 else 0.0 # 第四笔是中间直穿的剑光
			pts.append(fwd * (0.2 + reach * u) + Vector3.UP * (0.92 + sin(a) * amp) + side * cos(a) * amp * 0.8)
		_add_stroke(root, tw, pts, [0.72, 0.46, 0.58][i] if i < 3 else 0.14, LIUYUN if i != 1 else LIUYUN.lerp(Color.WHITE, 0.45), 0.85 if i < 3 else 0.0, i * 0.05 * sec, sec * 0.85, i * 4.7)
	var mist := _drops(LIUYUN.lerp(Color.WHITE, 0.5), 46, sec, BaseMaterial3D.BLEND_MODE_MIX)
	mist.position = fwd * (reach * 0.72) + Vector3.UP * 0.9
	mist.direction = fwd + Vector3.UP * 0.35
	mist.spread = 38.0
	mist.initial_velocity_min = 0.6
	mist.initial_velocity_max = 3.0
	mist.gravity = Vector3(0, 0.7, 0)
	mist.scale_amount_max = 2.0
	root.add_child(mist)
	_apply_speed()
	tw.chain().tween_callback(root.queue_free)
	return root


## 两仪剑（三式）：一人半高的一道剑光斜劈下来。red 是第一剑，蓝的第二剑反着来，两剑交叉
func spawn_liangyi_slash(center: Vector3, red: bool, sec: float) -> Node3D:
	var root := _fx_root("LiangyiRed" if red else "LiangyiBlue", center)
	var tw := _tween(root)
	tw.set_parallel(true)
	var col := LIANGYI_RED if red else LIANGYI_BLUE
	var m := -1.0 if red else 1.0
	for i in range(3):
		var pts := PackedVector3Array()
		var r := 2.75 - 0.36 * i
		for k in range(33):
			var a := lerpf(deg_to_rad(158.0), deg_to_rad(12.0), k / 32.0) # 从高处一侧弯着劈到低处另一侧
			# 弧的正中间压在敌人身上，两剑正好在那里交叉
			var p := Vector2(cos(a) * r, (sin(a) - 1.0) * r * 0.42).rotated(deg_to_rad(-38.0))
			pts.append(Vector3(p.x * m, p.y + 1.25 - 0.26 * i, 0.35 + 0.12 * i + (0.0 if red else 0.10)))
		_add_stroke(root, tw, pts, [0.95, 0.42, 0.20][i], col if i != 1 else col.lerp(Color.WHITE, 0.25), 0.25, i * 0.05 * sec, sec * 0.85, i * 3.1 + (0.0 if red else 9.0))
	var sparks := _drops(col.lerp(Color.WHITE, 0.25), 70, sec, BaseMaterial3D.BLEND_MODE_ADD)
	sparks.emission_sphere_radius = 1.0
	sparks.direction = Vector3(m, 0.4, 0.0)
	sparks.spread = 50.0
	root.add_child(sparks)
	_apply_speed()
	var light := OmniLight3D.new()
	light.light_color = col
	light.light_energy = 3.2
	light.omni_range = 6.5
	light.position = Vector3(0.0, 1.2, 1.0)
	root.add_child(light)
	tw.tween_property(light, "light_energy", 0.0, sec * 0.8)
	tw.chain().tween_callback(root.queue_free)
	return root


## 沿剑路铺一条正对镜头的带子，UV.x 沿路、UV.y 横跨
static func _ribbon_mesh(points: PackedVector3Array, width: float) -> ArrayMesh:
	var view := Vector3(0.0, 0.45, 0.89) # 镜头一直在南边偏上
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var n := points.size()
	for i in range(n):
		var side := (points[mini(i + 1, n - 1)] - points[maxi(i - 1, 0)]).cross(view)
		side = side.normalized() * width * 0.5 if side.length() > 0.001 else Vector3.RIGHT * width * 0.5
		for k: int in [0, 1]:
			st.set_uv(Vector2(float(i) / (n - 1), k))
			st.add_vertex(points[i] + side * (1.0 if k == 0 else -1.0))
	return st.commit()


## 竖着的一圈带子，UV.x 沿圆周
static func _band_mesh(radius: float, width: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 72
	for i in range(n):
		var quad: Array[Vector3] = []
		var uvs: Array[Vector2] = []
		for k: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
			var u := float(i + k.x) / n
			quad.append(Vector3(sin(u * TAU) * radius, (float(k.y) - 0.5) * width, cos(u * TAU) * radius))
			uvs.append(Vector2(u, k.y))
		for j: int in [0, 1, 2, 0, 2, 3]:
			st.set_uv(uvs[j])
			st.add_vertex(quad[j])
	return st.commit()


static func _drops(col: Color, amount: int, sec: float, blend: BaseMaterial3D.BlendMode) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = sec
	p.one_shot = true
	p.explosiveness = 0.95
	p.layers = WaterSystem.LAYER_ABOVE_WATER
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = blend
	m.vertex_color_use_as_albedo = true
	var q := QuadMesh.new()
	q.size = Vector2(0.07, 0.07)
	q.material = m
	p.mesh = q
	p.position.y = 0.6
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.5
	p.direction = Vector3(0, 0.45, 0)
	p.spread = 85.0
	p.initial_velocity_min = 2.4
	p.initial_velocity_max = 9.0
	p.gravity = Vector3(0, -6.5, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.7
	var g := Gradient.new()
	g.set_color(0, col)
	g.set_color(1, Color(col, 0.0))
	g.add_point(0.6, col)
	p.color_ramp = g
	p.emitting = true
	return p
