class_name SpeechView
extends Control

## 水墨风对话（看板 #81）：没有方框，底部一层淡墨，半身立绘压在左下角，选项是右侧的墨条。
## 平时对话（DialogueQuestManager）和剧情演出（CutsceneUI）共用这一套，这里只管画和逐字显示，流程各走各的。
## 坐标按 1920×1080 效果图写，见 InkUI。

signal advance_clicked()
signal choice_clicked(idx: int)

const BUST_DATA := "res://data/ui_busts.json"
const BUST_DIR := "res://assets/textures/portraits/bust_%s.png"
const CHARS_PER_SEC := 30.0
const BUST_SCALE := 0.8 # 立绘 1 像素占效果图多少像素
const BUBBLE := 44.0
const CONFIRM_QUIET_SEC := 0.4 # 选项弹出后要停手这么久才收确认键，免得连按 E 翻对白时直接选了第一项
const ORDINALS := ["一", "二", "三", "四", "五", "六", "七", "八", "九"]
const CHOICE_ROW := 88.0
const CHOICE_BOTTOM := 780.0
const CHOICE_TOP := 150.0

var band: Control # 底部墨带；室内取景按它的上沿给人让位
var stage: Control # 1280×720，贴着画面底边居中
var bust_rect: TextureRect
var portrait_rect: TextureRect # 没有立绘的人用像素头像，嵌在菱形框里
var portrait_frame: Control
var blot: TextureRect
var name_lbl: Label
var title_seal: Panel
var title_lbl: Label
var text_lbl: Label
var more_mark: Control
var choice_box: Control
var bubble: TextureRect
var choice_rows: Array[Button] = []
var choice_index: int = 0

var _typed: float = 0.0
var _time: float = 0.0
var _confirm_wait: float = 0.0
var _pending: Array = []
var _disabled: Array[bool] = []
static var _bust_cfg: Dictionary = {}


func _init() -> void:
	name = "SpeechView"
	theme = InkUI.theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	gui_input.connect(func(ev: InputEvent) -> void:
		var mb := ev as InputEventMouseButton
		if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			advance_clicked.emit()
	)
	band = Control.new()
	band.name = "Band"
	band.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	band.offset_top = -400.0 * InkUI.U
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(band)
	InkUI.image(band, "ink/speech_band", Rect2()).set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	stage = Control.new()
	stage.name = "Stage"
	stage.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	stage.offset_left = -640.0
	stage.offset_right = 640.0
	stage.offset_top = -720.0
	stage.offset_bottom = 0.0
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stage)

	blot = InkUI.image(stage, "ink/speech_blot", InkUI.rect(-10, 780, 760, 330))
	bust_rect = InkUI.image(stage, "", Rect2())
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/ui_bust.gdshader")
	mat.set_shader_parameter("edge_noise", InkUI.tex("ink/speech_edge"))
	bust_rect.material = mat
	_build_diamond()

	name_lbl = InkUI.label(stage, "", Rect2(), 60, Color("fbf6e8"), true, HORIZONTAL_ALIGNMENT_LEFT, 8)
	title_seal = InkUI.seal(stage, "字", 0, 0, 24)
	title_lbl = title_seal.get_child(0) as Label
	title_lbl.add_theme_font_override("font", InkUI.body_font())
	text_lbl = InkUI.label(stage, "", Rect2(), 42, Color("f3eee0"), false, HORIZONTAL_ALIGNMENT_LEFT, 6)
	text_lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	text_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_lbl.add_theme_constant_override("line_spacing", 7)
	more_mark = Control.new()
	more_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(more_mark)
	InkUI.place(more_mark, InkUI.rect(1640, 1000, 34, 34))
	more_mark.draw.connect(_draw_more)
	choice_box = Control.new()
	choice_box.name = "Choices"
	choice_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(choice_box)
	InkUI.place(choice_box, Rect2(0, 0, 1280, 720))

	bubble = TextureRect.new()
	var at := AtlasTexture.new()
	at.atlas = TextureLoader.load_tex("emote_bubbles.png")
	var cell := CutsceneActor.EMOTE_CELL
	at.region = Rect2(CutsceneActor.EMOTES.find("dots") * cell, 0, cell, cell)
	bubble.texture = at
	bubble.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bubble.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bubble.size = Vector2.ONE * BUBBLE
	bubble.visible = false
	add_child(bubble)
	move_child(bubble, 0)


func _build_diamond() -> void:
	portrait_frame = Control.new()
	portrait_frame.name = "PixelPortrait"
	portrait_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(portrait_frame)
	InkUI.place(portrait_frame, InkUI.rect(193, 632, 350, 350))
	InkUI.image(portrait_frame, "ink/diamond_tile", InkUI.rect(0, 0, 350, 350))
	portrait_rect = InkUI.image(portrait_frame, "", InkUI.rect(39, 39, 272, 272))
	portrait_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/ui_diamond.gdshader")
	portrait_rect.material = mat
	InkUI.image(portrait_frame, "ink/diamond_frame", InkUI.rect(0, 0, 350, 350), InkUI.FRAME)


# ------------------------------------------------------------------ 对白

## portrait 是像素头像；同名的半身立绘画好了（bust_<名字>.png）就自动换成立绘
func show_speech(speaker: String, title: String, portrait: Texture2D, portrait_file: String, text: String) -> void:
	hide_choices()
	var bust_id := bust_for(portrait_file)
	var bust := load(BUST_DIR % bust_id) as Texture2D if bust_id != "" else null
	bust_rect.texture = bust
	bust_rect.visible = bust != null
	portrait_rect.texture = portrait
	portrait_frame.visible = bust == null and portrait != null
	(portrait_rect.material as ShaderMaterial).set_shader_parameter("region", region_uv(portrait))
	blot.visible = bust != null or portrait != null
	if bust != null:
		_place_bust(bust_id)
	name_lbl.text = speaker
	title_lbl.text = title
	text_lbl.text = text
	_layout()
	_typed = 0.0
	text_lbl.visible_characters = 0
	more_mark.visible = false
	visible = true


## 裁剪贴图（AtlasTexture）在整张图里的位置，按比例；普通贴图就是整张
static func region_uv(t: Texture2D) -> Vector4:
	var at := t as AtlasTexture
	if at == null:
		return Vector4(0, 0, 1, 1)
	var full := at.atlas.get_size()
	return Vector4(at.region.position.x / full.x, at.region.position.y / full.y, at.region.size.x / full.x, at.region.size.y / full.y)


static func bust_for(portrait_file: String) -> String:
	var id := portrait_file.get_file().get_basename().trim_prefix("portrait_").trim_prefix("dlg_")
	if id == "hero_face" or id.begins_with("hero_face_"): # 主角换表情是 hero_face_laugh 这样的名字
		id = id.replace("hero_face", "hero_swordsman")
	return id if id != "" and ResourceLoader.exists(BUST_DIR % id) else ""


func _place_bust(id: String) -> void:
	if _bust_cfg.is_empty():
		_bust_cfg = JSON.parse_string(FileAccess.get_file_as_string(BUST_DATA))
	var cfg: Dictionary = (_bust_cfg["default"] as Dictionary).merged(_bust_cfg.get(id, {}), true)
	var cut := float(cfg["cut_y"])
	var mat := bust_rect.material as ShaderMaterial
	mat.set_shader_parameter("cut_y", cut)
	mat.set_shader_parameter("center_x", float(cfg["center_x"]))
	mat.set_shader_parameter("half_width", float(cfg["half_width"]))
	var trim: Array = cfg.get("trim_right", [9999, 9999])
	mat.set_shader_parameter("trim_right", Vector2(float(trim[0]), float(trim[1])))
	InkUI.place(bust_rect, InkUI.rect(88, 1018 - (cut + 70) * BUST_SCALE, 768 * BUST_SCALE, 1024 * BUST_SCALE))


## 有人像时名字在人像下面、正文在右；没有人像（设施、旁白）就整体居中
func _layout() -> void:
	var solo := not blot.visible
	var u := InkUI.U
	var name_w := InkUI.title_font().get_string_size(name_lbl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(60 * u)).x / u
	var has_title := title_lbl.text != ""
	var seal_w := InkUI.body_font().get_string_size(title_lbl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(24 * u)).x / u + 22.0
	var total := name_w + (16.0 + seal_w if has_title else 0.0)
	var x := (960.0 if solo else 368.0) - total * 0.5
	var y := 806.0 if solo else 984.0
	InkUI.place(name_lbl, InkUI.rect(x, y, name_w + 8.0, 76))
	title_seal.visible = has_title
	InkUI.place(title_seal, InkUI.rect(x + name_w + 16.0, y + 19.0, seal_w, 38))
	InkUI.place(title_lbl, InkUI.rect(0, 0, seal_w, 38))
	text_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if solo else HORIZONTAL_ALIGNMENT_LEFT
	InkUI.place(text_lbl, InkUI.rect(460.0 if solo else 680.0, 900.0 if solo else 848.0, 1010, 200))


func hide_speech() -> void:
	hide_choices()
	bubble.visible = false
	visible = false


func is_text_complete() -> bool:
	return text_lbl.visible_characters < 0 or text_lbl.visible_characters >= text_lbl.text.length()


func complete_text() -> void:
	text_lbl.visible_characters = -1
	if not _pending.is_empty():
		_build_choices(_pending)
		_pending = []


func tick(delta: float) -> void:
	if not visible:
		return
	_time += delta
	_confirm_wait = maxf(0.0, _confirm_wait - delta)
	if not is_text_complete():
		_typed += delta * CHARS_PER_SEC
		text_lbl.visible_characters = int(_typed)
	if is_text_complete() and not _pending.is_empty():
		complete_text()
	more_mark.visible = is_text_complete() and choice_rows.is_empty()
	more_mark.position.y = (1000.0 + 4.0 * sin(_time * 4.8)) * InkUI.U


func _draw_more() -> void:
	var pts := PackedVector2Array()
	for p: Vector2 in [Vector2(4, 9), Vector2(11, 16), Vector2(17, 25), Vector2(23, 16), Vector2(30, 9), Vector2(17, 18)]:
		pts.append(p * InkUI.U)
	more_mark.draw_colored_polygon(pts, Color("f3e6c4"))


## 说话的人头顶的小气泡。at 是头顶的世界坐标，top 是画面上方不能画的高度（演出的黑边）
func point_bubble(cam: Camera3D, at: Vector3, top: float = 0.0) -> void:
	bubble.visible = false
	if cam == null or cam.is_position_behind(at):
		return
	var p := cam.unproject_position(at)
	if get_viewport_rect().grow_side(SIDE_TOP, -top).grow(-BUBBLE).has_point(p):
		bubble.position = (p - Vector2(BUBBLE * 0.5, BUBBLE)).round()
		bubble.visible = true


# ------------------------------------------------------------------ 选项

## options：[{label, hint, disabled}]。disabled 的灰着、选不中，hint 里写还差什么。对白还在逐字出时先记着，字出完再摆
func show_choices(options: Array) -> void:
	hide_choices()
	if options.is_empty():
		return
	if is_text_complete():
		_build_choices(options)
	else:
		_pending = options.duplicate()


func hide_choices() -> void:
	_pending = []
	choice_rows.clear()
	_disabled.clear()
	choice_index = 0
	InkUI.clear(choice_box)


func _build_choices(options: Array) -> void:
	var widest := 590.0
	for o: Dictionary in options:
		var w := _text_w(str(o.get("label", "")), 36) + 74.0 + 60.0
		if str(o.get("hint", "")) != "":
			w += _text_w(str(o["hint"]), 25) + 30.0
		widest = maxf(widest, w)
	var pitch := minf(CHOICE_ROW, (CHOICE_BOTTOM - CHOICE_TOP) / options.size())
	var h := pitch - 10.0
	for i in range(options.size()):
		var o: Dictionary = options[i]
		var y := CHOICE_BOTTOM - pitch * (options.size() - i)
		var b := InkUI.hit_area(choice_box, InkUI.rect(1824.0 - widest, y, widest, h), func() -> void: _on_row_pressed(i))
		b.name = "Choice_%d" % i
		var off := bool(o.get("disabled", false))
		_disabled.append(off)
		if not off:
			b.mouse_entered.connect(select_choice.bind(i))
		InkUI.image(b, "ink/title_stroke", InkUI.rect(0, 0, widest, h), Color(1, 1, 1, 0.62 if off else 0.94)).name = "Idle"
		var red := InkUI.image(b, "ink/button_red", InkUI.rect(0, 0, widest, h))
		red.name = "On"
		red.visible = false
		InkUI.label(b, ORDINALS[i] if i < ORDINALS.size() else "", InkUI.rect(30, 0, 44, h - 4), 36, Color("d8bd78"), true).name = "No"
		InkUI.label(b, str(o.get("label", "")), InkUI.rect(74, 0, widest - 134, h - 4), 36, Color("f3eee0"), false, HORIZONTAL_ALIGNMENT_LEFT, 5).name = "Text"
		InkUI.label(b, str(o.get("hint", "")), InkUI.rect(74, 0, widest - 122, h - 4), 25, Color("e6ab8c") if off else Color("d2c8b2"), false, HORIZONTAL_ALIGNMENT_RIGHT, 5).name = "Hint"
		choice_rows.append(b)
	_confirm_wait = CONFIRM_QUIET_SEC
	select_choice(0)


static func _text_w(t: String, size: float) -> float:
	return InkUI.body_font().get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(size * InkUI.U)).x / InkUI.U


## 选不了的跳过去，顺着按键的方向找下一个能选的
func select_choice(idx: int) -> void:
	if choice_rows.is_empty() or not _disabled.has(false):
		return
	var step := -1 if idx < choice_index else 1
	choice_index = posmod(idx, choice_rows.size())
	while _disabled[choice_index]:
		choice_index = posmod(choice_index + step, choice_rows.size())
	for i in range(choice_rows.size()):
		var on := i == choice_index
		var b := choice_rows[i]
		(b.get_node("On") as Control).visible = on
		(b.get_node("Idle") as Control).visible = not on
		(b.get_node("No") as Label).add_theme_color_override("font_color", Color("ffe3a6") if on else (Color("7d776a") if _disabled[i] else Color("d8bd78")))
		(b.get_node("Text") as Label).add_theme_color_override("font_color", Color("fff6dc") if on else (Color("969187") if _disabled[i] else Color("f3eee0")))


func is_choice_disabled(idx: int) -> bool:
	return idx >= 0 and idx < _disabled.size() and _disabled[idx]


func _on_row_pressed(idx: int) -> void:
	if not is_choice_disabled(idx):
		choice_clicked.emit(idx)


## 确认键、数字键、点选项都先问这里。选项还没摆出来，或刚弹出还在连按时不收；停手够久才算数
func confirm_ready() -> bool:
	if not _pending.is_empty():
		return false
	if _confirm_wait <= 0.0:
		return true
	_confirm_wait = CONFIRM_QUIET_SEC
	return false
