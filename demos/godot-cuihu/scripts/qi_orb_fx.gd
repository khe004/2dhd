class_name QiOrbFx
extends Node3D

## 斗气：一个气球把人裹住，一闪一闪（看板 #136）。给某门武学、某个门派专属的增益用，泛用的走 boon_fx.gd。
## 换样子只改 STYLES：颜色、花纹、闪动的节奏。现在只有样板，还没接到招式上，等 Kai 点头。

## beat 是一轮闪动里每一下在第几秒、多亮；period 一轮多长；fade 每一下多久暗下去；low 不闪时留多亮。
## beat 空着就是慢慢一涨一落，像呼吸。
const STYLES := {
	"chunyang": { # 纯阳功：赤金的火，心跳一样连着两下
		"core": Color(1.0, 0.95, 0.74), "mid": Color(1.0, 0.63, 0.22), "edge": Color(0.88, 0.27, 0.10), "second": Color(0.88, 0.27, 0.10),
		"pattern": 0, "flow": 1.25, "lick": 1.0,
		"period": 1.25, "beat": [[0.0, 1.0], [0.26, 0.72]], "fade": 0.26, "low": 0.18,
	},
	"taiji": { # 太极功：一白一青两股气对着绕，像呼吸
		"core": Color(1.0, 1.0, 1.0), "mid": Color(0.88, 0.97, 0.99), "edge": Color(0.44, 0.70, 0.80), "second": Color(0.15, 0.35, 0.48),
		"pattern": 1, "flow": 0.75, "lick": 0.22,
		"period": 3.2, "beat": [], "fade": 0.0, "low": 0.22,
	},
}
const SIZE := 0.52 # 球的半径是头顶血条那么高的几成：正好连头带脚罩住
const MIN_RADIUS := 36.0 # 矮的野兽身子长，球不能再小
const RISE_SEC := 0.10 # 每一下亮起来多快
const FADE_SPEED := 3.0

var style := "" # 空串是收掉
var _shown := "" # 现在画的是哪一种
var _strength := 0.0
var _layers: Array[MeshInstance3D] = []
var _t := 0.0


## 第 t 秒闪到多亮，0 到 1
static func flash_at(id: String, t: float) -> float:
	var s: Dictionary = STYLES[id]
	var period: float = s["period"]
	var low: float = s["low"]
	var at := fposmod(t, period)
	var lit := 0.0
	if (s["beat"] as Array).is_empty():
		lit = 0.5 - 0.5 * cos(at / period * TAU)
	for b: Array in s["beat"]:
		var since := fposmod(at - float(b[0]), period)
		var rise := smoothstep(0.0, RISE_SEC, since)
		lit = maxf(lit, float(b[1]) * rise * exp(-maxf(0.0, since - RISE_SEC) / float(s["fade"])))
	return lerpf(low, 1.0, lit)


func _process(delta: float) -> void:
	_t += delta
	if style != _shown: # 先收旧的，再亮新的
		_strength = move_toward(_strength, 0.0, delta * FADE_SPEED)
		if _strength <= 0.0:
			_shown = style
			_t = 0.0
			if _shown != "":
				_dress(STYLES[_shown])
	else:
		_strength = move_toward(_strength, 1.0 if _shown != "" else 0.0, delta * FADE_SPEED)
	for m in _layers:
		m.visible = _shown != "" and _strength > 0.0
		if m.visible:
			var mat := m.material_override as ShaderMaterial
			mat.set_shader_parameter("strength", _strength)
			mat.set_shader_parameter("flash", flash_at(_shown, _t))


func _dress(s: Dictionary) -> void:
	if _layers.is_empty():
		var unit := get_parent() as BattleUnit
		var tall := (unit.get_head_world_pos().y - unit.position.y) / BattleUnit.PIXEL_SIZE
		var radius := roundf(maxf(MIN_RADIUS, tall * SIZE))
		for which in range(3):
			var mat := ShaderMaterial.new()
			mat.shader = load("res://shaders/qi_orb.gdshader") as Shader
			mat.set_shader_parameter("radius", radius)
			_layers.append(StatusFx.add_quad(self, mat, which, Vector2.ONE * radius * (2.4 if which == 2 else 3.2)))
	for m in _layers:
		var mat := m.material_override as ShaderMaterial
		for k: String in ["core", "mid", "edge", "second"]:
			var c: Color = s[k]
			mat.set_shader_parameter(k, Vector3(c.r, c.g, c.b))
		for k: String in ["pattern", "flow", "lick"]:
			mat.set_shader_parameter(k, s[k])
