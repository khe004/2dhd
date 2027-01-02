class_name MartialPage
extends InkPage

## 武学页（K）。两个分页：心法（主修、副修、升重、三组常用搭配）和招式（六格各装一招、升重、只列学会的）。
## 规则全在 MartialMeridianSystem，这里只显示和转发。

const TIER_CN := ["", "一", "二", "三", "四", "五", "六", "七", "八", "九", "十"]
const SUB_X := [705.0, 1165.0, 1300.0] # 副修菱形的中心
const RING := Vector2(950, 580)
const SLOT_NAMES: Array[String] = ["普攻", "二式", "三式", "绝式", "轻功", "心法"]
const SLOT_NOTES: Array[String] = [
	"随时能打，不用等冷却。", "出手快，用来填补冷却。", "范围群攻，或者给自己加增益。",
	"威力最大，冷却也最长。", "跳到别处，不占出招。", "运转主修的心法。",
]

var game_state: GameStateStore
var martial: MartialMeridianSystem
var dq: DialogueQuestManager

var rank_cap_text: Callable = Callable() # 武功 id -> 为什么练不上去（SectGuest.cap_text）
var art_id: String = ""
var skill_id: String = "basic_thrust" # 选中的格子里一招都没学会时是空串
var slot_idx: int = 0
var upgrade_btn: Button
var equip_btn: Button
var words_bottom: float = 0.0 # 招式说明写到哪，不能压到下面的“第几重”（门禁会量）
var primary_btn: Button
var sub_btn: Button
var preset_btns: Array[Button] = []
var preset_save_btns: Array[Button] = []


func setup(gs: GameStateStore, ms: MartialMeridianSystem, p_dq: DialogueQuestManager) -> void:
	game_state = gs
	martial = ms
	dq = p_dq


func _page_title() -> String:
	return "武学"


func _tabs() -> Array[String]:
	return ["心法", "招式"]


func on_open() -> void:
	if martial.primary_internal_id != "":
		art_id = martial.primary_internal_id
	_keep_known_skill()


## 这一格里学会了的招；没学会的不列
func learned_in_slot(slot: int) -> Array[String]:
	return martial.skills_for_slot(slot).filter(func(sid: String) -> bool: return martial.get_skill_rank(sid) > 0)


## 选中的招没学会，就换成这一格学会的
func _keep_known_skill() -> void:
	if skill_id != "" and martial.get_skill_rank(skill_id) > 0:
		slot_idx = martial.slot_of(skill_id)
		return
	var ids := learned_in_slot(slot_idx)
	skill_id = "" if ids.is_empty() else ids[0]


## 招式显示的名字。心法那一格写主修心法的名字
func move_name(sid: String) -> String:
	var art := martial.get_primary_art() if sid == "qi_channel" else null
	return art.display_name if art != null else (martial.skills_by_id[sid] as SkillData).display_name


## 招式的品级和重数。运功跟着主修心法走，自己没有重数
func move_grade(sid: String) -> String:
	var art := martial.get_primary_art() if sid == "qi_channel" else null
	if art != null:
		return "%s · 第%s重" % [art.tier_label, TIER_CN[martial.get_internal_rank(art.art_id)]]
	return "%s · 第%s重" % [(martial.skills_by_id[sid] as SkillData).tier_label, TIER_CN[martial.get_skill_rank(sid)]]


## 运功那一格的「升重」：翻到心法页，停在主修心法上
func show_primary_art() -> void:
	art_id = martial.primary_internal_id
	set_tab(0)


func learned_arts() -> Array[String]:
	var out: Array[String] = []
	for aid in martial.internal_art_order:
		if martial.get_internal_rank(aid) > 0:
			out.append(aid)
	return out


# ------------------------------------------------------------------ 操作

func pick_art(aid: String) -> void:
	art_id = aid
	rebuild.call_deferred()


func pick_skill(sid: String) -> void:
	skill_id = sid
	if sid != "":
		slot_idx = martial.slot_of(sid)
	rebuild.call_deferred()


## 点环上的格子：看这一格装着的招，空着就看学会的第一招
func pick_slot(slot: int) -> void:
	var sid := martial.equipped_in_slot(slot)
	var ids := learned_in_slot(slot)
	slot_idx = slot
	pick_skill(sid if sid != "" else ("" if ids.is_empty() else ids[0]))


func equip() -> void:
	martial.equip_skill(skill_id)


func upgrade() -> void:
	if tab == 0:
		martial.upgrade_internal_art(art_id, game_state.knowledge_level)
	else:
		martial.upgrade_skill(skill_id, game_state.knowledge_level)


func make_primary() -> void:
	martial.set_primary_internal(art_id)


func toggle_sub() -> void:
	if martial.sub_internal_ids.has(art_id):
		martial.remove_sub_internal(art_id)
	else:
		martial.add_sub_internal(art_id)


func apply_preset(i: int) -> void:
	if bool(martial.apply_preset(i)["ok"]):
		art_id = martial.primary_internal_id
		var weapon := str(martial.presets[i].equipment_snapshot.get("weapon", ""))
		if weapon != "" and game_state.inventory_items.has(weapon): # 存过兵器、东西还在，就一起换上
			game_state.equip_item("weapon", weapon)
	rebuild.call_deferred()


func save_preset(i: int) -> void:
	martial.save_preset(i, "", game_state.equipment_slots)
	rebuild.call_deferred()


func preset_is_empty(i: int) -> bool:
	return i >= martial.presets.size() or martial.presets[i].primary_internal_id == ""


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
	if tab == 1:
		var order: Array[String] = []
		for i in range(MartialMeridianSystem.LOADOUT_SLOTS):
			order.append_array(learned_in_slot(i))
		if order.is_empty():
			return
		pick_skill(order[posmod(order.find(skill_id) + dir, order.size())])
		return
	var arts := learned_arts()
	if not arts.is_empty():
		pick_art(arts[posmod(arts.find(art_id) + dir, arts.size())])


# ------------------------------------------------------------------ 画面

func _fill(root: Control) -> void:
	upgrade_btn = null
	equip_btn = null
	primary_btn = null
	sub_btn = null
	preset_btns.clear()
	preset_save_btns.clear()
	if tab == 0:
		_fill_arts(root)
	else:
		_fill_skills(root)


static func vein_color(vein_id: String) -> Color:
	return Wuxing.COLORS.get(vein_id, InkUI.PAPER)


func _vein_name(vein_id: String) -> String:
	return str(martial.get_vein_info(vein_id).get("short_name", ""))


func _fill_arts(root: Control) -> void:
	var arts := learned_arts()
	if not arts.has(art_id):
		art_id = martial.primary_internal_id if arts.has(martial.primary_internal_id) else ("" if arts.is_empty() else arts[0])
	var l := left_panel(root)
	heading(l, "已学心法", 0)
	InkUI.label(l, "武学点", InkUI.rect(200, 8, 130, 44), 24, InkUI.GOLD, false, HORIZONTAL_ALIGNMENT_RIGHT)
	InkUI.label(l, str(martial.martial_points), InkUI.rect(330, 4, 90, 48), 32, InkUI.BRIGHT_GOLD, false, HORIZONTAL_ALIGNMENT_RIGHT)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	l.add_child(scroll)
	InkUI.place(scroll, InkUI.rect(-16, 72, 462, 500))
	var list := Control.new()
	list.mouse_filter = Control.MOUSE_FILTER_PASS
	list.custom_minimum_size = Vector2(450, arts.size() * 98) * InkUI.U
	scroll.add_child(list)
	for i in range(arts.size()):
		_art_row(list, arts[i], i * 98.0)
	_fill_presets(l)

	var art := martial.internal_arts_by_id.get(art_id) as InternalArtData
	var main := martial.get_primary_art()
	var col := vein_color(main.vein_id) if main != null else Color("8fa09f")
	InkUI.image(root, "ink/enso", InkUI.rect(555, 150, 790, 790))
	_tinted_wash(root, InkUI.rect(555, 150, 790, 790), col)
	InkUI.figure(root, "sit", InkUI.rect(665, 190, 580, 580), col)
	if main != null:
		InkUI.glow(root, InkUI.rect(895, 505, 120, 120), Color(col, 0.95))
		_art_diamond(root, main, 955, 885, 170, true)
	for i in range(martial.sub_internal_ids.size()):
		_art_diamond(root, martial.internal_arts_by_id[martial.sub_internal_ids[i]], SUB_X[i], 915, 130, false)
	if not martial.sub_internal_ids.is_empty():
		var h := martial.compute_internal_harmony()
		InkUI.label(root, str(h["label"]), InkUI.rect(755, 1022, 400, 40), 25,
			Color("f09a7c") if str(h["status"]) == "conflict" else Color("ffe08a"), false, HORIZONTAL_ALIGNMENT_CENTER, 8)

	var r := right_panel(root)
	if art == null:
		heading(r, "还没有学过心法", 0)
		InkUI.paragraph(r, "先找人学一门。翠湖的清风使肯教吐纳功夫。", 0, 80, 456, 29, InkUI.DIM)
		return
	var rank := martial.get_internal_rank(art_id)
	_title(r, art.display_name, art.tier_label, true)
	var seal_w := (art.tier_label.length() + 0.8) * 27 + 16
	InkUI.label(r, _vein_name(art.vein_id) + "脉", InkUI.rect(seal_w, 84, 90, 44), 28, vein_color(art.vein_id))
	InkUI.label(r, "第%s重，共十重" % TIER_CN[rank], InkUI.rect(seal_w + 96, 84, 260, 44), 28, InkUI.GOLD)
	InkUI.rule(r, 0, 144, 460)
	var y := 150.0
	var rank_scale := 1.0 + (rank - 1) * MartialMeridianSystem.INTERNAL_RANK_STEP
	var col_i := 0
	for k: String in art.passive_bonuses: # 一行放两项，下面留给各重特效
		var info: Array = MeridianPage.BONUS_INFO.get(k, [k, "burst"])
		var v := float(art.passive_bonuses[k]) * rank_scale
		InkUI.stat_row(r, "", str(info[0]), MeridianPage.format_bonus(k, v), 236.0 * (col_i % 2), y, 220)
		col_i += 1
		if col_i % 2 == 0 or col_i == art.passive_bonuses.size():
			y += 48.0
	if martial.sub_internal_ids.has(art_id):
		y = InkUI.paragraph(r, "现在是副修，以上加成按六成算。", 0, y + 4, 456, 23, InkUI.DIM)
	InkUI.rule(r, 0, y + 8, 460)
	var act := InnerArts.channel_def(art_id, rank)
	y = InkUI.paragraph(r, "运功：%s%s。" % ["，".join(PackedStringArray(act["notes"])), "，真气 +%d" % int(act["qi_gain"]) if int(act["qi_gain"]) > 0 else ""], 0, y + 18, 456, 26, Color("d5cfbf"))
	words_bottom = _perks(r, InnerArts.PERKS.get(art_id, []).map(func(p: Array) -> Array: return [p[0], "%s：%s" % [p[1], p[2]]]), rank, y + 8.0)
	var cost := martial.get_upgrade_cost_internal(art_id)
	var points := martial.points_gain(art_id) if cost > 0 else 0
	_upgrade_block(r, cost, art.knowledge_req, "，得 %d 经脉点" % points if points > 0 else "", 596, "", _capped(art_id, rank))
	var is_main := martial.primary_internal_id == art_id
	var is_sub := martial.sub_internal_ids.has(art_id)
	primary_btn = InkUI.text_button(r, "主修中" if is_main else "设为主修", InkUI.rect(60, 742, 150, 48), 27, InkUI.GOLD, make_primary)
	primary_btn.disabled = is_main
	sub_btn = InkUI.text_button(r, "卸下副修" if is_sub else "设为副修", InkUI.rect(256, 742, 150, 48), 27, InkUI.GOLD, toggle_sub)
	sub_btn.disabled = is_main or (not is_sub and martial.sub_internal_ids.size() >= MartialMeridianSystem.MAX_SUB_INTERNALS)
	if sub_btn.disabled and not is_main:
		sub_btn.tooltip_text = "最多三门副修，先卸下一门"


func _art_row(list: Control, aid: String, y: float) -> void:
	var a: InternalArtData = martial.internal_arts_by_id[aid]
	var b := InkUI.list_row(list, InkUI.rect(0, y, 450, 94), aid == art_id, pick_art.bind(aid))
	b.name = "Art_" + aid
	b.mouse_filter = Control.MOUSE_FILTER_PASS # 滚轮要传给外面的滚动框
	WuxingSeal.create(b, a.vein_id, 32, 47, 44)
	InkUI.label(b, a.display_name, InkUI.rect(64, 8, 270, 46), 32)
	InkUI.label(b, "%s · %s · 第%s重" % [_vein_name(a.vein_id), a.tier_label, TIER_CN[martial.get_internal_rank(aid)]], InkUI.rect(64, 50, 280, 36), 23, Color("a9a496"))
	if martial.primary_internal_id == aid:
		InkUI.seal(b, "主修", 366, 30, 23)
	elif martial.sub_internal_ids.has(aid):
		InkUI.seal(b, "副修", 366, 30, 23, false, false)


func _fill_presets(l: Control) -> void:
	InkUI.rule(l, 0, 590, 420)
	heading(l, "常用搭配", 604, 36)
	for i in range(MartialMeridianSystem.PRESET_SLOT_COUNT):
		var empty := preset_is_empty(i)
		var on := not empty and martial.active_preset_index == i
		var b := InkUI.text_button(l, "空" if empty else preset_label(martial.presets[i].preset_name), InkUI.rect(i * 144, 658, 132, 68), 30,
			Color("77746a") if empty else (Color("ffe08a") if on else InkUI.PAPER), apply_preset.bind(i), true)
		b.flat = false
		b.disabled = empty
		b.tooltip_text = "" if empty else "换成这一套心法、招式、经脉加点"
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("262b2c")
		sb.border_color = Color("ecd083") if on else Color("5a5b52")
		sb.set_border_width_all(1)
		for s: String in ["normal", "hover", "pressed", "disabled"]:
			b.add_theme_stylebox_override(s, sb)
		preset_btns.append(b)
		var save := InkUI.text_button(l, "存入", InkUI.rect(i * 144, 732, 132, 40), 23, InkUI.GOLD, save_preset.bind(i))
		save.tooltip_text = "把现在的心法、招式和经脉加点存到这一格"
		save.disabled = martial.primary_internal_id == ""
		preset_save_btns.append(save)


## 「流派一 · 纯阳剑势」只留后半截，前面的格子编号看位置就知道
static func preset_label(full: String) -> String:
	return full.get_slice(" · ", full.get_slice_count(" · ") - 1)


func _art_diamond(root: Control, a: InternalArtData, cx: float, cy: float, size: float, main: bool) -> void:
	var b := InkUI.hit_area(root, InkUI.rect(cx - size / 2, cy - size / 2, size, size), pick_art.bind(a.art_id), "主修" if main else "副修")
	var f := InkUI.diamond(b, InkUI.rect(0, 0, size, size))
	if main:
		f.modulate = InkUI.FRAME_ON
	WuxingSeal.create(b, a.vein_id, size / 2, size / 2, size * 0.46)
	InkUI.label(root, a.display_name, InkUI.rect(cx - 90, cy + size / 2 - 10, 180, 36), 25, InkUI.PAPER, false, HORIZONTAL_ALIGNMENT_CENTER, 8)


## 环里的淡彩：把青色水墨换成脉系的颜色
func _tinted_wash(root: Control, r: Rect2, color: Color) -> void:
	var t := InkUI.image(root, "ink/wash", r)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/ui_tint.gdshader")
	m.set_shader_parameter("tint", color)
	t.material = m


func _title(r: Control, text: String, seal_text: String, bright: bool) -> void:
	InkUI.label(r, text, InkUI.rect(0, 0, 460, 72), 62, Color("f7f0dc"), true)
	InkUI.seal(r, seal_text, 0, 86, 27, false, bright)


## 招式升重卡在哪：四重要那条脉投够点数，七重要圆满一个大穴
func _gate_hint(gate: Dictionary) -> String:
	var mid := str(gate["meridian_id"])
	var where := str(martial.meridians_by_id[mid]["name"])
	if int(gate["at"]) == MartialMeridianSystem.SPENT_GATE_RANK:
		return "%s点够 %d 点，才能再升（现有 %d）" % [where, int(martial.rules["spent_for_rank4"]), martial.get_meridian_spent_points(mid)]
	for i in range(martial.node_count(mid)):
		if martial.meridians_by_id[mid]["nodes"][i].has("perk") and martial.is_node_full(mid, i): # 圆满过，心法不合歇着
			return "%s的大穴歇着，先换回同行的心法" % where
	return "%s圆满一个大穴，才能再升" % where


## 各重特效：练到了的亮，没练到的暗。返回写到哪
func _perks(r: Control, perks: Array, rank: int, y: float) -> float:
	for p: Array in perks:
		var on := rank >= int(p[0])
		InkUI.label(r, "%s重" % TIER_CN[int(p[0])], InkUI.rect(0, y, 60, 34), 24, InkUI.BRIGHT_GOLD if on else InkUI.DIM, true)
		y = InkUI.paragraph(r, str(p[1]), 62, y, 394, 24, InkUI.PAPER if on else InkUI.DIM) + 4.0
	return y


## 门派里做客学来的，练到上限就说为什么；没到上限返回空串
func _capped(id: String, rank: int) -> String:
	return rank_cap_text.call(id) if rank_cap_text.is_valid() and rank >= martial.cap_of(id) else ""


## 升重的花费和按钮。升不了时说清差什么
func _upgrade_block(r: Control, cost: int, knowledge: int, gain: String, y: float, gate: String = "", capped: String = "") -> void:
	var have := martial.martial_points
	var msg := "已练到顶" if capped == "" else capped
	var ok := false
	if cost > 0:
		msg = "升下一重 %d 武学点%s" % [cost, gain]
		ok = have >= cost and game_state.knowledge_level >= knowledge and gate == ""
		if gate != "":
			msg = gate
		elif game_state.knowledge_level < knowledge:
			msg = "学识要到 %d，书院读书、武当抄经" % knowledge
		elif have < cost:
			msg = "升下一重要 %d 武学点，还差 %d" % [cost, cost - have]
	InkUI.label(r, msg, InkUI.rect(-10, y, 480, 44), 27, InkUI.PAPER if ok or cost <= 0 else Color("f09a7c"), false, HORIZONTAL_ALIGNMENT_CENTER)
	upgrade_btn = InkUI.brush_button(r, "圆满" if cost <= 0 and capped == "" else "升重", InkUI.rect(78, y + 52, 310, 78), 40, upgrade)
	upgrade_btn.disabled = not ok


# ------------------------------------------------------------------ 招式

func _fill_skills(root: Control) -> void:
	_keep_known_skill()
	var slot := slot_idx
	var known := skill_id != ""
	var col := BattleSkillSlot.color_of(slot)
	_fill_slot_list(left_panel(root), slot)

	InkUI.image(root, "ink/enso", InkUI.rect(RING.x - 395, RING.y - 395, 790, 790))
	_tinted_wash(root, InkUI.rect(RING.x - 395, RING.y - 395, 790, 790), col if known else Color("8fa09f"))
	InkUI.figure(root, "dai", InkUI.rect(RING.x - 260, RING.y - 260, 520, 520), col if known else Color("8fa09f"))
	for i in range(MartialMeridianSystem.LOADOUT_SLOTS):
		var ang := -PI / 2 + i * TAU / MartialMeridianSystem.LOADOUT_SLOTS
		_slot_diamond(root, i, RING + Vector2(350 * cos(ang), 340 * sin(ang)), i == slot)

	var r := right_panel(root)
	if not known:
		heading(r, "这一格还空着", 0)
		InkUI.paragraph(r, learn_hint(martial.skills_for_slot(slot)[0]), 0, 80, 456, 29, InkUI.DIM)
		return
	var sk: SkillData = martial.skills_by_id[skill_id]
	var info := BattleManager.skill_def(skill_id)
	var words := sk.description
	if skill_id == "qi_channel": # 运功的好处看前台内功
		info = info.merged(InnerArts.channel_def(martial.primary_internal_id, martial.get_internal_rank(martial.primary_internal_id)), true)
		words = "%s%s。" % ["，".join(PackedStringArray(info["notes"])), "，真气 +%d" % int(info["qi_gain"]) if int(info["qi_gain"]) > 0 else ""]
	else:
		info = MovePerks.apply(info, martial.effective_skill_rank(skill_id))
	_title(r, move_name(skill_id), "已学会", true)
	InkUI.label(r, str(info["tag"]), InkUI.rect(118, 84, 340, 44), 28, InkUI.GOLD)
	WuxingSeal.create(r, sk.vein_id, 434, 106, 44)
	InkUI.rule(r, 0, 144, 460)
	var rank := martial.get_skill_rank(skill_id)
	var rows: Array[Array] = []
	if float(info["mult"]) > 0.0:
		rows.append(["威力", "%d%%" % roundi(float(info["mult"]) * martial.skill_rank_mult(skill_id) * 100.0)])
	if info.has("stamina_cost"):
		rows.append(["精力", str(martial.stamina_cost(skill_id, int(info["stamina_cost"])))])
	else:
		rows.append(["真气", str(int(info["qi_cost"])) if int(info["qi_cost"]) > 0 else "不耗"])
	if sk.neili_req > 0:
		rows.append(["%s真气" % Wuxing.NAMES[sk.vein_id], "要 %d" % sk.neili_req])
	if InnerInjury.SHARE.has(skill_id):
		rows.append(["内伤", "%d%%" % roundi(float(InnerInjury.SHARE[skill_id]) * 100.0)])
	if int(info["range"]) > 0:
		rows.append(["射程", "%d 格" % int(info["range"])])
	if int(info["cd"]) > 0:
		rows.append(["冷却", "%d 回合" % int(info["cd"])])
	var y := 150.0
	for i in range(rows.size()): # 一行放两项，下面留给各重特效
		InkUI.stat_row(r, "", str(rows[i][0]), str(rows[i][1]), 236.0 * (i % 2), y, 220)
		if i % 2 == 1 or i == rows.size() - 1:
			y += 48.0
	InkUI.rule(r, 0, y + 8, 460)
	y = InkUI.paragraph(r, words, 0, y + 18, 456, 26, Color("d5cfbf"))
	if skill_id == "qi_channel" and martial.get_primary_art() != null:
		words_bottom = y
		InkUI.label(r, move_grade(skill_id), InkUI.rect(-10, 552, 480, 44), 27, InkUI.GOLD, false, HORIZONTAL_ALIGNMENT_CENTER)
		upgrade_btn = InkUI.brush_button(r, "去心法页", InkUI.rect(78, 648, 310, 78), 40, show_primary_art)
		_equip_button(r, slot)
		return
	words_bottom = _perks(r, MovePerks.TABLE.get(skill_id, []), martial.effective_skill_rank(skill_id), y + 8.0)
	var used := martial.effective_skill_rank(skill_id)
	var now := "第%s重，现有武学点 %d" % [TIER_CN[rank], martial.martial_points]
	if used < rank:
		now = "第%s重，经脉不畅，只使得出第%s重" % [TIER_CN[rank], TIER_CN[used]]
	InkUI.label(r, now, InkUI.rect(-10, 552, 480, 44), 27, InkUI.GOLD if used == rank else Color("f09a7c"), false, HORIZONTAL_ALIGNMENT_CENTER)
	var gate := martial.rank_gate(skill_id)
	_upgrade_block(r, martial.get_upgrade_cost_skill(skill_id), sk.knowledge_req, "", 596, "" if gate.is_empty() else _gate_hint(gate), _capped(skill_id, rank))
	_equip_button(r, slot)


func _equip_button(r: Control, slot: int) -> void:
	var on := martial.equipped_in_slot(slot) == skill_id
	equip_btn = InkUI.text_button(r, "已装上" if on else "装上", InkUI.rect(133, 742, 200, 48), 30, InkUI.GOLD, equip)
	equip_btn.disabled = on


## 左边：选中的这一格能装哪些招
func _fill_slot_list(l: Control, slot: int) -> void:
	heading(l, "%s · 第%s格" % [SLOT_NAMES[slot], TIER_CN[slot + 1]], 0)
	var y := InkUI.paragraph(l, SLOT_NOTES[slot], 0, 62, 420, 25, InkUI.GOLD) + 14
	InkUI.rule(l, 0, y, 420)
	y += 14
	var ids := learned_in_slot(slot)
	if ids.is_empty():
		InkUI.label(l, "还没学会这一格的招式", InkUI.rect(0, y, 420, 50), 28, InkUI.DIM)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	l.add_child(scroll)
	InkUI.place(scroll, InkUI.rect(-16, y, 462, 720 - y))
	var list := Control.new()
	list.mouse_filter = Control.MOUSE_FILTER_PASS
	list.custom_minimum_size = Vector2(450, ids.size() * 98) * InkUI.U
	scroll.add_child(list)
	for i in range(ids.size()):
		_skill_row(list, ids[i], slot, i * 98.0)
	var no_sword := martial.is_sword_missing(martial.equipped_in_slot(slot))
	InkUI.label(l, "没佩剑，剑法用不了。去人物页佩剑" if no_sword else "每格带一招，开战以后不能换", InkUI.rect(0, 742, 420, 40), 24, Color("f09a7c") if no_sword else InkUI.DIM)


func _skill_row(list: Control, sid: String, slot: int, y: float) -> void:
	var sk: SkillData = martial.skills_by_id[sid]
	var b := InkUI.list_row(list, InkUI.rect(0, y, 450, 94), sid == skill_id, pick_skill.bind(sid))
	b.name = "Skill_" + sid
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	_glyph(b, sid, slot, true, InkUI.rect(8, 15, 64, 64))
	InkUI.label(b, move_name(sid), InkUI.rect(84, 8, 250, 46), 32, InkUI.CREAM)
	InkUI.label(b, move_grade(sid), InkUI.rect(84, 50, 260, 36), 23, Color("a9a496"))
	if martial.equipped_in_slot(slot) == sid:
		InkUI.seal(b, "缺剑" if martial.is_sword_missing(sid) else "已装", 366, 30, 23)


## 环上的一格：装着什么招，空着就只写格子名
func _slot_diamond(root: Control, slot: int, p: Vector2, on: bool) -> void:
	var sid := martial.equipped_in_slot(slot)
	var b := InkUI.hit_area(root, InkUI.rect(p.x - 80, p.y - 80, 160, 200), pick_slot.bind(slot))
	b.name = "Slot_%d" % slot
	var f := InkUI.diamond(b, InkUI.rect(0, 0, 160, 160))
	if on:
		f.modulate = InkUI.FRAME_ON
		InkUI.image(b, "ink/diamond_frame", InkUI.rect(-9, -9, 178, 178), Color(InkUI.FRAME_ON, 0.45))
	if sid != "":
		_glyph(b, sid, slot, true, InkUI.rect(36, 36, 88, 88))
	else:
		InkUI.label(b, "空", InkUI.rect(0, 50, 160, 56), 40, Color("77746a"), true, HORIZONTAL_ALIGNMENT_CENTER)
	var text := move_name(sid) if sid != "" else SLOT_NAMES[slot]
	InkUI.label(b, text, InkUI.rect(-20, 140, 200, 46), 31, Color("ffe08a") if on else (Color("f3ead2") if sid != "" else Color("b3aea0")), true, HORIZONTAL_ALIGNMENT_CENTER, 9)


func _glyph(parent: Control, sid: String, slot: int, lit: bool, r: Rect2) -> void:
	var g := InkUI.image(parent, "skills/" + sid, r, Color.WHITE if lit else Color(1, 1, 1, 0.6))
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/ui_skill_glyph.gdshader")
	m.set_shader_parameter("tint", BattleSkillSlot.color_of(slot) if lit else Color("7b7f7c"))
	m.set_shader_parameter("glow", 0.9 if lit else 0.0)
	g.material = m


## 谁教、要什么，直接从对话数据里找，免得两边写得不一样
func learn_hint(sid: String) -> String:
	if (martial.skills_by_id[sid] as SkillData).learn_hint != "":
		return (martial.skills_by_id[sid] as SkillData).learn_hint
	if NewbieVillage.TEACHERS.has(sid):
		var t: Dictionary = dq.npcs_by_id[NewbieVillage.TEACHERS[sid]]
		return "%s的%s会教。" % [_place_of(t), t["name"]]
	for did: String in dq.dialogues_by_id:
		var dlg: Dictionary = dq.dialogues_by_id[did]
		for nd: Dictionary in (dlg["nodes"] as Dictionary).values():
			for ch: Dictionary in nd.get("choices", []):
				var act: Variant = ch.get("action")
				if not (act is Dictionary) or str((act as Dictionary).get("learn", "")) != sid:
					continue
				var npc: Dictionary = dq.npcs_by_id.get(str(dlg.get("speaker_id", "")), {})
				var cost: Dictionary = (act as Dictionary).get("cost", {})
				var need := PackedStringArray()
				if cost.has("martial_points"):
					need.append("%d 武学点" % int(cost["martial_points"]))
				if cost.has("silver"):
					need.append("%d 两银子" % int(cost["silver"]))
				if (act as Dictionary).has("require_knowledge"):
					need.append("学识 %d" % int(act["require_knowledge"]))
				return "%s的%s肯教，要%s。" % [_place_of(npc), npc.get("name", ""), "、".join(need)]
	return "还不知道谁会教这一招。"


func _place_of(npc: Dictionary) -> String:
	return str(dq.world_router.get_region_data(str(npc.get("region_id", ""))).get("display_name", "")).replace(" ", "").replace("·", "")
