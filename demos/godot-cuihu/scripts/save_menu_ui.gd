class_name SaveMenuUI
extends Node

signal new_game_chosen()

## 看板 #35：存档菜单。探索时按 Esc 打开；启动时如果有存档，先以「继续上次」的样子出现。
## 只管显示和点击，存读规则都在 SaveManager。覆盖存档、读档丢进度这两件事要点第二下才生效。

const GOLD := Color(0.98, 0.88, 0.56)
const REASON_TEXT := {
	"empty": "空",
	"corrupt": "存档文件损坏，读不出来",
	"newer_version": "这个档是更新的版本存的，请先更新游戏",
	"busy": "现在不能读档，等对话或战斗结束再试",
}

var save_manager: SaveManager
var dq: DialogueQuestManager
var player: PlayerController
var growth_panel: GrowthPanelUI
var sect_panel: SectPanelUI
var hud: CuihuHUD
var pages: MenuPages # 全屏页面开着时不弹菜单（#47），由 MenuPages 填
var audio: AudioManager

var is_open: bool = false
var is_start_mode: bool = false
var _armed_btn: Button = null # 已点过一下、等第二下确认的按钮
var _armed_text: String = ""

var ui_layer: CanvasLayer
var overlay_bg: ColorRect
var main_panel: PanelContainer
var title_lbl: Label
var continue_btn: Button
var rows_box: VBoxContainer
var msg_lbl: Label
var close_btn: Button
var sound_btn: Button
var auto_lbl: Label
var save_btns: Dictionary = {} # slot_id -> Button
var load_btns: Dictionary = {}
var info_lbls: Dictionary = {}
var _auto_tween: Tween


func setup(p_sm: SaveManager, p_dq: DialogueQuestManager, p_player: PlayerController, p_growth: GrowthPanelUI,
		p_sect: SectPanelUI, p_hud: CuihuHUD) -> void:
	save_manager = p_sm
	dq = p_dq
	player = p_player
	growth_panel = p_growth
	sect_panel = p_sect
	hud = p_hud
	_build_ui()
	save_manager.slot_saved.connect(_on_slot_saved)
	save_manager.save_failed.connect(_on_save_failed)
	dq.dialogue_opened.connect(func(_n: String, _d: String) -> void: close_menu())


# ------------------------------------------------------------------ 开关

func can_open() -> bool:
	return save_manager.can_save() and not _other_ui_open()


func _other_ui_open() -> bool:
	return dq.is_dialogue_open or dq.is_journal_open or growth_panel.is_open or sect_panel.is_open \
		or (pages != null and pages.is_open)


func open_menu(start_mode: bool = false) -> bool:
	if is_open or not can_open():
		return false
	is_open = true
	is_start_mode = start_mode
	overlay_bg.visible = true
	player.controls_locked = true
	msg_lbl.text = ""
	refresh_ui()
	return true


## 启动时有能读的存档才弹出来；没有就直接开始新的一局
func open_on_launch() -> bool:
	return save_manager.latest_slot() != "" and open_menu(true)


func close_menu() -> void:
	if not is_open:
		return
	var was_start := is_start_mode
	is_open = false
	is_start_mode = false
	overlay_bg.visible = false
	_disarm()
	if save_manager.can_save() and not _other_ui_open():
		player.controls_locked = false
	if was_start:
		new_game_chosen.emit()


# 打开时在 _input 就把按键全收走：区域场景是后加进来的，_unhandled_input 会排在菜单前面
func _input(event: InputEvent) -> void:
	if not is_open or not (event is InputEventKey):
		return
	get_viewport().set_input_as_handled()
	var kev := event as InputEventKey
	if not kev.pressed or kev.echo:
		return
	match _key_of(kev):
		KEY_ESCAPE:
			close_menu()
		KEY_ENTER, KEY_KP_ENTER:
			if is_start_mode:
				_on_continue_pressed()


func _unhandled_input(event: InputEvent) -> void:
	if is_open or not (event is InputEventKey):
		return
	var kev := event as InputEventKey
	if kev.pressed and not kev.echo and _key_of(kev) == KEY_ESCAPE and open_menu():
		get_viewport().set_input_as_handled()


func _key_of(kev: InputEventKey) -> Key:
	return kev.physical_keycode if kev.physical_keycode != KEY_NONE else kev.keycode


# ------------------------------------------------------------------ 操作

func _on_continue_pressed() -> void:
	_do_load(save_manager.latest_slot())


func _on_save_pressed(slot_id: String) -> void:
	var btn: Button = save_btns[slot_id]
	if str(save_manager.describe_slot(slot_id)["status"]) != "empty" and not _confirm(btn, "确定覆盖？"):
		return
	_disarm()
	if save_manager.save_slot(slot_id):
		msg_lbl.text = "已存到「%s」。" % SaveManager.SLOT_LABELS[slot_id]
	refresh_ui()


func _on_load_pressed(slot_id: String) -> void:
	if not is_start_mode and not _confirm(load_btns[slot_id], "确定读取？"):
		msg_lbl.text = "读档会离开当前进度，没存的部分会丢。"
		return
	_do_load(slot_id)


func _do_load(slot_id: String) -> void:
	_disarm()
	var res := save_manager.load_slot(slot_id)
	if res == "ok":
		is_open = false
		is_start_mode = false
		overlay_bg.visible = false # 墨幕期间保持锁定，拉开时由 WorldRouter 放开
	else:
		msg_lbl.text = str(REASON_TEXT.get(res, res))
		refresh_ui()


## 第一下只改按钮文字并返回 false，再点同一个按钮才返回 true
func _confirm(btn: Button, ask: String) -> bool:
	if _armed_btn == btn:
		return true
	_disarm()
	_armed_btn = btn
	_armed_text = btn.text
	btn.text = ask
	return false


func _disarm() -> void:
	if _armed_btn != null:
		_armed_btn.text = _armed_text
	_armed_btn = null


func _on_slot_saved(_slot_id: String, is_auto: bool) -> void:
	if is_auto:
		_flash_auto("已自动存档")


func _on_save_failed(_slot_id: String) -> void:
	msg_lbl.text = "存档没写进去，请检查磁盘空间。"
	_flash_auto("存档没写进去，请检查磁盘空间")


func _flash_auto(text: String) -> void:
	if hud.is_hud_hidden:
		return
	auto_lbl.text = text
	auto_lbl.modulate.a = 1.0
	if _auto_tween != null:
		_auto_tween.kill()
	_auto_tween = create_tween()
	_auto_tween.tween_interval(1.2)
	_auto_tween.tween_property(auto_lbl, "modulate:a", 0.0, 0.6)


# ------------------------------------------------------------------ 刷新

func refresh_ui() -> void:
	title_lbl.text = "江湖再会 · 接着上次玩" if is_start_mode else "系统 · 存档与读档"
	close_btn.text = "开始新的一局" if is_start_mode else "关闭 [Esc]"
	sound_btn.visible = audio != null
	if audio != null:
		sound_btn.text = "声音：关" if audio.is_muted() else "声音：开"
	continue_btn.visible = is_start_mode
	if is_start_mode:
		continue_btn.text = "继续上次 [Enter]　%s" % str(save_manager.describe_slot(save_manager.latest_slot()).get("region_name", ""))
	for sid in SaveManager.ALL_SLOTS:
		var d := save_manager.describe_slot(sid)
		var ok := str(d["status"]) == "ok"
		var lbl: Label = info_lbls[sid]
		if ok:
			lbl.text = "%s　%s　%s\n%s　存于 %s" % [d["character_name"], d["region_name"], d["sect"], d["calendar"], d["saved_text"]]
		else:
			lbl.text = str(REASON_TEXT.get(str(d["status"]), ""))
		(load_btns[sid] as Button).disabled = not ok
		if save_btns.has(sid):
			(save_btns[sid] as Button).visible = not is_start_mode


# ------------------------------------------------------------------ 界面搭建

func _build_ui() -> void:
	ui_layer = CanvasLayer.new()
	ui_layer.name = "SaveMenuLayer"
	ui_layer.layer = 40
	add_child(ui_layer)

	var ui_root := Control.new()
	ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cjk_font := SystemFont.new()
	cjk_font.font_names = PackedStringArray(CuihuHUD.CJK_FONT_NAMES)
	var th := Theme.new()
	th.default_font = cjk_font
	ui_root.theme = th
	ui_layer.add_child(ui_root)

	auto_lbl = _label(ui_root, 12, Color(0.92, 0.90, 0.78))
	auto_lbl.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	auto_lbl.offset_left = -260
	auto_lbl.offset_right = -20
	auto_lbl.offset_top = -72
	auto_lbl.offset_bottom = -50
	auto_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	auto_lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.07, 0.07, 0.9))
	auto_lbl.add_theme_constant_override("outline_size", 4)
	auto_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	auto_lbl.modulate.a = 0.0

	overlay_bg = ColorRect.new()
	overlay_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay_bg.color = Color(0.03, 0.05, 0.05, 0.58)
	overlay_bg.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay_bg.visible = false
	ui_root.add_child(overlay_bg)

	main_panel = PanelContainer.new()
	main_panel.set_anchors_preset(Control.PRESET_CENTER)
	main_panel.offset_left = -330
	main_panel.offset_right = 330
	main_panel.offset_top = -245
	main_panel.offset_bottom = 245
	main_panel.add_theme_stylebox_override("panel", _style(Color(0.10, 0.14, 0.14, 0.97), Color(0.82, 0.68, 0.38, 0.95), 2, 14))
	overlay_bg.add_child(main_panel)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 9)
	main_panel.add_child(root_v)

	title_lbl = _label(root_v, 18, GOLD)
	continue_btn = _button(root_v, "继续上次", 15)
	continue_btn.custom_minimum_size = Vector2(0, 40)
	continue_btn.pressed.connect(_on_continue_pressed)

	rows_box = VBoxContainer.new()
	rows_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rows_box.add_theme_constant_override("separation", 6)
	root_v.add_child(rows_box)
	for sid in SaveManager.ALL_SLOTS:
		_build_row(sid)

	var footer := HBoxContainer.new()
	root_v.add_child(footer)
	msg_lbl = _label(footer, 12, Color(0.94, 0.80, 0.58))
	msg_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sound_btn = _button(footer, "声音：开", 13)
	sound_btn.pressed.connect(func() -> void:
		audio.toggle_mute()
		refresh_ui())
	close_btn = _button(footer, "关闭 [Esc]", 13)
	close_btn.pressed.connect(close_menu)


func _build_row(slot_id: String) -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _style(Color(0.94, 0.90, 0.82, 0.97), Color(0.62, 0.50, 0.30, 0.85), 1, 8))
	rows_box.add_child(card)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	card.add_child(h)
	var name_lbl := _label(h, 13, Color(0.45, 0.27, 0.16))
	name_lbl.text = str(SaveManager.SLOT_LABELS[slot_id])
	name_lbl.custom_minimum_size = Vector2(104, 38)
	name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var info := _label(h, 12, Color(0.17, 0.16, 0.14))
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	info.clip_text = true
	info_lbls[slot_id] = info
	if SaveManager.MANUAL_SLOTS.has(slot_id):
		var sb := _button(h, "存到这里", 12)
		sb.pressed.connect(_on_save_pressed.bind(slot_id))
		save_btns[slot_id] = sb
	var lb := _button(h, "读取", 12)
	lb.pressed.connect(_on_load_pressed.bind(slot_id))
	load_btns[slot_id] = lb


func _label(parent: Control, size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l


func _button(parent: Control, text: String, size: int) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(84, 30)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", Color(0.95, 0.91, 0.80))
	b.add_theme_color_override("font_disabled_color", Color(0.30, 0.28, 0.24))
	b.add_theme_stylebox_override("normal", _style(Color(0.16, 0.20, 0.20, 0.96), Color(0.68, 0.56, 0.32, 0.9), 1, 6))
	b.add_theme_stylebox_override("hover", _style(Color(0.26, 0.32, 0.30, 1.0), Color(0.94, 0.78, 0.42, 1.0), 1, 6))
	b.add_theme_stylebox_override("pressed", _style(Color(0.26, 0.32, 0.30, 1.0), Color(0.94, 0.78, 0.42, 1.0), 1, 6))
	b.add_theme_stylebox_override("disabled", _style(Color(0.36, 0.36, 0.33, 0.55), Color(0.5, 0.46, 0.38, 0.5), 1, 6))
	parent.add_child(b)
	return b


func _style(bg: Color, border: Color, bw: int, margin: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(margin)
	return sb
