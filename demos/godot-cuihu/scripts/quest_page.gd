class_name QuestPage
extends InkPage

## 任务页（O）。任务：左边清单，中间一条路把每一步串起来，右边来由和酬谢；见闻：听说过的门派和城镇。
## 进度都在 DialogueQuestManager，这里只看，只能改「追踪哪件事」。

const HAND := [DialogueQuestManager.QuestStatus.ACTIVE, DialogueQuestManager.QuestStatus.READY_TURNIN]
const PATH_TOP := 250.0
const PATH_LEN := 620.0
const VEIN_KEYS := {"纯阳": "chunyang", "归元": "guiyuan", "金刚": "jingang", "惊雷": "jinglei", "玄阴": "xuanyin"}

var dq: DialogueQuestManager
var icons: CharacterPage # 物品图标表在人物页
var quest_id: String = ""
var track_btn: Button
var quest_btns: Dictionary = {}


func setup(p_dq: DialogueQuestManager, p_icons: CharacterPage) -> void:
	dq = p_dq
	icons = p_icons


func _page_title() -> String:
	return "任务"


func _tabs() -> Array[String]:
	return ["任务", "见闻"]


func on_open() -> void:
	tab = 0
	quest_id = dq.tracked_quest_id()


func handle_key(key: Key) -> bool:
	match key:
		KEY_TAB:
			set_tab(1 - tab)
		KEY_LEFT, KEY_A:
			set_tab(0)
		KEY_RIGHT, KEY_D:
			set_tab(1)
		KEY_UP, KEY_W:
			_step(-1)
		KEY_DOWN, KEY_S:
			_step(1)
		_:
			return false
	return true


func _step(dir: int) -> void:
	var ids := quest_btns.keys()
	if not ids.is_empty():
		pick(str(ids[posmod(ids.find(quest_id) + dir, ids.size())]))


func pick(qid: String) -> void:
	quest_id = qid
	rebuild.call_deferred()


func track() -> void:
	dq.track_quest(quest_id)
	rebuild.call_deferred()


## 「[悬赏] 肃清黑风官道」拆成类别和名字，类别做成印章
static func short_title(full: String) -> String:
	return full.get_slice("] ", 1) if full.begins_with("[") else full


func _status(qid: String) -> int:
	return dq.get_quest_status(qid)


func _fill(root: Control) -> void:
	quest_btns.clear()
	track_btn = null
	if tab == 1:
		_fill_places(root)
	else:
		_fill_quests(root)


# ------------------------------------------------------------------ 任务

func _fill_quests(root: Control) -> void:
	var groups := {"手上的事": [], "可以接的事": [], "办完的事": []}
	for qid: String in dq.quest_order:
		var st := _status(qid)
		if st in HAND:
			groups["手上的事"].append(qid)
		elif st == DialogueQuestManager.QuestStatus.COMPLETED:
			groups["办完的事"].append(qid)
		elif not bool((dq.quests_by_id[qid] as Dictionary).get("hidden_until_started", false)):
			groups["可以接的事"].append(qid)
	var shown: Array = groups["手上的事"] + groups["可以接的事"] + groups["办完的事"]
	if not shown.has(quest_id):
		quest_id = "" if shown.is_empty() else str(shown[0])

	var l := left_panel(root)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	l.add_child(scroll)
	InkUI.place(scroll, InkUI.rect(-16, 0, 462, 780))
	var list := Control.new()
	list.mouse_filter = Control.MOUSE_FILTER_PASS
	scroll.add_child(list)
	var y := 0.0
	for g: String in groups:
		if (groups[g] as Array).is_empty() and g != "手上的事":
			continue
		if y > 0.0:
			InkUI.rule(list, 16, y + 10, 420)
			y += 30.0
		InkUI.label(list, g, InkUI.rect(16, y, 420, 56), 46 if g == "手上的事" else 38, InkUI.CREAM if g == "手上的事" else MUTED_HEAD, true)
		y += 70.0
		var side := dq.side_tasks() if g == "手上的事" else []
		for t: Dictionary in side: # 门派里零散的事，只写做到哪、去哪做
			InkUI.label(list, str(t["title"]), InkUI.rect(16, y, 420, 48), 32)
			InkUI.label(list, str(t["step"]), InkUI.rect(16, y + 44, 420, 36), 23, InkUI.GOLD)
			y += 94.0
		if (groups[g] as Array).is_empty() and side.is_empty():
			InkUI.label(list, "眼下没有要办的事", InkUI.rect(16, y, 420, 50), 28, InkUI.DIM)
			y += 60.0
		for qid: String in groups[g]:
			_quest_row(list, qid, y, g != "办完的事")
			y += 94.0
	list.custom_minimum_size = Vector2(450, y) * InkUI.U
	if quest_id == "":
		return
	_fill_path(root)
	_fill_detail(right_panel(root))


const MUTED_HEAD := Color("a9a496")


func _quest_row(list: Control, qid: String, y: float, live: bool) -> void:
	var qd: Dictionary = dq.quests_by_id[qid]
	var b := InkUI.list_row(list, InkUI.rect(0, y, 450, 90), qid == quest_id, pick.bind(qid))
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	InkUI.seal(b, str(qd.get("category", "")), 16, 27, 24, false, _status(qid) in HAND)
	InkUI.label(b, short_title(str(qd.get("title", qid))), InkUI.rect(102, 0, 320, 90), 32, InkUI.PAPER if live else MUTED_HEAD)
	if qid == dq.tracked_quest_id() and _status(qid) in HAND:
		InkUI.label(b, "追踪中", InkUI.rect(340, 58, 96, 30), 21, InkUI.BRIGHT_GOLD, false, HORIZONTAL_ALIGNMENT_RIGHT)
	quest_btns[qid] = b


func _step_state(i: int) -> int: # 0 还没到，1 该做这件，2 做完了
	var qd: Dictionary = dq.quests_by_id[quest_id]
	var st: Dictionary = dq.quest_states[quest_id]
	if _status(quest_id) == DialogueQuestManager.QuestStatus.COMPLETED or (st["completed_steps"] as Array).has(str(qd["steps"][i].get("step_id", ""))):
		return 2
	return 1 if _status(quest_id) in HAND and i == int(st["step_index"]) else 0


func _fill_path(root: Control) -> void:
	var qd: Dictionary = dq.quests_by_id[quest_id]
	var steps: Array = qd.get("steps", [])
	InkUI.vertical_label(root, short_title(str(qd.get("title", ""))), 568, 190, 84, InkUI.INK)
	var pts := PackedVector2Array()
	for i in range(steps.size()):
		var t := 0.4 if steps.size() == 1 else float(i) / (steps.size() - 1)
		pts.append(Vector2(738 + (i % 2) * 74, PATH_TOP + PATH_LEN * t))
	var road := Control.new()
	road.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(road)
	road.draw.connect(_draw_road.bind(road, pts))
	for i in range(steps.size()):
		var s: Dictionary = steps[i]
		var state := _step_state(i)
		var now := state == 1
		var text := str(s.get("done_text", s.get("text", ""))) if state == 2 else str(s.get("text", ""))
		var fs := 33.0 if now else 29.0
		var w := 1346.0 - pts[i].x - 46 # 右边到墨板为止
		var probe := InkUI.body_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(fs * InkUI.U)).x / InkUI.U
		var lines := ceili(probe / (w - 74))
		var bw := w if lines > 1 else probe + 74
		var bh := lines * fs * 1.25 + (38 if now else 0) + 26
		InkUI.image(root, "ink/button_grey", InkUI.rect(pts[i].x + 46, pts[i].y - bh / 2, bw, bh))
		var col: Color = [Color("d3cec0"), Color.WHITE, Color("ffe9a8")][state]
		var bottom := InkUI.paragraph(root, text, pts[i].x + 70, pts[i].y - bh / 2 + 9, bw - 70, fs, col)
		if now:
			InkUI.label(root, "可以交差了" if _status(quest_id) == DialogueQuestManager.QuestStatus.READY_TURNIN else "现在该做这件", InkUI.rect(pts[i].x + 70, bottom, 300, 34), 24, Color("ffd9b0"))
		var z := 86.0 if now else 62.0
		if state > 0:
			InkUI.glow(root, InkUI.rect(pts[i].x - z, pts[i].y - z, z * 2, z * 2), Color(Color("ff8a5c") if now else Color("f3cf6b"), 0.6))
		InkUI.image(root, ["icons/node_locked", "icons/node_next", "icons/node_open"][state], InkUI.rect(pts[i].x - z / 2, pts[i].y - z / 2, z, z))


func _draw_road(road: Control, pts: PackedVector2Array) -> void:
	for i in range(1, pts.size()):
		var a := pts[i - 1] * InkUI.U
		var b := pts[i] * InkUI.U
		var mid := (a + b) * 0.5 + Vector2(20 if i % 2 == 1 else -20, 0)
		var line := PackedVector2Array()
		for k in range(21):
			var t := k / 20.0
			line.append(a.lerp(mid, t).lerp(mid.lerp(b, t), t))
		road.draw_polyline(line, Color("14181a"), 8.6, true)
		if _step_state(i - 1) == 2:
			road.draw_polyline(line, Color("f3cf6b"), 3.4, true)
		else:
			for k in range(0, 20, 2):
				road.draw_line(line[k], line[k + 1], Color("8d9390"), 3.0, true)


func _fill_detail(r: Control) -> void:
	var qd: Dictionary = dq.quests_by_id[quest_id]
	heading(r, "来由", 0)
	var y := InkUI.paragraph(r, str(qd.get("summary", "")), 0, 68, 456, 29, Color("e4decf"))
	var giver := str((dq.npcs_by_id.get(str(qd.get("giver_npc", "")), {}) as Dictionary).get("name", ""))
	if giver != "":
		InkUI.label(r, "委托人　" + giver, InkUI.rect(0, y + 10, 456, 40), 25, InkUI.GOLD)
		y += 50.0
	InkUI.rule(r, 0, y + 20, 460)
	y += 42.0
	heading(r, "酬谢", y)
	y += 64.0
	var rew: Dictionary = qd.get("rewards", {})
	for row: Array in [["武学点", "martial_points", "%d"], ["银两", "silver", "%d"], ["善恶", "morality_delta", "%+d"]]:
		if int(rew.get(row[1], 0)) != 0:
			InkUI.stat_row(r, "", str(row[0]), str(row[2]) % int(rew[row[1]]), 0, y, 456)
			y += 58.0
	var item := str(rew.get("item", ""))
	if item != "":
		var p := Panel.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("262b2c")
		sb.border_color = Color("5a5b52")
		sb.set_border_width_all(1)
		p.add_theme_stylebox_override("panel", sb)
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.add_child(p)
		InkUI.place(p, InkUI.rect(0, y + 12, 88, 88))
		InkUI.image(p, "items/" + icons.item_icon(item), InkUI.rect(8, 8, 72, 72))
		InkUI.label(r, item, InkUI.rect(108, y + 12, 348, 88), 29)
	if _status(quest_id) in HAND:
		var on := dq.tracked_quest_id() == quest_id
		track_btn = InkUI.brush_button(r, "正在追踪" if on else "追踪这件事", InkUI.rect(78, 706, 310, 78), 38, track)
		track_btn.disabled = on
	elif _status(quest_id) == DialogueQuestManager.QuestStatus.NOT_STARTED and giver != "":
		InkUI.label(r, "去找%s接下这件事" % giver, InkUI.rect(0, 720, 466, 48), 28, InkUI.GOLD, false, HORIZONTAL_ALIGNMENT_CENTER)


# ------------------------------------------------------------------ 见闻

## 标过方位、而且游戏里真能去的才算「已标记」
func is_marked(s: Dictionary) -> bool:
	return dq.world_sects_marked and WorldRouter.PLAYABLE_REGIONS.has(str(s.get("region_id", "")))


func _fill_places(root: Control) -> void:
	var here := dq.world_router.current_region_id
	var list := dq.world_router.sect_summaries
	var pitch := minf(432.0, 1760.0 / maxi(1, list.size()))
	var w := pitch - 10
	for i in range(list.size()):
		var s := list[i]
		var c := _content(root, InkUI.rect(90 + i * pitch, 176, w, 820))
		var on := is_marked(s)
		InkUI.image(c, "ink/panel_left", InkUI.rect(0, 0, w, 820), Color(1, 1, 1, 1.0 if on else 0.8))
		var full := str(s.get("name", ""))
		InkUI.vertical_label(c, full.get_slice("（", 0), w - 140, 54, 82, Color("f7f0dc") if on else Color("c9c3b2"))
		var mine := here != "" and here == str(s.get("region_id", ""))
		InkUI.seal(c, "你在这里" if mine else ("已标记" if on else "未探明"), 38, 62, 25, false, on or mine)
		InkUI.rule(c, 38, 492, w - 76)
		var iw := w - 76
		var y := 510.0
		var veins := str(s.get("qi_vein", ""))
		var vcol := InkUI.PAPER
		for k: String in VEIN_KEYS:
			if veins.begins_with(k):
				vcol = MartialPage.vein_color(VEIN_KEYS[k])
		var join := int(s.get("join_min_morality", -100))
		for row: Array in [["在", str(s.get("province", "")), InkUI.PAPER], ["脉", veins.replace(" / ", "、"), vcol], ["拜师", "不限善恶" if join <= -60 else "善恶 %d 以上" % join, InkUI.PAPER]]:
			InkUI.label(c, str(row[0]), InkUI.rect(38, y, 60, 44), 25, InkUI.GOLD)
			InkUI.label(c, str(row[1]), InkUI.rect(98, y, iw - 60, 44), 25, row[2])
			y += 44.0
		InkUI.paragraph(c, str(s.get("brief", "")), 38, y + 14, iw, 25, Color("d5cfbf"))
