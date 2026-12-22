class_name CutsceneUI
extends CanvasLayer

## 演出的界面层（看板 #39）：上下黑边、对白、选项、人物题名、闪白和黑幕。只管画，流程在 CutscenePlayer。
## 坐标按 1280×720 画布写；零件和字体用 InkUI。头像现在是像素头像，正式立绘（#46）出来后换 portrait 字段即可。

signal choice_clicked(idx: int)
signal advance_clicked()
signal skip_clicked()

const BAR_H := 62.0
const CHARS_PER_SEC := 30.0
const PORTRAIT := 128.0
const CHOICE_ROW := 40.0
const TEXT_ROW := 33.0

var root: Control
var bar_top: ColorRect
var bar_bottom: ColorRect
var skip_btn: Button
var box: Control
var portrait_rect: TextureRect
var portrait_frame: Panel
var name_lbl: Label
var title_lbl: Label
var text_lbl: Label
var more_lbl: Label
var choice_box: Control
var choice_rows: Array[Button] = []
var card: Control
var fade_rect: ColorRect
var flash_rect: ColorRect

var choice_index: int = 0
var _bars_t: float = 0.0
var _typed: float = 0.0
var _blink: float = 0.0
var _card_t: float = 0.0
var _card_sec: float = 0.0
var _flash_t: float = 0.0
var _flash_sec: float = 0.0
var _flash_color: Color = Color.WHITE


func _ready() -> void:
	layer = 60 # 盖住主界面和各面板，压在切图和进战斗的墨幕（95、100）下面
	visible = false
	root = Control.new()
	root.name = "CutsceneRoot"
	root.theme = InkUI.theme()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.gui_input.connect(func(ev: InputEvent) -> void:
		var mb := ev as InputEventMouseButton
		if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			advance_clicked.emit()
	)
	add_child(root)

	bar_top = _bar(0.0)
	bar_bottom = _bar(1.0)
	fade_rect = _full_rect(Color(0.03, 0.035, 0.04, 0.0))
	_build_box()
	_build_card()
	choice_box = Control.new()
	choice_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(choice_box) # 选项接在对白下面，整块往上抬，不盖人
	flash_rect = _full_rect(Color(1.0, 1.0, 1.0, 0.0))

	skip_btn = InkUI.text_button(root, "跳过  Esc", Rect2(), 24, InkUI.DIM, func() -> void: skip_clicked.emit())
	skip_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	skip_btn.offset_left = -150.0
	skip_btn.offset_right = -24.0
	skip_btn.offset_top = 14.0
	skip_btn.offset_bottom = 48.0


func _bar(anchor_y: float) -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(0.03, 0.035, 0.04)
	r.anchor_right = 1.0
	r.anchor_top = anchor_y
	r.anchor_bottom = anchor_y
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(r)
	return r


func _full_rect(c: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = c
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(r)
	return r


## 横向两头淡出的墨底
func _ink_band(parent: Control, r: Rect2, alpha: float, solid_left: bool = false) -> void:
	var g := Gradient.new()
	var ink := Color(0.03, 0.035, 0.04) # 和黑边同色，接缝看不出来
	g.offsets = PackedFloat32Array([0.0, 0.14, 0.80, 1.0])
	g.colors = PackedColorArray([Color(ink, alpha if solid_left else 0.0), Color(ink, alpha), Color(ink, alpha), Color(ink, 0.0)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 256
	gt.height = 4
	var t := TextureRect.new()
	t.texture = gt
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	InkUI.place(t, r)


func _build_box() -> void:
	box = Control.new()
	box.name = "SpeechBox"
	box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(box)
	# 以画面底边中点为原点
	_ink_band(box, Rect2(-560, -196, 1120, 330), 0.90)
	InkUI.rule(box, -560 / InkUI.U, -197 / InkUI.U, 1120 / InkUI.U)

	portrait_frame = Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("232a2a")
	sb.border_color = InkUI.FRAME
	sb.set_border_width_all(2)
	portrait_frame.add_theme_stylebox_override("panel", sb)
	portrait_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(portrait_frame)
	InkUI.place(portrait_frame, Rect2(-442, -200, PORTRAIT + 8.0, PORTRAIT + 8.0))
	portrait_rect = TextureRect.new()
	portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_frame.add_child(portrait_rect)
	InkUI.place(portrait_rect, Rect2(4, 4, PORTRAIT, PORTRAIT))

	var u := InkUI.U
	name_lbl = InkUI.label(box, "", Rect2(-280, -190, 200, 40), 44, InkUI.BRIGHT_GOLD, true)
	title_lbl = InkUI.label(box, "", Rect2(-130, -184, 400, 32), 23, InkUI.DIM)
	text_lbl = InkUI.label(box, "", Rect2(-280, -146, 660, 88), 22.0 / u, InkUI.PAPER)
	text_lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	text_lbl.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	text_lbl.add_theme_constant_override("line_spacing", 6)
	more_lbl = InkUI.label(box, "继续  E", Rect2(290, -92, 110, 28), 23, InkUI.GOLD, false, HORIZONTAL_ALIGNMENT_RIGHT)
	box.visible = false


func _build_card() -> void:
	card = Control.new()
	card.name = "TitleCard"
	card.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.visible = false
	root.add_child(card)


# ------------------------------------------------------------------ 每帧

func reset() -> void:
	_bars_t = 0.0
	fade_rect.color.a = 0.0
	flash_rect.color.a = 0.0
	_flash_t = 0.0
	card.visible = false
	hide_speech()
	hide_choices()
	_apply_bars()


func advance(delta: float) -> void:
	_bars_t = minf(1.0, _bars_t + delta / 0.35)
	_apply_bars()
	if box.visible and not is_text_complete():
		_typed += delta * CHARS_PER_SEC
		text_lbl.visible_characters = int(_typed)
	_blink += delta
	more_lbl.visible = is_text_complete() and choice_rows.is_empty()
	more_lbl.modulate.a = 0.65 + 0.35 * sin(_blink * 4.0)
	if card.visible:
		_card_t += delta
		card.modulate.a = clampf(_card_t / 0.18, 0.0, 1.0) * clampf((_card_sec - _card_t) / 0.30, 0.0, 1.0)
		card.position.x = -40.0 * pow(1.0 - clampf(_card_t / 0.30, 0.0, 1.0), 2.0)
		if _card_t >= _card_sec:
			card.visible = false
	if _flash_t > 0.0:
		_flash_t = maxf(0.0, _flash_t - delta)
		flash_rect.color = Color(_flash_color, _flash_color.a * _flash_t / _flash_sec)


func _apply_bars() -> void:
	var h := BAR_H * (1.0 - pow(1.0 - _bars_t, 2.0))
	bar_top.offset_bottom = h
	bar_bottom.offset_top = -h
	skip_btn.modulate.a = _bars_t


# ------------------------------------------------------------------ 对白

func show_speech(speaker: String, title: String, portrait: Texture2D, text: String) -> void:
	name_lbl.text = speaker
	title_lbl.text = title
	title_lbl.position.x = name_lbl.position.x + InkUI.title_font().get_string_size(speaker, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(44 * InkUI.U)).x + 18.0
	portrait_rect.texture = portrait
	portrait_frame.visible = portrait != null
	text_lbl.text = text
	_typed = 0.0
	text_lbl.visible_characters = 0
	box.visible = true


func hide_speech() -> void:
	box.visible = false


func is_text_complete() -> bool:
	return text_lbl.visible_characters < 0 or text_lbl.visible_characters >= text_lbl.text.length()


func complete_text() -> void:
	text_lbl.visible_characters = -1


# ------------------------------------------------------------------ 选项

func show_choices(options: Array) -> void:
	hide_choices()
	choice_box.visible = true
	var extra := TEXT_ROW * (text_lbl.get_line_count() - 1) # 对白不止一行时选项跟着往下让
	_lift_box(CHOICE_ROW * options.size() - 22.0 + extra)
	skip_btn.visible = false # 选项跳不过去
	for i in range(options.size()):
		var o: Dictionary = options[i]
		var r := Rect2(-280, -112.0 + extra + CHOICE_ROW * i, 660, CHOICE_ROW - 4.0)
		var b := InkUI.text_button(choice_box, "", r, 30, InkUI.PAPER, func() -> void: choice_clicked.emit(i))
		b.mouse_entered.connect(select_choice.bind(i))
		var h := r.size.y
		var bg := Panel.new()
		bg.name = "Back"
		bg.show_behind_parent = true
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(bg)
		InkUI.place(bg, Rect2(Vector2.ZERO, r.size))
		InkUI.label(b, str(i + 1), Rect2(10, 0, 26, h), 30, InkUI.GOLD, true, HORIZONTAL_ALIGNMENT_CENTER)
		var lb := InkUI.label(b, str(o.get("label", "")), Rect2(48, 0, 340, h), 30)
		lb.name = "Text"
		InkUI.label(b, str(o.get("hint", "")), Rect2(388, 0, 256, h), 23, InkUI.DIM, false, HORIZONTAL_ALIGNMENT_RIGHT)
		choice_rows.append(b)
	select_choice(0)


func hide_choices() -> void:
	choice_rows.clear()
	InkUI.clear(choice_box)
	_lift_box(0.0)
	choice_box.visible = false
	skip_btn.visible = true


func _lift_box(h: float) -> void:
	box.offset_top = -h
	box.offset_bottom = -h


func select_choice(idx: int) -> void:
	if choice_rows.is_empty():
		return
	choice_index = posmod(idx, choice_rows.size())
	for i in range(choice_rows.size()):
		var on := i == choice_index
		(choice_rows[i].get_node("Text") as Label).add_theme_color_override("font_color", InkUI.FRAME_ON if on else InkUI.PAPER)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(InkUI.FRAME, 0.20 if on else 0.07)
		sb.border_color = Color(InkUI.FRAME_ON if on else InkUI.FRAME, 0.9 if on else 0.25)
		sb.border_width_left = 3
		(choice_rows[i].get_node("Back") as Panel).add_theme_stylebox_override("panel", sb)


# ------------------------------------------------------------------ 题名、闪白、黑幕

func show_card(text: String, sub: String, sec: float) -> void:
	InkUI.clear(card)
	InkUI.image(card, "ink/title_stroke", Rect2(60, -222, 470, 128), Color(1, 1, 1, 0.94))
	InkUI.label(card, text, Rect2(96, -208, 400, 96), 84, InkUI.CREAM, true, HORIZONTAL_ALIGNMENT_LEFT, 6.0)
	if sub != "":
		InkUI.seal(card, sub, 104 / InkUI.U, -104 / InkUI.U, 30)
	_card_t = 0.0
	_card_sec = sec
	card.modulate.a = 0.0
	card.visible = true


func hide_card() -> void:
	card.visible = false


func flash(color: Color, sec: float) -> void:
	_flash_color = color
	_flash_sec = maxf(0.01, sec)
	_flash_t = _flash_sec
	flash_rect.color = color
