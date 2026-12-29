class_name StatusFx
extends Node3D

## 身上带着状态时，脚下和下半身一直有的效果（看板 #136）。挂在 BattleUnit 底下，自己看它的状态。
## 最多同时画两样；再多就轮流换，免得盖住人。

const KINDS := {"burn": 0, "poison": 1, "frost": 2, "bleed": 3, "taiji": 4}
const SHOWN := 2
const TURN_SEC := 1.8 # 超过两样时多久换一次
const FADE_SPEED := 4.0
const BODY_PX := Vector2(64.0, 48.0)
const GROUND_PX := Vector2(60.0, 60.0)
const FLAME_PX := Vector2(80.0, 88.0)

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
			_layers[id] = [_flame(false), _flame(true)] if id == "burn" else [_layer(id, true), _layer(id, false)]
			_seen[id] = 0.0
	for id: String in _layers:
		_seen[id] = move_toward(float(_seen[id]), 1.0 if on.has(id) else 0.0, delta * FADE_SPEED)
		for m: MeshInstance3D in _layers[id]:
			m.visible = float(_seen[id]) > 0.0
			(m.material_override as ShaderMaterial).set_shader_parameter("strength", _seen[id])


func _layer(id: String, upright: bool) -> MeshInstance3D:
	var q := QuadMesh.new()
	var grain := BODY_PX if upright else GROUND_PX
	q.size = grain * BattleUnit.PIXEL_SIZE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/status_fx.gdshader") as Shader
	mat.set_shader_parameter("kind", KINDS[id])
	mat.set_shader_parameter("upright", 1.0 if upright else 0.0)
	mat.set_shader_parameter("px", grain)
	mat.set_shader_parameter("seed", float(unit.get_instance_id() % 97))
	mat.render_priority = 2 if upright else 1
	var m := _mesh(q, mat)
	if upright:
		m.position.y = q.size.y * 0.5
	else:
		m.rotation.x = -PI * 0.5
		m.position.y = 0.035
	return m


## 灼烧单独一套柔边的火：身后一层、身前一层，把人裹在中间
func _flame(front: bool) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = FLAME_PX * BattleUnit.PIXEL_SIZE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/status_flame.gdshader") as Shader
	mat.set_shader_parameter("front", 1.0 if front else 0.0)
	mat.set_shader_parameter("px", FLAME_PX)
	mat.set_shader_parameter("seed", float(unit.get_instance_id() % 97))
	mat.render_priority = 2 if front else -1
	var m := _mesh(q, mat)
	m.position.y = q.size.y * 0.5
	return m


func _mesh(q: QuadMesh, mat: ShaderMaterial) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = q
	m.material_override = mat
	m.layers = WaterSystem.LAYER_ABOVE_WATER
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	return m
