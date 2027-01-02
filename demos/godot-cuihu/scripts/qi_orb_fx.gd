class_name QiOrbFx
extends Node3D

## 斗气：一层薄薄的气泡把人罩住，平时很淡，隔一会儿亮一下（看板 #136）。
## 给某门武学、某个门派专属的增益用，泛用的走 boon_fx.gd。
## 身上有几种就叠几种，但始终是一个球：花纹轮流亮，再有几根气丝窜到球外。
## 换样子只改 STYLES：颜色、花纹、闪动的节奏。哪门内功用哪种在 BY_ART：运起功来就亮，增益散了就收。

## beat 是一轮闪动里每一下在第几秒、多亮；period 一轮多长；rise、fade 每一下亮起来、暗下去要多久；low 不闪时留多亮。
## beat 空着就是慢慢一涨一落，像呼吸。
## motion 是两种风格：0 原地闪动；1 亮光在球面上左右、上下游走，roam 是走多快，这时不看 beat。
const STYLES := {
	"chunyang": { # 纯阳功：淡金，火丝往上飘，心跳一样一强一弱两下
		"light": Color(1.0, 0.93, 0.62), "film": Color(0.98, 0.78, 0.32), "second": Color(0.98, 0.78, 0.32),
		"pattern": 0, "flow": 1.0, "motion": 0, "roam": 0.0,
		"period": 3.0, "beat": [[0.3, 1.0], [1.2, 0.55]], "rise": 0.35, "fade": 0.28, "low": 0.16,
	},
	"taiji": { # 太极功：青白，一白一青两股长丝对着绕，亮光绕着球游走
		"light": Color(0.90, 1.0, 0.98), "film": Color(0.55, 0.88, 0.86), "second": Color(0.16, 0.52, 0.60),
		"pattern": 1, "flow": 0.8, "motion": 1, "roam": 1.7,
		"period": 4.0, "beat": [], "rise": 0.0, "fade": 0.0, "low": 0.16,
	},
	"triad_guiyuan": { # 归元：素白一层，往里收，像慢慢吸气
		"light": Color(1.0, 1.0, 0.97), "film": Color(0.86, 0.91, 0.92), "second": Color(0.86, 0.91, 0.92),
		"pattern": 2, "flow": 1.0, "motion": 0, "roam": 0.0,
		"period": 4.6, "beat": [], "rise": 0.0, "fade": 0.0, "low": 0.55,
	},
	"triad_taiji": { # 太极：一白一墨两股气慢慢转
		"light": Color(1.0, 1.0, 0.97), "film": Color(0.72, 0.78, 0.80), "second": Color(0.07, 0.09, 0.11),
		"pattern": 3, "flow": 1.0, "motion": 0, "roam": 0.0,
		"period": 5.2, "beat": [], "rise": 0.0, "fade": 0.0, "low": 0.75,
	},
	"triad_wuji": { # 无极：亮环一圈圈往外荡
		"light": Color(0.96, 0.98, 1.0), "film": Color(0.66, 0.80, 0.92), "second": Color(0.66, 0.80, 0.92),
		"pattern": 4, "flow": 1.0, "motion": 0, "roam": 0.0,
		"period": 2.4, "beat": [], "rise": 0.0, "fade": 0.0, "low": 0.70,
	},
}
## 只为看颜色备的几种，先不定归哪门武学：亮边、薄膜、另一股丝、花纹、一轮几秒
const TINTS := {
	"jade": [Color(0.86, 1.0, 0.74), Color(0.42, 0.80, 0.36), Color(0.22, 0.58, 0.30), 0, 3.4],
	"azure": [Color(0.80, 0.92, 1.0), Color(0.32, 0.58, 0.95), Color(0.20, 0.36, 0.85), 0, 3.1],
	"violet": [Color(0.94, 0.84, 1.0), Color(0.66, 0.42, 0.92), Color(0.46, 0.24, 0.76), 1, 4.4],
	"rose": [Color(1.0, 0.86, 0.92), Color(0.95, 0.46, 0.66), Color(0.80, 0.26, 0.48), 1, 3.7],
	"ember": [Color(1.0, 0.86, 0.66), Color(0.96, 0.44, 0.20), Color(0.80, 0.24, 0.12), 0, 2.8],
	"silver": [Color(1.0, 1.0, 1.0), Color(0.80, 0.84, 0.90), Color(0.56, 0.60, 0.70), 1, 4.1],
	"indigo": [Color(0.82, 0.84, 1.0), Color(0.36, 0.36, 0.86), Color(0.22, 0.20, 0.60), 0, 3.6],
}
const BY_ART := {InnerArts.CHUNYANG: "chunyang", InnerArts.TAIJI: "taiji"} # 前台内功 -> 用哪种
const GROUP := "qi_orbs"
const CROWD := 9 # 场上有这么多个球时淡到底
const CROWD_LOW := 0.78 # 淡到底还剩几成
const SIZE := 0.53 # 球的半径、球心高度是头顶血条那么高的几成：刚好把人罩住，下半截没进地里
const HEART := 0.43
const MIN_TALL := 62.0 # 矮的野兽身子长，球不能再小
const FADE_SPEED := 3.0
const MAX_STACK := 3 # 着色器里就这么多格
const TURN_SEC := 1.7 # 叠着的时候，每种轮到自己亮多久
const OFF_TURN := 0.30 # 没轮到的留几成

var forced := false # 录像时自己指定 styles，不看身上的内功
var styles: Array[String] = [] # 身上有哪几种，空的就收掉
var _shown: Array[String] = [] # 现在画的是哪几种
var _seen: Array[float] = [] # 每种现在多浓：后加的慢慢显出来
var _stray := 0.0
var _strength := 0.0
var _layers: Array[MeshInstance3D] = []
var _t := 0.0
var _dressed: Array[String] = [] # 颜色、花纹已经送进着色器的是哪几种
static var _looks: Dictionary = {}


## 马上收掉，不慢慢淡
func reset() -> void:
	styles.clear()
	_shown.clear()
	_seen.clear()
	_strength = 0.0
	_stray = 0.0
	for m in _layers:
		m.visible = false


## u 身上这会儿该有哪几种
static func active(u: BattleUnit) -> Array[String]:
	var out: Array[String] = []
	if u.is_alive and u.qi_buff_turns > 0 and BY_ART.has(u.front_art):
		out.append(BY_ART[u.front_art])
	return out


## 运完功之后，原来那层气光留几成：有球的让给球
static func aura_share(u: BattleUnit) -> float:
	return 0.0 if BY_ART.has(u.front_art) else 1.0


static func look(id: String) -> Dictionary:
	if STYLES.has(id):
		return STYLES[id]
	if _looks.has(id):
		return _looks[id]
	var c: Array = TINTS[id]
	var s: Dictionary = (STYLES["taiji" if c[3] == 1 else "chunyang"] as Dictionary).duplicate()
	s.merge({"light": c[0], "film": c[1], "second": c[2], "period": c[4], "roam": 6.5 / float(c[4])}, true)
	_looks[id] = s
	return s


## 场上有 n 个球时，每个剩几成：人越多越淡，不然叠成一片
static func crowd_at(n: int) -> float:
	return lerpf(1.0, CROWD_LOW, clampf(float(n - 2) / float(CROWD - 2), 0.0, 1.0))


func _enter_tree() -> void:
	_t = float(get_tree().get_node_count_in_group(GROUP)) * 1.37 # 各亮各的，不一起闪
	add_to_group(GROUP)
	add_to_group(StatusFx.GROUP)


## 第 t 秒闪到多亮，0 到 1
static func flash_at(id: String, t: float) -> float:
	var s := look(id)
	var period: float = s["period"]
	var at := fposmod(t, period)
	var lit := 0.0
	if int(s["motion"]) == 1:
		return 0.90 + 0.10 * sin(at / period * TAU)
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
	if not is_visible_in_tree():
		return
	_t += delta
	if not forced:
		styles = active(get_parent() as BattleUnit)
	if styles.is_empty() and _shown.is_empty() and _strength <= 0.0:
		return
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
	var lively := 0
	for o in get_tree().get_nodes_in_group(GROUP):
		if (o as QiOrbFx).is_visible_in_tree() and not (o as QiOrbFx).styles.is_empty():
			lively += 1
	_strength = move_toward(_strength, 0.0 if want.is_empty() else crowd_at(lively), delta * FADE_SPEED)
	_stray = move_toward(_stray, 1.0 if want.size() > 1 else 0.0, delta * FADE_SPEED)
	if _layers.is_empty() and not _shown.is_empty():
		_build()
	for m in _layers:
		m.visible = _strength > 0.0 and not _shown.is_empty()
	if not _shown.is_empty():
		_dress()


func _build() -> void:
	var unit := get_parent() as BattleUnit
	# 镜头抬高时人被补高了，球挂在人身上会跟着抬，这里按本来的身高做
	var tall := maxf(MIN_TALL, (unit.get_head_world_pos().y - unit.position.y) / unit.scale.y / BattleUnit.PIXEL_SIZE)
	for which in range(3):
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/qi_orb.gdshader") as Shader
		mat.set_shader_parameter("radius", tall * SIZE)
		mat.set_shader_parameter("heart", tall * HEART)
		mat.set_shader_parameter("grain", BattleUnit.PIXEL_SIZE)
		# 身前那层要大一圈，气丝会窜到球外
		_layers.append(StatusFx.add_quad(self, mat, which, Vector2.ONE * ceilf(tall * SIZE * (3.5 if which == 1 else 2.2))))
		if which < 2:
			_layers[-1].position.y = tall * HEART * BattleUnit.PIXEL_SIZE # 片子的正中就是球心


func _dress() -> void:
	var p := {"lit": []}
	var fresh := _dressed != _shown # 换了样子才重送颜色和花纹
	if fresh:
		_dressed = _shown.duplicate()
		p.merge({"pattern": [], "light": [], "film": [], "second": [], "flow": [], "motion": [], "roam": []})
	var shell := 0.0
	for i in range(MAX_STACK):
		var on := i < _shown.size()
		var s := look(_shown[i] if on else _shown[0])
		var lit := flash_at(_shown[i], _t) * turn_at(i, _shown.size(), _t) * _seen[i] if on else 0.0
		shell = maxf(shell, lit * (0.35 if int(s["motion"]) == 1 else 1.0)) # 游走的薄膜一直淡着，亮的是那团光
		p["lit"].append(lit)
		if not fresh:
			continue
		p["pattern"].append(s["pattern"])
		for k: String in ["flow", "motion", "roam"]:
			p[k].append(s[k])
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
