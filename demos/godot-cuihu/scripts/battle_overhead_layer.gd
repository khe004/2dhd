class_name BattleOverheadLayer
extends Control

## 单位头顶的气血条和集气条、当前行动者的白菱形，选招时再加预计伤害和正面 / 侧击 / 背击。

const BAR_W := 58.0

var entries: Array[Dictionary] = []
var hits: Dictionary = {} # unit_id -> BattleManager.estimate_damage() 的结果
var anim_t: float = 0.0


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
	draw_rect(Rect2(bx - 1.0, by - 1.0, BAR_W + 2.0, 11.0), Color(0.04, 0.05, 0.05, 0.9))
	draw_rect(Rect2(bx, by, BAR_W * hp_r, 5.5), Color("5fae72") if bool(e["is_player"]) else Color("cf4a36"))
	if hits.has(e["id"]):
		var lost := minf(hp_r, float(hits[e["id"]]["damage"]) / maxf(1.0, float(e["max_hp"])))
		draw_rect(Rect2(bx + BAR_W * (hp_r - lost), by, BAR_W * lost, 5.5), Color("f7d9a5"))
	draw_rect(Rect2(bx, by + 6.5, BAR_W * clampf(float(e["atb_ratio"]), 0.0, 1.0), 2.5), Color("d9b04e"))
	if bool(e["is_active"]):
		var c := Vector2(sp.x, by - 13.0 + sin(anim_t * 5.2) * 3.0)
		draw_colored_polygon(_diamond(c, 8.0), Color(0.05, 0.06, 0.06, 0.9))
		draw_colored_polygon(_diamond(c, 6.0), Color("fff6dc"))


func _draw_damage(e: Dictionary, est: Dictionary) -> void:
	var sp: Vector2 = e["pos"]
	var y := sp.y - 24.0
	var num := "-%d" % int(est["damage"])
	var rel := str((est["relation"] as Dictionary)["label"])
	var f := InkUI.title_font()
	var fb := InkUI.body_font()
	var wn := f.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
	var wr := fb.get_string_size(rel, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	var x := sp.x - (wn + 3.0 + wr) * 0.5
	var rel_col := InkUI.PAPER if str(est["relation"]["type"]) == "FRONT" else Color("ffc25a")
	draw_string_outline(f, Vector2(x, y), num, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, 7, Color(0.05, 0.04, 0.03, 0.95))
	draw_string(f, Vector2(x, y), num, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color("ffe2a0"))
	draw_string_outline(fb, Vector2(x + wn + 3.0, y), rel, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 6, Color(0.05, 0.04, 0.03, 0.95))
	draw_string(fb, Vector2(x + wn + 3.0, y), rel, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, rel_col)


static func _diamond(c: Vector2, r: float) -> PackedVector2Array:
	return PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.78, 0), c + Vector2(0, r), c + Vector2(-r * 0.78, 0)])
