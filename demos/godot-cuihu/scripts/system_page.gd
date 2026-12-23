class_name SystemPage
extends InkPage

## 系统页（Esc）：四幅存档挂轴、更早的自动存档、声音开关。启动时如果有存档，先以「继续上次」的样子出现。
## 只管显示和点击，存读规则都在 SaveManager。覆盖存档、读档丢进度这两件事要点第二下才生效。

signal loading() # 读档已经开始，墨幕落下

const REASON_TEXT := {
	"empty": "空",
	"corrupt": "存档坏了，读不出来",
	"newer_version": "是更新的版本存的，请先更新游戏",
	"busy": "现在不能读档，等对话或战斗结束再试",
}
const NOW_SLOTS: Array[String] = ["auto", "slot_1", "slot_2", "slot_3"]
const OLD_SLOTS: Array[String] = ["auto_prev", "auto_prev2"]

var saves: SaveManager
var audio: AudioManager
var start_mode: bool = false
var show_old: bool = false
var message: String = ""
var armed: String = "" # 已点过一下、等第二下确认的操作，例如 "save:slot_1"

var save_btns: Dictionary = {} # slot_id -> Button
var load_btns: Dictionary = {}
var sound_btn: Button
var old_btn: Button
var continue_btn: Button


func setup(p_saves: SaveManager, p_audio: AudioManager) -> void:
	saves = p_saves
	audio = p_audio


func _page_title() -> String:
	return "再会" if start_mode else "系统"


func _has_back() -> bool:
	return false


func on_open() -> void:
	show_old = false
	message = ""
	armed = ""


func handle_key(key: Key) -> bool:
	if start_mode and (key == KEY_ENTER or key == KEY_KP_ENTER):
		continue_last()
		return true
	return false


# ------------------------------------------------------------------ 操作

func continue_last() -> void:
	_do_load(saves.latest_slot())


func press_save(slot_id: String) -> void:
	if str(saves.describe_slot(slot_id)["status"]) != "empty" and not _confirm("save:" + slot_id):
		message = "再点一下，覆盖「%s」原来的进度。" % SaveManager.SLOT_LABELS[slot_id]
		rebuild()
		return
	armed = ""
	message = "存档没写进去，请检查磁盘空间。"
	if saves.save_slot(slot_id):
		message = "已存到「%s」。" % SaveManager.SLOT_LABELS[slot_id]
	rebuild()


func press_load(slot_id: String) -> void:
	if not start_mode and not _confirm("load:" + slot_id):
		message = "再点一下就读档。现在没存的进度会丢。"
		rebuild()
		return
	_do_load(slot_id)


func toggle_old() -> void:
	show_old = not show_old
	armed = ""
	message = ""
	rebuild()


func toggle_sound() -> void:
	audio.toggle_mute()
	rebuild()


func _do_load(slot_id: String) -> void:
	armed = ""
	var res := saves.load_slot(slot_id)
	if res == "ok":
		loading.emit()
	else:
		message = str(REASON_TEXT.get(res, res))
		rebuild()


## 第一下只记住并返回 false，再点同一个按钮才返回 true
func _confirm(act: String) -> bool:
	if armed == act:
		return true
	armed = act
	return false


# ------------------------------------------------------------------ 画面

func _fill(root: Control) -> void:
	save_btns.clear()
	load_btns.clear()
	continue_btn = null
	InkUI.vertical_label(root, "江湖行迹", 96, 190, 88, InkUI.INK)
	var slots := OLD_SLOTS if show_old else NOW_SLOTS
	for i in range(slots.size()):
		_scroll(_content(root, InkUI.rect(270 + i * 394, 170, 380, 690)), slots[i])
	InkUI.label(root, message, InkUI.rect(270, 862, 1560, 44), 28, Color("ffe3b0"), false, HORIZONTAL_ALIGNMENT_LEFT, 8)

	sound_btn = InkUI.text_button(root, "声音　" + ("关" if audio.is_muted() else "开"), InkUI.rect(264, 922, 190, 70), 40, Color("f3ead2"), toggle_sound, true, 8)
	old_btn = InkUI.text_button(root, "回到存档" if show_old else "更早的自动存档", InkUI.rect(500, 922, 330, 70), 40, Color("d9d3c3"), toggle_old, true, 8)
	if start_mode:
		InkUI.text_button(root, "开始新的一局", InkUI.rect(1180, 922, 280, 70), 40, Color("f3ead2"), close_requested.emit, true, 8)
		continue_btn = InkUI.brush_button(root, "继续上次", InkUI.rect(1510, 912, 320, 84), 42, continue_last)
		continue_btn.tooltip_text = "回车"
	else:
		InkUI.brush_button(root, "返回江湖", InkUI.rect(1510, 912, 320, 84), 42, close_requested.emit).tooltip_text = "Esc"


func _scroll(c: Control, slot_id: String) -> void:
	var d := saves.describe_slot(slot_id)
	var status := str(d["status"])
	var ok := status == "ok"
	var manual := SaveManager.MANUAL_SLOTS.has(slot_id) and not start_mode
	InkUI.image(c, "ink/panel_left", InkUI.rect(0, 0, 380, 690), Color(1, 1, 1, 1.0 if ok else 0.72))
	InkUI.seal(c, str({"auto_prev": "上一局", "auto_prev2": "再上一局"}.get(slot_id, SaveManager.SLOT_LABELS[slot_id])), 42, 50, 26, false, not SaveManager.MANUAL_SLOTS.has(slot_id))
	if ok:
		var parts := place_parts(str(d["region_name"]))
		InkUI.vertical_label(c, parts[0], 232, 54, 80, Color("f7f0dc"))
		if parts[1] != "":
			InkUI.vertical_label(c, parts[1], 184, 64, 29, InkUI.GOLD, false)
		InkUI.rule(c, 42, 428, 296)
		InkUI.label(c, str(d["character_name"]), InkUI.rect(42, 442, 300, 46), 32)
		var y := 490.0
		for line: String in [d["sect"], d["calendar"], d["saved_text"]]:
			InkUI.label(c, line, InkUI.rect(42, y, 310, 36), 24, Color("b5b0a1"))
			y += 36.0
	else:
		var l := InkUI.label(c, str(REASON_TEXT.get(status, status)), InkUI.rect(50, 250, 280, 160), 54 if status == "empty" else 30, Color("9a968a"), status == "empty", HORIZONTAL_ALIGNMENT_CENTER)
		l.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	if manual:
		var text := "确定覆盖" if armed == "save:" + slot_id else ("存" if status != "empty" else "存在这里")
		var b := InkUI.brush_button(c, text, InkUI.rect(36, 602, 150 if status != "empty" else 306, 62), 30, press_save.bind(slot_id))
		for s: String in ["normal", "hover", "pressed"]:
			var sb := StyleBoxTexture.new()
			sb.texture = InkUI.tex("ink/button_grey" if armed != "save:" + slot_id else "ink/button_red")
			sb.modulate_color = Color(1.25, 1.25, 1.25) if s == "hover" else Color.WHITE
			b.add_theme_stylebox_override(s, sb)
		save_btns[slot_id] = b
	if status != "empty" or not manual:
		var b := InkUI.brush_button(c, "确定读取" if armed == "load:" + slot_id else "读", InkUI.rect(192 if manual else 90, 602, 150 if manual else 200, 62), 30, press_load.bind(slot_id))
		b.disabled = not ok
		load_btns[slot_id] = b


## 「武当山·玉虚宫」拆成大字「武当山」和小字「玉虚宫」；「中原·洛阳城」前半是大区，倒过来
static func place_parts(full: String) -> Array[String]:
	var p := full.replace(" ", "").split("·")
	if p.size() < 2:
		return [full, ""]
	if p[0] in ["中原", "嵩山"]:
		return [p[1], p[0]]
	return [p[0], p[1]]
