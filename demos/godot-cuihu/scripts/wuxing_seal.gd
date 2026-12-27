class_name WuxingSeal
extends Control

## 五行的小圆印：五行色的底，墨色的字。头顶血条旁、招式格、内功都用这一个样子。

const INK := Color("16191a")

var vein: String = "":
	set(v):
		vein = v
		queue_redraw()
## 真气够几成：不够时圆印只涂满这么多，其余是墨底
var fill: float = 1.0:
	set(v):
		fill = v
		queue_redraw()


## cx、cy、d 按 1920×1080 效果图写
static func create(parent: Node, p_vein: String, cx: float, cy: float, d: float) -> WuxingSeal:
	var s := WuxingSeal.new()
	s.vein = p_vein
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(s)
	InkUI.place(s, InkUI.rect(cx - d * 0.5, cy - d * 0.5, d, d))
	return s


func _draw() -> void:
	paint(self, size * 0.5, size.x * 0.5, vein, fill)


static func paint(c: CanvasItem, at: Vector2, r: float, p_vein: String, p_fill: float = 1.0) -> void:
	if Wuxing.CHARS.has(p_vein):
		paint_char(c, at, r, p_vein, str(Wuxing.CHARS[p_vein]), p_fill)


## 同样的圆印，换一个字（状态用）
static func paint_char(c: CanvasItem, at: Vector2, r: float, p_vein: String, ch: String, p_fill: float = 1.0) -> void:
	var col: Color = Wuxing.COLORS[p_vein]
	var full := p_fill >= 0.999
	c.draw_circle(at, r, INK, true, -1.0, true)
	if full:
		c.draw_circle(at, r - maxf(1.0, r * 0.10), col, true, -1.0, true)
	else: # 从底下往上涂到 p_fill 那么高
		var inner := r - maxf(1.0, r * 0.10)
		var half := acos(clampf(2.0 * p_fill - 1.0, -1.0, 1.0)) # 液面两端离正上方的角度
		var pts := PackedVector2Array()
		for i in range(25):
			var a := -PI * 0.5 + half + (TAU - 2.0 * half) * float(i) / 24.0
			pts.append(at + Vector2(cos(a), sin(a)) * inner)
		c.draw_colored_polygon(pts, Color(col, 0.55))
		c.draw_arc(at, inner, 0.0, TAU, 32, Color(col, 0.7), 1.0, true)
	var f := InkUI.title_font()
	var fs := maxi(8, roundi(r * 1.45))
	var w := f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var p := at + Vector2(-w * 0.5, (f.get_ascent(fs) - f.get_descent(fs)) * 0.5)
	if not full:
		c.draw_string_outline(f, p, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, INK)
	c.draw_string(f, p, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, INK if full else InkUI.PAPER)
