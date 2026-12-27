class_name InkStatBar
extends Control

## 气血 / 真气 / 精力条：名称在左，数字压在条的上方。主界面和人物页共用。

const SEALED := Color("4a2f5e")

var title: String = ""
var fill: Color = Color.WHITE
var value: int = 0
var max_value: int = 1
var sealed: int = 0 # 被内伤压掉的上限，画在右端，暗的
var cost: int = 0 # 预计要花掉的一段，画成浅色

var _num: Label


static func create(parent: Node, p_title: String, kind: String, r: Rect2) -> InkStatBar:
	var b := InkStatBar.new()
	b.title = p_title
	b.fill = InkUI.BAR_COLORS[kind]
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(b)
	InkUI.place(b, r)
	var w := r.size.x / InkUI.U
	InkUI.label(b, p_title, InkUI.rect(0, 0, 66, 44), 25, InkUI.PAPER, false, HORIZONTAL_ALIGNMENT_LEFT, 5)
	b._num = InkUI.label(b, "", InkUI.rect(76, -5, w - 94, 30), 21, InkUI.PAPER, false, HORIZONTAL_ALIGNMENT_RIGHT, 5)
	return b


func set_values(p_value: int, p_max: int, p_sealed: int = 0) -> void:
	sealed = p_sealed
	max_value = maxi(1, p_max)
	value = clampi(p_value, 0, max_value)
	_num.text = "%d / %d" % [value, max_value]
	queue_redraw()


func set_cost(p_cost: int) -> void:
	cost = p_cost
	queue_redraw()


func _draw() -> void:
	var x0 := 76.0 * InkUI.U
	var y0 := 22.0 * InkUI.U
	var h := 17.0 * InkUI.U
	_bar(Rect2(x0, y0, size.x - x0, h), Color("0c0e0e"))
	var inner := Rect2(x0 + 2, y0 + 2, (size.x - x0 - 4) * float(value) / float(max_value + sealed), h - 4)
	if inner.size.x > 6.0:
		_bar(inner, fill)
		_bar(Rect2(inner.position, Vector2(inner.size.x, inner.size.y * 0.45)), Color(1, 1, 1, 0.16))
	if sealed > 0:
		var sw := (size.x - x0 - 4) * float(sealed) / float(max_value + sealed)
		_bar(Rect2(size.x - 2 - sw, y0 + 2, sw, h - 4), SEALED)
		draw_line(Vector2(size.x - 2 - sw, y0 + 1), Vector2(size.x - 2 - sw, y0 + h - 1), Color("8a5fb0"), 2.0)
	if cost > 0 and inner.size.x > 6.0:
		var cw := inner.size.x * minf(1.0, float(cost) / float(value))
		_bar(Rect2(inner.end.x - cw, inner.position.y, cw, inner.size.y), Color(1, 1, 1, 0.5))


func _bar(r: Rect2, c: Color) -> void:
	var cut := minf(r.size.y * 0.6, r.size.x)
	draw_colored_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), Vector2(r.end.x - cut, r.end.y), Vector2(r.position.x, r.end.y)]), c)
