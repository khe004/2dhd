class_name BattleInspectPage
extends InkPage

## 战斗查看页（看板 #131）：左边我方、右边敌方，中间写选中那人的底细和招式。
## 鼠标停在招式上，右下写这一招的详情；数据全部来自 BattleInspectInfo。开着时战斗停住。

const LIST_W := 262.0
const ROW_H := 92.0
const MID_X := 384.0
const MID_W := 526.0
const MOVE_X := 984.0
const MOVE_W := 566.0
const TOP := 176.0
const BOTTOM := 1000.0
const CELL := 94.0
const UP_COLOR := Color("a6e08a")
const DOWN_COLOR := Color("f09a7c")

var unit: BattleUnit
var move_idx: int = 0
var moves: Array[Dictionary] = []

var _bm: BattleManager
var _seen: int = 0 # 页面上写的是哪一刻的数
var _detail: Control
var _frames: Array[TextureRect] = []
var _scrolls: Dictionary = {} # 重建后各栏滚到原来的位置


## 一招打到哪：红的打得到，青的够得着，亮的是出手的人，朝上出手
class ReachGrid extends Control:
	var hit: Array = []
	var reach: Array = []
	var radius: int = 2

	func _draw() -> void:
		var n := radius * 2 + 1
		var step := size.x / n
		for y in range(n):
			for x in range(n):
				var c := Vector2i(x - radius, y - radius)
				var col := Color("30383a")
				if reach.has(c):
					col = Color("416a7c")
				if hit.has(c):
					col = Color("c63d2c")
				if c == Vector2i.ZERO:
					col = Color("6fc3b4") if not hit.has(c) else Color("c63d2c").lerp(Color("6fc3b4"), 0.7)
				draw_rect(Rect2(x * step, y * step, step - 1.5, step - 1.5), col)


func _init() -> void:
	super()
	close_requested.connect(close)


func open(bm: BattleManager, who: BattleUnit) -> void:
	_bm = bm
	visible = true
	_scrolls.clear()
	select(who)


func close() -> void:
	visible = false
	unit = null


func select(who: BattleUnit) -> void:
	if who != unit:
		_scrolls.erase("mid")
		_scrolls.erase("move")
	unit = who
	move_idx = 0
	rebuild()


## 两边的人排成一串，↑↓ 按这个顺序换
func roster() -> Array[BattleUnit]:
	return _side(true) + _side(false)


func _side(friend: bool) -> Array[BattleUnit]:
	return _bm.all_units.filter(func(u: BattleUnit) -> bool: return u.is_friend() == friend and u.is_alive)


func handle_key(key: Key) -> bool:
	match key:
		KEY_TAB, KEY_ESCAPE:
			close()
		KEY_UP, KEY_W:
			_step(-1)
		KEY_DOWN, KEY_S:
			_step(1)
		_:
			return false
	return true


func _step(by: int) -> void:
	var all := roster()
	if all.is_empty():
		return
	select(all[posmod(all.find(unit) + by, all.size())])


## 出到一半的招会接着演完，数变了就重写
func _process(_delta: float) -> void:
	if not visible:
		return
	if not unit.is_alive: # 看着看着倒下了
		if _bm.hero.is_alive:
			select(_bm.hero)
		else:
			close()
	elif _stamp() != _seen:
		rebuild()


func _stamp() -> int:
	var v: Array = [_bm.phase, _bm.skill_cooldowns]
	for u in _bm.all_units:
		v.append_array([u.is_alive, u.hp, u.qi, u.ward, u.max_ward, u.stamina, u.statuses, u.inner_wound])
	v.append_array([unit.atk, unit.enemy_cooldowns, unit.channel_cd, unit.ward_broken, unit.stun_turns, unit.stun_by_wall, unit.pulse_locks, unit.mianjin, unit.mianjin_turns,
		unit.armor_shred_turns, unit.raging, unit.guard_turns, unit.qi_buff_turns, unit.taiji, unit.sword_qi, unit.fist_force, unit.next_hit_bonus,
		unit.qinggong_buff_turns, unit.move_bonus, unit.next_move_bonus])
	return v.hash()


func _page_title() -> String:
	return "查看"


func rebuild() -> void:
	for k: String in _scrolls:
		if is_instance_valid(_scrolls[k][0]):
			_scrolls[k][1] = (_scrolls[k][0] as ScrollContainer).scroll_vertical
	_seen = _stamp()
	moves = BattleInspectInfo.moves(unit, _bm)
	move_idx = clampi(move_idx, 0, maxi(0, moves.size() - 1))
	for i in range(moves.size()): # 这一格还空着，先看第一个学会的
		if not bool(moves[move_idx].get("empty", false)):
			break
		move_idx = i
	super()


func _fill(root: Control) -> void:
	var ends := BattleInspectInfo.win_lose(_bm)
	for i in range(2):
		InkUI.seal(root, "胜负"[i], 500 + i * 660, 46, 28, false, i == 0)
		InkUI.label(root, ends[i], InkUI.rect(566 + i * 660, 42, 580, 50), 28, InkUI.PAPER, false, HORIZONTAL_ALIGNMENT_LEFT, 6)
	_list(root, true, 16)
	_list(root, false, 1596)
	InkUI.image(root, "ink/panel_left", InkUI.rect(330, 146, 632, 896))
	InkUI.image(root, "ink/panel_right", InkUI.rect(934, 146, 652, 896))
	_fill_person(root)
	_fill_moves(root)


## 能上下滚的一栏，里面按效果图坐标往下排
func _column(root: Control, id: String, r: Rect2) -> Control:
	var s := ScrollContainer.new()
	s.name = "Scroll_" + id
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(s)
	InkUI.place(s, r)
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	s.add_child(c)
	var at: int = _scrolls[id][1] if _scrolls.has(id) else 0
	_scrolls[id] = [s, at]
	return c


## 排完了定下总高，再滚回原处
func _finish(id: String, c: Control, h: float) -> void:
	c.custom_minimum_size = Vector2(0, h * InkUI.U)
	if int(_scrolls[id][1]) > 0:
		(_scrolls[id][0] as ScrollContainer).set_deferred("scroll_vertical", _scrolls[id][1])


func _list(root: Control, friend: bool, x: float) -> void:
	InkUI.image(root, "ink/panel_left" if friend else "ink/panel_right", InkUI.rect(x, 146, 308, 896))
	InkUI.label(root, "我方" if friend else "敌方", InkUI.rect(x + 28, TOP, 200, 56), 40, InkUI.CREAM if friend else Color("f0b49c"), true)
	var id := "ours" if friend else "foes"
	var c := _column(root, id, InkUI.rect(x + 22, TOP + 66, LIST_W + 10, BOTTOM - TOP - 90))
	var y := 0.0
	for u in _side(friend):
		var row := InkUI.list_row(c, InkUI.rect(0, y, LIST_W, ROW_H - 6), u == unit, select.bind(u))
		_portrait(row, u, 6, 4, 78)
		InkUI.label(row, u.unit_name, InkUI.rect(92, 6, LIST_W - 96, 40), 25 if u.unit_name.length() < 7 else 21, InkUI.PAPER)
		var back := ColorRect.new()
		back.color = Color("0c0e0e")
		var bar := ColorRect.new()
		bar.color = InkUI.BAR_COLORS["hp"]
		for b: ColorRect in [back, bar]:
			b.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(b)
		InkUI.place(back, InkUI.rect(92, 54, LIST_W - 108, 12))
		InkUI.place(bar, InkUI.rect(93, 55, (LIST_W - 110) * float(u.hp) / float(maxi(1, u.max_hp)), 10))
		y += ROW_H
	_finish(id, c, y)


func _portrait(parent: Control, u: BattleUnit, x: float, y: float, d: float) -> void:
	InkUI.image(parent, "ink/diamond_tile", InkUI.rect(x, y, d, d))
	var info := BattleHUD.get_order_portrait(u)
	var p := TurnOrderBar.Portrait.new()
	p.tex = info["tex"]
	p.crop = float(info.get("crop", 1.0))
	p.texture_filter = int(info.get("filter", CanvasItem.TEXTURE_FILTER_NEAREST)) as CanvasItem.TextureFilter
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	InkUI.place(p, InkUI.rect(x + d * 0.14, y + d * 0.14, d * 0.72, d * 0.72))
	InkUI.image(parent, "ink/diamond_frame", InkUI.rect(x, y, d, d), InkUI.GOLD if u.is_friend() else Color("c9785c"))


# ------------------------------------------------------------------ 中间：底细

func _fill_person(root: Control) -> void:
	var c := _column(root, "mid", InkUI.rect(MID_X, TOP, MID_W + 14, BOTTOM - TOP))
	_portrait(c, unit, 0, 0, 158)
	InkUI.label(c, unit.unit_name, InkUI.rect(172, 0, 210, 60), 44 if unit.unit_name.length() < 5 else 32, InkUI.CREAM, true)
	if not unit.is_player:
		InkUI.label(c, unit.subtitle, InkUI.rect(MID_W - 200, 14, 200, 40), 23, InkUI.GOLD, false, HORIZONTAL_ALIGNMENT_RIGHT)
	var bars: Array = [["气血", "hp", unit.hp, unit.max_hp, 0]]
	if unit.max_ward > 0:
		bars.push_front(["护体", "ward", unit.ward, unit.max_ward, 0])
	if unit.max_qi > 0 and unit.unit_kind != "dummy":
		bars.append(["真气", "qi", unit.qi, unit.max_qi, unit.inner_wound])
	if unit.is_player:
		bars.append(["精力", "stamina", unit.stamina, unit.max_stamina, 0])
	var y := 62.0
	for b: Array in bars:
		InkStatBar.create(c, b[0], b[1], InkUI.rect(172, y, MID_W - 172, 44)).set_values(b[2], b[3], b[4])
		y += 42.0
	y = maxf(y, 158.0) + 8.0
	if unit.is_player and _bm.game_state != null:
		for i in range(GameStateStore.ATTR_KEYS.size()):
			var key := GameStateStore.ATTR_KEYS[i]
			InkUI.label(c, GameStateStore.ATTR_LABELS[key], InkUI.rect(i * 132, y, 70, 42), 28, Color("f1dca0"), true)
			InkUI.label(c, str(_bm.game_state.get_attr(key)), InkUI.rect(i * 132 + 70, y, 56, 42), 28)
		y += 48.0
	InkUI.rule(c, 0, y, MID_W)
	y += 8.0
	var rows := BattleInspectInfo.stats(unit)
	for i in range(rows.size()):
		var sx := (i % 2) * 270.0
		var sy := y + floorf(i / 2.0) * 44.0
		InkUI.image(c, "icons/stat_" + str(rows[i][0]), InkUI.rect(sx, sy + 7, 30, 30), Color("e9dcb6"))
		InkUI.label(c, str(rows[i][1]), InkUI.rect(sx + 42, sy, 120, 44), 25)
		InkUI.label(c, str(rows[i][2]), InkUI.rect(sx + 150, sy, 100, 44), 28, [InkUI.BRIGHT_GOLD, UP_COLOR, DOWN_COLOR][int(rows[i][3])], false, HORIZONTAL_ALIGNMENT_RIGHT)
	y += ceilf(rows.size() / 2.0) * 44.0 + 4.0
	y = _states(c, y)
	y = _arts(c, y)
	_finish("mid", c, y + 10.0)


func _title(c: Control, text: String, y: float, w: float = MID_W) -> float:
	InkUI.rule(c, 0, y, w)
	InkUI.label(c, text, InkUI.rect(0, y + 6, 200, 46), 34, InkUI.CREAM, true)
	return y + 54.0


func _states(c: Control, y: float) -> float:
	y = _title(c, "状态", y)
	var list := BattleInspectInfo.states(unit, _bm.hero.atk)
	if list.is_empty():
		InkUI.label(c, "没有", InkUI.rect(0, y, 200, 36), 25, InkUI.DIM)
		return y + 42.0
	for s in list:
		var mark := Control.new()
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(mark)
		InkUI.place(mark, InkUI.rect(0, y, 36, 36))
		mark.draw.connect(func() -> void: WuxingSeal.paint_char(mark, mark.size * 0.5, mark.size.x * 0.5, s["vein"], s["char"]))
		InkUI.label(c, s["name"], InkUI.rect(46, y, 110, 36), 25, UP_COLOR if s["good"] else DOWN_COLOR)
		InkUI.label(c, s["count"], InkUI.rect(150, y, 90, 36), 23, InkUI.BRIGHT_GOLD)
		y = maxf(y + 40.0, InkUI.paragraph(c, s["desc"], 240, y + 3.0, MID_W - 240.0, 23) + 6.0)
	return y


## 五行、内功、兵器
func _arts(c: Control, y: float) -> float:
	var veins: Array = unit.neili_by_vein.keys().filter(func(v: String) -> bool: return roundi(float(unit.neili_by_vein[v])) > 0)
	if unit.front_art == "" and veins.is_empty() and not unit.is_player and unit.vein == "":
		return y
	if unit.front_art != "" or not veins.is_empty() or unit.vein != "":
		y = _title(c, "五行" if unit.front_art == "" else "内功", y)
	if veins.is_empty() and unit.neili > 0 and unit.vein != "":
		WuxingSeal.create(c, unit.vein, 18, y + 18, 34)
		InkUI.label(c, "%s行真气 %d" % [Wuxing.NAMES[unit.vein], unit.neili], InkUI.rect(46, y, 300, 36), 25)
		y += 42.0
	for i in range(veins.size()):
		var vx := (i % 4) * 130.0
		WuxingSeal.create(c, veins[i], vx + 18, y + 18, 34)
		InkUI.label(c, str(roundi(float(unit.neili_by_vein[veins[i]]))), InkUI.rect(vx + 46, y, 90, 36), 25)
		if i % 4 == 3 or i == veins.size() - 1:
			y += 42.0
	var foe := BattleInspectInfo.ward_matchup(unit)
	if foe != "":
		y = InkUI.paragraph(c, foe, 0, y, MID_W, 24, InkUI.GOLD) + 6.0
	var arts: Array = unit.art_ranks.keys()
	if unit.front_art != "" and not arts.has(unit.front_art):
		arts.push_front(unit.front_art)
	for a: String in arts:
		var rank := int(unit.art_ranks.get(a, 0))
		var front := a == unit.front_art
		InkUI.label(c, InnerArts.name_of(a), InkUI.rect(0, y, 262, 40), 28, InkUI.BRIGHT_GOLD if front else InkUI.PAPER, true)
		InkUI.label(c, ("第%s重" % MartialPage.TIER_CN[rank] if rank > 0 else "") + ("  前台" if front and arts.size() > 1 else ""), InkUI.rect(262, y, MID_W - 262, 40), 23, InkUI.GOLD, false, HORIZONTAL_ALIGNMENT_RIGHT)
		y += 42.0
		for p: Array in InnerArts.PERKS.get(a, []):
			y = _perk(c, [p[0], "%s：%s" % [p[1], p[2]], rank >= int(p[0]) and (front or p[1] != "运功")], y, MID_W)
	if unit.is_player and _bm.game_state != null:
		var w := str(_bm.game_state.equipment_slots.get("weapon", ""))
		y = _title(c, "兵器", y + 4.0)
		InkUI.label(c, w if w != "" else "空手", InkUI.rect(0, y, MID_W, 38), 26, InkUI.PAPER if w != "" else InkUI.DIM)
		y += 42.0
	return y


## 一条重数特效，没练到的暗着
func _perk(c: Control, p: Array, y: float, w: float) -> float:
	InkUI.label(c, "%s重" % MartialPage.TIER_CN[int(p[0])], InkUI.rect(0, y, 60, 32), 23, InkUI.BRIGHT_GOLD if p[2] else InkUI.DIM, true)
	return InkUI.paragraph(c, str(p[1]), 62, y + 2.0, w - 62.0, 23, InkUI.PAPER if p[2] else Color(InkUI.DIM, 0.55)) + 4.0


# ------------------------------------------------------------------ 右边：招式

func _fill_moves(root: Control) -> void:
	InkUI.label(root, "招式", InkUI.rect(MOVE_X, TOP, 200, 50), 40, InkUI.CREAM, true)
	_frames.clear()
	if moves.is_empty():
		InkUI.label(root, "没有招式", InkUI.rect(MOVE_X, TOP + 60, 300, 40), 26, InkUI.DIM)
		return
	for i in range(moves.size()):
		var m := moves[i]
		var b := InkUI.hit_area(root, InkUI.rect(MOVE_X + i * (CELL + 3), TOP + 54, CELL, CELL + 34), _show_move.bind(i))
		var frame := InkUI.diamond(b, InkUI.rect(0, 0, CELL, CELL))
		_frames.append(frame)
		if m.get("empty", false):
			b.modulate.a = 0.35
			continue
		b.mouse_entered.connect(_show_move.bind(i))
		if m["icon"] != "":
			var g := InkUI.image(b, "skills/" + str(m["icon"]), InkUI.rect(18, 16, CELL - 36, CELL - 36))
			var mat := ShaderMaterial.new()
			mat.shader = load("res://shaders/ui_skill_glyph.gdshader")
			mat.set_shader_parameter("tint", m["color"])
			g.material = mat
		else: # 对手的招没有图标，写招名里的一个字
			InkUI.label(b, _short(m)[0], InkUI.rect(0, 0, CELL, CELL), 44, m["color"], true, HORIZONTAL_ALIGNMENT_CENTER)
		if m["left"] > 0:
			InkUI.label(b, str(m["left"]), InkUI.rect(0, 0, CELL, CELL), 44, Color.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER, 10)
		InkUI.label(b, _short(m), InkUI.rect(-6, CELL - 4, CELL + 12, 30), 20 if _short(m).length() < 5 else 17, InkUI.PAPER, false, HORIZONTAL_ALIGNMENT_CENTER, 6)
	_detail = _column(root, "move", InkUI.rect(MOVE_X, TOP + 196, MOVE_W, BOTTOM - TOP - 196))
	_show_move(move_idx)


## “太极剑·点剑”只留“点剑”
static func _short(m: Dictionary) -> String:
	var parts := str(m["name"]).split("·")
	return parts[parts.size() - 1]


func _reach_grid(parent: Control, m: Dictionary, x: float, y: float, d: float) -> void:
	var g := ReachGrid.new()
	g.hit = m["hit"]
	g.reach = m["reach"]
	g.radius = m["radius"]
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(g)
	InkUI.place(g, InkUI.rect(x, y, d, d))


func _show_move(i: int) -> void:
	var m := moves[i]
	if m.get("empty", false):
		return
	if i != move_idx:
		_scrolls["move"][1] = 0
		(_scrolls["move"][0] as ScrollContainer).scroll_vertical = 0
	move_idx = i
	for k in range(_frames.size()):
		_frames[k].modulate = InkUI.FRAME_ON if k == i else Color(InkUI.FRAME, 0.55)
	InkUI.clear(_detail)
	var c := _detail
	var w := MOVE_W - 16.0
	InkUI.rule(c, 0, 0, w)
	InkUI.label(c, m["name"], InkUI.rect(0, 8, 420, 52), 38, (m["color"] as Color).lerp(Color.WHITE, 0.35), true)
	if int(m["rank"]) > 0:
		InkUI.label(c, "第%s重" % MartialPage.TIER_CN[int(m["rank"])], InkUI.rect(w - 150, 12, 150, 44), 25, InkUI.GOLD, false, HORIZONTAL_ALIGNMENT_RIGHT)
	var y := 62.0
	var tx := 0.0
	if str(m["vein"]) != "":
		WuxingSeal.create(c, m["vein"], 16, y + 18, 32)
		tx = 42.0
	InkUI.label(c, m["tag"], InkUI.rect(tx, y, 380, 36), 24, InkUI.DIM)
	y += 42.0
	var rows: Array = []
	if int(m["attack"]) > 0:
		rows.append(["攻击力", str(m["attack"])])
	if int(m["break"]) > 0:
		rows.append(["摧破", str(m["break"])])
	if float(m["inner"]) > 0.0:
		rows.append(["转成内伤", CharacterPage._pct(m["inner"])])
	rows.append([m["pool"], str(m["cost"]) if int(m["cost"]) > 0 else "不耗"])
	if int(m["cd"]) > 0:
		rows.append(["冷却", "%d 回合" % m["cd"] + ("，还剩 %d" % m["left"] if int(m["left"]) > 0 else "")])
	var top := y
	for r: Array in rows:
		InkUI.label(c, r[0], InkUI.rect(0, y, 120, 38), 25)
		InkUI.label(c, r[1], InkUI.rect(124, y, 230, 38), 27, InkUI.BRIGHT_GOLD)
		y += 40.0
	if int(m["radius"]) > 0:
		_reach_grid(c, m, w - 196, top, 190)
		if not (m["reach"] as Array).is_empty():
			var both := not (m["hit"] as Array).is_empty()
			InkUI.label(c, "青：够得着" + ("  红：打得到" if both else ""), InkUI.rect(w - 236, top + 194, 236, 30), 20, InkUI.DIM, false, HORIZONTAL_ALIGNMENT_RIGHT)
			top += 28.0
		y = maxf(y, top + 200.0)
	if m["blocked"] != "":
		y = InkUI.paragraph(c, m["blocked"], 0, y, w, 25, DOWN_COLOR) + 4.0
	if m["desc"] != "":
		y = InkUI.paragraph(c, m["desc"], 0, y + 2.0, w, 24, InkUI.DIM) + 8.0
	for l: String in m["lines"]:
		y = InkUI.paragraph(c, "· " + l, 0, y, w, 25) + 5.0
	if not (m["perks"] as Array).is_empty():
		y += 6.0
		InkUI.rule(c, 0, y, w)
		y += 8.0
		for p: Array in m["perks"]:
			y = _perk(c, p, y, w)
	_finish("move", c, y + 8.0)
