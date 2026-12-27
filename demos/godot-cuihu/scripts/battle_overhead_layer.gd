class_name BattleOverheadLayer
extends Control

## 单位头顶的护体条、气血条和集气条、当前行动者的白菱形，选招时再加预计伤害、方位和能不能摧破。

const BAR_W := 58.0
const SEAL_R := 9.5
const WARD_FX_SEC := 0.45
const WARD_NOTES := { # 选招时写在方位下面；打不破就不写，数字和护体条已经看得出来
	"break": ["可摧破", Color("ffd98a")],
	"broken": ["破体", Color("ffb08a")],
}

var entries: Array[Dictionary] = []
var hits: Dictionary = {} # unit_id -> BattleManager.estimate_damage() 的结果
var anim_t: float = 0.0
var ward_fx: Dictionary = {} # unit_id -> {"event", "t"}：护体刚挨的那一下


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	anim_t += delta
	if not entries.is_empty():
		queue_redraw()


func _draw() -> void:
	# 先画条、后画字，挨着站的两个人不会互相压住数字
	for e in entries:
		_draw_bars(e)
	for e in entries:
		if hits.has(e["id"]):
			_draw_damage(e, hits[e["id"]])


func _draw_bars(e: Dictionary) -> void:
	var sp: Vector2 = e["pos"]
	var hp_r := clampf(float(e["hp"]) / maxf(1.0, float(e["max_hp"])), 0.0, 1.0)
	var bx := sp.x - BAR_W * 0.5
	var by := sp.y - 18.0
	_draw_ward(e, bx, by - 6.5)
	if int(e["max_ward"]) > 0:
		var seal := Vector2(bx - 9.0, by + 1.0)
		if int(e["channel"]) > 0: # 运着功：印外面亮一圈，左边写还剩几回合
			var col: Color = Wuxing.COLORS.get(e["vein"], Ward.DEFAULT_COLOR)
			draw_circle(seal, SEAL_R + 5.0 + sin(anim_t * 4.0) * 1.5, Color(col, 0.42), true, -1.0, true)
			draw_arc(seal, SEAL_R + 2.0, 0.0, TAU, 28, Color.WHITE.lerp(col, 0.3), 2.0, true)
			_count(seal + Vector2(-SEAL_R - 15.0, 6.0), int(e["channel"]), 18)
		WuxingSeal.paint(self, seal, SEAL_R, e["vein"])
	draw_rect(Rect2(bx - 1.0, by - 1.0, BAR_W + 2.0, 11.0), Color(0.04, 0.05, 0.05, 0.9))
	draw_rect(Rect2(bx, by, BAR_W * hp_r, 5.5), Color("5fae72") if bool(e["is_player"]) else Color("cf4a36"))
	if hits.has(e["id"]):
		var lost := minf(hp_r, float(hits[e["id"]]["damage"]) / maxf(1.0, float(e["max_hp"])))
		draw_rect(Rect2(bx + BAR_W * (hp_r - lost), by, BAR_W * lost, 5.5), Color("f7d9a5"))
	draw_rect(Rect2(bx, by + 6.5, BAR_W * clampf(float(e["atb_ratio"]), 0.0, 1.0), 2.5), Color("d9b04e"))
	var mx := bx + 5.0
	for m: Array in e["marks"]:
		WuxingSeal.paint_char(self, Vector2(mx, by + 21.0), 9.5, m[1], m[0])
		_count(Vector2(mx + 9.0, by + 28.0), int(m[2]), 15)
		mx += 27.0
	if bool(e["is_active"]):
		var c := Vector2(sp.x, by - (13.0 if int(e["max_ward"]) <= 0 else (30.0 if int(e["ward_broken"]) > 0 else 19.0)) + sin(anim_t * 5.2) * 3.0)
		draw_colored_polygon(_diamond(c, 8.0), Color(0.05, 0.06, 0.06, 0.9))
		draw_colored_polygon(_diamond(c, 6.0), Color("fff6dc"))


func _count(p: Vector2, n: int, size: int) -> void:
	var f := InkUI.title_font()
	draw_string_outline(f, p, str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color(0.05, 0.04, 0.03, 0.95))
	draw_string(f, p, str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, size, InkUI.PAPER)


## 护体条：贴在气血条上面一细条，破体时换成"破体 2"，刚打破时碎片往两边散
func _draw_ward(e: Dictionary, bx: float, y: float) -> void:
	if int(e["max_ward"]) <= 0:
		return
	var col: Color = Wuxing.COLORS.get(e["vein"], Ward.DEFAULT_COLOR)
	var fx: Dictionary = ward_fx.get(e["id"], {})
	var ft := (anim_t - float(fx["t"])) / WARD_FX_SEC if not fx.is_empty() else 1.0
	if int(e["ward_broken"]) <= 0:
		draw_rect(Rect2(bx - 1.0, y - 1.0, BAR_W + 2.0, 6.0), Color(0.04, 0.05, 0.05, 0.9))
		var c := col.lerp(Color.WHITE, 1.0 - ft) if ft < 1.0 else col
		draw_rect(Rect2(bx, y, BAR_W * clampf(float(e["ward"]) / float(e["max_ward"]), 0.0, 1.0), 4.0), c)
	elif not hits.has(e["id"]):
		var f := InkUI.title_font()
		var s := "破体 %d" % int(e["ward_broken"])
		var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		var p := Vector2(bx + (BAR_W - w) * 0.5, y + 1.0)
		draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 6, Color(0.05, 0.04, 0.03, 0.95))
		draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("ffb08a"))
	if ft < 1.0 and str(fx["event"]) == "break":
		for i in range(8):
			var side := float(i) - 3.5
			var at := Vector2(bx + BAR_W * (float(i) + 0.5) / 8.0 + side * 6.0 * ft, y - 14.0 * ft + (18.0 + float(i % 3) * 8.0) * ft * ft)
			draw_rect(Rect2(at, Vector2(5.0, 3.0)), Color(col.lerp(Color.WHITE, 0.4), 1.0 - ft))


func _draw_damage(e: Dictionary, est: Dictionary) -> void:
	var sp: Vector2 = e["pos"]
	_draw_matchup(sp, float(est.get("matchup", 1.0)))
	var ward_note: Array = WARD_NOTES.get(est.get("ward", "none"), [])
	var y := sp.y - (24.0 if ward_note.is_empty() else 29.0)
	var ry := y if ward_note.is_empty() else y - 15.0
	var num := "-%d" % int(est["damage"])
	var rel := str((est["relation"] as Dictionary)["label"])
	var f := InkUI.title_font()
	var wn := f.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
	var wr := f.get_string_size(rel, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	var x := sp.x - (wn + 3.0 + wr) * 0.5
	var rel_col := InkUI.PAPER if str(est["relation"]["type"]) == "FRONT" else Color("ffc25a")
	draw_string_outline(f, Vector2(x, y), num, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, 7, Color(0.05, 0.04, 0.03, 0.95))
	draw_string(f, Vector2(x, y), num, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color("ffe2a0"))
	if int(est.get("wound", 0)) > 0: # 内伤写在上面一行
		var inner := "内伤 -%d" % int(est["wound"])
		var ip := Vector2(sp.x - f.get_string_size(inner, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x * 0.5, y - 36.0)
		draw_string_outline(f, ip, inner, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, 6, Color(0.05, 0.04, 0.03, 0.95))
		draw_string(f, ip, inner, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, BattleManager.INNER_COLOR.lightened(0.2))
	draw_string_outline(f, Vector2(x + wn + 3.0, ry), rel, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 6, Color(0.05, 0.04, 0.03, 0.95))
	draw_string(f, Vector2(x + wn + 3.0, ry), rel, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, rel_col)
	if not ward_note.is_empty():
		var note := str(ward_note[0])
		var np := Vector2(x + wn + 3.0, y + 1.0)
		draw_string_outline(f, np, note, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 6, Color(0.05, 0.04, 0.03, 0.95))
		draw_string(f, np, note, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, ward_note[1])


## 生克：写在对方五行印的底下，不和旁边人的数字打架
func _draw_matchup(sp: Vector2, matchup: float) -> void:
	if is_equal_approx(matchup, 1.0):
		return
	var f := InkUI.title_font()
	var s := "克" if matchup > 1.0 else "受克"
	var p := Vector2(sp.x - BAR_W * 0.5 - 9.0 - f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x * 0.5, sp.y + 10.0)
	draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, 6, Color(0.05, 0.04, 0.03, 0.95))
	draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color("ffd98a") if matchup > 1.0 else Color("f09a7c"))


static func _diamond(c: Vector2, r: float) -> PackedVector2Array:
	return PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.78, 0), c + Vector2(0, r), c + Vector2(-r * 0.78, 0)])
