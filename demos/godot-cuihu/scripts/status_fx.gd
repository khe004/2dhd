class_name StatusFx
extends Node3D

## 身上带着状态时，裹在身上的效果（看板 #136）。挂在 BattleUnit 底下，自己看它的状态。
## 最多同时画两样；再多就轮流换，免得盖住人。

const KINDS := {"burn": 0, "poison": 1, "frost": 2, "bleed": 3, "taiji": 4}
const SHOWN := 2
const TURN_SEC := 1.8 # 超过两样时多久换一次
const FADE_SPEED := 4.0
const BODY_PX := Vector2(80.0, 88.0)
const GROUND_PX := Vector2(60.0, 60.0)

var unit: BattleUnit
var _layers: Dictionary = {} # 状态 -> 这个状态的几层
var _seen: Dictionary = {} # 状态 -> 现在多浓
var _t := 0.0


func _ready() -> void:
	unit = get_parent() as BattleUnit


static func active(u: BattleUnit) -> Array[String]:
	var out: Array[String] = []
	if not u.is_alive:
		return out
	if u.taiji > 0:
		out.append("taiji")
	for id: String in Statuses.ORDER:
		if KINDS.has(id) and Statuses.layers(u, id) > 0:
			out.append(id)
	return out


func _process(delta: float) -> void:
	_t += delta
	var on := active(unit)
	if on.size() > SHOWN:
		var first := int(_t / TURN_SEC) % on.size()
		on = [on[first], on[(first + 1) % on.size()]] as Array[String]
	for id in on:
		if not _layers.has(id):
			_layers[id] = [_layer(id, 0), _layer(id, 1)] if id == "burn" else [_layer(id, 0), _layer(id, 1), _layer(id, 2)]
			_seen[id] = 0.0
	for id: String in _layers:
		_seen[id] = move_toward(float(_seen[id]), 1.0 if on.has(id) else 0.0, delta * FADE_SPEED)
		for m: MeshInstance3D in _layers[id]:
			m.visible = float(_seen[id]) > 0.0
			(m.material_override as ShaderMaterial).set_shader_parameter("strength", _seen[id])


## which：0 身后，1 身前，2 贴地
func _layer(id: String, which: int) -> MeshInstance3D:
	var q := QuadMesh.new()
	var grain := GROUND_PX if which == 2 else BODY_PX
	q.size = grain * BattleUnit.PIXEL_SIZE
	var mat := ShaderMaterial.new()
	if id == "burn":
		mat.shader = load("res://shaders/status_flame.gdshader") as Shader
		mat.set_shader_parameter("front", float(which))
	else:
		mat.shader = load("res://shaders/status_fx.gdshader") as Shader
		mat.set_shader_parameter("kind", KINDS[id])
		mat.set_shader_parameter("layer", which)
	mat.set_shader_parameter("px", grain)
	mat.set_shader_parameter("seed", float(unit.get_instance_id() % 97))
	mat.render_priority = [-1, 2, -2][which]
	var m := MeshInstance3D.new()
	m.mesh = q
	m.material_override = mat
	m.layers = WaterSystem.LAYER_ABOVE_WATER
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if which == 2:
		m.rotation.x = -PI * 0.5
		m.position.y = 0.035
	else:
		m.position.y = q.size.y * 0.5
	add_child(m)
	return m
