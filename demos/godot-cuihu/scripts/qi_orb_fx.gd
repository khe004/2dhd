class_name QiOrbFx
extends Node3D

## 斗气：一层薄薄的气泡把人罩住，平时很淡，隔一会儿亮一下（看板 #136）。
## 给某门武学、某个门派专属的增益用，泛用的走 boon_fx.gd。
## 换样子只改 STYLES：颜色、花纹、闪动的节奏。现在只有样板，还没接到招式上，等 Kai 点头。

## beat 是一轮闪动里每一下在第几秒、多亮；period 一轮多长；rise、fade 每一下亮起来、暗下去要多久；low 不闪时留多亮。
## beat 空着就是慢慢一涨一落，像呼吸。
const STYLES := {
	"chunyang": { # 纯阳功：淡金，火丝往上飘，心跳一样一强一弱两下
		"light": Color(1.0, 0.93, 0.62), "film": Color(0.98, 0.78, 0.32), "second": Color(0.98, 0.78, 0.32),
		"pattern": 0, "flow": 1.0,
		"period": 3.0, "beat": [[0.3, 1.0], [1.2, 0.55]], "rise": 0.35, "fade": 0.28, "low": 0.16,
	},
	"taiji": { # 太极功：青白，一白一青两股长丝对着绕，像呼吸
		"light": Color(0.90, 1.0, 0.98), "film": Color(0.55, 0.88, 0.86), "second": Color(0.16, 0.52, 0.60),
		"pattern": 1, "flow": 0.8,
		"period": 4.0, "beat": [], "rise": 0.0, "fade": 0.0, "low": 0.16,
	},
}
const SIZE := 0.59 # 球的半径、球心高度是头顶血条那么高的几成：比人高一点，下半截没进地里
const HEART := 0.43
const MIN_TALL := 62.0 # 矮的野兽身子长，球不能再小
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
		var up: float = s["rise"]
		var rise := smoothstep(0.0, up, since)
		lit = maxf(lit, float(b[1]) * rise * exp(-maxf(0.0, since - up) / float(s["fade"])))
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
			var lit := flash_at(_shown, _t)
			mat.set_shader_parameter("strength", _strength * lit)
			mat.set_shader_parameter("flash", lit)


func _dress(s: Dictionary) -> void:
	if _layers.is_empty():
		var unit := get_parent() as BattleUnit
		var tall := (unit.get_head_world_pos().y - unit.position.y) / BattleUnit.PIXEL_SIZE
		tall = maxf(MIN_TALL, tall)
		for which in range(3):
			var mat := ShaderMaterial.new()
			mat.shader = load("res://shaders/qi_orb.gdshader") as Shader
			mat.set_shader_parameter("radius", tall * SIZE)
			mat.set_shader_parameter("heart", tall * HEART)
			_layers.append(StatusFx.add_quad(self, mat, which, Vector2.ONE * ceilf(tall * SIZE * 2.2)))
	for m in _layers:
		var mat := m.material_override as ShaderMaterial
		for k: String in ["light", "film", "second"]:
			var c: Color = s[k]
			mat.set_shader_parameter(k, Vector3(c.r, c.g, c.b))
		for k: String in ["pattern", "flow"]:
			mat.set_shader_parameter(k, s[k])
