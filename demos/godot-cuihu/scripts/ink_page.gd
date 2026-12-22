class_name InkPage
extends Control

## 全屏水墨页的底子：山水背景铺满窗口，内容放在居中的 1280×720 画布（stage）里。
## 子类实现 _fill(root)，数据一变就整页重建，不留半新半旧的控件。

var stage: Control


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
	_fill(stage)


func _page_title() -> String:
	return ""


func _fill(_root: Control) -> void:
	pass


## 返回 true 表示这个键页面自己用掉了
func handle_key(_key: Key) -> bool:
	return false


func side_panel(root: Control) -> Control:
	InkUI.image(root, "ink/panel_right", InkUI.rect(1376, 146, 540, 896))
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(c)
	InkUI.place(c, InkUI.rect(1428, 200, 440, 776))
	return c
