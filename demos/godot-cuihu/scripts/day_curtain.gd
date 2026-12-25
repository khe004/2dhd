class_name DayCurtain
extends CanvasLayer

## 过一夜、一旬或一月的过场（任务 #58、#101）：天色压到夜里 → 换日 → 写上新的一天 → 天亮。
## 只管画面和锁操作；换日由调用方传进来，在全黑时执行。

const DUSK := Color(0.16, 0.10, 0.16)
const NIGHT := Color(0.02, 0.03, 0.06)
const DAWN := Color(0.93, 0.80, 0.62)

var player: PlayerController = null
var game_state: GameStateStore = null
var busy_fn: Callable = Callable() # 换日后又弹了对话之类的，就不放开操作

var _sky: ColorRect
var _text: Label
var _tween: Tween = null


func _init() -> void:
	layer = 60
	_sky = ColorRect.new()
	_sky.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sky.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_sky)
	visible = false


func setup(p_player: PlayerController, p_gs: GameStateStore, p_busy_fn: Callable) -> void:
	player = p_player
	game_state = p_gs
	busy_fn = p_busy_fn
	_text = Label.new()
	_text.set_anchors_preset(Control.PRESET_FULL_RECT)
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_text.add_theme_font_override("font", InkUI.title_font())
	_text.add_theme_font_size_override("font_size", 44)
	_text.add_theme_color_override("font_color", InkUI.CREAM)
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_text)


## 过场里按键全收走（面板都在 _input 或 _unhandled_input 里等键，本节点挂在它们之后，会先收到）
func _input(event: InputEvent) -> void:
	if is_playing() and (event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton):
		get_viewport().set_input_as_handled()


## 读档时中止：还没换的那一天就不换了
func abort() -> void:
	if not is_playing():
		return
	_tween.kill()
	_tween = null
	_done()


func is_playing() -> bool:
	return _tween != null and _tween.is_running()


func play(pass_night: Callable, days: int = 1) -> void:
	if is_playing():
		return
	visible = true
	if player != null:
		player.controls_locked = true
	_sky.color = Color(DUSK, 0.0)
	_text.modulate.a = 0.0
	_tween = create_tween()
	_tween.tween_property(_sky, "color", Color(DUSK, 0.75), 0.6)
	_tween.tween_property(_sky, "color", Color(NIGHT, 1.0), 0.6)
	_tween.tween_callback(func() -> void:
		pass_night.call()
		_text.text = date_text() if days <= 1 else "%s\n%s" % ["弹指一旬" if days < 30 else "忽焉一月", date_text()])
	_tween.tween_property(_text, "modulate:a", 1.0, 0.4)
	_tween.tween_interval(0.9)
	_tween.tween_property(_text, "modulate:a", 0.0, 0.3)
	_tween.tween_property(_sky, "color", Color(DAWN, 0.55), 0.5)
	_tween.tween_property(_sky, "color", Color(DAWN, 0.0), 0.7)
	_tween.tween_callback(_done)


func date_text() -> String:
	var cal := game_state.world_calendar
	return "%s · %s · %s" % [GameStateStore.SEASON_NAMES[int(cal["season_index"])], GameStateStore.date_text(cal), GameStateStore.SHICHEN_NAMES[int(cal["shichen_index"])]]


func _done() -> void:
	_tween = null
	visible = false
	if player != null and not (busy_fn.is_valid() and bool(busy_fn.call())):
		player.controls_locked = false
