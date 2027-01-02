class_name MeridianPage
extends InkPage

## 经脉页（N）。两层：打坐人形外围六脉（overview）；点进一条换成招式剪影，十个穴连成分叉的线。
## 小穴是光点，大穴是太极圆印，外圈分三段，点一次亮一段；按住「冲穴」可以连着点，选中的穴再点一下也是冲。
## 加点规则全在 MartialMeridianSystem，这里只显示和转发。穴位坐标在 data/ui_meridian_layout.json。

const LAYOUT_PATH := "res://data/ui_meridian_layout.json"
const BONUS_INFO := {
	"atk": ["攻击", "sword"], "max_hp": ["气血", "drop"], "def": ["防御", "shield"], "max_qi": ["真气", "swirl"],
	"spd": ["身速", "wing"], "crit_rate": ["暴击", "burst"], "crit_damage_mult": ["暴击伤害", "burst"],
	"dodge_rate": ["闪避", "wing"], "combo_rate": ["追击", "twin"], "base_move": ["移动", "boot"],
	"skill_mult_bonus": ["招式威力", "burst"], "front_dr_bonus": ["正面减伤", "shield"],
	"qi_cost_reduction": ["真气消耗", "swirl"],
	"ward_pct": ["护体", "shield"],
}
const FLAT_KEYS := ["atk", "max_hp", "def", "max_qi", "spd", "base_move"]
const KIND_NAMES := {"small": "小穴", "major": "大穴", "final": "终穴"}
const NODE_R := {"small": 13.0, "major": 27.0, "final": 34.0}
const HOLD_FIRST := 0.40 # 按住多久开始连点
const HOLD_NEXT := 0.13
const WARN := Color("e58a6c")
const CENTER := Vector2(690, 585)

var martial: MartialMeridianSystem
var in_detail: bool = false
var meridian_id: String = "ren"
var node_index: int = 0
var words_bottom: float = 0.0 # 右边上半截的字写到哪，不能压到「共得」那一段（门禁会量）
var notice: String = "" # 旧存档退过点，总览上提一句，点过一次就收
var action_btn: Button # 总览里是「行功」，单脉里是「冲穴」
var wash_btn: Button
var wash_all_btn: Button
var layout: Dictionary = {}

var _hold: float = -1.0 # 按住「冲穴」以后还有多久点下一次，负数是没按着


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


func level(i: int, mid: String = "") -> int:
	return martial.node_level(meridian_id if mid == "" else mid, i)


## 点过、但撑它的心法换下去了，正歇着
func dormant(i: int, mid: String = "") -> bool:
	var m := meridian_id if mid == "" else mid
	return level(i, m) > 0 and not martial.is_node_awake(m, i)


## 「火行心法五重，或混元七重」
static func gate_text(gate: Dictionary) -> String:
	var need := func(vein: String, rank: int) -> String:
		return "%s心法%s重" % ["混元" if vein == Wuxing.MIXED else Wuxing.NAMES[vein] + "行", MartialPage.TIER_CN[rank]]
	var s: String = need.call(gate["vein"], gate["rank"])
	return s if int(gate["mixed"]) == 0 else "%s或混元%s重" % [s, MartialPage.TIER_CN[int(gate["mixed"])]]


## 有没有哪个穴现在就能点（图标栏红点用）
static func any_affordable(ms: MartialMeridianSystem) -> bool:
	for mid in MartialMeridianSystem.MERIDIAN_ORDER:
		for i in range(ms.node_count(mid)):
			if ms.node_block(mid, i) == "":
				return true
	return false


static func format_bonus(key: String, v: float) -> String:
	if key == "base_move":
		return "+%d 格" % roundi(v)
	if FLAT_KEYS.has(key):
		return "+%d" % roundi(v) # 和规则层一样四舍五入
	var pct := snappedf(v * 100.0, 0.1)
	return "%s%s%%" % ["-" if key == "qi_cost_reduction" else "+", str(roundi(pct)) if is_equal_approx(pct, roundf(pct)) else "%.1f" % pct]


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
	node_index = _next_node()
	rebuild.call_deferred()


func step(dir: int) -> void:
	armed = ""
	var order := MartialMeridianSystem.MERIDIAN_ORDER
	meridian_id = order[posmod(order.find(meridian_id) + dir, order.size())]
	node_index = _next_node()
	rebuild.call_deferred()


## 进来先选哪一穴：点到一半的，其次能点的，再其次最前面没圆满的
func _next_node() -> int:
	var first_open := -1
	var first_left := -1
	for i in range(nodes().size()):
		if level(i) == MartialMeridianSystem.NODE_FULL:
			continue
		var why := martial.node_block(meridian_id, i)
		if level(i) > 0 and why == "":
			return i
		if first_open < 0 and why == "":
			first_open = i
		if first_left < 0:
			first_left = i
	return first_open if first_open >= 0 else maxi(first_left, 0)


## 点别的穴是选中，点选中的那个是冲
func pick_node(i: int) -> void:
	if i == node_index:
		open_node()
		return
	node_index = i
	rebuild.call_deferred()


func can_open_node() -> bool:
	return martial.node_block(meridian_id, node_index) == ""


func open_node() -> void:
	if bool(martial.press_node(meridian_id, node_index)["ok"]):
		notice = ""
		rebuild.call_deferred()


func _process(delta: float) -> void:
	if _hold < 0.0:
		return
	if not action_btn.get_global_rect().has_point(action_btn.get_global_mouse_position()): # 拖开了就是不想点
		_hold = -1.0
		return
	if not is_visible_in_tree() or not in_detail or not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or not can_open_node():
		_hold = -1.0
		return
	_hold -= delta
	if _hold <= 0.0:
		_hold = HOLD_NEXT
		open_node()


## 退回这一条脉的全部点数（无损）
func wash() -> void:
	martial.wash_meridian(meridian_id)
	node_index = 0
	rebuild.call_deferred()


## 六条脉一起退回（无损）。退完要一次一次重新点，所以点两下才生效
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
		pips.draw.connect(_draw_pips.bind(pips, mid))

	var s := side_panel(root)
	InkUI.label(s, str(data()["name"]), InkUI.rect(0, 0, 440, 76), 66, InkUI.CREAM, true)
	InkUI.label(s, str(data()["focus"]), InkUI.rect(0, 84, 440, 44), 30, InkUI.GOLD)
	InkUI.rule(s, 0, 150, 440)
	WuxingSeal.create(s, str(data()["vein_id"]), 400, 44, 60)
	var spent := martial.get_meridian_spent_points(meridian_id)
	var asleep := range(nodes().size()).filter(func(i: int) -> bool: return dormant(i)).size()
	InkUI.label(s, "已点 %d / %d" % [spent, martial.full_cost(meridian_id)] + ("，%d 个大穴歇着" % asleep if asleep > 0 else ""), InkUI.rect(0, 164, 440, 44), 27, InkUI.DIM)
	var y := 212.0
	if spent == 0:
		y = InkUI.paragraph(s, str(data()["summary"]) + "。", 0, y + 4, 440, 27) + 8
	else:
		_basic_bonuses(s, y)
		y += 50.0
	y = _perk_list(s, y + 4)
	InkUI.rule(s, 0, y + 8, 440)
	words_bottom = _gated_moves(s, y + 20)
	InkUI.label(s, "经脉点　%d" % martial.get_available_meridian_points(), InkUI.rect(0, 614, 440, 40), 30, InkUI.PAPER, false, HORIZONTAL_ALIGNMENT_CENTER)
	InkUI.label(s, "一共得过 %d，最多 %d" % [martial.get_total_meridian_points_earned(), martial.max_points()], InkUI.rect(0, 650, 440, 34), 23, InkUI.DIM, false, HORIZONTAL_ALIGNMENT_CENTER)
	if notice != "":
		InkUI.label(root, notice, InkUI.rect(CENTER.x - 460, 1024, 920, 48), 29, Color("ffe3b0"), false, HORIZONTAL_ALIGNMENT_CENTER, 8)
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

	_fill_node(side_panel(root))


## 右边：上半截是选中的穴，中间是这条脉一共得了什么，下面冲穴
func _fill_node(s: Control) -> void:
	var nd: Dictionary = nodes()[node_index]
	var lv := level(node_index)
	var full := lv >= MartialMeridianSystem.NODE_FULL
	var big := nd.has("perk")
	InkUI.label(s, str(nd["name"]), InkUI.rect(0, 0, 440, 84), 72, InkUI.CREAM, true)
	InkUI.label(s, "%s%s" % [data()["name"], KIND_NAMES[nd["kind"]]], InkUI.rect(0, 88, 300, 40), 28, InkUI.GOLD)
	if big:
		InkUI.seal(s, str(KIND_NAMES[nd["kind"]]), str(nd["name"]).length() * 78 + 14, 32, 26)
	WuxingSeal.create(s, str(data()["vein_id"]), 416, 106, 44)
	InkUI.rule(s, 0, 138, 440)
	for k in range(MartialMeridianSystem.NODE_FULL):
		_click_box(s, k, lv, martial.click_cost(meridian_id, node_index, k))

	var y := 232.0
	var last := big and lv == MartialMeridianSystem.NODE_FULL - 1 # 大穴的第三次不加属性，给特效
	for k: String in nd["bonuses"]:
		var info: Array = BONUS_INFO[k]
		var each := float(nd["bonuses"][k])
		if full:
			InkUI.stat_row(s, str(info[1]), "此穴共得　" + str(info[0]), format_bonus(k, each * (lv - (1 if big else 0))), 0, y, 440)
		elif not last:
			InkUI.stat_row(s, str(info[1]), "下一次　" + str(info[0]), format_bonus(k, each), 0, y, 440)
		else:
			InkUI.label(s, "再点一次就圆满", InkUI.rect(0, y, 440, 62), 30)
	y += 60.0
	if big:
		InkUI.label(s, "圆满　" + str(nd["perk"]["name"]), InkUI.rect(0, y - 4, 440, 46), 34, Color("ffe39a") if full else InkUI.CREAM, true)
		y = InkUI.paragraph(s, str(nd["perk"]["text"]), 0, y + 44, 440, 26)
		var gate := martial.node_gate(meridian_id, node_index)
		y = InkUI.paragraph(s, "要运转" + gate_text(gate), 0, y + 4, 440, 24, InkUI.DIM if bool(gate["met"]) else WARN)
	elif lv == 0:
		y = InkUI.paragraph(s, "点过一次就能往后走，不必先点满。", 0, y + 4, 440, 26, InkUI.DIM)
	words_bottom = y

	InkUI.rule(s, 0, 452, 440)
	InkUI.label(s, "%s共得" % data()["name"], InkUI.rect(0, 462, 200, 40), 27, InkUI.DIM)
	InkUI.label(s, "%d / %d 点" % [martial.get_meridian_spent_points(meridian_id), martial.full_cost(meridian_id)], InkUI.rect(200, 462, 240, 40), 27, InkUI.DIM, false, HORIZONTAL_ALIGNMENT_RIGHT)
	var sums := martial.meridian_bonuses(meridian_id)
	_basic_bonuses(s, 498)
	var perks := PackedStringArray()
	for each_nd: Dictionary in nodes():
		if each_nd.has("perk") and martial.active_perks(meridian_id).has(str(each_nd["perk"]["id"])):
			perks.append(str(each_nd["perk"]["name"]))
	if not perks.is_empty():
		InkUI.label(s, "圆满　" + "、".join(perks), InkUI.rect(0, 548, 440, 42), 28, Color("ffe39a"))
	if sums.is_empty():
		InkUI.label(s, "还没有点过", InkUI.rect(0, 504, 440, 44), 28)

	InkUI.rule(s, 0, 596, 440)
	var avail := martial.get_available_meridian_points()
	var why := martial.node_block(meridian_id, node_index)
	var msg := ""
	match why:
		"full":
			msg = "心法不合，此穴歇着" if dormant(node_index) else "此穴已圆满"
		"after":
			msg = ("先圆满「%s」" if big else "先点一次「%s」") % str(nodes()[int(nd["after"])]["name"])
		"art":
			msg = "心法不够，冲不开"
		_:
			msg = "消耗 %d 点　现有 %d 点" % [martial.click_cost(meridian_id, node_index, lv), avail]
	InkUI.label(s, msg, InkUI.rect(0, 606, 440, 46), 30, WARN if why in ["points", "art"] or dormant(node_index) else InkUI.PAPER, false, HORIZONTAL_ALIGNMENT_CENTER)
	action_btn = InkUI.brush_button(s, "圆满" if full else "冲穴", InkUI.rect(65, 658, 310, 78), 42, open_node)
	action_btn.disabled = why != ""
	action_btn.tooltip_text = "心法每升一重得经脉点" if why == "points" else "按住可以连着点"
	action_btn.button_down.connect(func() -> void: _hold = HOLD_FIRST)
	wash_btn = InkUI.text_button(s, "洗这条脉", InkUI.rect(140, 740, 160, 38), 25, Color("cfc6ae"), wash)
	wash_btn.tooltip_text = "退回这条脉用掉的全部经脉点，没有损耗"
	wash_btn.disabled = martial.get_meridian_spent_points(meridian_id) == 0


## 三次各要几点：点过的填金，下一次描橙
func _click_box(s: Control, k: int, lv: int, cost: int) -> void:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.95, 0.78, 0.36, 0.18 if k < lv else 0.0)
	sb.border_color = Color("f2c65c") if k < lv else (Color("ef8a55") if k == lv else Color("6d726e"))
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(3)
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.add_child(p)
	InkUI.place(p, InkUI.rect(k * 151, 158, 138, 60))
	InkUI.label(p, "已点" if k < lv else "%d 点" % cost, InkUI.rect(0, 0, 138, 58), 29,
		Color("ffe39a") if k < lv else (Color("ffd0ac") if k == lv else Color("a9a99f")), false, HORIZONTAL_ALIGNMENT_CENTER)


## 总览右边：三个大穴的特效，圆满的亮着
func _perk_list(s: Control, y: float) -> float:
	for i in range(nodes().size()):
		var nd: Dictionary = nodes()[i]
		if nd.has("perk"):
			var on := martial.is_node_full(meridian_id, i) and not dormant(i)
			InkUI.label(s, str(nd["perk"]["name"]), InkUI.rect(0, y, 90, 40), 30, Color("ffe39a") if on else Color("a9a99f"), true)
			var l := InkUI.paragraph(s, str(nd["perk"]["text"]), 96, y + 4, 344, 23, InkUI.PAPER if on else Color("a9a99f"))
			y = l + 6
	return y


## 总览右边：学会的招式里哪几门看这条脉，要点到什么地步
func _gated_moves(s: Control, y: float) -> float:
	var names := PackedStringArray()
	for sid in martial.skill_order:
		if martial.is_learned(sid) and (martial.skills_by_id[sid] as SkillData).gate_meridian == meridian_id:
			names.append(martial.display_name_of(sid))
	y = InkUI.paragraph(s, "、".join(names) if not names.is_empty() else "上品以上、同一行的招式", 0, y, 440, 26, InkUI.GOLD)
	return InkUI.paragraph(s, "点够 %d 升四重，圆满一个大穴升七重" % int(martial.rules["spent_for_rank4"]), 0, y + 2, 440, 24, InkUI.DIM)


## 这条脉加的两种属性，并排一行。大穴特效里的数写在特效那句话里，这里不重复
func _basic_bonuses(s: Control, y: float) -> void:
	var sums := martial.meridian_bonuses(meridian_id)
	var x := 0.0
	for i in range(2):
		for k: String in nodes()[i]["bonuses"]: # 头两穴正好一样一种
			if sums.has(k):
				InkUI.stat_row(s, "", str(BONUS_INFO[k][0]), format_bonus(k, float(sums[k])), x, y, 210)
				x += 230.0


func _points(mid: String, field: String, area: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Array in (layout[mid] as Dictionary)[field]:
		out.append(Vector2(float(p[0]), float(p[1])) * area)
	return out


func _build_node(web: Control, i: int) -> void:
	var nd: Dictionary = nodes()[i]
	var p := _points(meridian_id, "figure", web.size)[i] / InkUI.U
	var small := str(nd["kind"]) == "small"
	var lv := level(i)
	var full := lv >= MartialMeridianSystem.NODE_FULL and not dormant(i)
	var sel := i == node_index
	var r: float = NODE_R[nd["kind"]]
	var ring_r := r + (9.0 if small else 11.0)
	if martial.node_block(meridian_id, i) == "":
		var ring := Control.new()
		ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		web.add_child(ring)
		InkUI.place(ring, InkUI.rect(p.x, p.y, 0, 0))
		ring.draw.connect(func() -> void: ring.draw_arc(Vector2.ZERO, (ring_r + 8) * InkUI.U, 0, TAU, 48, Color(0.94, 0.54, 0.33, 0.75), 1.6, true))
		var tw := ring.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		tw.tween_property(ring, "scale", Vector2.ONE * 1.12, 0.9)
		tw.tween_property(ring, "scale", Vector2.ONE, 0.9)
	var mark := Control.new()
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	web.add_child(mark)
	InkUI.place(mark, InkUI.rect(p.x, p.y, 0, 0))
	mark.draw.connect(_draw_node.bind(mark, nd, lv, dormant(i), sel))

	var fs := 29.0 if small else (40.0 if sel else 35.0)
	var gap := ring_r + (26.0 if sel else 12.0) + (10.0 if str(nd["kind"]) == "final" else 0.0)
	var col := Color("ffe39a") if full else (Color("ffd9a0") if lv > 0 and not dormant(i) else Color("d3d3ca"))
	var box := Rect2()
	var align := HORIZONTAL_ALIGNMENT_CENTER
	match str((layout[meridian_id] as Dictionary)["label_side"])[i]:
		"l":
			box = InkUI.rect(p.x - gap - 200, p.y - 28, 200, 56)
			align = HORIZONTAL_ALIGNMENT_RIGHT
		"r":
			box = InkUI.rect(p.x + gap, p.y - 28, 200, 56)
			align = HORIZONTAL_ALIGNMENT_LEFT
		"u":
			box = InkUI.rect(p.x - 100, p.y - gap - 46, 200, 56)
		_:
			box = InkUI.rect(p.x - 100, p.y + gap - 10, 200, 56)
	InkUI.label(web, str(nd["name"]), box, fs, col, not small, align, 9)
	var tip := str(nd["name"]) if small else "%s，圆满得「%s」：%s" % [nd["name"], nd["perk"]["name"], nd["perk"]["text"]]
	InkUI.hit_area(web, InkUI.rect(p.x - ring_r - 6, p.y - ring_r - 6, ring_r * 2 + 12, ring_r * 2 + 12), pick_node.bind(i), tip).name = "Node_%d" % i


## 一个穴：外圈三段，中间小穴是光点、大穴是太极圆印
static func _draw_node(c: Control, nd: Dictionary, lv: int, asleep: bool, sel: bool) -> void:
	var u := InkUI.U
	var small := str(nd["kind"]) == "small"
	var r := float(NODE_R[nd["kind"]]) * u
	var ring_r := r + (9.0 if small else 11.0) * u
	var full := lv >= MartialMeridianSystem.NODE_FULL and not asleep
	if full:
		for k in range(8):
			c.draw_circle(Vector2.ZERO, ring_r + (2 + k * 3.2) * u, Color(1.0, 0.85, 0.46, 0.06), true, -1.0, true)
	c.draw_circle(Vector2.ZERO, ring_r + 4 * u, Color(0.063, 0.078, 0.082, 0.85), true, -1.0, true)
	for k in range(MartialMeridianSystem.NODE_FULL):
		var from := -PI * 0.5 + k * TAU / 3.0 + 0.16
		var lit := Color("8a7a4e") if asleep else (Color("ffe08a") if full else Color("f2c65c"))
		c.draw_arc(Vector2.ZERO, ring_r, from, from + TAU / 3.0 - 0.32, 20, lit if k < lv else Color("6d726e"), (5.0 if small else 6.0) * u, true)
	if small:
		c.draw_circle(Vector2.ZERO, r - 3 * u, Color("ffe9ac") if full else (Color("c79a3c") if lv > 0 else Color("4c5250")), true, -1.0, true)
	elif full:
		_draw_taiji(c, r - 2 * u, Color("fff0bd"), Color("c4851f"))
	elif lv > 0 and not asleep:
		_draw_taiji(c, r - 2 * u, Color("a9cfd6"), Color("2d5560"))
	else:
		_draw_taiji(c, r - 2 * u, Color("8f9490"), Color("33393a"))
	if str(nd["kind"]) == "final":
		c.draw_arc(Vector2.ZERO, ring_r + 9 * u, 0, TAU, 48, Color("ffe08a") if full else Color("8f9490"), 1.4, true)
	if sel:
		var q := ring_r + 20 * u
		c.draw_polyline(PackedVector2Array([Vector2(0, -q), Vector2(q, 0), Vector2(0, q), Vector2(-q, 0), Vector2(0, -q)]), Color.WHITE, 2.0, true)


static func _draw_taiji(c: Control, r: float, light: Color, dark: Color) -> void:
	c.draw_circle(Vector2.ZERO, r, dark, true, -1.0, true)
	var half := PackedVector2Array()
	for i in range(33): # 右半圆
		half.append(Vector2.from_angle(-PI * 0.5 + PI * i / 32.0) * r)
	c.draw_colored_polygon(half, light)
	c.draw_circle(Vector2(0, -r * 0.5), r * 0.5, light, true, -1.0, true)
	c.draw_circle(Vector2(0, r * 0.5), r * 0.5, dark, true, -1.0, true)
	c.draw_circle(Vector2(0, -r * 0.5), r * 0.15, dark, true, -1.0, true)
	c.draw_circle(Vector2(0, r * 0.5), r * 0.15, light, true, -1.0, true)


func _draw_links(web: Control) -> void:
	var pts := _points(meridian_id, "figure", web.size)
	for i in range(1, pts.size()):
		var from := pts[int(nodes()[i]["after"])]
		if level(i) > 0:
			web.draw_line(from, pts[i], Color(1.0, 0.84, 0.44, 0.18), 13 * InkUI.U, true)
			web.draw_line(from, pts[i], Color("ffdc82"), 3.2, true)
		else:
			web.draw_dashed_line(from, pts[i], Color(0.67, 0.69, 0.67, 0.9), 2.0, 5.0, true, true)


func _draw_seated(web: Control) -> void:
	for mid: String in MartialMeridianSystem.MERIDIAN_ORDER:
		var pts := _points(mid, "seated", web.size)
		var cur := mid == meridian_id
		var nds: Array = martial.meridians_by_id[mid]["nodes"]
		for i in range(1, pts.size()):
			if level(i, mid) > 0:
				web.draw_line(pts[int(nds[i]["after"])], pts[i], Color(0.95, 0.8, 0.42, 0.9 if cur else 0.35), 2.2 if cur else 1.2, true)
			elif cur:
				web.draw_line(pts[int(nds[i]["after"])], pts[i], Color(0.81, 0.85, 0.83, 0.28), 1.0, true)
		for i in range(pts.size()):
			var big := 1.0 if str(nds[i]["kind"]) == "small" else 1.5
			if level(i, mid) > 0:
				web.draw_circle(pts[i], (9.0 if cur else 5.5) * big, Color(0.95, 0.8, 0.42, 0.25), true, -1.0, true)
				web.draw_circle(pts[i], (4.2 if cur else 2.8) * big, Color("ffe7a6"), true, -1.0, true)
			elif cur:
				web.draw_arc(pts[i], 3.4 * big, 0, TAU, 20, Color(0.81, 0.85, 0.83, 0.9), 1.1, true)


## 一穴一个菱形，大穴大一点：灰是没点，暗金是点了没满或歇着，亮金是圆满
func _draw_pips(c: Control, mid: String) -> void:
	var nds: Array = martial.meridians_by_id[mid]["nodes"]
	for i in range(nds.size()):
		var p := Vector2(c.size.x * 0.5 + (i - (nds.size() - 1) * 0.5) * 12.0, c.size.y * 0.5)
		var full := martial.is_node_full(mid, i) and not dormant(i, mid)
		var big := 0.8 if str(nds[i]["kind"]) == "small" else 1.1
		for pair: Array in [[7.0, Color(0.85, 0.82, 0.75, 0.45)], [6.0, Color("171a1b")], [4.7, Color("f2cd6a") if full else (Color("8f7a45") if level(i, mid) > 0 else Color("2b2f30"))]]:
			var q := float(pair[0]) * big
			c.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -q), p + Vector2(q, 0), p + Vector2(0, q), p + Vector2(-q, 0)]), pair[1])
