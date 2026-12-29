class_name BoonFx
extends Node3D

## 正面状态：脚下一圈光环，身边漂着东西（看板 #136）。形式都一样，靠颜色和漂浮物认。挂在 BattleUnit 底下。
## 刚得到或又加了一层时亮足，过几秒收成淡的一圈。同时有几样就轮流亮，一次只有一圈。
## 运功自己有一套气光（qi_aura_vfx.gd），不归这里。

const KINDS := {"guard": 0, "heal": 1, "qinggong": 2, "taiji": 3, "sword_qi": 4, "fist_force": 5, "charge": 6, "rage": 7}
const COLORS := { # [亮的, 深的]，屏幕上看到的颜色
	"guard": [Color(1.0, 0.95, 0.76), Color(0.87, 0.68, 0.32)],
	"heal": [Color(0.86, 1.0, 0.90), Color(0.33, 0.74, 0.50)],
	"qinggong": [Color(0.90, 1.0, 0.99), Color(0.36, 0.74, 0.76)],
	"taiji": [Color(0.95, 0.99, 1.0), Color(0.28, 0.52, 0.66)],
	"sword_qi": [Color(0.90, 0.94, 1.0), Color(0.42, 0.50, 0.86)],
	"fist_force": [Color(1.0, 0.90, 0.74), Color(0.74, 0.48, 0.26)],
	"charge": [Color(1.0, 0.88, 0.62), Color(0.95, 0.50, 0.20)],
	"rage": [Color(1.0, 0.72, 0.56), Color(0.80, 0.16, 0.12)],
}
const BODY_PX := Vector2(96.0, 96.0)
const RING_PX := Vector2(96.0, 96.0)
const BRIGHT_SEC := 2.6 # 亮足多久
const REST_STRENGTH := 0.5 # 之后留多浓
const TURN_SEC := 2.4
const FADE_SPEED := 3.5
const HEAL_SEC := 2.4 # 回血回气是一下子的事，亮这么久就收
const HEAL_MIN := 0.05 # 一次回满血（真气）的这么多才亮，每回合的小回复不算

var unit: BattleUnit
var _layers: Dictionary = {}
var _seen: Dictionary = {} # 状态 -> 现在多浓
var _had: Dictionary = {} # 状态 -> 上一帧几层
var _born: Dictionary = {} # 状态 -> 什么时候亮起来的
var _heal_left := 0.0
var _t := 0.0


func _ready() -> void:
	unit = get_parent() as BattleUnit
	unit.healed.connect(func() -> void:
		_heal_left = HEAL_SEC
		_born["heal"] = _t)


## 身上现在有哪几样正面状态 -> 几层（几回合）
static func active(u: BattleUnit) -> Dictionary:
	var out := {}
	if not u.is_alive:
		return out
	if u.taiji > 0:
		out["taiji"] = u.taiji
	if u.guard_turns > 0:
		out["guard"] = u.guard_turns
	if u.qinggong_buff_turns > 0:
		out["qinggong"] = u.qinggong_buff_turns
	if u.sword_qi > 0:
		out["sword_qi"] = u.sword_qi
	if u.fist_force > 0:
		out["fist_force"] = u.fist_force
	if u.next_hit_bonus > 0.0:
		out["charge"] = 1
	if u.raging:
		out["rage"] = 1
	return out


## 这会儿该亮哪一样，空串是都不亮
func showing() -> String:
	if unit.is_alive and _heal_left > 0.0:
		return "heal"
	var on := active(unit)
	for id: String in on: # 刚得到的先亮
		if _t - float(_born.get(id, -99.0)) < BRIGHT_SEC:
			return id
	return "" if on.is_empty() else str(on.keys()[int(_t / TURN_SEC) % on.size()])


func _process(delta: float) -> void:
	_t += delta
	_heal_left = maxf(0.0, _heal_left - delta)
	var on := active(unit)
	for id: String in on:
		if int(on[id]) > int(_had.get(id, 0)):
			_born[id] = _t
	_had = on
	var now := showing()
	if now != "" and not _layers.has(now):
		_layers[now] = [_layer(now, 0), _layer(now, 1), _layer(now, 2)]
		_seen[now] = 0.0
	for id: String in _layers:
		var age := _t - float(_born.get(id, 0.0))
		_seen[id] = move_toward(float(_seen[id]), 1.0 if id == now else 0.0, delta * FADE_SPEED)
		var settle := lerpf(1.0, REST_STRENGTH, smoothstep(BRIGHT_SEC, BRIGHT_SEC + 1.0, age))
		for m: MeshInstance3D in _layers[id]:
			m.visible = float(_seen[id]) > 0.0
			var mat := m.material_override as ShaderMaterial
			mat.set_shader_parameter("strength", float(_seen[id]) * settle)
			mat.set_shader_parameter("grow", ease(clampf(age / 0.45, 0.0, 1.0), 0.4))
			mat.set_shader_parameter("age", age)


func _layer(id: String, which: int) -> MeshInstance3D:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/status_boon.gdshader") as Shader
	mat.set_shader_parameter("kind", KINDS[id])
	for i in range(2):
		var c: Color = COLORS[id][i]
		mat.set_shader_parameter(["pale", "deep"][i], Vector3(c.r, c.g, c.b))
	return StatusFx.add_quad(self, mat, which, RING_PX if which == 2 else BODY_PX)
