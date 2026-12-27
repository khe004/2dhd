class_name MeridianPage
extends InkPage

## 经脉页（N）。两层：打坐人形外围六脉（overview）；点进一条换成招式剪影，穴位连线，逐个冲开。
## 加点规则全在 MartialMeridianSystem，这里只显示和转发。穴位坐标在 data/ui_meridian_layout.json。

const LAYOUT_PATH := "res://data/ui_meridian_layout.json"
const BONUS_INFO := {
	"atk": ["攻击", "sword"], "max_hp": ["气血", "drop"], "def": ["防御", "shield"], "max_qi": ["真气", "swirl"],
	"spd": ["身速", "wing"], "crit_rate": ["暴击", "burst"], "crit_damage_mult": ["暴击伤害", "burst"],
	"dodge_rate": ["闪避", "wing"], "combo_rate": ["连击", "twin"], "base_move": ["移动", "boot"],
	"skill_mult_bonus": ["招式威力", "burst"], "front_dr_bonus": ["正面减伤", "shield"],
	"qi_cost_reduction": ["真气消耗", "swirl"], "init_atb": ["开战集气", "swirl"],
	"ward_pct": ["护体", "shield"], "max_stamina": ["精力上限", "wing"],
	"crit_atb_bonus": ["暴击回集气", "swirl"], "kill_atb_refund": ["击杀回集气", "swirl"],
}
const FLAT_KEYS := ["atk", "max_hp", "def", "max_qi", "spd", "base_move", "init_atb", "crit_atb_bonus", "kill_atb_refund", "max_stamina"]
const ORDINALS := ["一", "二", "三", "四", "五", "六", "七", "八", "九"]
const CENTER := Vector2(690, 585)

var martial: MartialMeridianSystem
var in_detail: bool = false
var meridian_id: String = "ren"
var node_index: int = 0
var gate_bottom: float = 0.0 # “要运转”写到哪，不能压到下面的提示（门禁会量）
var action_btn: Button # 总览里是「行功」，单脉里是「冲穴」
var wash_btn: Button
var wash_all_btn: Button
var layout: Dictionary = {}


func setup(ms: MartialMeridianSystem) -> void:
	martial = ms
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT_PATH))
	if raw is Dictionary:
		layout = (raw as Dictionary).get("meridians", {})


func _page_title() -> String:
	return "经脉"


func _has_back() -> bool:
	return not in_detail # 单脉里左下角是「返回六脉」


func on_open() -> void:
	super()
	in_detail = false


func data() -> Dictionary:
	return martial.meridians_by_id[meridian_id]


func nodes() -> Array:
	return data()["nodes"]


func opened(mid: String = "") -> int:
	return martial.get_meridian_unlocked_count(meridian_id if mid == "" else mid)


func gate_met(i: int) -> bool:
	return bool(martial.node_gate(meridian_id, i).get("met", true))


## 已经打通、但撑它的心法换下去了，正歇着
func dormant(i: int, mid: String = "") -> bool:
	var m := meridian_id if mid == "" else mid
	return i < opened(m) and i >= martial.get_active_node_count(m)


## 「火行心法第五重，或混元心法第七重」
static func gate_text(gate: Dictionary) -> String:
	var need := func(vein: String, rank: int) -> String:
		return "%s心法第%s重" % ["混元" if vein == Wuxing.MIXED else Wuxing.NAMES[vein] + "行", MartialPage.TIER_CN[rank]]
	var s: String = need.call(gate["vein"], gate["rank"])
	return s if int(gate["mixed"]) == 0 else s + "\n或" + str(need.call(Wuxing.MIXED, gate["mixed"]))


## 有没有哪条脉现在就能冲穴（图标栏红点用）
static func any_affordable(ms: MartialMeridianSystem) -> bool:
	var avail := ms.get_available_meridian_points()
	for mid in MartialMeridianSystem.MERIDIAN_ORDER:
		var nxt := ms.get_meridian_next_node(mid)
		if not nxt.is_empty() and int(nxt.get("cost", 1)) <= avail and bool(ms.node_gate(mid, ms.get_meridian_unlocked_count(mid)).get("met", true)):
			return true
	return false


static func format_bonus(key: String, v: float) -> String:
	if key == "base_move":
		return "+%d 格" % roundi(v)
	if FLAT_KEYS.has(key):
		return "+%d" % roundi(v) # 和规则层一样四舍五入
	return "%s%d%%" % ["-" if key == "qi_cost_reduction" else "+", roundi(v * 100.0)]


# ------------------------------------------------------------------ 操作

func show_overview() -> void:
	in_detail = false
	rebuild.call_deferred()


func pick(mid: String) -> void:
	armed = ""
	if mid == meridian_id:
		enter()
		return
	meridian_id = mid
	rebuild.call_deferred()


func enter() -> void:
	armed = ""
	in_detail = true
	node_index = mini(opened(), nodes().size() - 1)
	rebuild.call_deferred()


func step(dir: int) -> void:
	armed = ""
	var order := MartialMeridianSystem.MERIDIAN_ORDER
	meridian_id = order[posmod(order.find(meridian_id) + dir, order.size())]
	node_index = mini(opened(), nodes().size() - 1)
	rebuild.call_deferred()


func pick_node(i: int) -> void:
	node_index = i
	rebuild.call_deferred()


func can_open_node() -> bool:
	return node_index == opened() and int((nodes()[node_index] as Dictionary)["cost"]) <= martial.get_available_meridian_points() and gate_met(node_index)


func open_node() -> void:
	if not can_open_node():
		return
	if bool(martial.allocate_meridian_node(meridian_id)["ok"]):
		node_index = mini(opened(), nodes().size() - 1)
		rebuild.call_deferred()


## 退回这一条脉的全部点数（无损）
func wash() -> void:
	while opened() > 0:
		if not bool(martial.deallocate_meridian_node(meridian_id)["ok"]):
			break
	node_index = 0
	rebuild.call_deferred()


## 六条脉一起退回（无损）。退完要一穴一穴重新点，所以点两下才生效
func wash_all() -> void:
	if confirm("wash_all"):
		martial.reset_all_meridians()
		node_index = 0
	rebuild.call_deferred()


func handle_key(key: Key) -> bool:
	match key:
		KEY_ESCAPE:
			if not in_detail:
				return false
			show_overview()
		KEY_LEFT, KEY_A:
			step(-1)
		KEY_RIGHT, KEY_D:
			step(1)
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_E:
			if in_detail:
				open_node()
			else:
				enter()
		_:
			return false
	return true


# ------------------------------------------------------------------ 画面

func _fill(root: Control) -> void:
	if in_detail:
		_fill_detail(root)
	else:
		_fill_overview(root)


func _fill_overview(root: Control) -> void:
	var c := CENTER
	InkUI.image(root, "ink/enso", InkUI.rect(c.x - 390, c.y - 390, 780, 780))
	InkUI.image(root, "ink/wash", InkUI.rect(c.x - 390, c.y - 390, 780, 780))
	var body := InkUI.rect(c.x - 340, c.y - 352, 680, 680)
	InkUI.figure(root, "sit", body)
	var web := Control.new()
	web.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(web)
	InkUI.place(web, body)
	web.draw.connect(_draw_seated.bind(web))

	var order := MartialMeridianSystem.MERIDIAN_ORDER
	for i in range(order.size()):
		var mid := order[i]
		var ang := deg_to_rad(-120.0 + 60.0 * i)
		var p := c + Vector2(cos(ang) * 518.0, sin(ang) * 377.0)
		var b := InkUI.hit_area(root, InkUI.rect(p.x - 95, p.y - 86, 190, 216), pick.bind(mid))
		b.name = "Meridian_" + mid
		var frame := InkUI.diamond(b, InkUI.rect(10, 0, 170, 170))
		if mid == meridian_id:
			frame.modulate = InkUI.FRAME_ON
			InkUI.image(b, "ink/diamond_frame", InkUI.rect(1, -9, 188, 188), Color(InkUI.FRAME_ON, 0.45))
		var fig := InkUI.image(b, "silhouettes/" + mid, InkUI.rect(27, 4, 136, 136))
		fig.pivot_offset = fig.size * 0.5
		b.mouse_entered.connect(func() -> void: fig.scale = Vector2.ONE * 1.07)
		b.mouse_exited.connect(func() -> void: fig.scale = Vector2.ONE)
		InkUI.label(b, str(martial.meridians_by_id[mid]["name"]), InkUI.rect(0, 128, 190, 52), 44, Color("f6ecd0"), true, HORIZONTAL_ALIGNMENT_CENTER, 9)
		var pips := Control.new()
		pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(pips)
		InkUI.place(pips, InkUI.rect(0, 184, 190, 20))
		WuxingSeal.create(b, str(martial.meridians_by_id[mid]["vein_id"]), 158, 28, 40)
		pips.draw.connect(_draw_pips.bind(pips, opened(mid), martial.get_active_node_count(mid), (martial.meridians_by_id[mid]["nodes"] as Array).size()))

	var s := side_panel(root)
	InkUI.label(s, str(data()["name"]), InkUI.rect(0, 0, 440, 76), 66, InkUI.CREAM, true)
	InkUI.label(s, str(data()["focus"]), InkUI.rect(0, 84, 440, 44), 30, InkUI.GOLD)
	InkUI.rule(s, 0, 150, 440)
	WuxingSeal.create(s, str(data()["vein_id"]), 400, 44, 60)
	var n := opened()
	var live := martial.get_active_node_count(meridian_id)
	InkUI.label(s, "已通 %d / %d 穴" % [n, nodes().size()] + ("，%d 穴歇着" % (n - live) if live < n else ""), InkUI.rect(0, 170, 440, 44), 27, InkUI.DIM)
	var total := {}
	for i in range(live):
		var bon: Dictionary = nodes()[i]["bonuses"]
		for k: String in bon:
			# 这两项在规则里取最大值，不累加
			total[k] = maxf(total.get(k, 0.0), float(bon[k])) if k in ["crit_atb_bonus", "kill_atb_refund"] else float(total.get(k, 0.0)) + float(bon[k])
	var y := _bonus_rows(s, total, 218)
	if n == 0:
		InkUI.label(s, "还没有打通穴位", InkUI.rect(0, 222, 440, 48), 30)
		y = 280.0
	if n < nodes().size():
		var nxt: Dictionary = nodes()[n]
		InkUI.rule(s, 0, y + 16, 440)
		InkUI.label(s, "下一穴", InkUI.rect(0, y + 34, 440, 40), 27, InkUI.DIM)
		InkUI.label(s, str(nxt["name"]), InkUI.rect(0, y + 74, 300, 56), 44, InkUI.CREAM, true)
		if bool(nxt["is_major"]):
			InkUI.seal(s, "大穴", str(nxt["name"]).length() * 48 + 20, y + 86, 22)
	InkUI.label(s, "经脉点　%d" % martial.get_available_meridian_points(), InkUI.rect(0, 614, 440, 50), 30, InkUI.PAPER, false, HORIZONTAL_ALIGNMENT_CENTER)
	action_btn = InkUI.brush_button(s, "行功", InkUI.rect(65, 690, 310, 80), 42, enter)
	wash_btn = null
	wash_all_btn = InkUI.text_button(root, "确定全洗" if armed == "wash_all" else "六脉全洗", InkUI.rect(84, 930, 220, 60), 40, Color("f3ead2"), wash_all, true, 9)
	wash_all_btn.tooltip_text = "退回六条脉用掉的全部经脉点，没有损耗"
	wash_all_btn.disabled = martial.get_meridian_spent_points() == 0


func _fill_detail(root: Control) -> void:
	var c := CENTER
	InkUI.image(root, "ink/enso", InkUI.rect(c.x - 430, 165, 860, 860))
	InkUI.image(root, "ink/wash", InkUI.rect(c.x - 430, 165, 860, 860))
	var body := InkUI.rect(c.x - 480, 126, 960, 960)
	InkUI.figure(root, meridian_id, body)
	var web := Control.new()
	web.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(web)
	InkUI.place(web, body)
	web.draw.connect(_draw_links.bind(web))
	# 选中的最后画，标签不被邻穴压住
	for i in range(nodes().size()):
		if i != node_index:
			_build_node(web, i)
	_build_node(web, node_index)

	InkUI.vertical_label(root, str(data()["name"]), 88, 180, 104, InkUI.INK)
	InkUI.vertical_label(root, str(data()["focus"]).replace(" ", ""), 206, 200, 32, InkUI.INK, false)
	for dir: int in [-1, 1]:
		var r := InkUI.rect(44.0 if dir < 0 else 1270.0, 545, 70, 110)
		var arrow := InkUI.image(root, "icons/arrow_left", r, Color("15181a"))
		arrow.flip_h = dir > 0
		InkUI.hit_area(root, r, step.bind(dir), "上一条经脉" if dir < 0 else "下一条经脉")
	InkUI.text_button(root, "返回六脉", InkUI.rect(84, 930, 220, 72), 46, Color("f3ead2"), show_overview, true, 9)

	var nd: Dictionary = nodes()[node_index]
	var s := side_panel(root)
	InkUI.label(s, str(nd["name"]), InkUI.rect(0, 0, 440, 84), 72, InkUI.CREAM, true)
	if bool(nd["is_major"]):
		InkUI.seal(s, "大穴", str(nd["name"]).length() * 78 + 14, 32, 26)
	InkUI.label(s, "%s第%s穴" % [data()["name"], ORDINALS[node_index]], InkUI.rect(0, 92, 440, 44), 28, InkUI.GOLD)
	WuxingSeal.create(s, str(data()["vein_id"]), 400, 114, 44)
	InkUI.rule(s, 0, 158, 440)
	var y := _bonus_rows(s, nd["bonuses"], 178)
	var gate := martial.node_gate(meridian_id, node_index)
	if not gate.is_empty():
		InkUI.rule(s, 0, y + 10, 440)
		InkUI.label(s, "要运转", InkUI.rect(0, y + 24, 130, 40), 27, InkUI.DIM)
		gate_bottom = InkUI.paragraph(s, gate_text(gate), 130, y + 24, 310, 27, InkUI.PAPER if bool(gate["met"]) else Color("e58a6c"))
	var avail := martial.get_available_meridian_points()
	var done := node_index < opened()
	var msg := ""
	if done:
		msg = "此穴已通" if not dormant(node_index) else "心法不合，此穴歇着"
	elif node_index > opened():
		msg = "先打通「%s」" % str(nodes()[node_index - 1]["name"])
	else:
		msg = "消耗经脉点 %d　现有 %d" % [int(nd["cost"]), avail]
	var enough := done or node_index > opened() or int(nd["cost"]) <= avail
	InkUI.label(s, msg, InkUI.rect(0, 560, 440, 50), 30, InkUI.PAPER if enough else Color("e58a6c"), false, HORIZONTAL_ALIGNMENT_CENTER)
	if not enough:
		InkUI.label(s, "心法升重可得经脉点", InkUI.rect(0, 526, 440, 36), 24, InkUI.DIM, false, HORIZONTAL_ALIGNMENT_CENTER)
	action_btn = InkUI.brush_button(s, "已通" if done else "冲穴", InkUI.rect(65, 624, 310, 80), 42, open_node)
	action_btn.disabled = not can_open_node()
	wash_btn = InkUI.text_button(s, "洗穴重来", InkUI.rect(140, 716, 160, 50), 25, Color("cfc6ae"), wash)
	wash_btn.tooltip_text = "退回这条脉用掉的全部经脉点，没有损耗"
	wash_btn.disabled = opened() == 0


func _bonus_rows(parent: Control, bonuses: Dictionary, y: float) -> float:
	for k: String in bonuses:
		var info: Array = BONUS_INFO.get(k, [k, "burst"])
		InkUI.stat_row(parent, str(info[1]), str(info[0]), format_bonus(k, float(bonuses[k])), 0, y, 440)
		y += 62.0 if bonuses.size() < 4 else 50.0
	return y


func _points(mid: String, field: String, area: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Array in (layout[mid] as Dictionary)[field]:
		out.append(Vector2(float(p[0]), float(p[1])) * area)
	return out


func _build_node(web: Control, i: int) -> void:
	var nd: Dictionary = nodes()[i]
	var p := _points(meridian_id, "figure", web.size)[i] / InkUI.U
	var major := bool(nd["is_major"])
	var on := i < opened() and not dormant(i)
	var nxt := i == opened()
	var sel := i == node_index
	var r := 26.0 if major else 20.0
	if nxt:
		var ring := Control.new()
		ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		web.add_child(ring)
		InkUI.place(ring, InkUI.rect(p.x, p.y, 0, 0))
		ring.draw.connect(func() -> void: ring.draw_arc(Vector2.ZERO, (r + 11) * InkUI.U, 0, TAU, 48, Color("ef8a55"), 2.5, true))
		var tw := ring.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		tw.tween_property(ring, "scale", Vector2.ONE * 1.18, 0.9)
		tw.tween_property(ring, "scale", Vector2.ONE, 0.9)
	var art := "icons/node_open" if on else ("icons/node_next" if nxt else "icons/node_locked")
	InkUI.image(web, art, InkUI.rect(p.x - r * 1.14, p.y - r * 1.14, r * 2.28, r * 2.28))
	var marks := Control.new()
	marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	web.add_child(marks)
	InkUI.place(marks, InkUI.rect(p.x, p.y, 0, 0))
	marks.draw.connect(func() -> void:
		if major:
			marks.draw_arc(Vector2.ZERO, (r - 7) * InkUI.U, 0, TAU, 40, Color("8a5d14") if on else Color("e9e2cf"), 1.4, true)
		if sel:
			var q := (r + 16) * InkUI.U
			marks.draw_polyline(PackedVector2Array([Vector2(0, -q), Vector2(q, 0), Vector2(0, q), Vector2(-q, 0), Vector2(0, -q)]), Color.WHITE, 1.8, true))
	var left := str((layout[meridian_id] as Dictionary)["label_side"])[i] == "l"
	var fs := 36.0 if sel else 29.0
	var gap := r + (20.0 if sel else 10.0)
	var col := Color("ffe39a") if on else (Color("ffd0ac") if nxt else Color("d3d3ca"))
	InkUI.label(web, str(nd["name"]), InkUI.rect(p.x - gap - 200 if left else p.x + gap, p.y - 28, 200, 56), fs, col, false,
		HORIZONTAL_ALIGNMENT_RIGHT if left else HORIZONTAL_ALIGNMENT_LEFT, 9)
	InkUI.hit_area(web, InkUI.rect(p.x - r - 5, p.y - r - 5, r * 2 + 10, r * 2 + 10), pick_node.bind(i), str(nd["name"])).name = "Node_%d" % i


func _draw_links(web: Control) -> void:
	var pts := _points(meridian_id, "figure", web.size)
	var n := opened()
	for i in range(n):
		for k in range(8):
			web.draw_circle(pts[i], (24 + k * 3.2) * InkUI.U, Color(1.0, 0.85, 0.46, 0.07), true, -1.0, true)
	for i in range(1, pts.size()):
		if i < n:
			web.draw_line(pts[i - 1], pts[i], Color("ffdc82"), 3.8, true)
		else:
			web.draw_dashed_line(pts[i - 1], pts[i], Color(0.67, 0.69, 0.67, 0.9), 2.0, 5.0, true, true)


func _draw_seated(web: Control) -> void:
	for mid: String in MartialMeridianSystem.MERIDIAN_ORDER:
		var pts := _points(mid, "seated", web.size)
		var cur := mid == meridian_id
		var n := opened(mid)
		for i in range(1, n):
			web.draw_line(pts[i - 1], pts[i], Color(0.95, 0.8, 0.42, 0.9 if cur else 0.35), 2.2 if cur else 1.2, true)
		for i in range(pts.size()):
			if i < n:
				web.draw_circle(pts[i], 9.0 if cur else 5.5, Color(0.95, 0.8, 0.42, 0.25), true, -1.0, true)
				web.draw_circle(pts[i], 4.2 if cur else 2.8, Color("ffe7a6"), true, -1.0, true)
			else:
				web.draw_arc(pts[i], 3.4 if cur else 2.0, 0, TAU, 20, Color(0.81, 0.85, 0.83, 0.9 if cur else 0.35), 1.1, true)


func _draw_pips(c: Control, n: int, active: int, total: int) -> void:
	for i in range(total):
		var p := Vector2(c.size.x * 0.5 + (i - (total - 1) * 0.5) * 14.7, c.size.y * 0.5)
		for pair: Array in [[7.4, Color(0.85, 0.82, 0.75, 0.45)], [6.4, Color("171a1b")], [5.0, Color("f2cd6a") if i < active else (Color("7d6f4c") if i < n else Color("2b2f30"))]]:
			var q: float = pair[0]
			c.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -q), p + Vector2(q, 0), p + Vector2(0, q), p + Vector2(-q, 0)]), pair[1])
