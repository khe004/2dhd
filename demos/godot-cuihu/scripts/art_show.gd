class_name ArtShow
extends RefCounted

## 演出里把一门武功打一遍（任务 #99）：学武功时师父打一手、主角跟着打一手。
## 动作和特效沿用战斗里那一套，只是没有对手、不算伤害。由 CutscenePlayer 的 "art" 步骤驱动。
## beats 每拍：[第几秒, 表, 列, 往前探多少, 特效, 震屏]，表留空就沿用上一拍。
## size 是特效缩到战斗里的几成，pace 是放快几倍：学武功时按长拳的体量来，不压暗、不拉远镜头（Kai 2026-12-25 定）。
## 表名按主角的写；别人没有这么细的表，拳掌都用自己的 palm 表，列号照 PALM_COLS 换。
## 剑法是六帧的刺、扫、运剑（thrust / sweep / form）；别人有六帧“扫”的，扫和运剑用它，其余退回四列的出招表

const PALM_COLS := {"taiji_a": [0, 0, 0, 0], "taiji_b": [3, 2, 1, 3]}
const FORM_TO_SWEEP: Array[int] = [0, 1, 3, 3, 4, 5]
const SWORD_TO_COMBAT := {"thrust": [0, 1, 1, 2, 2, 3], "sweep": [0, 1, 1, 2, 1, 3], "form": [0, 1, 2, 2, 2, 3]}
const SHOWS := {
	"wudang_fist": {"sec": 1.15, "beats": [[0.0, "fist", 0, 0.0], [0.16, "", 1, -0.10], [0.30, "", 2, 0.34, "fist", 0.06], [0.80, "", 3, 0.10]]},
	"cotton_palm": {"size": 0.62, "pace": 1.15, "sec": 1.75, "beats": [[0.0, "palm", 0, 0.0], [0.20, "", 1, -0.08], [0.34, "", 2, 0.30, "cotton"], [0.94, "", 2, 0.30, "cotton_burst", 0.06], [1.40, "", 3, 0.10]]},
	"tiger_claw": {"size": 0.7, "pace": 1.1, "sec": 1.75, "beats": [[0.0, "claw", 0, 0.0], [0.18, "", 1, 0.02], [0.31, "", 2, 0.30, "claw_a", 0.05], [0.52, "", 1, 0.12], [0.66, "", 2, 0.36, "claw_b", 0.05], [0.86, "", 3, 0.44, "grip", 0.06], [1.45, "", 0, 0.08]]},
	"iron_palm": {"reach": 1.5, "size": 0.45, "pace": 1.2, "sec": 2.05, "beats": [[0.0, "iron", 0, 0.0, "iron_gather"], [0.24, "", 1, -0.08, "iron_hand"], [0.64, "", 2, 0.36], [0.82, "", 2, 0.36, "iron_impact", 0.14], [1.65, "", 3, 0.10]]},
	"taiji_fist": {"size": 0.36, "pace": 1.75, "sec": 4.30, "beats": [[0.0, "taiji_a", 0, 0.0, "wheel"], [0.55, "taiji_b", 2, 0.0], [1.45, "", 1, 0.22], [2.10, "", 1, 0.22, "", 0.06], [3.35, "", 1, 0.22, "", 0.14], [3.95, "", 3, 0.0]]},
	"taiyi_sword": {"size": 0.75, "pace": 1.0, "sec": 1.0, "beats": [[0.0, "thrust", 0, 0.12], [0.14, "", 2, 0.20], [0.26, "", 3, 0.36, "flower", 0.05], [0.68, "", 5, 0.10]]},
	"liuyun_sword": {"size": 0.65, "pace": 1.1, "sec": 1.45, "beats": [[0.0, "thrust", 0, -0.12], [0.12, "", 1, -0.12], [0.23, "", 2, 0.16], [0.32, "", 3, 0.46, "cloud", 0.06], [0.78, "", 4, 0.36], [1.05, "", 5, 0.14]]},
	"liangyi_sword": {"reach": 2.05, "size": 0.5, "pace": 1.3, "sec": 2.20, "beats": [[0.0, "sweep", 0, -0.14], [0.16, "", 1, -0.14], [0.33, "", 2, 0.04], [0.42, "", 3, 0.22, "red", 0.08], [0.76, "", 4, 0.22], [1.02, "", 3, 0.30, "blue", 0.10], [1.80, "", 5, 0.12]]},
	"taiji_sword": {"reach": 1.5, "size": 0.36, "pace": 1.65, "sec": 4.0, "beats": [[0.0, "form", 0, 0.0, "disc"], [0.38, "", 1, 0.0], [0.72, "", 2, 0.0, "yang"], [1.60, "", 1, 0.0], [2.05, "", 1, 0.0, "yin"], [2.57, "", 3, 0.0, "release", 0.14], [3.10, "", 4, 0.0], [3.45, "", 5, 0.0]]},
	"zhenwu_sword": {"reach": 1.6, "size": 0.34, "pace": 1.75, "sec": 4.40, "beats": [[0.0, "form", 0, 0.0, "dipper_ground"], [0.42, "", 1, 0.0], [0.84, "", 1, 0.0, "dipper_sky"], [1.14, "", 1, 0.0, "xuanwu"], [1.94, "", 3, 0.0, "star_fall", 0.06], [2.38, "", 3, 0.0, "big_sword"], [2.68, "", 3, 0.0, "big_impact", 0.16], [3.40, "", 4, 0.0], [3.85, "", 5, 0.0]]},
	"heyun_step": {"size": 0.7, "pace": 1.0, "sec": 1.80, "move": "dash", "beats": [[0.0, "run", 6, 0.0], [0.12, "", 6, 0.0, "crane_out"], [0.36, "", 0, 0.0, "feathers"], [0.90, "", 6, 0.0], [1.02, "", 6, 0.0, "crane_back"], [1.26, "", 0, 0.0, "feathers"]]},
	"tiyun_zong": {"size": 0.7, "pace": 1.0, "sec": 1.30, "move": "climb", "beats": [[0.0, "run", 0, 0.0], [0.17, "", 6, 0.0, "step"], [0.34, "", 0, 0.0, "step"], [0.51, "", 6, 0.0, "step"], [1.0, "walk", 0, 0.0, "", 0.05]]},
	"art_wudang_chunyang": {"size": 0.7, "pace": 1.2, "sec": 2.40, "beats": [[0.0, "channel", 0, 0.0, "breaths"], [0.5, "", 1, 0.0], [1.0, "", 2, 0.0], [1.5, "", 3, 0.0], [2.0, "", 0, 0.0]]},
	"art_wudang_taiji": {"size": 0.6, "pace": 1.2, "sec": 2.60, "beats": [[0.0, "channel", 0, 0.0, "disc_small"], [0.5, "", 1, 0.0], [1.0, "", 2, 0.0, "breaths"], [1.5, "", 3, 0.0], [2.0, "", 0, 0.0]]},
}
const DASH_LEN := 2.0

var actor: CutsceneActor
var vfx: WudangSkillVFX
var on_shake: Callable = Callable()
var on_sfx: Callable = Callable()
var _show: Dictionary
var _base: Vector3
var _fwd: Vector3
var _t: float = 0.0
var _next: int = 0
var _sheet: String = ""
var _size: float = 1.0


## 主角的六帧剑法换到别人身上：返回 [表, 列]
static func sword_for_others(sheet: String, col: int, has_sweep: bool) -> Array:
	if has_sweep and sheet != "thrust":
		return ["art_sweep", col if sheet == "sweep" else FORM_TO_SWEEP[col]]
	return ["combat", int((SWORD_TO_COMBAT[sheet] as Array)[col])]


static func has_show(art: String) -> bool:
	return SHOWS.has(art)


func start(p_actor: CutsceneActor, art: String) -> void:
	actor = p_actor
	_show = SHOWS[art]
	_base = actor.get_pos()
	var d: Vector2 = [Vector2(0, 1), Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1)][actor.row]
	_fwd = Vector3(d.x, 0.0, d.y)
	_size = float(_show.get("size", 1.0))
	vfx.set_speed(float(_show.get("pace", 1.0)))
	vfx.scale = Vector3.ONE * _size # 绕着脚下缩
	vfx.position = _base * (1.0 - _size)
	vfx.ground_y = _base.y


func tick(delta: float) -> bool:
	_t += delta * float(_show.get("pace", 1.0))
	var beats: Array = _show["beats"]
	while _next < beats.size() and _t >= float(beats[_next][0]):
		_beat(beats[_next])
		_next += 1
	match str(_show.get("move", "")):
		"dash": # 闪出去，停一下，再闪回来
			actor.visible_sprite(not (_t > 0.12 and _t < 0.36 or _t > 1.02 and _t < 1.26))
			actor.set_pos(_base + _fwd * (DASH_LEN * _size if _t >= 0.24 and _t < 1.14 else 0.0))
		"climb": # 原地连踏三步，一步比一步高
			var hs: Array[float] = [0.0, 0.65, 1.25, 1.85]
			var i := int(_t / 0.17)
			var u := fmod(_t, 0.17) / 0.17
			var y := lerpf(hs[i], hs[i + 1], u) + sin(u * PI) * 0.22 if i < 3 else 1.85 * (1.0 - pow(clampf((_t - 0.51) / 0.45, 0.0, 1.0), 2.0))
			actor.set_pos(_base + Vector3.UP * y * _size)
	if _t < float(_show["sec"]):
		return false
	finish()
	return true


## 演完或者被跳过：人站回原处
func finish() -> void:
	actor.visible_sprite(true)
	actor.set_pos(_base)
	actor.set_pose("idle")


func _beat(b: Array) -> void:
	if str(b[1]) != "":
		_sheet = str(b[1])
	actor.show_art(_sheet, int(b[2]))
	if not _show.has("move"):
		actor.set_pos(_base + _fwd * float(b[3]))
	if b.size() > 4 and str(b[4]) != "":
		_spawn(str(b[4]))
	if b.size() > 5:
		on_shake.call(minf(float(b[5]), 0.06))


func _spawn(fx: String) -> void:
	var here := _base + (actor.get_pos() - _base) / _size # 特效整体缩过，换回缩之前的位置
	var small := _size < 1.0 # 长拳没缩，照战斗里的位置
	var ahead := _base + _fwd * (float(_show.get("reach", 1.35)) / _size if small else BattleStage.CELL_SIZE) # reach 是落点离人多远（米）
	var hand := here + _fwd * (0.45 / _size if small else 0.0) # 从手前出去的，别糊在身上
	match fx:
		"fist":
			vfx.spawn_fist_wind(here, _fwd, 0.50)
		"cotton":
			vfx.spawn_cotton_palms(hand, _fwd, 0.60)
		"cotton_burst":
			vfx.spawn_cotton_burst(ahead, 0.70, 1.0)
		"claw_a", "claw_b":
			vfx.spawn_claw_slash(ahead, 1.0 if fx == "claw_a" else -1.0, 0.50)
		"grip":
			vfx.spawn_claw_grip(ahead, 0.16, 0.85)
		"iron_gather":
			vfx.spawn_iron_gather(_base, 0.55)
		"iron_hand":
			vfx.spawn_iron_hand(ahead, _fwd, 0.42, 0.16, 0.40)
		"iron_impact":
			vfx.spawn_iron_impact(ahead, _fwd, 1.30)
		"wheel":
			vfx.spawn_taiji_wheel(_base + _fwd * (0.95 / _size), _base + _fwd * (1.75 / _size), 1.45, 0.62, 1.35, 0.75)
		"flower":
			vfx.spawn_taiyi_flower(hand, _fwd, 0.50)
		"cloud":
			vfx.spawn_liuyun_cloud(hand, _fwd, 0.95)
		"red", "blue":
			vfx.spawn_liangyi_slash(ahead, fx == "red", 1.30)
		"disc":
			vfx.spawn_taiji_disc(ahead, 0.60, 3.10)
		"disc_small":
			vfx.spawn_taiji_disc(_base, 0.50, 2.10, 3.6)
		"yang":
			vfx.spawn_taiji_half(ahead, true, 0.85)
			vfx.spawn_sword_rings(ahead, 0.95, true, 1.35)
		"yin":
			vfx.spawn_taiji_half(ahead, false, 0.32)
		"release":
			vfx.spawn_sword_rings(ahead, 0.85, false, 1.5)
			vfx.release_taiji_halves(0.90)
			vfx.spawn_release_burst(ahead, 1.10)
		"dipper_ground":
			vfx.spawn_dipper(ahead, true, 0.62, 1.30)
		"dipper_sky":
			vfx.spawn_dipper(ahead, false, 0.85, 2.35)
		"xuanwu":
			vfx.spawn_xuanwu(ahead, 0.85, 0.72)
		"star_fall":
			vfx.spawn_star_fall(ahead, 0.62)
		"big_sword":
			vfx.spawn_zhenwu_sword(ahead, 0.30, 0.75)
		"big_impact":
			vfx.spawn_zhenwu_impact(ahead, 1.10)
		"crane_out", "crane_back":
			var far := _base + _fwd * DASH_LEN
			vfx.spawn_feathers(_base if fx == "crane_out" else far, 1.0, 22)
			vfx.spawn_crane_streak(_base if fx == "crane_out" else far, far if fx == "crane_out" else _base, 0.42)
		"feathers":
			vfx.spawn_feathers(here, 0.9, 16)
		"step":
			vfx.spawn_step_cloud(here + Vector3(0.0, 0.0, -0.05), 0.75, 1.0)
		"breaths":
			vfx.spawn_two_breaths(_base, 1.6)
	on_sfx.call("sfx_sword_slash" if SWORD_TO_COMBAT.has(_sheet) and fx in ["flower", "cloud", "red", "blue", "release", "big_impact"] else "")
