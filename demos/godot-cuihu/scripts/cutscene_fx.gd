class_name CutsceneFx
extends Node3D

## 演出里会动的光影（看板 #128）：火盆、聚气、两股真气对撞、贴地推开的气浪。都由 cutscene_player.gd 的步骤调，写法见 docs/CUTSCENES.md。
## - 每样东西都自带会闪的点光源，照得到人、地面和周围的景物；配合 dim 步骤把四周压暗才看得出来
## - 说话的时候不停：对撞一直顶着，直到写了 "off" 那一步
## - 收场、跳过、切图都走 clear()，不留东西

const PX := PlayerController.PIXEL_SIZE
const HAND := Vector3(0.0, 0.66, 0.10) # 掌心离脚底多高
const HAND_REACH := 0.36
const BLAST := 1.7 # 对撞那团光的边长
const COLORS := { # 芯、身、边、光
	"gold": [Color(1.0, 0.95, 0.80), Color(1.0, 0.62, 0.20), Color(0.72, 0.24, 0.06), Color(1.0, 0.62, 0.28)],
	"ice": [Color(0.90, 0.98, 1.0), Color(0.34, 0.70, 1.0), Color(0.10, 0.26, 0.74), Color(0.42, 0.72, 1.0)],
	"jade": [Color(0.92, 1.0, 0.94), Color(0.30, 0.86, 0.62), Color(0.06, 0.42, 0.34), Color(0.44, 0.95, 0.72)],
	"crimson": [Color(1.0, 0.90, 0.86), Color(0.95, 0.26, 0.20), Color(0.46, 0.04, 0.08), Color(1.0, 0.36, 0.28)],
	"white": [Color(1.0, 1.0, 1.0), Color(0.86, 0.93, 1.0), Color(0.50, 0.60, 0.74), Color(0.88, 0.94, 1.0)],
}

var _t: float = 0.0
var _fires: Dictionary = {} # id -> {root, light, energy}
var _gathers: Dictionary = {} # 演员 id -> {root, who, light, orb, t, sec}
var _rings: Array[Dictionary] = []
var _clash: Dictionary = {}


static func _shader_mat(path: String, params: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % path) as Shader
	for k: String in params:
		m.set_shader_parameter(k, params[k])
	return m


static func _mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers = WaterSystem.LAYER_ABOVE_WATER
	parent.add_child(mi)
	return mi


static func _quad(parent: Node3D, size: Vector2, mat: Material, pos: Vector3) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = size
	return _mesh(parent, q, mat, pos)


static func _light(parent: Node3D, color: Color, reach: float, pos: Vector3, shadow: bool = false) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = color
	l.omni_range = reach
	l.omni_attenuation = 1.2
	l.light_energy = 0.0
	l.shadow_enabled = shadow
	l.shadow_bias = 0.06
	l.position = pos
	parent.add_child(l)
	return l


func _root(node_name: String, pos: Vector3) -> Node3D:
	var r := Node3D.new()
	r.name = node_name
	add_child(r)
	r.global_position = pos
	return r


## 四散的光点。dir 为零就往四面飞
static func _sparks(parent: Node3D, pos: Vector3, color: Color, amount: int, life: float, dir: Vector3, spread: float, speed: Vector2, fall: float, px: float = 2.0) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = pos
	p.amount = amount
	p.lifetime = life
	p.local_coords = false
	p.direction = dir
	p.spread = spread
	p.gravity = Vector3(0.0, -fall, 0.0)
	p.initial_velocity_min = speed.x
	p.initial_velocity_max = speed.y
	p.damping_min = 0.6
	p.damping_max = 1.8
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.5
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.disable_fog = true
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(1.5, 1.5, 1.5)
	var q := QuadMesh.new()
	q.size = Vector2(px, px) * PX
	q.material = m
	p.mesh = q
	var g := Gradient.new()
	g.set_color(0, color.lerp(Color.WHITE, 0.2))
	g.set_color(1, color * 0.5)
	p.color_ramp = g
	var c := Curve.new()
	c.add_point(Vector2(0.0, 1.0))
	c.add_point(Vector2(0.6, 0.8))
	c.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = c
	p.layers = WaterSystem.LAYER_ABOVE_WATER
	parent.add_child(p)
	return p


# ------------------------------------------------------------------ 火盆

func fire(id: String, pos: Vector3, size: float, energy: float, shadow: bool = true) -> void:
	douse(id)
	var r := _root("Fire_" + id, pos)
	MountainKit.own_part(GlbLoader.instantiate_kit_part("wd_dorm_in.glb", "WD_Brazier", r, Vector3.ZERO, Vector3.ZERO, Vector3.ONE * size, "Brazier"), true)
	var seed_v := float(_fires.size()) * 7.3 + 1.0
	var tall := Vector2(30.0, 44.0) * PX * 1.25 * size
	_quad(r, tall, _shader_mat("stage_flame", {"seed": seed_v}), Vector3(0.0, 0.34 * size + tall.y * 0.5, 0.0))
	var up := _sparks(r, Vector3(0.0, 0.6 * size, 0.0), Color(1.0, 0.52, 0.14), 26, 2.4, Vector3.UP, 16.0, Vector2(0.5, 1.5), -0.25)
	up.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	up.emission_box_extents = Vector3(0.16, 0.05, 0.16) * size
	up.preprocess = 2.0
	_fires[id] = {"root": r, "light": _light(r, Color(1.0, 0.56, 0.24), 6.0 * size, Vector3(0.0, 0.95 * size, 0.25), shadow), "energy": energy, "seed": seed_v}


func douse(id: String) -> void:
	if _fires.has(id):
		_drop(_fires[id]["root"])
		_fires.erase(id)


# ------------------------------------------------------------------ 聚气

## 掌心里攒起一团光，光点从四面往里吸；sec 秒攒满
func gather(who: CutsceneActor, color: String, sec: float) -> void:
	release(who.actor_id)
	var c: Array = COLORS[color]
	var r := _root("Gather_" + who.actor_id, _hand(who, 0.0))
	var orb := _shader_mat("stage_burst", {"left_color": c[1], "right_color": c[1], "px_count": 60.0})
	_quad(r, Vector2.ONE * 60.0 * PX, orb, Vector3.ZERO)
	var pull := _sparks(r, Vector3.ZERO, c[1], 40, 0.55, Vector3.UP, 180.0, Vector2(0.0, 0.1), 0.0)
	pull.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE_SURFACE
	pull.emission_sphere_radius = 1.0
	pull.radial_accel_min = -8.0
	pull.radial_accel_max = -6.0
	_gathers[who.actor_id] = {"root": r, "who": who, "orb": orb, "light": _light(r, c[3], 6.5, Vector3(0.0, 0.1, 0.35), true), "t": 0.0, "sec": maxf(sec, 0.01)}


func release(id: String) -> void:
	if _gathers.has(id):
		_drop(_gathers[id]["root"])
		_gathers.erase(id)


## 掌心在哪；push 朝面对的方向伸出去多少
static func _hand(a: CutsceneActor, push: float) -> Vector3:
	var fwd: Vector3 = [Vector3.BACK, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD][a.row]
	return a.get_pos() + HAND + fwd * (HAND_REACH + push)


# ------------------------------------------------------------------ 气浪

func ring(pos: Vector3, color: String, size: float, sec: float) -> void:
	var m := _shader_mat("stage_ring", {"ring_color": (COLORS[color] as Array)[0], "seed": _t * 3.1, "px_count": size * 2.0 / PX})
	var p := PlaneMesh.new()
	p.size = Vector2.ONE * size * 2.0
	var r := _root("Ring", pos + Vector3(0.0, 0.05, 0.0))
	_mesh(r, p, m, Vector3.ZERO)
	var l := _light(r, (COLORS[color] as Array)[3], size, Vector3(0.0, 0.5, 0.0))
	_rings.append({"root": r, "mat": m, "light": l, "t": 0.0, "sec": maxf(sec, 0.05)})


# ------------------------------------------------------------------ 对撞

## a、b 两人隔空对掌。size 是粗细，镜头远就写大一点。at 是撞在哪：0 贴着 a，1 贴着 b；再写一次（人和顺序不变）就在 sec 秒里推过去，颜色和粗细以第一次为准
func clash(a: CutsceneActor, b: CutsceneActor, colors: Array, at: float, sec: float, size: float = 1.0) -> void:
	if not _clash.is_empty() and _clash["a"] == a and _clash["b"] == b:
		_clash.merge({"from": _clash["at"], "goal": at, "t": 0.0, "sec": sec}, true)
		if sec <= 0.0:
			settle()
		return
	end_clash()
	var r := _root("Clash", Vector3.ZERO)
	var ca: Array = COLORS[str(colors[0])]
	var cb: Array = COLORS[str(colors[1])]
	var left := ca if a.get_pos().x <= b.get_pos().x else cb
	var right := cb if left == ca else ca
	var beams: Array = []
	for i in range(4): # 每边一粗一细两层，细的快一点、错开一点，看着是气不是带子
		var c: Array = ca if i % 2 == 0 else cb
		var m := _shader_mat("stage_qi", {"core_color": c[0], "body_color": c[1], "edge_color": c[2], "seed": 3.0 + i * 5.7})
		beams.append([_quad(r, Vector2.ONE, m, Vector3.ZERO), m, i % 2 == 0, 1.0 if i < 2 else 0.55])
	var blast := _shader_mat("stage_burst", {"left_color": left[1], "right_color": right[1], "px_count": BLAST * size / PX})
	var core := _quad(r, Vector2.ONE * BLAST * size, blast, Vector3.ZERO)
	var sparks := [
		_sparks(r, Vector3.ZERO, right[1], 70, 0.8, Vector3(-0.6, 0.5, 0.2), 62.0, Vector2(1.6, 5.0), 4.0, 1.4),
		_sparks(r, Vector3.ZERO, left[1], 70, 0.8, Vector3(0.6, 0.5, 0.2), 62.0, Vector2(1.6, 5.0), 4.0, 1.4),
	]
	var dust := _sparks(r, Vector3.ZERO, Color(0.78, 0.86, 0.94), 60, 0.9, Vector3(1.0, 0.0, 0.0), 180.0, Vector2(3.0, 6.0), 0.0, 1.6)
	dust.flatness = 0.92 # 地上的浮雪被风推着往外跑
	for s: CPUParticles3D in sparks + [dust]:
		s.initial_velocity_min *= size
		s.initial_velocity_max *= size
	_clash = {"root": r, "size": size, "a": a, "b": b, "beams": beams, "blast": blast, "core": core, "sparks": sparks, "dust": dust,
		"la": _light(r, ca[3], 6.5 * size, Vector3.ZERO), "lb": _light(r, cb[3], 6.5 * size, Vector3.ZERO), "lc": _light(r, Color(0.95, 0.96, 1.0), 9.0 * size, Vector3.ZERO, true),
		"at": at, "from": at, "goal": at, "t": 0.0, "sec": 0.0, "age": 0.0, "wave": 0.0}
	_pose_clash()


## 正在推、正在攒的，一步到位（跳过时用）
func settle() -> void:
	for g: Dictionary in _gathers.values():
		g["t"] = g["sec"]
	if not _clash.is_empty():
		_clash["at"] = _clash["goal"]
		_clash["sec"] = 0.0
		_pose_clash()


func end_clash() -> void:
	if not _clash.is_empty():
		_drop(_clash["root"])
		_clash = {}


func clash_on() -> bool:
	return not _clash.is_empty()


func fx_count() -> int:
	return get_child_count()


## 对撞顶着的时候，镜头跟着轻轻发抖
func rumble() -> float:
	return 0.0 if _clash.is_empty() else 0.010


func _pose_clash() -> void:
	var pa := _hand(_clash["a"], 0.0)
	var pb := _hand(_clash["b"], 0.0)
	var grow := smoothstep(0.0, 0.30, float(_clash["age"]))
	var u := clampf(float(_clash["at"]) + sin(_t * 9.0) * 0.012 + sin(_t * 23.0) * 0.008, 0.08, 0.92)
	var meet := pa.lerp(pb, u)
	var tight := 1.0 + 0.10 * sin(_t * 17.0) + 0.06 * sin(_t * 41.0)
	for bm: Array in _clash["beams"]:
		var mi := bm[0] as MeshInstance3D
		var from := pa if bm[2] else pb
		var to := from.lerp(meet, grow)
		var len_x := maxf(absf(to.x - from.x), 0.02)
		var tall := 0.95 * float(bm[3]) * float(_clash["size"])
		mi.scale = Vector3(len_x if bm[2] == (pb.x >= pa.x) else -len_x, tall, 1.0) # UV.x 从掌心往外走
		mi.global_position = (from + to) * 0.5 + Vector3(0.0, 0.0, 0.03 if float(bm[3]) < 1.0 else 0.0)
		(bm[1] as ShaderMaterial).set_shader_parameter("px_count", Vector2(maxf(roundf(len_x / PX), 1.0), roundf(tall / PX)))
		(bm[1] as ShaderMaterial).set_shader_parameter("power", grow * tight)
	(_clash["core"] as Node3D).global_position = meet + Vector3(0.0, 0.0, 0.06)
	(_clash["blast"] as ShaderMaterial).set_shader_parameter("power", grow * tight * 1.1)
	for s: CPUParticles3D in _clash["sparks"]:
		s.global_position = meet
		s.emitting = grow > 0.6
	(_clash["dust"] as Node3D).global_position = Vector3(meet.x, (_clash["a"] as CutsceneActor).get_pos().y + 0.06, meet.z)
	var k := grow * (0.86 + 0.20 * sin(_t * 19.0) + 0.14 * sin(_t * 31.0 + 1.0))
	(_clash["la"] as OmniLight3D).global_position = pa.lerp(meet, 0.6) + Vector3(0.0, 0.10, 0.70)
	(_clash["la"] as OmniLight3D).light_energy = 1.7 * k * (1.35 - u * 0.5)
	(_clash["lb"] as OmniLight3D).global_position = pb.lerp(meet, 0.6) + Vector3(0.0, 0.10, 0.70)
	(_clash["lb"] as OmniLight3D).light_energy = 1.7 * k * (0.85 + u * 0.5)
	(_clash["lc"] as OmniLight3D).global_position = meet + Vector3(0.0, 0.15, 0.12)
	(_clash["lc"] as OmniLight3D).light_energy = 0.75 * k


# ------------------------------------------------------------------ 每帧

func advance(delta: float) -> void:
	_t += delta
	for id: String in _gathers.keys(): # 人半路撤了，光也跟着撤
		if not is_instance_valid(_gathers[id]["who"]):
			release(id)
	if not _clash.is_empty() and not (is_instance_valid(_clash["a"]) and is_instance_valid(_clash["b"])):
		end_clash()
	for f: Dictionary in _fires.values():
		var s := float(f["seed"])
		(f["light"] as OmniLight3D).light_energy = float(f["energy"]) * (0.86 + 0.16 * sin(_t * 8.1 + s) + 0.12 * sin(_t * 13.7 + s * 2.0) + 0.06 * sin(_t * 29.0 + s))
	for g: Dictionary in _gathers.values():
		g["t"] = float(g["t"]) + delta
		var u := smoothstep(0.0, 1.0, minf(1.0, float(g["t"]) / float(g["sec"])))
		(g["root"] as Node3D).global_position = _hand(g["who"], -0.10)
		(g["orb"] as ShaderMaterial).set_shader_parameter("power", 0.25 + 0.75 * u)
		(g["light"] as OmniLight3D).light_energy = 2.4 * u * (0.9 + 0.18 * sin(_t * 21.0))
	for i in range(_rings.size() - 1, -1, -1):
		var r := _rings[i]
		r["t"] = float(r["t"]) + delta / float(r["sec"])
		if float(r["t"]) >= 1.0:
			_drop(r["root"])
			_rings.remove_at(i)
			continue
		var e := 1.0 - pow(1.0 - float(r["t"]), 2.4)
		(r["mat"] as ShaderMaterial).set_shader_parameter("t", e)
		(r["light"] as OmniLight3D).light_energy = 1.4 * (1.0 - e)
	if _clash.is_empty():
		return
	_clash["age"] = float(_clash["age"]) + delta
	if float(_clash["sec"]) > 0.0:
		_clash["t"] = minf(1.0, float(_clash["t"]) + delta / float(_clash["sec"]))
		_clash["at"] = lerpf(_clash["from"], _clash["goal"], smoothstep(0.0, 1.0, _clash["t"]))
	_clash["wave"] = float(_clash["wave"]) - delta
	if float(_clash["wave"]) <= 0.0: # 顶着的时候，气浪一圈接一圈往外推
		_clash["wave"] = 0.75
		var c := (_clash["dust"] as Node3D).global_position
		ring(Vector3(c.x, c.y - 0.06, c.z), "white", 4.6 * float(_clash["size"]), 1.1)
	_pose_clash()


func _drop(n: Node) -> void:
	remove_child(n)
	n.free()


func clear() -> void:
	_fires.clear()
	_gathers.clear()
	_rings.clear()
	_clash = {}
	for n in get_children():
		_drop(n)
