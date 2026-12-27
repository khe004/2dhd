class_name InkPage
extends Control

## 全屏水墨页的底子：山水背景铺满窗口，内容放在居中的 1280×720 画布（stage）里。
## 子类实现 _fill(root)，数据一变就整页重建，不留半新半旧的控件。

signal close_requested()

const CONFIRM_QUIET_MS := 400 # 第一下之后停手这么久才收第二下，免得双击直接确认

var stage: Control
var tab: int = 0
var tab_btns: Array[Button] = []
var armed: String = "" # 已点过一下、等第二下确认的操作，例如 "save:slot_1"

var _armed_ms: int = 0


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = InkUI.theme()
	var bg := InkUI.image(self, "ink/page_bg", Rect2())
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	stage = Control.new()
	stage.name = "Stage"
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.set_anchors_preset(Control.PRESET_CENTER)
	stage.offset_left = -640
	stage.offset_right = 640
	stage.offset_top = -360
	stage.offset_bottom = 360
	add_child(stage)


func rebuild() -> void:
	InkUI.clear(stage)
	InkUI.image(stage, "ink/title_stroke", InkUI.rect(-46, -8, 500, 144))
	InkUI.label(stage, _page_title(), InkUI.rect(96, 20, 300, 92), 76, InkUI.PAPER, true, HORIZONTAL_ALIGNMENT_LEFT, 6)
	tab_btns.clear()
	var names := _tabs()
	for i in range(names.size()):
		var b := InkUI.hit_area(stage, InkUI.rect(476 + i * 182, 24, 176, 84), set_tab.bind(i))
		InkUI.image(b, "ink/button_red" if i == tab else "ink/button_grey", InkUI.rect(0, 0, 176, 84))
		InkUI.label(b, names[i], InkUI.rect(0, 0, 176, 78), 44, Color("fff3dc") if i == tab else Color("cfc8b6"), true, HORIZONTAL_ALIGNMENT_CENTER)
		tab_btns.append(b)
	_fill(stage)
	if _has_back():
		InkUI.text_button(stage, "返回", InkUI.rect(84, 1008, 96, 56), 38, Color("f3ead2"), close_requested.emit, true, 8)
		InkUI.label(stage, "Esc", InkUI.rect(182, 1016, 60, 44), 22, InkUI.GOLD, false, HORIZONTAL_ALIGNMENT_LEFT, 7)


func set_tab(i: int) -> void:
	tab = i
	rebuild.call_deferred()


## 标题右边的分页，没有就不画
func _tabs() -> Array[String]:
	return []


func _has_back() -> bool:
	return true


## 打开页面时先调一次，把上次看到一半的状态收好
func on_open() -> void:
	armed = ""


## 覆盖存档这类收不回来的事要点两下：第一下只记住并返回 false，停一下再点同一处才返回 true
func confirm(act: String) -> bool:
	var now := Time.get_ticks_msec()
	if armed == act and now - _armed_ms >= CONFIRM_QUIET_MS:
		armed = ""
		return true
	armed = act
	_armed_ms = now
	return false


func _page_title() -> String:
	return ""


func _fill(_root: Control) -> void:
	pass


## 返回 true 表示这个键页面自己用掉了
func handle_key(_key: Key) -> bool:
	return false


## 左右两块墨板，返回里面放内容的一层
func left_panel(root: Control) -> Control:
	InkUI.image(root, "ink/panel_left", InkUI.rect(16, 146, 520, 896))
	return _content(root, InkUI.rect(66, 196, 420, 790))


func right_panel(root: Control) -> Control:
	InkUI.image(root, "ink/panel_right", InkUI.rect(1364, 146, 560, 896))
	return _content(root, InkUI.rect(1408, 196, 466, 790))


func heading(parent: Control, text: String, y: float, size: float = 46) -> void:
	InkUI.label(parent, text, InkUI.rect(0, y, 420, size * 1.2), size, InkUI.CREAM, true)


func _content(root: Control, r: Rect2) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(c)
	InkUI.place(c, r)
	return c


func side_panel(root: Control) -> Control:
	InkUI.image(root, "ink/panel_right", InkUI.rect(1376, 146, 540, 896))
	return _content(root, InkUI.rect(1428, 200, 440, 776))
