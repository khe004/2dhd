class_name CuihuHUD
extends CanvasLayer

signal preset_selected(index: int)
signal lighting_toggled()
signal dof_toggled()

var root_panel: Control
var btn_presets: Array[Button] = []
var btn_light: Button
var btn_dof: Button
var status_label: Label
var is_hud_hidden: bool = false

func _ready() -> void:
	_build_ui()


func _build_ui() -> void:
	root_panel = Control.new()
	root_panel.name = "HUDRoot"
	root_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_panel)

	# Top-left Title Card (semi-transparent ink-wash panel with gold border)
	var title_box := PanelContainer.new()
	title_box.position = Vector2(18, 16)
	title_box.add_theme_stylebox_override("panel", _make_ink_panel(Color(0.08, 0.11, 0.11, 0.72), Color(0.76, 0.62, 0.34, 0.75)))
	root_panel.add_child(title_box)

	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 2)
	title_box.add_child(tv)

	var t_main := Label.new()
	t_main.text = "翠湖小筑 · HD-2D"
	t_main.add_theme_font_size_override("font_size", 18)
	t_main.add_theme_color_override("font_color", Color(0.95, 0.85, 0.56))
	tv.add_child(t_main)

	var t_sub := Label.new()
	t_sub.text = "Godot 4.7 Forward+ · 像素体素微缩实景"
	t_sub.add_theme_font_size_override("font_size", 11)
	t_sub.add_theme_color_override("font_color", Color(0.78, 0.85, 0.82, 0.88))
	tv.add_child(t_sub)

	# Top-right Camera & Render Controls
	var bar := HBoxContainer.new()
	bar.anchor_left = 1.0
	bar.anchor_right = 1.0
	bar.offset_left = -560
	bar.offset_right = -18
	bar.offset_top = 16
	bar.offset_bottom = 52
	bar.alignment = BoxContainer.ALIGNMENT_END
	bar.add_theme_constant_override("separation", 6)
	root_panel.add_child(bar)

	var preset_names := ["1 全景主视角", "2 侠客近景", "3 拱桥溪瀑", "4 栈桥荷塘"]
	for i in range(preset_names.size()):
		var b := _make_btn(preset_names[i])
		var idx := i
		b.pressed.connect(func(): preset_selected.emit(idx))
		bar.add_child(b)
		btn_presets.append(b)

	btn_light = _make_btn("L 昼间暖阳")
	btn_light.pressed.connect(func(): lighting_toggled.emit())
	bar.add_child(btn_light)

	btn_dof = _make_btn("F 景深:开")
	btn_dof.pressed.connect(func(): dof_toggled.emit())
	bar.add_child(btn_dof)

	# Bottom-center Compact Controls Hint
	var hint_panel := PanelContainer.new()
	hint_panel.anchor_left = 0.5
	hint_panel.anchor_right = 0.5
	hint_panel.anchor_top = 1.0
	hint_panel.anchor_bottom = 1.0
	hint_panel.offset_left = -335
	hint_panel.offset_right = 335
	hint_panel.offset_top = -44
	hint_panel.offset_bottom = -14
	hint_panel.add_theme_stylebox_override("panel", _make_ink_panel(Color(0.07, 0.10, 0.10, 0.68), Color(0.55, 0.52, 0.40, 0.55)))
	root_panel.add_child(hint_panel)

	status_label = Label.new()
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.text = "WASD/方向键：侠客漫步  |  右键拖拽：视角微调  |  1-4：机位  |  L：昼昏切换  |  F：移轴景深  |  H：隐藏界面"
	status_label.add_theme_font_size_override("font_size", 12)
	status_label.add_theme_color_override("font_color", Color(0.88, 0.90, 0.85))
	hint_panel.add_child(status_label)

	set_active_preset(0)


func set_active_preset(idx: int) -> void:
	for i in range(btn_presets.size()):
		var b := btn_presets[i]
		if i == idx:
			b.add_theme_color_override("font_color", Color(0.98, 0.86, 0.48))
		else:
			b.add_theme_color_override("font_color", Color(0.86, 0.90, 0.88))


func update_lighting_label(is_dusk: bool) -> void:
	if btn_light != null:
		btn_light.text = "L 暮色华灯" if is_dusk else "L 昼间暖阳"


func update_dof_label(enabled: bool) -> void:
	if btn_dof != null:
		btn_dof.text = "F 景深:开" if enabled else "F 景深:关"


func set_hud_visible(vis: bool) -> void:
	is_hud_hidden = not vis
	if root_panel != null:
		root_panel.visible = vis


func _make_btn(label_text: String) -> Button:
	var b := Button.new()
	b.text = label_text
	b.focus_mode = Control.FOCUS_NONE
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
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	return sb
