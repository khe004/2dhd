class_name CutsceneUI
extends CanvasLayer

## 演出的界面层（看板 #39）：上下黑边、人物题名、闪白和黑幕，对白和选项用 SpeechView（#80）。只管画，流程在 CutscenePlayer。
## 坐标按 1280×720 画布写；零件和字体用 InkUI。

signal choice_clicked(idx: int)
signal advance_clicked()
signal skip_clicked()
signal auto_clicked()

const BAR_H := 62.0

var root: Control
var bar_top: ColorRect
var bar_bottom: ColorRect
var low_shade: TextureRect
var skip_btn: Button
var auto_btn: Button
var view: SpeechView
var card: Control
var fade_rect: ColorRect
var flash_rect: ColorRect

var _bars_t: float = 0.0
var _shade: float = 0.0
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
	low_shade = _shade_rect()
	view = SpeechView.new()
	view.advance_clicked.connect(func() -> void: advance_clicked.emit())
	view.choice_clicked.connect(func(idx: int) -> void: choice_clicked.emit(idx))
	root.add_child(view)
	_build_card()
	flash_rect = _full_rect(Color(1.0, 1.0, 1.0, 0.0))

	auto_btn = _corner_btn("自动", "A", -91.0, func() -> void: auto_clicked.emit())
	skip_btn = _corner_btn("跳过", "Esc", -60.0, func() -> void: skip_clicked.emit())


## 右下角的毛笔小字，后面跟着按键
func _corner_btn(text: String, key: String, y: float, on_press: Callable) -> Button:
	var b := InkUI.hit_area(root, Rect2(), on_press)
	b.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	b.offset_left = -126.0
	b.offset_right = -28.0
	b.offset_top = y
	b.offset_bottom = y + 31.0
	InkUI.label(b, text, Rect2(0, 0, 56, 31), 32, Color("e9e2cf"), true, HORIZONTAL_ALIGNMENT_LEFT, 6).name = "Text"
	InkUI.label(b, key, Rect2(56, 1, 42, 31), 22, Color("c9ad6a"), false, HORIZONTAL_ALIGNMENT_LEFT, 5)
	return b


func set_auto(on: bool) -> void:
	(auto_btn.get_node("Text") as Label).add_theme_color_override("font_color", InkUI.FRAME_ON if on else Color("e9e2cf"))


## 说话时底部黑边往上晕开，和墨带接起来
func _shade_rect() -> TextureRect:
	var g := Gradient.new()
	var ink := Color(0.03, 0.035, 0.04)
	g.offsets = PackedFloat32Array([0.0, 0.65, 1.0])
	g.colors = PackedColorArray([Color(ink, 0.0), ink, ink])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_to = Vector2(0, 1)
	gt.width = 4
	gt.height = 256
	var t := TextureRect.new()
	t.texture = gt
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	t.offset_top = -180.0
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.modulate.a = 0.0
	root.add_child(t)
	return t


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
	_shade = 0.0
	_apply_bars()


func advance(delta: float) -> void:
	_bars_t = minf(1.0, _bars_t + delta / 0.35)
	_shade = move_toward(_shade, 1.0 if view.visible else 0.0, delta / 0.2)
	view.tick(delta)
	_apply_bars()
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
	low_shade.modulate.a = _shade
	skip_btn.modulate.a = _bars_t
	auto_btn.modulate.a = _bars_t


# ------------------------------------------------------------------ 对白、选项

func show_choices(options: Array) -> void:
	view.show_choices(options)
	skip_btn.visible = false # 选项跳不过去
	auto_btn.visible = false


func hide_choices() -> void:
	view.hide_choices()
	skip_btn.visible = true
	auto_btn.visible = true


func hide_speech() -> void:
	hide_choices()
	view.hide_speech()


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
