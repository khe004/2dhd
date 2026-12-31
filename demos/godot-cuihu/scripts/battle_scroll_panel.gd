class_name BattleScrollPanel
extends Control

## 战斗两侧的竖幅（看板 #50）：左边写选中招式的威力、消耗和范围，右边写敌人的气血和状态。
## 宽和高都压在棋盘北边两角的空档里，默认机位下不盖格子（--verify-battle-ui 会量）。

const W := 262.0
const MAX_H := 372.0
const BAD := Color("f09a7c")
## 数值表里没有单独字段的效果，按招式写一句
const NOTES := {
	"snow_qinggong": ["移动 +2，两回合"],
	"heyun_step": ["能越过敌人"],
	"tiyun_zong": ["能越过敌人"],
	"tiger_claw": ["扣脉满两层停一回合"],
}

var aoe_cells: Array = [] # 左幅范围小图里标红的格子
var content_h: float = 0.0

var _art: String = ""
var _y: float = 0.0


## 5×5 的范围小图
class RangeGrid extends Control:
	var cells: Array = []
	var origin: Vector2i = Vector2i(2, 2)
	var hit_color: Color = Color("c63d2c")

	func _draw() -> void:
		var step := size.x / 5.0
		for y in range(5):
			for x in range(5):
				var c := Color("30383a")
				if cells.has([x, y]):
					c = hit_color
				if Vector2i(x, y) == origin:
					c = Color("6fc3b4") if not cells.has([x, y]) else hit_color.lerp(Color("6fc3b4"), 0.7)
				draw_rect(Rect2(x * step, y * step, step - 2.0, step - 2.0), c)


static func create(parent: Node, art: String, x: float, y: float) -> BattleScrollPanel:
	var p := BattleScrollPanel.new()
	p._art = art
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.visible = false
	parent.add_child(p)
	InkUI.place(p, InkUI.rect(x, y, W, MAX_H))
	return p


func show_skill(sk: Dictionary, cost: int, mult: float, cooldown: int, qi: int, no_sword: bool = false, break_power: int = 0, hero: BattleUnit = null) -> void:
	_begin()
	var aoe_type := str(sk["aoe_type"])
	_head(str(sk["name"]), str(sk["tag"]), BattleSkillSlot.color_of(int(sk["index"])).lerp(Color.WHITE, 0.35), 40)
	if hero != null and hero.neili > 0 and mult > 0.0:
		_element(Wuxing.skill_vein(hero, str(sk["id"])), Wuxing.fulfil(hero, str(sk["id"])))
	if mult > 0.0:
		if break_power > 0: # 和威力并排，不另占一行
			InkUI.label(self, "摧破", InkUI.rect(152, _y + 1.0, 50, 34), 22)
			InkUI.label(self, str(break_power), InkUI.rect(196, _y - 1.0, W - 220, 38), 24, InkUI.BRIGHT_GOLD, false, HORIZONTAL_ALIGNMENT_RIGHT)
			InkUI.label(self, "%d%%" % roundi(mult * 100.0), InkUI.rect(78, _y - 2.0, 64, 38), 26, InkUI.BRIGHT_GOLD)
			_row("威力", "")
		else:
			_row("威力", "%d%%" % roundi(mult * 100.0))
	var pool := "精力" if sk.has("stamina_cost") else "真气"
	var have := hero.stamina if pool == "精力" and hero != null else qi
	_row(pool, str(cost) if cost > 0 else "不耗", BAD if cost > have else InkUI.BRIGHT_GOLD)
	if int(sk["range"]) > 0:
		_row("射程", "%d 格" % int(sk["range"]))
	if int(sk["cd"]) > 0:
		_row("冷却", "%d 回合" % int(sk["cd"]))
	var lines := effect_lines(sk, hero)
	var rule := Wuxing.skill_rule(str(sk["id"]))
	var short := "" # 五行真气不够：有几点 / 要几点
	if hero != null and Wuxing.fulfil(hero, str(sk["id"])) < 1.0:
		short = "%s真气 %d / %d" % [Wuxing.NAMES[rule[0]], roundi(Wuxing.line(hero.neili_by_vein, str(rule[0]))), int(rule[1])]
	var rows := int(short != "" or no_sword or cooldown > 0 or cost > have) + 1 + int(mult > 0.0) + int(int(sk["range"]) > 0) + int(int(sk["cd"]) > 0)
	aoe_cells = sk["mini_aoe"]
	if aoe_type != "SELF":
		var g := RangeGrid.new()
		g.cells = aoe_cells
		g.origin = Vector2i(int(sk["mini_origin"][0]), int(sk["mini_origin"][1]))
		if aoe_type == "QINGGONG":
			g.hit_color = Color("5a93b5")
		g.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(g)
		var n := rows + lines.size()
		var side := 100.0 if n < 5 else (76.0 if n < 7 else (48.0 if n < 8 else 36.0)) # 字多了小图让出位置，免得竖幅伸到棋盘上
		InkUI.place(g, InkUI.rect((W - side) * 0.5, _y + 4.0, side, side))
		_y += side + 5.0
	for l in lines:
		_line(l)
	# 只写最要紧的一条：先说为什么用不了，能用才说五行真气不够（圆印也没涂满）
	if no_sword:
		_line("没佩剑，用不了", BAD)
	elif cooldown > 0:
		_line("还要等 %d 回合" % cooldown, BAD)
	elif cost > have:
		_line("%s还差 %d" % [pool, cost - have], BAD)
	elif short != "":
		_line(short, BAD)
	_end()


## 这一招除了威力和消耗之外的好处，一条一句（查看页也用）
static func effect_lines(sk: Dictionary, hero: BattleUnit) -> Array[String]:
	var lines: Array[String] = []
	if int(sk["qi_gain"]) > 0:
		lines.append("出招后回真气 %d" % int(sk["qi_gain"]))
	var gains := PackedStringArray() # 打中以后自己攒的
	for g: Array in [["sword_qi", "剑气"], ["guiyuan", "归元"]]:
		if int(sk.get(g[0], 0)) > 0:
			gains.append("%s %d 层" % [g[1], int(sk[g[0]])])
	if not gains.is_empty():
		lines.append(("打中攒" if gains.size() == 1 else "") + "，".join(gains))
	if bool(sk.get("detonate", false)):
		lines.append("引爆剑气，每层 +%d%%" % roundi((BattleManager.SWORD_QI_MULT + float(sk.get("detonate_bonus", 0.0))) * 100.0))
	if bool(sk.get("taiji", false)):
		lines.append("用光太极，每层 +%d%%" % roundi((InnerArts.TAIJI_DEAL + float(sk.get("taiji_deal", 0.0))) * 100.0))
	if sk.has("wuji_deal"):
		lines.append("用光无极，每层 +%d%%" % roundi(float(sk["wuji_deal"]) * 100.0))
	if sk.has("land_guiyuan"):
		lines.append("落在敌人身边攒归元")
	if sk.has("knockback"):
		lines.append("打退 %d 格%s" % [int(sk["knockback"]), "，引爆绵劲" if sk.has("burst_mianjin") else ""])
	if sk.has("next_hit"):
		lines.append("下一招 +%d%%" % roundi(float(sk["next_hit"]) * 100.0))
	var marks: Dictionary = sk.get("apply", {})
	var names := PackedStringArray()
	if int(sk.get("mianjin", 0)) > 0:
		names.append("绵劲 %d 层" % int(sk["mianjin"]))
	for id: String in marks:
		names.append("%s %d 层" % [Statuses.INFO[id]["name"], int(marks[id])])
	for i in range(0, names.size(), 2): # 一行放两样
		lines.append("，".join(names.slice(i, i + 2)))
	lines.append_array(NOTES.get(str(sk["id"]), []))
	lines.append_array(sk.get("notes", []))
	return lines


## 后台内功：点两下换到前台
func show_art(art: InternalArtData, can_switch: bool, armed: bool) -> void:
	_begin()
	_head(art.display_name, art.tier_label, Wuxing.COLORS[art.vein_id].lerp(Color.WHITE, 0.35), 40)
	_element(art.vein_id)
	if not can_switch:
		_line("这一回合换不了", BAD)
	else:
		_line("再点一下就换" if armed else "换到前台")
		_line("这一回合不能再动", BAD)
	_end()


func show_enemy(u: BattleUnit) -> void:
	_begin()
	var marks := PackedStringArray()
	if u.mianjin > 0:
		marks.append("绵劲 %d" % u.mianjin)
	if u.stun_turns > 0:
		marks.append("筋脉扣死")
	elif u.pulse_locks > 0:
		marks.append("扣脉 %d" % u.pulse_locks)
	if u.guiyuan > 0:
		marks.append("归元 %d" % u.guiyuan)
	if u.taiji > 0:
		marks.append("太极 %d" % u.taiji)
	if u.wuji > 0:
		marks.append("无极 %d" % u.wuji)
	for id: String in Statuses.ORDER:
		if Statuses.layers(u, id) > 0:
			marks.append("%s %d" % [Statuses.INFO[id]["name"], Statuses.layers(u, id)])
	if marks.size() > 3: # 太多了写不下，剩下的看头顶的印
		marks = marks.slice(0, 2)
		marks.append("…")
	# 身上有状态就写在名号那一行，不另占一行，免得竖幅压到棋盘
	_head(u.unit_name, u.subtitle if marks.is_empty() else " · ".join(marks), InkUI.CREAM, 32, InkUI.GOLD if marks.is_empty() else BAD)
	_element(u.vein)
	if u.max_ward > 0:
		if u.ward_broken > 0:
			_row("护体", "破体 %d" % u.ward_broken, BAD)
		else:
			_row("护体", "%d / %d" % [u.ward, u.max_ward], InkUI.BAR_COLORS["ward"])
		_y -= 2.0
	_bar("气血", "hp", u.hp, u.max_hp)
	if u.max_qi > 0:
		_bar("真气", "qi", u.qi, u.max_qi, u.inner_wound)
	var stats := ["攻 %d" % roundi(u.atk * u.get_atk_buff_mult()), "防 %d" % roundi(u.get_effective_def()), "移 %d" % u.get_effective_move_range()]
	for i in range(3):
		InkUI.label(self, stats[i], InkUI.rect(26 + [0, 88, 166][i], _y, 70, 32), 21)
	_y += 34.0
	if u.front_art != "":
		_rule()
		_line(InnerArts.name_of(u.front_art) + (" · %d 回合" % mini(u.qi_buff_turns, InnerArts.BUFF_TURNS) if u.qi_buff_turns > 0 else ""), InkUI.BRIGHT_GOLD if u.qi_buff_turns > 0 else InkUI.PAPER)
	if u.raging:
		_rule()
		_line("发狂", Color("ff8a5c"))
	if u.guard_turns > 0:
		_rule()
		_line("架招 · %d 回合" % u.guard_turns, InkUI.BRIGHT_GOLD)
	elif not u.enemy_skill_ids.is_empty():
		_rule()
		var half := false # 只写招名，四个字以内的两招一行，长的单独一行
		var names := u.enemy_skill_ids.map(func(sid: String) -> String: return str(EnemyAI.get_skill(sid).get("name", sid)).split("·")[-1])
		names.sort_custom(func(a: String, b: String) -> bool: return a.length() <= 4 and b.length() > 4)
		for n: String in names:
			if n.length() > 4:
				if half:
					_y += 27.0
					half = false
				_line(n)
				continue
			InkUI.label(self, n, InkUI.rect(134 if half else 26, _y, 106, 30), 22)
			if half:
				_y += 27.0
			half = not half
		if half:
			_y += 27.0
	_end()


func get_text() -> String:
	var out := PackedStringArray()
	for l: Label in find_children("*", "Label", true, false):
		out.append(l.text)
	return "\n".join(out)


func _begin() -> void:
	InkUI.clear(self)
	aoe_cells = []
	_y = 18.0
	InkUI.image(self, _art, InkUI.rect(0, 0, W, 100)).name = "Paper"


func _end() -> void:
	content_h = _y + 16.0
	(get_node("Paper") as TextureRect).size.y = content_h * InkUI.U
	size.y = content_h * InkUI.U
	visible = true


func _head(title: String, sub: String, color: Color, title_size: float, sub_color: Color = InkUI.GOLD) -> void:
	InkUI.label(self, title, InkUI.rect(26, _y, W - 40, 44), title_size, color, true)
	InkUI.label(self, sub, InkUI.rect(26, _y + 43, W - 40, 30), 21, sub_color)
	_y += 74.0
	_rule()


## 五行印，放在名号那一行的右头
func _element(vein: String, fill: float = 1.0) -> void:
	WuxingSeal.create(self, vein, W - 40, 76, 36).fill = fill


func _rule() -> void:
	InkUI.rule(self, 22, _y + 2.0, W - 44)
	_y += 9.0


func _row(key: String, value: String, color: Color = InkUI.BRIGHT_GOLD) -> void:
	InkUI.label(self, key, InkUI.rect(26, _y, 100, 34), 24)
	InkUI.label(self, value, InkUI.rect(26, _y - 2.0, W - 50, 38), 26, color, false, HORIZONTAL_ALIGNMENT_RIGHT)
	_y += 30.0


func _line(text: String, color: Color = InkUI.PAPER) -> void:
	InkUI.label(self, text, InkUI.rect(26, _y, W - 44, 30), 22, color)
	_y += 27.0


func _bar(title: String, kind: String, value: int, max_value: int, sealed: int = 0) -> void:
	InkStatBar.create(self, title, kind, InkUI.rect(26, _y + 6.0, W - 50, 44)).set_values(value, max_value, sealed)
	_y += 42.0
