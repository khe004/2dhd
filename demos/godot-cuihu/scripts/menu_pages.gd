class_name MenuPages
extends Node

## 七个全屏页面的总开关（看板 #47、#82）：图标栏、快捷键、谁开谁关、开着时锁住操作，都在这里。
## 页面本身是 InkPage 的子类，互相切换时不关背景。

signal page_changed(page_id: String) # 空串表示已关
signal new_game_chosen() # 启动时选了「开始新的一局」

const KEY_TO_ENTRY := {
	KEY_P: "character", KEY_N: "meridian", KEY_K: "martial", KEY_G: "sect", KEY_O: "quest", KEY_M: "map", KEY_ESCAPE: "system",
}

var saves: SaveManager
var dq: DialogueQuestManager
var player: PlayerController
var hud: CuihuHUD
var martial: MartialMeridianSystem

var is_open: bool = false
var current: String = ""
var ui_layer: CanvasLayer
var icon_bar: MenuIconBar
var pages: Dictionary = {} # id -> InkPage
var character_page := CharacterPage.new()
var meridian_page := MeridianPage.new()
var martial_page := MartialPage.new()
var sect_page := SectPage.new()
var quest_page := QuestPage.new()
var map_page := MapPage.new()
var system_page := SystemPage.new()
var auto_lbl: Label # 右下角的「已自动存档」

var _auto_tween: Tween
var _dirty: bool = false
var _loads: int = 0 # 读过几次档，等墨幕的那一次过时了就作废


func setup(p_saves: SaveManager, p_dq: DialogueQuestManager, p_player: PlayerController, p_hud: CuihuHUD, gs: GameStateStore,
		ms: MartialMeridianSystem, sm: SectManager, director: SectStoryDirector, audio: AudioManager) -> void:
	saves = p_saves
	dq = p_dq
	player = p_player
	hud = p_hud
	martial = ms
	character_page.setup(gs, ms, sm, dq)
	meridian_page.setup(ms)
	martial_page.setup(gs, ms, dq)
	sect_page.setup(sm, director, dq)
	quest_page.setup(dq, character_page)
	map_page.setup(saves.router, player)
	system_page.setup(saves, audio)
	pages = {"character": character_page, "meridian": meridian_page, "martial": martial_page,
		"sect": sect_page, "quest": quest_page, "map": map_page, "system": system_page}

	ui_layer = CanvasLayer.new()
	ui_layer.name = "MenuPagesLayer"
	ui_layer.layer = 26
	ui_layer.visible = false
	add_child(ui_layer)
	for id: String in pages:
		(pages[id] as InkPage).visible = false
		(pages[id] as InkPage).close_requested.connect(close)
		ui_layer.add_child(pages[id])
	icon_bar = MenuIconBar.new()
	ui_layer.add_child(icon_bar)
	_build_auto_note()

	icon_bar.requested.connect(toggle)
	hud.menu_requested.connect(toggle)
	hud.bind_status(gs, ms)
	system_page.loading.connect(_on_loading)
	saves.slot_loaded.connect(_on_slot_loaded.unbind(1))
	saves.slot_saved.connect(func(_id: String, is_auto: bool) -> void:
		if is_auto:
			_flash_auto("已自动存档")
			system_page.forget_auto_load()
			_on_data_changed())
	saves.save_failed.connect(func(id: String) -> void:
		if id == SaveManager.SLOT_AUTO: # 手动存失败，系统页自己会说
			_flash_auto("存档没写进去，请检查磁盘空间"))
	dq.dialogue_opened.connect(func(_n: String, _d: String) -> void: close())
	dq.quest_page_requested.connect(func() -> void: toggle("quest"))

	gs.state_changed.connect(_on_data_changed)
	ms.growth_changed.connect(_on_data_changed)
	for sig: String in SectPage.SECT_SIGNAL_ARGS:
		sm.connect(sig, _on_data_changed.unbind(int(SectPage.SECT_SIGNAL_ARGS[sig])))
	director.story_event.connect(_on_data_changed.unbind(3))
	dq.quest_accepted.connect(_on_data_changed.unbind(1))
	dq.quest_updated.connect(_on_data_changed.unbind(2))
	dq.quest_completed.connect(_on_data_changed.unbind(2))


func page() -> InkPage:
	return pages.get(current)


## 对话、战斗、演出、转场时都不能开
func can_open() -> bool:
	return is_open or saves.can_save()


func toggle(entry_id: String) -> void:
	if is_open and entry_id == current:
		close()
	else:
		open(entry_id)


func open(entry_id: String) -> bool:
	if not can_open() or not pages.has(entry_id):
		return false
	system_page.start_mode = false
	_show(entry_id)
	return true


## 启动时有能读的存档才先问要不要接着玩；没有就返回 false，直接开始新的一局
func open_on_launch() -> bool:
	if saves.latest_slot() == "" or not can_open():
		return false
	system_page.start_mode = true
	_show("system")
	return true


func _show(entry_id: String) -> void:
	current = entry_id
	if not is_open:
		dq.clear_toast() # 走路时留下的提示不带进页面，页面里新弹的照常显示
	is_open = true
	player.controls_locked = true
	for id: String in pages:
		(pages[id] as InkPage).visible = id == entry_id
	page().on_open()
	page().rebuild()
	icon_bar.visible = not system_page.start_mode
	icon_bar.set_current(entry_id)
	icon_bar.set_dot("meridian", MeridianPage.any_affordable(martial))
	ui_layer.visible = true
	page_changed.emit(current)


func close() -> void:
	if not is_open:
		return
	var was_start := system_page.start_mode
	system_page.start_mode = false
	meridian_page.notice = ""
	is_open = false
	current = ""
	ui_layer.visible = false
	if saves.can_save(): # 对话、战斗、墨幕把页面顶掉时，锁由它们自己放
		player.controls_locked = false
	page_changed.emit("")
	if was_start:
		new_game_chosen.emit()


## 读档的墨幕期间保持锁定，拉开时由 WorldRouter 放开
func _on_loading() -> void:
	system_page.start_mode = false
	close()


# 开着的时候在 _input 就把按键收走，免得区域场景抢先响应（它们是后加进来的，_unhandled_input 排在前面）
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
	elif KEY_TO_ENTRY.has(key) and not system_page.start_mode:
		toggle(str(KEY_TO_ENTRY[key]))


func _unhandled_input(event: InputEvent) -> void:
	if is_open or not (event is InputEventKey):
		return
	var kev := event as InputEventKey
	if kev.pressed and not kev.echo and open(str(KEY_TO_ENTRY.get(_key_of(kev), ""))):
		get_viewport().set_input_as_handled()


static func _key_of(kev: InputEventKey) -> Key:
	return kev.physical_keycode if kev.physical_keycode != KEY_NONE else kev.keycode


## 旧存档的穴位退过点：墨幕散了直接带到经脉页，免得忘了重点就去打架
func _on_slot_loaded() -> void:
	_loads += 1
	var mine := _loads
	close()
	meridian_page.notice = ""
	if not martial.points_refunded:
		return
	martial.points_refunded = false
	meridian_page.notice = "经脉改过了，点过的穴位都已退回，请重新点一遍"
	while not can_open(): # 墨幕还没散，或者一读进来就在说话
		await get_tree().process_frame
		if mine != _loads or not is_inside_tree(): # 等的时候又读了别的档
			return
	open("meridian")


## 一次操作会连着发好几个信号，攒到这一帧末尾只重建一次
func _on_data_changed() -> void:
	if is_open and not _dirty:
		_dirty = true
		_refresh.call_deferred()


func _refresh() -> void:
	_dirty = false
	if is_open:
		page().rebuild()
		icon_bar.set_dot("meridian", MeridianPage.any_affordable(martial))


# ------------------------------------------------------------------ 自动存档的小字

func _build_auto_note() -> void:
	var layer := CanvasLayer.new()
	layer.name = "AutosaveNote"
	layer.layer = 40
	add_child(layer)
	auto_lbl = InkUI.label(layer, "", Rect2(), 24, InkUI.PAPER, false, HORIZONTAL_ALIGNMENT_RIGHT, 7)
	auto_lbl.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	auto_lbl.offset_left = -300
	auto_lbl.offset_right = -20
	auto_lbl.offset_top = -72
	auto_lbl.offset_bottom = -46
	auto_lbl.modulate.a = 0.0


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
