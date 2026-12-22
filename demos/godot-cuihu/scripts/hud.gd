class_name CuihuHUD
extends CanvasLayer

signal preset_selected(index: int)
signal lighting_toggled()
signal dof_toggled()
signal season_cycled()
signal weather_cycled()
signal qi_toggled()
signal qi_style_cycled()
signal battle_toggled()

const CJK_FONT_NAMES := [
	"Hiragino Sans GB",
	"Noto Sans CJK SC",
	"Noto Sans SC",
	"Heiti SC",
	"STHeiti",
	"WenQuanYi Micro Hei",
	"Droid Sans Fallback",
	"Microsoft YaHei",
	"Arial Unicode MS",
]

var root_panel: Control
var btn_presets: Array[Button] = []
var btn_qi: Button
var btn_qi_style: Button
var btn_battle: Button
var btn_season: Button
var btn_weather: Button
var btn_light: Button
var btn_dof: Button
var status_label: Label
var title_main_label: Label
var title_sub_label: Label
var prompt_panel: PanelContainer
var prompt_label: Label
var is_hud_hidden: bool = false


func _ready() -> void:
	_build_ui()


func _build_ui() -> void:
	root_panel = Control.new()
	root_panel.name = "HUDRoot"
	root_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cjk_font := SystemFont.new()
	cjk_font.font_names = PackedStringArray(CJK_FONT_NAMES)
	var hud_theme := Theme.new()
	hud_theme.default_font = cjk_font
	root_panel.theme = hud_theme
	add_child(root_panel)

	# Top-left Title Card (semi-transparent ink-wash panel with gold border)
	var title_box := PanelContainer.new()
	title_box.position = Vector2(18, 16)
	title_box.mouse_filter = Control.MOUSE_FILTER_STOP
	title_box.add_theme_stylebox_override("panel", _make_ink_panel(Color(0.08, 0.11, 0.11, 0.72), Color(0.76, 0.62, 0.34, 0.75)))
	root_panel.add_child(title_box)

	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 2)
	title_box.add_child(tv)

	title_main_label = Label.new()
	title_main_label.text = "翠湖小筑 · HD-2D"
	title_main_label.add_theme_font_size_override("font_size", 18)
	title_main_label.add_theme_color_override("font_color", Color(0.95, 0.85, 0.56))
	tv.add_child(title_main_label)

	title_sub_label = Label.new()
	title_sub_label.text = "Godot 4.7 Forward+ · 像素体素微缩实景"
	title_sub_label.add_theme_font_size_override("font_size", 11)
	title_sub_label.add_theme_color_override("font_color", Color(0.78, 0.85, 0.82, 0.88))
	tv.add_child(title_sub_label)

	# Top-right Compact Two-Row Camera, Qi Aura & Atmosphere Controls (never overlaps title card, plaque or teahouse roof)
	var ctrl_stack := VBoxContainer.new()
	ctrl_stack.name = "TopRightControls"
	ctrl_stack.anchor_left = 1.0
	ctrl_stack.anchor_right = 1.0
	ctrl_stack.offset_left = -690
	ctrl_stack.offset_right = -18
	ctrl_stack.offset_top = 14
	ctrl_stack.offset_bottom = 80
	ctrl_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ctrl_stack.add_theme_constant_override("separation", 5)
	root_panel.add_child(ctrl_stack)

	# Row 1: Camera Presets (1-5)
	var bar_cam := HBoxContainer.new()
	bar_cam.alignment = BoxContainer.ALIGNMENT_END
	bar_cam.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_cam.add_theme_constant_override("separation", 6)
	ctrl_stack.add_child(bar_cam)

	var preset_names := ["1 跟随侠客", "2 侠客近景", "3 拱桥溪瀑", "4 栈桥荷塘", "5 全景"]
	for i in range(preset_names.size()):
		var b := _make_btn(preset_names[i])
		var idx := i
		b.pressed.connect(func(): preset_selected.emit(idx))
		bar_cam.add_child(b)
		btn_presets.append(b)

	# Row 2: Qi Aura (K/V) + Orthogonal Season (C), Weather (T), Day/Dusk (L), DoF (F)
	var bar_atmo := HBoxContainer.new()
	bar_atmo.alignment = BoxContainer.ALIGNMENT_END
	bar_atmo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_atmo.add_theme_constant_override("separation", 6)
	ctrl_stack.add_child(bar_atmo)

	btn_qi = _make_btn("K 运功")
	btn_qi.pressed.connect(func(): qi_toggled.emit())
	bar_atmo.add_child(btn_qi)

	btn_qi_style = _make_btn("V 碧海青莲")
	btn_qi_style.pressed.connect(func(): qi_style_cycled.emit())
	bar_atmo.add_child(btn_qi_style)

	btn_battle = _make_btn("B 演武")
	btn_battle.add_theme_color_override("font_color", Color(0.98, 0.86, 0.48))
	btn_battle.pressed.connect(func(): battle_toggled.emit())
	bar_atmo.add_child(btn_battle)

	btn_season = _make_btn("C 夏·翠荷")
	btn_season.pressed.connect(func(): season_cycled.emit())
	bar_atmo.add_child(btn_season)

	btn_weather = _make_btn("T 晴·微风")
	btn_weather.pressed.connect(func(): weather_cycled.emit())
	bar_atmo.add_child(btn_weather)

	btn_light = _make_btn("L 昼间暖阳")
	btn_light.pressed.connect(func(): lighting_toggled.emit())
	bar_atmo.add_child(btn_light)

	btn_dof = _make_btn("F 景深:开")
	btn_dof.pressed.connect(func(): dof_toggled.emit())
	bar_atmo.add_child(btn_dof)

	# Floating Chinese-style interaction prompt above bottom hint bar
	prompt_panel = PanelContainer.new()
	prompt_panel.name = "InteractPrompt"
	prompt_panel.anchor_left = 0.5
	prompt_panel.anchor_right = 0.5
	prompt_panel.anchor_top = 1.0
	prompt_panel.anchor_bottom = 1.0
	prompt_panel.offset_left = -172
	prompt_panel.offset_right = 172
	prompt_panel.offset_top = -90
	prompt_panel.offset_bottom = -54
	prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pstyle := _make_ink_panel(Color(0.08, 0.14, 0.13, 0.84), Color(0.88, 0.74, 0.42, 0.90))
	pstyle.set_border_width_all(1)
	pstyle.set_corner_radius_all(16)
	pstyle.content_margin_left = 14
	pstyle.content_margin_right = 14
	pstyle.content_margin_top = 6
	pstyle.content_margin_bottom = 6
	prompt_panel.add_theme_stylebox_override("panel", pstyle)
	prompt_panel.visible = false
	root_panel.add_child(prompt_panel)

	prompt_label = Label.new()
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	prompt_label.text = "[E] 落座饮茶"
	prompt_label.add_theme_font_size_override("font_size", 13)
	prompt_label.add_theme_color_override("font_color", Color(0.98, 0.89, 0.58))
	prompt_panel.add_child(prompt_label)

	# Bottom-center Compact Controls Hint (includes K 运功, V 功法, C 四季 & T 天气)
	var hint_panel := PanelContainer.new()
	hint_panel.anchor_left = 0.5
	hint_panel.anchor_right = 0.5
	hint_panel.anchor_top = 1.0
	hint_panel.anchor_bottom = 1.0
	hint_panel.offset_left = -622
	hint_panel.offset_right = 622
	hint_panel.offset_top = -42
	hint_panel.offset_bottom = -14
	hint_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	hint_panel.add_theme_stylebox_override("panel", _make_ink_panel(Color(0.07, 0.10, 0.10, 0.74), Color(0.58, 0.53, 0.39, 0.60)))
	root_panel.add_child(hint_panel)

	status_label = Label.new()
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.text = "WASD 走 | Shift 跑 | B 演武 | P 经脉 | G 门派 | O 任务 | Esc 存档 | K 运功 | V 功法 | J/左键 剑招 | Q 拔剑 | E 交互 | 右键 视角 | 1-5 机位 | C 四季 | T 天气 | L 昼昏 | F 景深 | M 静音 | H 界面"
	status_label.add_theme_font_size_override("font_size", 11)
	status_label.add_theme_color_override("font_color", Color(0.89, 0.91, 0.86))
	hint_panel.add_child(status_label)

	set_active_preset(0)


func set_region_header(main_title: String, subtitle: String) -> void:
	if title_main_label != null:
		title_main_label.text = main_title
	if title_sub_label != null:
		title_sub_label.text = subtitle


func set_interact_prompt(show_prompt: bool, text: String = "") -> void:
	if prompt_panel == null or prompt_label == null:
		return
	if show_prompt and text != "":
		prompt_label.text = text
		prompt_panel.visible = true
	else:
		prompt_panel.visible = false


func set_active_preset(idx: int) -> void:
	for i in range(btn_presets.size()):
		var b := btn_presets[i]
		if i == idx:
			b.add_theme_color_override("font_color", Color(0.98, 0.86, 0.48))
		else:
			b.add_theme_color_override("font_color", Color(0.86, 0.90, 0.88))


func update_season_label(label_text: String) -> void:
	if btn_season != null:
		btn_season.text = label_text


func update_weather_label(label_text: String) -> void:
	if btn_weather != null:
		btn_weather.text = label_text


func update_lighting_label(is_dusk: bool) -> void:
	if btn_light != null:
		btn_light.text = "L 暮色华灯" if is_dusk else "L 昼间暖阳"


func update_dof_label(enabled: bool) -> void:
	if btn_dof != null:
		btn_dof.text = "F 景深:开" if enabled else "F 景深:关"


func update_qi_state(active: bool, channeling: bool, style_label: String, accent_col: Color) -> void:
	if btn_qi != null:
		if channeling:
			btn_qi.text = "K 运功中"
			btn_qi.add_theme_color_override("font_color", accent_col.lerp(Color.WHITE, 0.25))
		elif active:
			btn_qi.text = "K 护体中"
			btn_qi.add_theme_color_override("font_color", accent_col.lerp(Color.WHITE, 0.30))
		else:
			btn_qi.text = "K 运功"
			btn_qi.add_theme_color_override("font_color", Color(0.88, 0.90, 0.88))
	if btn_qi_style != null:
		btn_qi_style.text = style_label
		if active:
			btn_qi_style.add_theme_color_override("font_color", accent_col.lerp(Color.WHITE, 0.22))
		else:
			btn_qi_style.add_theme_color_override("font_color", Color(0.86, 0.90, 0.88))


func set_hud_visible(vis: bool) -> void:
	is_hud_hidden = not vis
	if root_panel != null:
		root_panel.visible = vis


func _make_btn(label_text: String) -> Button:
	var b := Button.new()
	b.text = label_text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.add_theme_font_size_override("font_size", 12)
	b.add_theme_color_override("font_color", Color(0.88, 0.90, 0.88))
	b.add_theme_stylebox_override("normal", _make_ink_panel(Color(0.08, 0.12, 0.12, 0.74), Color(0.68, 0.56, 0.34, 0.65)))
	b.add_theme_stylebox_override("hover", _make_ink_panel(Color(0.15, 0.21, 0.20, 0.88), Color(0.92, 0.76, 0.44, 0.90)))
	b.add_theme_stylebox_override("pressed", _make_ink_panel(Color(0.20, 0.26, 0.24, 0.92), Color(0.98, 0.82, 0.48, 1.0)))
	return b


func _make_ink_panel(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(5)
	sb.content_margin_left = 9
	sb.content_margin_right = 9
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	return sb
