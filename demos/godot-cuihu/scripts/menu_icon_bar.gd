class_name MenuIconBar
extends Control

## 右上角的菱形图标栏。主界面和全屏页面各放一条，点击只发 requested，由 MenuPages 决定开什么。
## 还没做的功能不放图标；做好后在 ENTRIES 里加一行。

signal requested(entry_id: String)

const ENTRIES := [
	{"id": "character", "key": "P", "name": "人物", "art": "silhouettes/chong"},
	{"id": "meridian", "key": "N", "name": "经脉", "art": "silhouettes/sit"},
	{"id": "martial", "key": "K", "name": "武学", "art": "icons/menu_book"},
	{"id": "sect", "key": "G", "name": "门派", "art": "icons/menu_gate"},
	{"id": "quest", "key": "O", "name": "任务", "art": "icons/menu_quest"},
	{"id": "map", "key": "M", "name": "地图", "art": "icons/menu_map"},
	{"id": "system", "key": "Esc", "name": "系统", "art": "icons/menu_esc"},
]
const STEP := 114.0

var buttons: Dictionary = {} # id -> Button
var _frames: Dictionary = {}
var _reds: Dictionary = {} # 当前页的朱红底
var _names: Dictionary = {}
var _dots: Dictionary = {}


func _init() -> void:
	name = "MenuIconBar"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = InkUI.theme()
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	var w := STEP * ENTRIES.size()
	offset_left = -(w + 26.0) * InkUI.U
	offset_right = -26.0 * InkUI.U
	offset_top = 14.0 * InkUI.U
	offset_bottom = 164.0 * InkUI.U
	var line := ColorRect.new()
	line.color = Color("15181a")
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(line)
	InkUI.place(line, InkUI.rect(20, 55, w + 6, 5))
	for i in range(ENTRIES.size()):
		_build_entry(i, ENTRIES[i])


func _build_entry(i: int, e: Dictionary) -> void:
	var id := str(e["id"])
	var b := InkUI.hit_area(self, InkUI.rect(i * STEP, 0, STEP, 150), func() -> void: requested.emit(id),
		"%s（%s）" % [e["name"], e["key"]])
	_frames[id] = InkUI.diamond(b, InkUI.rect(0, 0, 114, 114))
	var red := InkUI.image(b, "ink/diamond_on", InkUI.rect(0, 0, 114, 114))
	red.visible = false
	b.move_child(red, 1) # 墨底之上、细框之下
	_reds[id] = red
	var is_figure := str(e["art"]).begins_with("silhouettes/")
	InkUI.image(b, str(e["art"]), InkUI.rect(21, 11, 72, 72) if is_figure else InkUI.rect(33, 22, 48, 48), Color("f3eee0"))
	InkUI.label(b, str(e["key"]), InkUI.rect(0, 83, STEP, 26), 22, Color.WHITE, false, HORIZONTAL_ALIGNMENT_CENTER, 7)
	_names[id] = InkUI.label(b, str(e["name"]), InkUI.rect(0, 112, STEP, 30), 26, InkUI.PAPER, true, HORIZONTAL_ALIGNMENT_CENTER, 7)
	var dot := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("c8372a")
	sb.border_color = Color("1a1a1a")
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	dot.add_theme_stylebox_override("panel", sb)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.visible = false
	b.add_child(dot)
	InkUI.place(dot, InkUI.rect(78, 12, 20, 20))
	_dots[id] = dot
	b.mouse_entered.connect(func() -> void: b.modulate = Color(1.25, 1.25, 1.25))
	b.mouse_exited.connect(func() -> void: b.modulate = Color.WHITE)
	buttons[id] = b


func set_current(id: String) -> void:
	for k: String in _frames:
		(_reds[k] as TextureRect).visible = k == id
		(_frames[k] as TextureRect).modulate = InkUI.FRAME_ON if k == id else InkUI.FRAME
		(_names[k] as Label).add_theme_color_override("font_color", Color("ffe08a") if k == id else InkUI.PAPER)


## 红点：有事可做时才亮
func set_dot(id: String, on: bool) -> void:
	(_dots[id] as Panel).visible = on


func has_dot(id: String) -> bool:
	return (_dots[id] as Panel).visible
