class_name InkUI
extends RefCounted

## 水墨风界面的公用零件（看板 #47）：字体、贴图、按钮、菱形图标、数值条。
## 坐标一律按 1920×1080 效果图写，乘 U 换成工程的 1280×720 画布，方便和效果图对照。
## 贴图都在 assets/ui/ 下按名字取，正式图覆盖同名文件即可，规格见 docs/UI_ART_SPEC.md。

const U := 2.0 / 3.0
const ART_DIR := "res://assets/ui/"

const PAPER := Color("ece6d6")
const CREAM := Color("f0e4c0")
const GOLD := Color("d9c48c")
const BRIGHT_GOLD := Color("f3d98f")
const DIM := Color("cfc8b6")
const INK := Color("1c1f20")
const FRAME := Color("b9a672")
const FRAME_ON := Color("f0d080")

const BAR_COLORS := {"hp": Color("cc4f38"), "qi": Color("4f95aa"), "stamina": Color("74a05a")}

static var _tex: Dictionary = {}
static var _body_font: Font
static var _title_font: Font


## name 不带扩展名，例如 "silhouettes/ren"；先找 png 再找 webp
static func tex(art_name: String) -> Texture2D:
	if _tex.has(art_name):
		return _tex[art_name]
	for ext: String in [".png", ".webp"]:
		var path := ART_DIR + art_name + ext
		if ResourceLoader.exists(path):
			_tex[art_name] = load(path) as Texture2D
			return _tex[art_name]
	push_error("InkUI: 找不到界面贴图 %s" % art_name)
	return null


static func body_font() -> Font:
	if _body_font == null:
		_body_font = _with_fallback("fonts/ink_body.woff2", [])
	return _body_font


## 毛笔标题字；缺的字（如「髎」）退回正文字体
static func title_font() -> Font:
	if _title_font == null:
		_title_font = _with_fallback("fonts/ink_title.woff2", [body_font()])
	return _title_font


static func _with_fallback(path: String, extra: Array[Font]) -> Font:
	var sys := SystemFont.new()
	sys.font_names = PackedStringArray(CuihuHUD.CJK_FONT_NAMES)
	var fv := FontVariation.new()
	fv.base_font = load(ART_DIR + path) as Font
	var chain: Array[Font] = extra.duplicate()
	chain.append(sys)
	fv.fallbacks = chain
	return fv


static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = body_font()
	var tip := StyleBoxFlat.new()
	tip.bg_color = Color(0.08, 0.09, 0.09, 0.96)
	tip.border_color = Color(FRAME, 0.7)
	tip.set_border_width_all(1)
	tip.set_content_margin_all(8)
	t.set_stylebox("panel", "TooltipPanel", tip)
	t.set_color("font_color", "TooltipLabel", PAPER)
	t.set_font_size("font_size", "TooltipLabel", 15)
	return t


static func rect(x: float, y: float, w: float, h: float) -> Rect2:
	return Rect2(x * U, y * U, w * U, h * U)


static func place(c: Control, r: Rect2) -> void:
	c.position = r.position
	c.size = r.size


static func image(parent: Node, art_name: String, r: Rect2, tint: Color = Color.WHITE) -> TextureRect:
	var t := TextureRect.new()
	if art_name != "":
		t.texture = tex(art_name)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.modulate = tint
	parent.add_child(t)
	place(t, r)
	return t


static func silhouette(parent: Node, art_name: String, r: Rect2) -> TextureRect:
	var t := image(parent, art_name, r)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/ui_silhouette.gdshader")
	t.material = m
	return t


## size 是效果图里的字号；outline 大于 0 时描深色边，给直接压在画面上的字用
static func label(parent: Node, text: String, r: Rect2, size: float, color: Color = PAPER, brush: bool = false,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, outline: float = 0.0) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", title_font() if brush else body_font())
	l.add_theme_font_size_override("font_size", roundi(size * U))
	l.add_theme_color_override("font_color", color)
	if outline > 0.0:
		l.add_theme_color_override("font_outline_color", Color(0.05, 0.06, 0.06, 0.88))
		l.add_theme_constant_override("outline_size", roundi(outline * U))
	parent.add_child(l)
	place(l, r)
	return l


## 竖排字：一字一行
static func vertical_label(parent: Node, text: String, x: float, y: float, size: float, color: Color,
		brush: bool = true, outline: float = 0.0) -> Label:
	var chars := PackedStringArray()
	for i in range(text.length()):
		chars.append(text[i])
	var l := label(parent, "\n".join(chars), rect(x, y, size * 1.3, size * 1.1 * text.length()), size, color, brush,
		HORIZONTAL_ALIGNMENT_CENTER, outline)
	l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	var f := title_font() if brush else body_font()
	l.add_theme_constant_override("line_spacing", roundi(size * U * 1.1 - f.get_height(roundi(size * U))))
	return l


## 朱红印章。vertical 时竖排
static func seal(parent: Node, text: String, x: float, y: float, size: float, vertical: bool = false) -> Panel:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("a5301f")
	sb.border_color = Color(0.97, 0.92, 0.84, 0.45)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(3)
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	var n := text.length()
	if vertical:
		place(p, rect(x, y, size * 1.5, size * (1.1 * n + 0.6)))
		vertical_label(p, text, size * 0.1, size * 0.25, size, Color("f7ead5"))
	else:
		place(p, rect(x, y, size * (n + 0.8), size * 1.5))
		label(p, text, rect(0, 0, size * (n + 0.8), size * 1.5), size, Color("f7ead5"), true, HORIZONTAL_ALIGNMENT_CENTER)
	return p


static func rule(parent: Node, x: float, y: float, w: float) -> void:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	g.colors = PackedColorArray([Color(FRAME, 0.0), Color(FRAME, 0.65), Color(FRAME, 0.0)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 128
	gt.height = 2
	var t := TextureRect.new()
	t.texture = gt
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	place(t, rect(x, y, w, 2.5))


## 菱形墨底加细框；返回细框，选中时改它的 modulate
static func diamond(parent: Node, r: Rect2) -> TextureRect:
	image(parent, "ink/diamond_tile", r)
	return image(parent, "ink/diamond_frame", r, FRAME)


## 只负责点击、不画任何东西的按钮，外观由调用方叠上去
static func hit_area(parent: Node, r: Rect2, on_press: Callable, tip: String = "") -> Button:
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = tip
	for s: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	b.pressed.connect(on_press)
	parent.add_child(b)
	place(b, r)
	return b


## 笔刷按钮
static func brush_button(parent: Node, text: String, r: Rect2, size: float, on_press: Callable) -> Button:
	var b := hit_area(parent, r, on_press)
	b.flat = false # flat 按钮不画 normal 底图
	b.text = text
	b.add_theme_font_override("font", title_font())
	b.add_theme_font_size_override("font_size", roundi(size * U))
	b.add_theme_color_override("font_color", Color("fff3dc"))
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color("a9a99f"))
	for pair: Array in [["normal", "button_red", 1.0], ["hover", "button_red", 1.2], ["pressed", "button_red", 0.85], ["disabled", "button_grey", 1.0]]:
		var sb := StyleBoxTexture.new()
		sb.texture = tex("ink/" + str(pair[1]))
		var v := float(pair[2])
		sb.modulate_color = Color(v, v, v)
		b.add_theme_stylebox_override(str(pair[0]), sb)
	return b


## 文字按钮
static func text_button(parent: Node, text: String, r: Rect2, size: float, color: Color, on_press: Callable,
		brush: bool = false, outline: float = 0.0) -> Button:
	var b := hit_area(parent, r, on_press)
	b.text = text
	b.add_theme_font_override("font", title_font() if brush else body_font())
	b.add_theme_font_size_override("font_size", roundi(size * U))
	b.add_theme_color_override("font_color", color)
	b.add_theme_color_override("font_hover_color", FRAME_ON)
	b.add_theme_color_override("font_disabled_color", Color(color, 0.35))
	if outline > 0.0:
		b.add_theme_color_override("font_outline_color", Color(0.05, 0.06, 0.06, 0.88))
		b.add_theme_constant_override("outline_size", roundi(outline * U))
	return b


## 图标 + 名称 + 右对齐的数值
static func stat_row(parent: Node, icon: String, text: String, value: String, x: float, y: float, w: float) -> void:
	image(parent, "icons/stat_" + icon, rect(x, y + 11, 40, 40), Color("e9dcb6"))
	label(parent, text, rect(x + 58, y, w - 58, 62), 30)
	label(parent, value, rect(x, y, w, 62), 38, BRIGHT_GOLD, false, HORIZONTAL_ALIGNMENT_RIGHT)


static func clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()
