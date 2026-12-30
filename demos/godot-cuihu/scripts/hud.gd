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
signal menu_requested(entry_id: String) # 右上角图标栏（#47），由 MenuPages 处理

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
var demo_root: Control # 只在 --demo-controls 时显示：机位、天气、运功等演示按钮和底部提示条
var demo_controls: bool = false
var region_label: Label
var date_label: Label
var is_late_night: Callable # () -> bool：夜里巡山的时候，时辰牌写亥时
var day_guide_label: Label # 眼下该做什么（门派地界里才有）
var day_guide_bg: TextureRect # 墨条衬底，亮处也看得清
var shichen_label: Label
var icon_bar: MenuIconBar
var _stamina_alpha: float = -1.0 # 负数：还没定过，头一次直接到位，不淡入淡出
var _stamina_tween: Tween
var bars: Dictionary = {} # hp / qi / stamina -> InkStatBar
var _game_state: GameStateStore
var _martial: MartialMeridianSystem
var prompt_panel: PanelContainer
var prompt_label: Label
var is_hud_hidden: bool = false
var is_talking: bool = false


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

	_build_status_card()
	icon_bar = MenuIconBar.new()
	icon_bar.requested.connect(func(id: String) -> void: menu_requested.emit(id))
	root_panel.add_child(icon_bar)

	demo_root = Control.new()
	demo_root.name = "DemoControls"
	demo_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	demo_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	demo_root.visible = false
	root_panel.add_child(demo_root)

	# 演示用的机位、斗气、天气按钮，放在底部提示条上方
	var ctrl_stack := VBoxContainer.new()
	ctrl_stack.name = "TopRightControls"
	ctrl_stack.anchor_left = 1.0
	ctrl_stack.anchor_right = 1.0
	ctrl_stack.offset_left = -690
	ctrl_stack.offset_right = -18
	ctrl_stack.anchor_top = 1.0
	ctrl_stack.anchor_bottom = 1.0
	ctrl_stack.offset_top = -116
	ctrl_stack.offset_bottom = -50
	ctrl_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ctrl_stack.add_theme_constant_override("separation", 5)
	demo_root.add_child(ctrl_stack)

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

	# Row 2: Qi Aura (U/V) + Orthogonal Season (C), Weather (T), Day/Dusk (L), DoF (F)
	var bar_atmo := HBoxContainer.new()
	bar_atmo.alignment = BoxContainer.ALIGNMENT_END
	bar_atmo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_atmo.add_theme_constant_override("separation", 6)
	ctrl_stack.add_child(bar_atmo)

	btn_qi = _make_btn("U 运功")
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
	var pstyle := StyleBoxTexture.new()
	pstyle.texture = InkUI.tex("ink/title_stroke")
	pstyle.expand_margin_left = 24
	pstyle.expand_margin_right = 24
	pstyle.expand_margin_top = 8
	pstyle.expand_margin_bottom = 8
	prompt_panel.add_theme_stylebox_override("panel", pstyle)
	prompt_panel.visible = false
	root_panel.add_child(prompt_panel)

	prompt_label = Label.new()
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	prompt_label.text = "[E] 落座饮茶"
	prompt_label.add_theme_font_override("font", InkUI.body_font())
	prompt_label.add_theme_font_size_override("font_size", 18)
	prompt_label.add_theme_color_override("font_color", InkUI.CREAM)
	prompt_panel.add_child(prompt_label)

	# Bottom-center Compact Controls Hint （只在演示模式显示）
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
	demo_root.add_child(hint_panel)

	status_label = Label.new()
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.text = "【演示】B 演武 | U 运功 | V 功法 | 1-5 机位 | C 四季 | T 天气 | L 昼昏 | F 景深 | J/左键 剑招 | Q 拔剑 | Shift 跑 | 右键 视角 | H 界面"
	status_label.add_theme_font_size_override("font_size", 11)
	status_label.add_theme_color_override("font_color", Color(0.89, 0.91, 0.86))
	hint_panel.add_child(status_label)

	set_active_preset(0)


## 左上角：头像、三条数值、时辰和地名
func _build_status_card() -> void:
	var card := Control.new()
	card.name = "StatusCard"
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.theme = InkUI.theme()
	root_panel.add_child(card)
	InkUI.image(card, "ink/hud_stroke", InkUI.rect(110, 24, 560, 190))
	var face := Control.new()
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	card.add_child(face)
	InkUI.place(face, InkUI.rect(44, 41, 156, 156))
	var face_tex := InkUI.tex("portraits/hero_face")
	face.draw.connect(func() -> void:
		var uv := PackedVector2Array([Vector2(0.5, 0), Vector2(1, 0.5), Vector2(0.5, 1), Vector2(0, 0.5)])
		var pts := PackedVector2Array()
		for p in uv:
			pts.append(p * face.size)
		face.draw_polygon(pts, PackedColorArray([Color.WHITE]), uv, face_tex))
	InkUI.image(card, "ink/diamond_frame", InkUI.rect(36, 33, 172, 172), InkUI.GOLD)
	var rows := [["气血", "hp"], ["真气", "qi"], ["精力", "stamina"]]
	for i in range(rows.size()):
		bars[rows[i][1]] = InkStatBar.create(card, str(rows[i][0]), str(rows[i][1]), InkUI.rect(222, 58 + i * 43, 370, 44))
	var seal := InkUI.seal(card, "辰时", 37, 208, 27)
	shichen_label = seal.get_child(0) as Label
	date_label = InkUI.label(card, "", InkUI.rect(122, 204, 400, 50), 34, InkUI.PAPER, true, HORIZONTAL_ALIGNMENT_LEFT, 9)
	region_label = InkUI.label(card, "翠湖小筑", InkUI.rect(38, 254, 500, 50), 34, InkUI.CREAM, true, HORIZONTAL_ALIGNMENT_LEFT, 9)
	day_guide_bg = InkUI.image(card, "ink/hud_stroke", InkUI.rect(24, 302, 640, 46))
	day_guide_bg.visible = false
	day_guide_label = InkUI.label(card, "", InkUI.rect(40, 304, 620, 40), 25, InkUI.PAPER, false, HORIZONTAL_ALIGNMENT_LEFT, 8)
	InkUI.hit_area(card, InkUI.rect(36, 33, 172, 172), func() -> void: menu_requested.emit("character"), "人物（P）")


func bind_status(gs: GameStateStore, ms: MartialMeridianSystem) -> void:
	_game_state = gs
	_martial = ms
	gs.state_changed.connect(refresh_status)
	gs.stamina_changed.connect(_refresh_stamina)
	gs.calendar_advanced.connect(func(_c: Dictionary) -> void: refresh_status())
	ms.growth_changed.connect(refresh_status)
	refresh_status()


func refresh_status() -> void:
	if _game_state == null or _martial == null:
		return
	# 探索时气血、真气总是满的，战斗里另有自己的血条
	var d := _martial.compute_derived_stats(_game_state)
	(bars["hp"] as InkStatBar).set_values(int(d["max_hp"]), int(d["max_hp"]))
	(bars["qi"] as InkStatBar).set_values(int(d["max_qi"]), int(d["max_qi"]))
	_refresh_stamina()
	var cal := _game_state.world_calendar
	shichen_label.text = GameStateStore.SHICHEN_NAMES[11 if is_late_night.is_valid() and is_late_night.call() else clampi(int(cal["shichen_index"]), 0, 11)]
	date_label.text = "%s · %s" % [GameStateStore.SEASON_NAMES[GameStateStore.season_of(cal)], GameStateStore.date_text(cal)]
	icon_bar.set_dot("meridian", MeridianPage.any_affordable(_martial))


## 精力满着就收起来，用过才露面
func _refresh_stamina() -> void:
	var bar := bars["stamina"] as InkStatBar
	bar.set_values(_game_state.stamina, _game_state.max_stamina)
	var want := 0.0 if _game_state.stamina >= _game_state.max_stamina else 1.0
	if _stamina_alpha < 0.0:
		_stamina_alpha = want
		bar.modulate.a = want
	if not is_equal_approx(want, _stamina_alpha):
		_stamina_alpha = want
		if _stamina_tween != null:
			_stamina_tween.kill()
		_stamina_tween = bar.create_tween()
		_stamina_tween.tween_property(bar, "modulate:a", want, 0.15 if want > 0.0 else 0.6)


static func _cn_day(n: int) -> String:
	const D := ["", "一", "二", "三", "四", "五", "六", "七", "八", "九"]
	if n >= 1000:
		return str(n)
	if n >= 100: # 大地图上一趟走得久
		var rest := n % 100
		return str(D[floori(n / 100.0) % 10]) + "百" + ("零" if rest > 0 and rest < 10 else "一" if rest >= 10 and rest < 20 else "") + _cn_day(rest)
	var tens := floori(n / 10.0)
	return ("" if tens == 0 else ("十" if tens == 1 else str(D[tens]) + "十")) + str(D[n % 10])


## 演示按钮和对应按键（机位、天气、运功、演武），正式版默认收起，启动时加 --demo-controls 才有
func set_demo_controls(on: bool) -> void:
	demo_controls = on
	demo_root.visible = on


## 只显示地名；副标题是开发说明，不给玩家看
func set_region_header(main_title: String, _subtitle: String) -> void:
	region_label.text = main_title.get_slice(" · ", 0)


func set_day_guide(text: String) -> void:
	day_guide_label.text = "" if text == "" else "◆ " + text
	day_guide_bg.visible = text != ""
	refresh_status()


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
			btn_qi.text = "U 运功中"
			btn_qi.add_theme_color_override("font_color", accent_col.lerp(Color.WHITE, 0.25))
		elif active:
			btn_qi.text = "U 护体中"
			btn_qi.add_theme_color_override("font_color", accent_col.lerp(Color.WHITE, 0.30))
		else:
			btn_qi.text = "U 运功"
			btn_qi.add_theme_color_override("font_color", Color(0.88, 0.90, 0.88))
	if btn_qi_style != null:
		btn_qi_style.text = style_label
		if active:
			btn_qi_style.add_theme_color_override("font_color", accent_col.lerp(Color.WHITE, 0.22))
		else:
			btn_qi_style.add_theme_color_override("font_color", Color(0.86, 0.90, 0.88))


func set_hud_visible(vis: bool) -> void:
	is_hud_hidden = not vis
	_sync_root()


## 和 NPC 说话时整个收起；和 H 键的隐藏各记各的
func set_talking(on: bool) -> void:
	is_talking = on
	_sync_root()


func _sync_root() -> void:
	if root_panel != null:
		root_panel.visible = not is_hud_hidden and not is_talking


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
