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
const GOLD := Color(1.0, 0.72, 0.22) # 真武荡魔剑
const FEATHER := Color(0.97, 0.98, 1.0) # 鹤云步
const DAWN := Color(1.0, 0.58, 0.30) # 梯云纵，霞橙
const STAR_SHADER := preload("res://shaders/zhenwu_star.gdshader")
const BEAST_SHADER := preload("res://shaders/zhenwu_beast.gdshader")
const BIG_SWORD_SHADER := preload("res://shaders/zhenwu_sword.gdshader")
const STAR_HALO_SHADER := preload("res://shaders/zhenwu_star_halo.gdshader")
const QI_STRAND_SHADER := preload("res://shaders/qi_strand.gdshader")
const STAR_LINE_SHADER := preload("res://shaders/zhenwu_star_line.gdshader")
const CLOUD_SHADER := preload("res://shaders/cloud_puff.gdshader")
const EARTH := Color(0.80, 0.58, 0.32) # 武当长拳，土黄
const MOON := Color(0.70, 0.88, 0.92) # 绵掌，月白带淡青
const TIGER := Color(1.0, 0.50, 0.12) # 虎爪手，虎斑橙
const WHEEL_SHADER := preload("res://shaders/taiji_ink.gdshader") # 太极拳，墨和白里透紫的光
const WHEEL_QUAD := 10.0
const WHEEL_R := 1.55 # 竖在身后的时候
const WHEEL_GROUND_R := 2.75 # 铺在地上，正好五格宽
const EMBER := Color(1.0, 0.42, 0.10) # 震山铁掌，铁里烧着的火
const PALM_SHADER := preload("res://shaders/palm_print.gdshader")
const CLAW_SHADER := preload("res://shaders/claw_mark.gdshader")
const IRON_SHADER := preload("res://shaders/iron_hand.gdshader")
const CRACK_SHADER := preload("res://shaders/ground_crack.gdshader")
const PALM_TEX := preload("res://assets/textures/fx_palm.png")
const IRON_TEX := preload("res://assets/textures/fx_iron_hand.png")
const BEAST_TEX := preload("res://assets/textures/fx_xuanwu.png")
const BIG_SWORD_TEX := preload("res://assets/textures/fx_zhenwu_sword.png")
const DIPPER: Array[Vector2] = [Vector2(-1.0, 0.02), Vector2(-0.62, 0.30), Vector2(-0.30, 0.24), Vector2(0.04, 0.14), Vector2(0.10, -0.26), Vector2(0.60, -0.32), Vector2(0.68, 0.12)]
const DIPPER_SIZE: Array[float] = [1.25, 1.05, 1.0, 0.8, 1.1, 1.0, 1.2] # 亮暗不一样大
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
func spawn_taiji_disc(origin: Vector3, open_sec: float, life_sec: float, size: float = DISC_SIZE, strength: float = 1.0) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = "TaijiDisc"
	pivot.position = Vector3(origin.x, BattleStage.GRID_Y + 0.06, origin.z)
	add_child(pivot)
	var mat := ShaderMaterial.new()
	mat.shader = DISC_SHADER
	mat.render_priority = 2
	mat.set_shader_parameter("disc_size", size)
	mat.set_shader_parameter("strength", strength)
	mat.set_shader_parameter("reveal", 0.0)
	mat.set_shader_parameter("spin", 0.0) # 没设过的参数补间动不了
	mat.set_shader_parameter("alpha_scale", 1.0)
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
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


# ------------------------------------------------------------------ 真武荡魔剑

## 北斗七星，一颗接一颗亮，再用金线连起来。ground 时铺在地上，否则挂在天上
func spawn_dipper(center: Vector3, ground: bool, light_sec: float, life_sec: float) -> Node3D:
	var pos := Vector3(center.x, BattleStage.GRID_Y + 0.08, center.z) if ground else Vector3(center.x, 4.55, center.z - 1.9)
	var root := _fx_root("ZhenwuDipperGround" if ground else "ZhenwuDipperSky", pos)
	var tw := _tween(root)
	tw.set_parallel(true)
	var span := 2.5 if ground else 3.6
	var pts := PackedVector3Array()
	for p in DIPPER:
		pts.append(Vector3(p.x * span, 0.0, -p.y * span) if ground else Vector3(p.x * span, p.y * span * 0.62, 0.0))
	for i in range(pts.size()):
		var at := light_sec * i / pts.size()
		_add_star(root, tw, pts[i], DIPPER_SIZE[i] * (1.7 if ground else 1.5), 1.9 if ground else 1.35, at, life_sec, ground)
		if i > 0:
			_add_line(root, tw, pts[i - 1], pts[i], 0.14, at, life_sec, ground)
	if not ground: # 四周撒些小星，天幕不空
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		for i in range(26):
			var p := Vector3(rng.randf_range(-5.2, 5.2), rng.randf_range(-1.5, 2.0), rng.randf_range(-0.6, -0.1))
			_add_star(root, tw, p, rng.randf_range(0.28, 0.62), rng.randf_range(0.5, 1.0), rng.randf_range(0.0, light_sec), life_sec, false)
	tw.chain().tween_callback(root.queue_free)
	return root


## 一颗星：先猛地一亮，再收住，慢慢闪
func _add_star(root: Node3D, tw: Tween, pos: Vector3, size: float, glow: float, delay: float, life_sec: float, ground: bool) -> void:
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size
	for shader: Shader in [STAR_HALO_SHADER, STAR_SHADER]:
		var mat := ShaderMaterial.new()
		mat.shader = shader
		mat.render_priority = 6
		mat.set_shader_parameter("star_color", GOLD)
		mat.set_shader_parameter("glow", 0.0)
		mat.set_shader_parameter("px_count", roundf(size / BattleUnit.PIXEL_SIZE))
		mat.set_shader_parameter("phase", pos.x * 3.1 + pos.y * 7.7)
		var star := _add_mesh(root, q, mat, "Star%d" % root.get_child_count())
		star.position = pos
		if ground:
			star.rotation_degrees.x = -90.0
		tw.tween_property(mat, "shader_parameter/glow", glow * 1.8, 0.10).set_delay(delay)
		tw.tween_property(mat, "shader_parameter/glow", glow, 0.25).set_delay(delay + 0.10)
		tw.tween_property(mat, "shader_parameter/glow", 0.0, 0.30).set_delay(life_sec - 0.30)


## 两颗星之间的细金线：从上一颗画到下一颗，线上有光点往前走
func _add_line(root: Node3D, tw: Tween, a: Vector3, b: Vector3, width: float, delay: float, life_sec: float, ground: bool) -> void:
	var gap := (b - a).normalized() * 0.16 # 两头让开星芯
	a += gap
	b -= gap
	var mat := ShaderMaterial.new()
	mat.shader = STAR_LINE_SHADER
	mat.render_priority = 5
	mat.set_shader_parameter("line_color", GOLD)
	mat.set_shader_parameter("draw", 0.0)
	mat.set_shader_parameter("alpha_scale", 1.0)
	mat.set_shader_parameter("px_count", Vector2(roundf(a.distance_to(b) / BattleUnit.PIXEL_SIZE), roundf(width / BattleUnit.PIXEL_SIZE)))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var side := (b - a).cross(Vector3.UP if ground else Vector3.BACK).normalized() * width * 0.5
	for v: Array in [[a + side, Vector2(0, 0)], [a - side, Vector2(0, 1)], [b + side, Vector2(1, 0)], [b - side, Vector2(1, 1)]]:
		st.set_uv(v[1])
		st.add_vertex(v[0])
	_add_mesh(root, st.commit(), mat, "Line")
	tw.tween_property(mat, "shader_parameter/draw", 1.0, 0.16).set_delay(maxf(0.0, delay - 0.10))
	tw.tween_property(mat, "shader_parameter/alpha_scale", 0.0, 0.25).set_delay(life_sec - 0.30)


## 龟蛇巨影：从目标身后的地里升起来，剑落的时候往前一压再散
func spawn_xuanwu(center: Vector3, rise_sec: float, hold_sec: float) -> Node3D:
	var tex_size := BEAST_TEX.get_size()
	var h := 5.0 # 约三人高
	var root := _fx_root("ZhenwuXuanwu", Vector3(center.x, BattleStage.GRID_Y + h * 0.5 - 0.25, center.z - 2.4))
	var mat := ShaderMaterial.new()
	mat.shader = BEAST_SHADER
	mat.render_priority = 1
	for kv: Array in [["tex", BEAST_TEX], ["reveal", 0.0], ["energy", 0.9], ["dissolve", 0.0], ["gold", GOLD], ["px_count", tex_size]]:
		mat.set_shader_parameter(kv[0], kv[1])
	var q := QuadMesh.new()
	q.size = Vector2(h * tex_size.x / tex_size.y, h)
	_add_mesh(root, q, mat, "Beast")
	var light := OmniLight3D.new()
	light.light_color = GOLD
	light.light_energy = 0.0
	light.omni_range = 8.0
	light.position = Vector3(0.0, -0.6, 1.6)
	root.add_child(light)
	var tw := _tween(root)
	tw.set_parallel(true)
	tw.tween_property(mat, "shader_parameter/reveal", 1.2, rise_sec)
	tw.tween_property(light, "light_energy", 2.0, rise_sec)
	var t := rise_sec + hold_sec
	tw.tween_property(mat, "shader_parameter/energy", 1.7, 0.18).set_delay(t)
	tw.tween_property(root, "scale", Vector3.ONE * 1.14, 0.55).set_delay(t).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "shader_parameter/dissolve", 1.0, 0.75).set_delay(t + 0.30)
	tw.tween_property(light, "light_energy", 0.0, 0.8).set_delay(t + 0.25)
	tw.chain().tween_callback(root.queue_free)
	return root


## 七道星光从天上的北斗打下来
func spawn_star_fall(center: Vector3, sec: float) -> Node3D:
	var root := _fx_root("ZhenwuStarFall", center)
	var tw := _tween(root)
	tw.set_parallel(true)
	for i in range(DIPPER.size()):
		var from := Vector3(DIPPER[i].x * 3.6, 4.5 + DIPPER[i].y * 2.2, -1.8)
		var a := TAU * i / DIPPER.size()
		var to := Vector3(cos(a) * 1.5, 0.15, sin(a) * 1.0) if i > 0 else Vector3(0.0, 0.15, 0.2)
		_add_stroke(root, tw, PackedVector3Array([from, from.lerp(to, 0.35), from.lerp(to, 0.7), to]), 0.24, GOLD, 0.0, i * 0.05, sec - 0.30, i * 2.3)
	tw.chain().tween_callback(root.queue_free)
	return root


## 巨剑从天上落下，插在正中间。drop 秒落地，插 hold 秒再散
func spawn_zhenwu_sword(center: Vector3, drop: float, hold: float) -> Node3D:
	var h := BIG_SWORD_TEX.get_height() * BattleUnit.PIXEL_SIZE
	var root := _fx_root("ZhenwuSword", Vector3(center.x, h * 0.5 + 6.5, center.z + 0.25))
	var mat := ShaderMaterial.new()
	mat.shader = BIG_SWORD_SHADER
	mat.render_priority = 4
	mat.set_shader_parameter("albedo_tex", BIG_SWORD_TEX)
	mat.set_shader_parameter("gold", GOLD)
	mat.set_shader_parameter("dissolve", 0.0)
	mat.set_shader_parameter("energy", 1.0)
	var q := QuadMesh.new()
	q.size = Vector2(BIG_SWORD_TEX.get_width() * BattleUnit.PIXEL_SIZE, h)
	_add_mesh(root, q, mat, "Sword")
	# 落下来拖的光
	var beam := ShaderMaterial.new()
	beam.shader = STROKE_SHADER
	beam.render_priority = 3
	for kv: Array in [["mid_color", GOLD], ["core_color", Color(1.0, 0.95, 0.78)], ["energy", 1.3], ["cloud", 0.35], ["seed", 3.0], ["head", 1.0], ["tail_len", 1.0], ["alpha_scale", 0.85]]:
		beam.set_shader_parameter(kv[0], kv[1])
	var trail := _add_mesh(root, _ribbon_mesh(PackedVector3Array([Vector3(0, 9, 0), Vector3(0, 5, 0), Vector3(0, 1, 0), Vector3(0, -h * 0.5, 0)]), 2.3), beam, "Trail")
	trail.position.z = -0.12
	var tw := _tween(root)
	tw.set_parallel(true)
	tw.tween_property(root, "position:y", BattleStage.GRID_Y + h * 0.5 - 0.55, drop).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	tw.tween_property(beam, "shader_parameter/alpha_scale", 0.0, 0.45).set_delay(drop)
	tw.tween_property(mat, "shader_parameter/energy", 2.6, 0.05).set_delay(drop)
	tw.tween_property(mat, "shader_parameter/energy", 1.0, 0.40).set_delay(drop + 0.05)
	tw.tween_property(mat, "shader_parameter/dissolve", 1.0, 0.40).set_delay(drop + hold)
	tw.chain().tween_callback(root.queue_free)
	return root


## 落地：金浪贴地推开，黑金碎点溅起来
func spawn_zhenwu_impact(center: Vector3, sec: float) -> Node3D:
	var root := _fx_root("ZhenwuImpact", Vector3(center.x, BattleStage.GRID_Y + 0.10, center.z))
	var tw := _tween(root)
	tw.set_parallel(true)
	for i in range(3):
		var mat := ShaderMaterial.new()
		mat.shader = RING_SHADER
		mat.render_priority = 6
		for kv: Array in [["stroke_color", GOLD if i != 1 else INK], ["edge_color", Color(1.0, 0.93, 0.70)], ["tail_len", 1.08], ["head", 1.06], ["alpha_scale", 1.0], ["seed", 5.0 + i * 6.0]]:
			mat.set_shader_parameter(kv[0], kv[1])
		var wave := _add_mesh(root, _band_mesh(1.0, 0.62 - 0.16 * i), mat, "Wave%d" % i)
		wave.position.y = 0.22 + 0.14 * i
		wave.rotation_degrees.y = 180.0 - 50.0 * i
		wave.scale = Vector3(0.4, 1.0, 0.4)
		var r := 4.4 - 0.9 * i
		tw.tween_property(wave, "scale", Vector3(r, 0.7, r), sec).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.tween_property(mat, "shader_parameter/alpha_scale", 0.0, sec * 0.5).set_delay(sec * 0.5)
	root.add_child(_drops(INK, 120, sec, BaseMaterial3D.BLEND_MODE_MIX))
	root.add_child(_drops(GOLD, 170, sec, BaseMaterial3D.BLEND_MODE_ADD))
	_apply_speed()
	var light := OmniLight3D.new()
	light.light_color = GOLD
	light.light_energy = 6.0
	light.omni_range = 10.0
	light.position.y = 1.2
	root.add_child(light)
	tw.tween_property(light, "light_energy", 0.0, sec * 0.8)
	tw.chain().tween_callback(root.queue_free)
	return root


# ------------------------------------------------------------------ 轻功

## 鹤云步：一把白羽散开，慢慢飘下来。起步和落地各一次
func spawn_feathers(pos: Vector3, sec: float, amount: int) -> Node3D:
	var root := _fx_root("HeyunFeathers", pos + Vector3.UP * 0.85)
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = sec
	p.one_shot = true
	p.explosiveness = 1.0
	p.layers = WaterSystem.LAYER_ABOVE_WATER
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.albedo_texture = _feather_tex()
	m.vertex_color_use_as_albedo = true
	var q := QuadMesh.new()
	q.size = Vector2(16, 7) * BattleUnit.PIXEL_SIZE * 1.2
	q.material = m
	p.mesh = q
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.38
	p.direction = Vector3.UP
	p.spread = 80.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 2.8
	p.damping_min = 2.2
	p.damping_max = 3.4
	p.gravity = Vector3(0.25, -1.3, 0.0)
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.angular_velocity_min = -150.0
	p.angular_velocity_max = 150.0
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.25
	p.color = FEATHER
	root.add_child(p)
	p.emitting = true
	_apply_speed()
	var tw := _tween(root)
	tw.tween_interval(sec * 0.94) # 粒子跑完一轮前就收，不然会回到起点闪一下
	tw.tween_callback(root.queue_free)
	return root


## 鹤影：一道白羽似的长痕从起点掠到落点
func spawn_crane_streak(from: Vector3, to: Vector3, sec: float) -> Node3D:
	var root := _fx_root("HeyunStreak", from)
	var tw := _tween(root)
	tw.set_parallel(true)
	for i in range(3):
		var pts := PackedVector3Array()
		for k in range(17):
			var u := k / 16.0
			pts.append((to - from) * u + Vector3.UP * (0.75 + 0.14 * (i - 1) + sin(u * PI) * (0.55 + 0.16 * i)))
		_add_stroke(root, tw, pts, [0.42, 0.16, 0.12][i], Color(0.74, 0.86, 0.98), 0.55 if i == 0 else 0.0, i * 0.04 * sec, sec * 0.9, i * 3.7)
	tw.chain().tween_callback(root.queue_free)
	return root


## 梯云纵：脚下踩出一朵霞云，踩过就散
func spawn_step_cloud(pos: Vector3, sec: float, size: float) -> Node3D:
	var root := _fx_root("TiyunCloud", pos)
	var mat := ShaderMaterial.new()
	mat.shader = CLOUD_SHADER
	mat.render_priority = 3
	for kv: Array in [["grow", 0.0], ["dissolve", 0.0], ["seed", pos.y * 7.0], ["bottom_color", DAWN]]:
		mat.set_shader_parameter(kv[0], kv[1])
	var q := QuadMesh.new()
	q.size = Vector2(1.5, 0.75) * size
	var puff := _add_mesh(root, q, mat, "Puff")
	puff.rotation_degrees.x = -25.0
	var tw := _tween(root)
	tw.set_parallel(true)
	tw.tween_property(mat, "shader_parameter/grow", 1.0, sec * 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(root, "position:y", pos.y - 0.18, sec)
	tw.tween_property(mat, "shader_parameter/dissolve", 1.0, sec * 0.55).set_delay(sec * 0.45)
	tw.chain().tween_callback(root.queue_free)
	return root


## 太极功：一黑一白两股气从脚边盘上来，绕身走一圈半，最后收进丹田；脚下淡淡一圈太极
func spawn_two_breaths(origin: Vector3, sec: float) -> Node3D:
	var root := _fx_root("TwoBreaths", Vector3(origin.x, BattleStage.GRID_Y, origin.z))
	spawn_taiji_disc(origin, sec * 0.30, sec, 3.0, 0.38)
	var tw := _tween(root)
	tw.set_parallel(true)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in range(14): # 每股七缕，粗细、远近、快慢都差一点，看着才是气，不是带子
		var dark := i % 2 == 0
		var lead := i < 4
		var width := rng.randf_range(0.12, 0.16) if lead else rng.randf_range(0.04, 0.09)
		var radius := rng.randf_range(0.70, 0.98)
		var mat := ShaderMaterial.new()
		mat.shader = QI_STRAND_SHADER
		mat.render_priority = 5
		for kv: Array in [["body_color", INK if dark else PAPER], ["edge_color", Color(0.24, 0.28, 0.33) if dark else Color(0.70, 0.80, 0.86)], ["tail_len", rng.randf_range(0.42, 0.62)], ["head", 0.0], ["alpha_scale", 1.0], ["seed", 3.0 + i * 4.7], ["px_count", Vector2(460.0, roundf(width / BattleUnit.PIXEL_SIZE))]]:
			mat.set_shader_parameter(kv[0], kv[1])
		var coil := _add_mesh(root, _coil_mesh(radius, width, 1.6, rng.randf_range(0.36, 0.60)), mat, "Breath%d" % i)
		var from := 180.0 * i + rng.randf_range(-24.0, 24.0)
		coil.rotation_degrees = Vector3(rng.randf_range(-6.0, 6.0), from, rng.randf_range(-6.0, 6.0))
		coil.position.y = rng.randf_range(0.10, 0.24)
		var d := sec * rng.randf_range(0.0, 0.08)
		tw.tween_property(mat, "shader_parameter/head", 1.12, sec * 0.80).set_delay(d).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(coil, "rotation_degrees:y", from + 260.0, sec * 0.95 - d).set_delay(d)
		# 收进丹田
		tw.tween_property(coil, "scale", Vector3(0.12, 0.12, 0.12), sec * 0.26).set_delay(sec * 0.68).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(coil, "position:y", 0.48, sec * 0.26).set_delay(sec * 0.68)
		tw.tween_property(mat, "shader_parameter/alpha_scale", 0.0, sec * 0.05).set_delay(sec * 0.93)
	var sm := ShaderMaterial.new()
	sm.shader = STAR_SHADER
	sm.render_priority = 6
	sm.set_shader_parameter("star_color", Color(0.80, 0.90, 1.0))
	sm.set_shader_parameter("glow", 0.0)
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 0.9
	var core := _add_mesh(root, q, sm, "Dantian")
	core.position = Vector3(0.0, 0.55, 0.22)
	tw.tween_property(sm, "shader_parameter/glow", 1.3, sec * 0.10).set_delay(sec * 0.88)
	tw.tween_property(sm, "shader_parameter/glow", 0.0, 0.30).set_delay(sec * 0.98)
	tw.chain().tween_callback(root.queue_free)
	return root


# ------------------------------------------------------------------ 拳掌（任务 #94）

## 一道掌影。from 飞到 to，to 到了以后散掉；在天上不缩放，像素才跟人一样粗
func _add_palm(root: Node3D, tw: Tween, from: Vector3, to: Vector3, col: Color, delay: float, fly: float, fade: float, roll: float = 0.0, ease_type: int = Tween.EASE_OUT) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = PALM_SHADER
	mat.render_priority = 6
	for kv: Array in [["albedo_tex", PALM_TEX], ["tint", col], ["energy", 1.25], ["dissolve", 1.0]]:
		mat.set_shader_parameter(kv[0], kv[1])
	var q := QuadMesh.new()
	q.size = PALM_TEX.get_size() * BattleUnit.PIXEL_SIZE
	var palm := _add_mesh(root, q, mat, "Palm%d" % root.get_child_count())
	palm.position = from
	palm.rotation_degrees.z = roll
	tw.tween_property(mat, "shader_parameter/dissolve", 0.0, minf(0.08, fly)).set_delay(delay)
	tw.tween_property(palm, "position", to, fly).set_delay(delay).set_trans(Tween.TRANS_QUART if ease_type == Tween.EASE_IN else Tween.TRANS_QUAD).set_ease(ease_type)
	tw.tween_property(mat, "shader_parameter/dissolve", 1.0, fade).set_delay(delay + fly)


## 贴地推开的一圈气浪
func _add_wave(root: Node3D, tw: Tween, col: Color, edge: Color, width: float, radius: float, y: float, sec: float, seed_v: float) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = RING_SHADER
	mat.render_priority = 5
	for kv: Array in [["stroke_color", col], ["edge_color", edge], ["tail_len", 1.08], ["head", 1.06], ["alpha_scale", 1.0], ["seed", seed_v]]:
		mat.set_shader_parameter(kv[0], kv[1])
	var wave := _add_mesh(root, _band_mesh(1.0, width), mat, "Wave%d" % root.get_child_count())
	wave.position.y = y
	wave.rotation_degrees.y = 180.0 - seed_v * 9.0
	wave.scale = Vector3(0.3, 1.0, 0.3)
	tw.tween_property(wave, "scale", Vector3(radius, 0.7, radius), sec).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "shader_parameter/alpha_scale", 0.0, sec * 0.5).set_delay(sec * 0.5)


## 武当长拳：拳头前面一圈圈拳风往前推，脚下带起一点土
func spawn_fist_wind(origin: Vector3, fwd: Vector3, sec: float) -> Node3D:
	var root := _fx_root("FistWind", origin)
	var tw := _tween(root)
	tw.set_parallel(true)
	for i in range(3):
		var mat := ShaderMaterial.new()
		mat.shader = RING_SHADER
		mat.render_priority = 5
		for kv: Array in [["stroke_color", EARTH.lerp(Color.WHITE, 0.15 * i)], ["edge_color", Color(1.0, 0.93, 0.78)], ["tail_len", 1.08], ["head", 1.06], ["alpha_scale", 1.0], ["seed", 2.0 + i * 5.0]]:
			mat.set_shader_parameter(kv[0], kv[1])
		var pivot := Node3D.new()
		root.add_child(pivot)
		pivot.position = fwd * (0.75 + 0.22 * i) + Vector3.UP * 0.86
		pivot.basis = Basis(Quaternion(Vector3.UP, (fwd + Vector3(0.0, 0.25, 0.62)).normalized())) # 圈朝拳头打的方向，再往镜头偏一点，看得出是圈
		pivot.scale = Vector3.ONE * 0.12
		_add_mesh(pivot, _band_mesh(1.0, 0.20), mat, "Ring")
		var d := i * 0.05 * sec
		tw.tween_property(pivot, "scale", Vector3(1, 0.8, 1) * [0.62, 0.46, 0.30][i], sec * 0.6).set_delay(d).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.tween_property(pivot, "position", pivot.position + fwd * 0.35, sec * 0.6).set_delay(d)
		tw.tween_property(mat, "shader_parameter/alpha_scale", 0.0, sec * 0.4).set_delay(d + sec * 0.5)
	var dust := _drops(EARTH, 34, sec, BaseMaterial3D.BLEND_MODE_MIX)
	dust.position = fwd * 1.0 + Vector3.UP * 0.75
	dust.direction = fwd + Vector3.UP * 0.2
	dust.spread = 40.0
	dust.initial_velocity_max = 4.5
	root.add_child(dust)
	_apply_speed()
	tw.chain().tween_callback(root.queue_free)
	return root


## 绵掌：三道掌影从身前错开飞过去，叠到对手身上
func spawn_cotton_palms(origin: Vector3, fwd: Vector3, sec: float) -> Node3D:
	var root := _fx_root("CottonPalms", origin)
	var tw := _tween(root)
	tw.set_parallel(true)
	var to := fwd * BattleStage.CELL_SIZE + Vector3(0.0, 0.88, 0.36)
	for i in range(3): # 先在对手头顶和两边一道道亮出来，停一下，再一起合上去
		var off: Vector3 = [Vector3(-0.85, 0.62, 0.0), Vector3(0.85, 0.62, 0.0), Vector3(0.0, 1.30, 0.0)][i]
		_add_palm(root, tw, to + off + Vector3(0.0, 0.0, 0.03 * i), to + Vector3(0.0, 0.0, 0.03 * i), MOON.lerp(Color.WHITE, 0.14 * i), i * sec * 0.20, sec * (1.0 - 0.20 * i), 0.20, [24.0, -24.0, 0.0][i], Tween.EASE_IN)
	tw.chain().tween_callback(root.queue_free)
	return root


## 绵劲在身上炸开：一圈软软的月白气浪
func spawn_cotton_burst(pos: Vector3, sec: float, size: float) -> Node3D:
	var root := _fx_root("CottonBurst", Vector3(pos.x, BattleStage.GRID_Y, pos.z))
	var tw := _tween(root)
	tw.set_parallel(true)
	for i in range(2):
		_add_wave(root, tw, MOON.lerp(Color.WHITE, 0.25 * i), Color(0.95, 1.0, 1.0), 0.24 * size, (1.15 - 0.35 * i) * size, 0.75 + 0.20 * i, sec, 3.0 + i * 6.0)
	var puff := _drops(MOON.lerp(Color.WHITE, 0.3), int(44 * size), sec, BaseMaterial3D.BLEND_MODE_MIX)
	puff.gravity = Vector3(0, 0.8, 0)
	puff.initial_velocity_max = 3.2 * size
	puff.position.y = 0.85
	root.add_child(puff)
	_apply_speed()
	tw.chain().tween_callback(root.queue_free)
	return root


func _add_claw(root: Node3D, tw: Tween, size: float, grip: bool, flip: float, draw: float, life: float) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = CLAW_SHADER
	mat.render_priority = 6
	for kv: Array in [["tint", TIGER], ["px_count", Vector2.ONE * roundf(size / BattleUnit.PIXEL_SIZE)], ["grip", grip], ["flip", flip], ["show", 0.0], ["fade", 0.0]]:
		mat.set_shader_parameter(kv[0], kv[1])
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size
	_add_mesh(root, q, mat, "Claw").position = Vector3(0.0, 0.82, 0.38)
	tw.tween_property(mat, "shader_parameter/show", 1.0, draw).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN if grip else Tween.EASE_OUT)
	tw.tween_property(mat, "shader_parameter/fade", 1.0, 0.24).set_delay(life - 0.24)


## 虎爪手：斜着撕下三道爪痕
func spawn_claw_slash(pos: Vector3, flip: float, sec: float) -> Node3D:
	var root := _fx_root("ClawSlash", pos)
	var tw := _tween(root)
	tw.set_parallel(true)
	_add_claw(root, tw, 1.75, false, flip, sec * 0.28, sec)
	var chips := _drops(TIGER, 22, sec, BaseMaterial3D.BLEND_MODE_MIX)
	chips.position = Vector3(0.0, 0.85, 0.3)
	chips.direction = Vector3(-flip, -0.3, 0.2)
	chips.spread = 35.0
	chips.initial_velocity_max = 5.0
	root.add_child(chips)
	_apply_speed()
	tw.chain().tween_callback(root.queue_free)
	return root


## 五根爪尖往中间一扣。被扣住动不了的回合也放一次
func spawn_claw_grip(pos: Vector3, close: float, sec: float) -> Node3D:
	var root := _fx_root("ClawGrip", pos)
	var tw := _tween(root)
	tw.set_parallel(true)
	_add_claw(root, tw, 2.10, true, 1.0, close, maxf(sec, close + 0.3))
	tw.chain().tween_callback(root.queue_free)
	return root


## 太极拳：身后竖着一轮太极，draw 秒慢慢绕出来；draw 秒到了放平，fly 秒贴地飞到 target，
## 边飞边铺大；在那儿越转越快转 whirl 秒，外圈的墨甩出去；最后 burst 秒散开
func spawn_taiji_wheel(origin: Vector3, target: Vector3, draw: float, fly: float, whirl: float, burst: float) -> Node3D:
	var root := _fx_root("TaijiWheel", Vector3(origin.x, BattleStage.GRID_Y + WHEEL_R + 0.12, origin.z - 0.85))
	var ground := Vector3(target.x, BattleStage.GRID_Y + 0.09, target.z)
	var mat := ShaderMaterial.new()
	mat.shader = WHEEL_SHADER
	mat.render_priority = 2
	for kv: Array in [["size_m", WHEEL_QUAD], ["radius", WHEEL_R * 0.8], ["spin", 0.0], ["reveal", 0.0], ["splash", 0.0], ["vortex", 0.0], ["dissolve", 0.0], ["glow", 1.05]]:
		mat.set_shader_parameter(kv[0], kv[1])
	var q := QuadMesh.new()
	q.size = Vector2.ONE * WHEEL_QUAD
	_add_mesh(root, q, mat, "Wheel")
	var light := OmniLight3D.new()
	light.light_color = Color(0.84, 0.82, 1.0)
	light.light_energy = 0.0
	light.omni_range = 8.0
	light.position = Vector3(0.0, 0.0, 1.0) # 竖着的时候在前面，放平了就在上面
	root.add_child(light)

	var land := draw + fly
	var end := land + whirl
	var tw := _tween(root)
	tw.set_parallel(true)
	tw.tween_property(mat, "shader_parameter/reveal", 1.0, draw * 0.80).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(mat, "shader_parameter/radius", WHEEL_R, draw).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "shader_parameter/splash", 0.30, draw)
	tw.tween_property(light, "light_energy", 1.8, draw)
	# 慢慢转 → 飞的时候带起来 → 落地飞旋 → 散开时收住
	tw.tween_property(mat, "shader_parameter/spin", -PI * 0.9, draw)
	tw.tween_property(mat, "shader_parameter/spin", -PI * 2.1, fly).set_delay(draw).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(mat, "shader_parameter/spin", -PI * 11.0, whirl).set_delay(land)
	tw.tween_property(mat, "shader_parameter/spin", -PI * 12.6, burst).set_delay(end).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	# 放平、飞过去、铺大
	tw.tween_property(root, "rotation_degrees:x", -90.0, fly * 0.72).set_delay(draw).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(root, "position:x", ground.x, fly).set_delay(draw).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(root, "position:z", ground.z, fly).set_delay(draw).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(root, "position:y", ground.y, fly * 0.85).set_delay(draw).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(mat, "shader_parameter/radius", WHEEL_GROUND_R, fly).set_delay(draw).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(mat, "shader_parameter/splash", 1.0, whirl * 0.35).set_delay(land).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "shader_parameter/vortex", 1.0, fly + whirl * 0.30).set_delay(draw).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT) # 白边没了，圆也扯散成漩涡
	tw.tween_property(mat, "shader_parameter/glow", 1.5, whirl).set_delay(land)
	tw.tween_property(light, "light_energy", 4.0, whirl).set_delay(land)
	# 散
	tw.tween_property(mat, "shader_parameter/radius", WHEEL_GROUND_R * 1.22, burst).set_delay(end).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "shader_parameter/dissolve", 1.0, burst).set_delay(end)
	tw.tween_property(light, "light_energy", 0.0, burst).set_delay(end)
	for spec: Array in [[land - fly * 0.15, whirl, 260, false], [end, burst, 240, true]]:
		tw.tween_callback(_spawn_ink_chips.bind(ground, float(spec[1]), int(spec[2]), bool(spec[3]))).set_delay(float(spec[0]))
	tw.chain().tween_callback(root.queue_free)
	return root


## 甩出去的墨：一片片细长的墨，顺着转向从外圈飞起来，飞满半个场子
func _spawn_ink_chips(ground: Vector3, sec: float, amount: int, all_at_once: bool) -> void:
	var root := _fx_root("InkChips", ground)
	var sliver := SphereMesh.new() # 两头尖的一小片
	sliver.radius = 0.06
	sliver.height = 0.44
	sliver.radial_segments = 4
	sliver.rings = 1
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = INK
	sliver.material = m
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(0.65, 0.9))
	shrink.add_point(Vector2(1.0, 0.0))
	const SIDES := 10 # 绕外圈摆十个口，每个口顺着切线往外甩
	var life := 0.85
	for i in range(SIDES):
		var out := Vector3(cos(TAU * i / SIDES), 0.0, sin(TAU * i / SIDES))
		var p := CPUParticles3D.new()
		p.amount = maxi(1, amount / SIDES)
		p.lifetime = life
		p.one_shot = all_at_once
		p.explosiveness = 0.92 if all_at_once else 0.0
		p.randomness = 0.6
		p.layers = WaterSystem.LAYER_ABOVE_WATER
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.mesh = sliver
		p.position = out * WHEEL_GROUND_R
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = 0.45
		p.direction = (out.cross(Vector3.UP) + out * 0.55 + Vector3.UP * 0.85).normalized()
		p.spread = 26.0
		p.initial_velocity_min = 3.0
		p.initial_velocity_max = 10.0
		p.gravity = Vector3(0, -6.5, 0)
		p.particle_flag_align_y = true
		p.scale_amount_min = 0.35
		p.scale_amount_max = 1.3
		p.scale_amount_curve = shrink
		p.emitting = true
		root.add_child(p)
	_apply_speed()
	var tw := _tween(root)
	tw.tween_interval(sec if not all_at_once else 0.05)
	if not all_at_once:
		tw.tween_callback(func() -> void:
			for p: CPUParticles3D in root.get_children():
				p.emitting = false)
	tw.tween_interval(life / 0.92)
	tw.tween_callback(root.queue_free)


## 震山铁掌蓄劲：脚下的石屑和火星往上浮，气往掌心收
func spawn_iron_gather(origin: Vector3, sec: float) -> Node3D:
	var root := _fx_root("IronGather", Vector3(origin.x, BattleStage.GRID_Y, origin.z))
	var tw := _tween(root)
	tw.set_parallel(true)
	for i in range(2):
		var up := _drops(EMBER if i == 0 else INK, 46, sec, BaseMaterial3D.BLEND_MODE_ADD if i == 0 else BaseMaterial3D.BLEND_MODE_MIX)
		up.explosiveness = 0.0
		up.one_shot = false
		up.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
		up.emission_ring_axis = Vector3.UP
		up.emission_ring_radius = 1.5
		up.emission_ring_inner_radius = 0.5
		up.emission_ring_height = 0.1
		up.position.y = 0.1
		up.direction = Vector3.UP
		up.spread = 8.0
		up.initial_velocity_min = 0.8
		up.initial_velocity_max = 2.4
		up.gravity = Vector3(0, 0.8, 0)
		root.add_child(up)
		tw.tween_callback(up.set.bind("emitting", false)).set_delay(sec * 0.7)
	_apply_speed()
	var light := OmniLight3D.new()
	light.light_color = EMBER
	light.light_energy = 0.0
	light.omni_range = 5.0
	light.position = Vector3(0.0, 0.8, 0.8)
	root.add_child(light)
	tw.tween_property(light, "light_energy", 2.6, sec * 0.8)
	tw.tween_property(light, "light_energy", 0.0, sec * 0.5).set_delay(sec)
	tw.chain().tween_callback(root.queue_free)
	return root


## 天上一只铁手：先在半空现出来停住，再整个拍到地上，过一会儿碎掉
func spawn_iron_hand(center: Vector3, fwd: Vector3, hang: float, drop: float, hold: float) -> Node3D:
	var root := _fx_root("IronHand", Vector3(center.x, BattleStage.GRID_Y + 2.5, center.z))
	var flat := Basis(fwd.cross(Vector3.UP), fwd, Vector3.UP) # 指尖朝前，手背朝天
	var face := Vector3(0.0, 0.45, 0.89).normalized() # 悬着的时候手背冲着镜头
	var point := (fwd * 0.7 + Vector3.UP).slide(face).normalized()
	var raised := Basis(point.cross(face), point, face).orthonormalized()
	root.basis = raised
	var tw := _tween(root)
	tw.set_parallel(true)
	var q := QuadMesh.new()
	q.size = IRON_TEX.get_size() * BattleUnit.PIXEL_SIZE
	for i in range(5): # 叠五层，手才有厚度
		var mat := ShaderMaterial.new()
		mat.shader = IRON_SHADER
		mat.render_priority = 4
		for kv: Array in [["albedo_tex", IRON_TEX], ["ember", EMBER], ["shade", 1.0 if i == 4 else 0.22 + 0.05 * i], ["energy", 0.7], ["dissolve", 1.0]]:
			mat.set_shader_parameter(kv[0], kv[1])
		_add_mesh(root, q, mat, "Layer%d" % i).position.z = 0.09 * (i - 4)
		tw.tween_property(mat, "shader_parameter/dissolve", 0.0, hang * 0.55)
		tw.tween_property(mat, "shader_parameter/energy", 2.4, 0.05).set_delay(hang + drop)
		tw.tween_property(mat, "shader_parameter/energy", 0.8, hold).set_delay(hang + drop + 0.05)
		tw.tween_property(mat, "shader_parameter/dissolve", 1.0, 0.45).set_delay(hang + drop + hold)
	tw.tween_property(root, "position:y", root.position.y + 0.35, hang).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var q0 := raised.get_rotation_quaternion()
	var q1 := flat.get_rotation_quaternion()
	tw.tween_method(func(t: float) -> void: root.quaternion = q0.slerp(q1, t), 0.0, 1.0, drop).set_delay(hang).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(root, "position:y", BattleStage.GRID_Y + 0.46, drop).set_delay(hang).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(root.queue_free)
	return root


## 拍到地上：掌印、裂缝、两道土浪，碎石和火星崩起来
func spawn_iron_impact(center: Vector3, fwd: Vector3, sec: float) -> Node3D:
	var root := _fx_root("IronImpact", Vector3(center.x, BattleStage.GRID_Y + 0.05, center.z))
	var tw := _tween(root)
	tw.set_parallel(true)
	var mat := ShaderMaterial.new()
	mat.shader = CRACK_SHADER
	mat.render_priority = 2
	for kv: Array in [["hand_tex", IRON_TEX], ["hand_m", IRON_TEX.get_size() * BattleUnit.PIXEL_SIZE], ["size_m", 5.2], ["ember", EMBER], ["show", 0.0], ["heat", 1.0], ["fade", 0.0]]:
		mat.set_shader_parameter(kv[0], kv[1])
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 5.2
	_add_mesh(root, q, mat, "Crack").basis = Basis(fwd.cross(Vector3.UP), fwd, Vector3.UP)
	tw.tween_property(mat, "shader_parameter/show", 1.0, 0.22).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "shader_parameter/heat", 0.0, sec * 0.75).set_delay(sec * 0.20)
	tw.tween_property(mat, "shader_parameter/fade", 1.0, sec * 0.25).set_delay(sec * 0.75)
	for i in range(2):
		_add_wave(root, tw, [EARTH.darkened(0.45), INK][i], [EARTH, EMBER][i], 0.62 - 0.20 * i, 3.3 - 0.9 * i, 0.26 + 0.12 * i, sec * 0.6, 5.0 + i * 6.0)
	for spec: Array in [[INK, 90, 2.6, BaseMaterial3D.BLEND_MODE_MIX], [EARTH.darkened(0.35), 80, 2.0, BaseMaterial3D.BLEND_MODE_MIX], [EMBER, 110, 0.9, BaseMaterial3D.BLEND_MODE_ADD]]:
		var rock := _drops(spec[0], int(spec[1]), sec * 0.7, spec[3])
		rock.scale_amount_max = float(spec[2])
		rock.emission_sphere_radius = 1.4
		rock.direction = Vector3.UP
		rock.spread = 55.0
		rock.gravity = Vector3(0, -13.0, 0)
		root.add_child(rock)
	_apply_speed()
	var light := OmniLight3D.new()
	light.light_color = EMBER
	light.light_energy = 6.0
	light.omni_range = 9.0
	light.position.y = 1.2
	root.add_child(light)
	tw.tween_property(light, "light_energy", 0.0, sec * 0.6)
	tw.chain().tween_callback(root.queue_free)
	return root


## 盘旋上升的一条带子，UV.x 从脚边到肩头
static func _coil_mesh(radius: float, width: float, turns: float, rise: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var n := 96
	for i in range(n + 1):
		var u := float(i) / n
		var r := radius * (1.0 - 0.28 * u)
		for k: int in [0, 1]:
			st.set_uv(Vector2(u, k))
			st.add_vertex(Vector3(sin(u * turns * TAU) * r, u * rise + (0.5 - k) * width, cos(u * turns * TAU) * r))
	return st.commit()


static var _feather_cache: ImageTexture

## 一片羽毛，16×7 像素
static func _feather_tex() -> ImageTexture:
	if _feather_cache != null:
		return _feather_cache
	var rows := [
		"......####......",
		"....########....",
		"..###########...",
		"ooooooooooooo###",
		"..###########...",
		"...########.....",
		".....###........"]
	var img := Image.create_empty(16, 7, false, Image.FORMAT_RGBA8)
	for y in range(7):
		for x in range(16):
			var ch: String = rows[y][x]
			if ch != ".":
				img.set_pixel(x, y, Color(0.72, 0.78, 0.86) if ch == "o" else Color.WHITE)
	_feather_cache = ImageTexture.create_from_image(img)
	return _feather_cache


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
