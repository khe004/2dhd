class_name MenuPages
extends Node

## 全屏页面的总开关（看板 #47）：管人物页、经脉页，也把图标栏和快捷键转给旧的武学、门派、任务、系统面板。
## 旧面板以后逐个换成 InkPage，换的时候只动 open()。

signal page_changed(page_id: String) # 空串表示已关

const KEY_TO_ENTRY := {KEY_P: "character", KEY_N: "meridian", KEY_K: "martial", KEY_G: "sect", KEY_O: "quest"}

var save_menu: SaveMenuUI
var growth: GrowthPanelUI
var sect_panel: SectPanelUI
var dq: DialogueQuestManager
var player: PlayerController
var hud: CuihuHUD
var martial: MartialMeridianSystem

var is_open: bool = false
var current: String = ""
var ui_layer: CanvasLayer
var icon_bar: MenuIconBar
var character_page: CharacterPage
var meridian_page: MeridianPage


func setup(p_save_menu: SaveMenuUI, gs: GameStateStore, ms: MartialMeridianSystem, sm: SectManager, audio: AudioManager) -> void:
	save_menu = p_save_menu
	save_menu.audio = audio
	growth = save_menu.growth_panel
	sect_panel = save_menu.sect_panel
	dq = save_menu.dq
	player = save_menu.player
	hud = save_menu.hud
	martial = ms
	save_menu.pages = self

	ui_layer = CanvasLayer.new()
	ui_layer.name = "MenuPagesLayer"
	ui_layer.layer = 26
	ui_layer.visible = false
	add_child(ui_layer)
	character_page = CharacterPage.new()
	character_page.setup(gs, ms, sm)
	ui_layer.add_child(character_page)
	meridian_page = MeridianPage.new()
	meridian_page.setup(ms)
	ui_layer.add_child(meridian_page)
	icon_bar = MenuIconBar.new()
	ui_layer.add_child(icon_bar)

	icon_bar.requested.connect(toggle)
	hud.menu_requested.connect(toggle)
	hud.bind_status(gs, ms)
	gs.state_changed.connect(_on_data_changed)
	ms.growth_changed.connect(_on_data_changed)
	dq.dialogue_opened.connect(func(_n: String, _d: String) -> void: close())


func page() -> InkPage:
	return meridian_page if current == "meridian" else character_page


## 对话、战斗、转场，或别的面板开着时都不能开
func can_open() -> bool:
	return is_open or (save_menu.can_open() and not save_menu.is_open)


func toggle(entry_id: String) -> void:
	if is_open and entry_id == current:
		close()
	else:
		open(entry_id)


func open(entry_id: String) -> bool:
	if not can_open():
		return false
	if entry_id != "character" and entry_id != "meridian":
		close()
		match entry_id:
			"martial":
				growth.set_panel_visible(true)
			"sect":
				sect_panel.set_panel_visible(true)
			"quest":
				dq.set_journal_visible(true)
			"system":
				save_menu.open_menu()
		return true
	current = entry_id
	is_open = true
	player.controls_locked = true
	hud.set_interact_prompt(false)
	if entry_id == "meridian":
		meridian_page.in_detail = false
	character_page.visible = entry_id == "character"
	meridian_page.visible = entry_id == "meridian"
	page().rebuild()
	icon_bar.set_current(entry_id)
	icon_bar.set_dot("meridian", MeridianPage.any_affordable(martial))
	ui_layer.visible = true
	page_changed.emit(current)
	return true


func close() -> void:
	if not is_open:
		return
	is_open = false
	current = ""
	ui_layer.visible = false
	if save_menu.can_open():
		player.controls_locked = false
	page_changed.emit("")


# 开着的时候在 _input 就把按键收走，免得区域场景或别的面板抢先响应（和存档菜单同一做法）
func _input(event: InputEvent) -> void:
	if not is_open or not (event is InputEventKey):
		return
	get_viewport().set_input_as_handled()
	var kev := event as InputEventKey
	if not kev.pressed or kev.echo:
		return
	var key := _key_of(kev)
	if page().handle_key(key):
		return
	if key == KEY_ESCAPE:
		close()
	elif KEY_TO_ENTRY.has(key):
		toggle(str(KEY_TO_ENTRY[key]))


func _unhandled_input(event: InputEvent) -> void:
	if is_open or not (event is InputEventKey):
		return
	var kev := event as InputEventKey
	if not kev.pressed or kev.echo:
		return
	# G、O、K、Esc 由各自的旧面板处理，这里只接两个新页面
	var id := str(KEY_TO_ENTRY.get(_key_of(kev), ""))
	if (id == "character" or id == "meridian") and open(id):
		get_viewport().set_input_as_handled()


static func _key_of(kev: InputEventKey) -> Key:
	return kev.physical_keycode if kev.physical_keycode != KEY_NONE else kev.keycode


func _on_data_changed() -> void:
	if is_open:
		page().rebuild.call_deferred()
		icon_bar.set_dot("meridian", MeridianPage.any_affordable(martial))
