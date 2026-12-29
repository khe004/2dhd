class_name QiOrbFx
extends Node3D

## 斗气：一层薄薄的气泡把人罩住，平时很淡，隔一会儿亮一下（看板 #136）。
## 给某门武学、某个门派专属的增益用，泛用的走 boon_fx.gd。
## 身上有几种就叠几种，但始终是一个球：花纹轮流亮，再有几根气丝窜到球外。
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
const SIZE := 0.53 # 球的半径、球心高度是头顶血条那么高的几成：刚好把人罩住，下半截没进地里
const HEART := 0.43
const MIN_TALL := 62.0 # 矮的野兽身子长，球不能再小
const FADE_SPEED := 3.0
const MAX_STACK := 3 # 着色器里就这么多格
const TURN_SEC := 1.7 # 叠着的时候，每种轮到自己亮多久
const OFF_TURN := 0.30 # 没轮到的留几成

var styles: Array[String] = [] # 身上有哪几种，空的就收掉
var _shown: Array[String] = [] # 现在画的是哪几种
var _seen: Array[float] = [] # 每种现在多浓：后加的慢慢显出来
var _stray := 0.0
var _strength := 0.0
var _layers: Array[MeshInstance3D] = []
var _t := 0.0


## 第 t 秒闪到多亮，0 到 1
static func flash_at(id: String, t: float) -> float:
	var s: Dictionary = STYLES[id]
	var period: float = s["period"]
	var at := fposmod(t, period)
	var lit := 0.0
	if (s["beat"] as Array).is_empty():
		lit = 0.5 - 0.5 * cos(at / period * TAU)
	for b: Array in s["beat"]:
		var since := fposmod(at - float(b[0]), period)
		var up: float = s["rise"]
		var rise := smoothstep(0.0, up, since)
		lit = maxf(lit, float(b[1]) * rise * exp(-maxf(0.0, since - up) / float(s["fade"])))
	return lerpf(float(s["low"]), 1.0, lit)


## 叠了 n 种时，第 i 种这会儿轮到几成
static func turn_at(i: int, n: int, t: float) -> float:
	if n < 2:
		return 1.0
	var off := absf(fposmod(t / TURN_SEC - float(i) + float(n) * 0.5, float(n)) - float(n) * 0.5) # 离自己那一轮的正中多远
	return lerpf(1.0, OFF_TURN, smoothstep(0.30, 0.80, off))


func _process(delta: float) -> void:
	_t += delta
	var want: Array[String] = styles.slice(0, MAX_STACK)
	for i in range(_shown.size() - 1, -1, -1): # 没了的先淡出，淡完再腾出格子
		var here := want.has(_shown[i])
		_seen[i] = move_toward(_seen[i], 1.0 if here else 0.0, delta * FADE_SPEED)
		if not here and _seen[i] <= 0.0:
			_shown.remove_at(i)
			_seen.remove_at(i)
	for id in want:
		if not _shown.has(id) and _shown.size() < MAX_STACK:
			_shown.append(id)
			_seen.append(0.0)
	_strength = move_toward(_strength, 0.0 if want.is_empty() else 1.0, delta * FADE_SPEED)
	_stray = move_toward(_stray, 1.0 if want.size() > 1 else 0.0, delta * FADE_SPEED)
	if _layers.is_empty() and not _shown.is_empty():
		_build()
	for m in _layers:
		m.visible = _strength > 0.0 and not _shown.is_empty()
	if not _shown.is_empty():
		_dress()


func _build() -> void:
	var unit := get_parent() as BattleUnit
	var tall := maxf(MIN_TALL, (unit.get_head_world_pos().y - unit.position.y) / BattleUnit.PIXEL_SIZE)
	for which in range(3):
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/qi_orb.gdshader") as Shader
		mat.set_shader_parameter("radius", tall * SIZE)
		mat.set_shader_parameter("heart", tall * HEART)
		# 身前那层要大一圈，气丝会窜到球外
		_layers.append(StatusFx.add_quad(self, mat, which, Vector2.ONE * ceilf(tall * SIZE * (3.5 if which == 1 else 2.2))))


func _dress() -> void:
	var p := {"pattern": [], "light": [], "film": [], "second": [], "flow": [], "lit": []}
	var shell := 0.0
	for i in range(MAX_STACK):
		var on := i < _shown.size()
		var s: Dictionary = STYLES[_shown[i] if on else _shown[0]]
		var lit := flash_at(_shown[i], _t) * turn_at(i, _shown.size(), _t) * _seen[i] if on else 0.0
		shell = maxf(shell, lit)
		p["lit"].append(lit)
		p["pattern"].append(s["pattern"])
		p["flow"].append(s["flow"])
		for k: String in ["light", "film", "second"]:
			var c: Color = s[k]
			p[k].append(Vector3(c.r, c.g, c.b))
	for m in _layers:
		var mat := m.material_override as ShaderMaterial
		for k: String in p:
			mat.set_shader_parameter(k, p[k])
		mat.set_shader_parameter("count", _shown.size())
		mat.set_shader_parameter("shell", shell)
		mat.set_shader_parameter("stray", _stray)
		mat.set_shader_parameter("strength", _strength)
