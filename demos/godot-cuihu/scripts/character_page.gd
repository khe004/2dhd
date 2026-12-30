class_name CharacterPage
extends InkPage

## 人物页（P）：左边属性，中间立绘，右边装备和背包。能改的只有处世立场，和刚开局时的出身。

const ITEM_PATH := "res://data/ui_items.json"
const ATTR_FIGURES := {"strength": "ren", "comprehension": "sit", "constitution": "chong", "agility": "dai"}
const SLOT_INFO := {
	"weapon": ["兵器", "sword"], "robe": ["衣袍", "robe"], "bracer": ["护腕", "bracer"],
	"boots": ["鞋履", "boots"], "jade_pendant": ["玉佩", "jade"],
}
## 立绘统一 3:4、768×1024 透明底，和 #46 共用一套
const PORTRAIT_DIR := "res://assets/textures/portraits/"
const BAG_COLUMNS := 5
const BAG_MIN_CELLS := 15

var game_state: GameStateStore
var martial: MartialMeridianSystem
var sects: SectManager
var dq: DialogueQuestManager
var debug_allow_origin_switch: bool = false

var bag_items: Array[String] = []
var selected: String = "" # 选中的物品名
var detail_name_lbl: Label
var detail_desc_lbl: Label
var gear_btn: Button # 佩戴 / 卸下选中的东西，不能装备的没有
var origin_btn: Button
var stance_btns: Dictionary = {} # stance_id -> Button
var _items: Dictionary = {}


func setup(gs: GameStateStore, ms: MartialMeridianSystem, sm: SectManager, p_dq: DialogueQuestManager) -> void:
	game_state = gs
	dq = p_dq
	martial = ms
	sects = sm
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(ITEM_PATH))
	if raw is Dictionary:
		_items = (raw as Dictionary).get("items", {})


func _page_title() -> String:
	return "人物"


func select(item_name: String) -> void:
	selected = item_name
	rebuild.call_deferred()


func toggle_gear() -> void:
	var slot := GameStateStore.gear_slot_of(selected)
	var worn := str(game_state.equipment_slots.get(slot, "")) == selected
	game_state.equip_item(slot, "" if worn else selected)


func item_icon(item_name: String) -> String:
	return str((_items.get(item_name, {}) as Dictionary).get("icon", "letter"))


## 出身只能在刚开局时换：没花过武学点、没得过酬谢、没推进过任务。战斗中页面本来就开不了
func can_switch_origin() -> bool:
	if debug_allow_origin_switch:
		return true
	return game_state.is_fresh_origin_state() and not dq.has_any_quest_progressed()


func next_origin() -> void:
	if not can_switch_origin():
		return
	var order := game_state.origin_order
	game_state.apply_origin(str(order[(order.find(game_state.origin_id) + 1) % order.size()]), game_state.character_name, game_state.gender)


func pick_stance(sid: String) -> void:
	game_state.set_stance(sid)


## 背包里不重复列已经穿戴在身上的东西
func _collect_bag() -> void:
	bag_items.clear()
	var worn: Array = game_state.equipment_slots.values()
	for it in game_state.inventory_items:
		if not worn.has(it):
			bag_items.append(it)
	if not bag_items.has(selected) and not (selected != "" and worn.has(selected)):
		selected = bag_items[0] if not bag_items.is_empty() else str(game_state.equipment_slots.get("weapon", ""))


func _fill(root: Control) -> void:
	_collect_bag()
	_fill_portrait(root)
	_fill_stats(root)
	_fill_gear(root)


func _fill_portrait(root: Control) -> void:
	InkUI.image(root, "ink/enso", InkUI.rect(545, 160, 860, 860), Color(1, 1, 1, 0.9))
	InkUI.image(root, "ink/wash", InkUI.rect(545, 160, 860, 860))
	var hero := InkUI.image(root, "", InkUI.rect(600, 122, 720, 960))
	hero.texture = load(PORTRAIT_DIR + "bust_hero_swordsman.png") as Texture2D
	InkUI.vertical_label(root, game_state.character_name, 528, 214, 66, Color("f3ead2"), true, 12)
	var sid := sects.home_sect_id() if sects != null else ""
	InkUI.seal(root, "散人" if sid == "" else sects.get_sect(sid).display_name, 618, 232, 29, true)


func _fill_stats(root: Control) -> void:
	InkUI.image(root, "ink/panel_left", InkUI.rect(16, 146, 520, 896))
	var x := 66.0
	InkUI.label(root, "属性", InkUI.rect(x, 194, 300, 56), 46, InkUI.CREAM, true)
	InkUI.label(root, "已服属性丹 %d 颗" % game_state.get_total_pills_consumed(), InkUI.rect(x + 160, 204, 260, 44), 24, InkUI.GOLD, false, HORIZONTAL_ALIGNMENT_RIGHT)
	var d := martial.compute_derived_stats(game_state)
	var rows := [["气血", "hp", int(d["max_hp"]), int(d["max_hp"])], ["真气", "qi", int(d["max_qi"]), int(d["max_qi"])],
		["精力", "stamina", game_state.stamina, game_state.max_stamina]]
	for i in range(rows.size()):
		var bar := InkStatBar.create(root, str(rows[i][0]), str(rows[i][1]), InkUI.rect(x, 272 + i * 52, 420, 44))
		bar.set_values(int(rows[i][2]), int(rows[i][3]))
	for i in range(GameStateStore.ATTR_KEYS.size()):
		var key := GameStateStore.ATTR_KEYS[i]
		var ax := x - 10 + i * 109.3
		InkUI.diamond(root, InkUI.rect(ax, 443, 112, 112))
		InkUI.image(root, "silhouettes/" + str(ATTR_FIGURES[key]), InkUI.rect(ax + 14, 446, 86, 86))
		InkUI.label(root, GameStateStore.ATTR_LABELS[key], InkUI.rect(ax, 520, 112, 38), 30, Color("f1dca0"), true, HORIZONTAL_ALIGNMENT_CENTER, 7)
		InkUI.label(root, str(game_state.get_attr(key)), InkUI.rect(ax, 556, 112, 46), 38, InkUI.PAPER, false, HORIZONTAL_ALIGNMENT_CENTER)
		var tip := InkUI.hit_area(root, InkUI.rect(ax, 443, 112, 160), func() -> void: pass, "%s：%s" % [GameStateStore.ATTR_LABELS[key], GameStateStore.ATTR_DESCS[key]])
		tip.tooltip_text += "\n" + _pill_text(key)
		tip.mouse_default_cursor_shape = Control.CURSOR_HELP
	InkUI.rule(root, x, 624, 420)
	var stats := [["sword", "攻击", str(int(d["atk"]))], ["shield", "防御", str(int(d["def_stat"]))],
		["wing", "身速", str(int(d["spd"]))], ["boot", "移动", "%d 格" % int(d["base_move"])],
		["burst", "暴击", _pct(float(d["crit_rate"]))], ["swirl", "闪避", _pct(float(d["dodge_rate"]))]]
	for i in range(stats.size()):
		var sx := x + (i % 2) * 210
		var sy := 646.0 + floorf(i / 2.0) * 57
		InkUI.image(root, "icons/stat_" + str(stats[i][0]), InkUI.rect(sx, sy + 8, 32, 32), Color("e9dcb6"))
		InkUI.label(root, str(stats[i][1]), InkUI.rect(sx + 44, sy, 60, 48), 25)
		InkUI.label(root, str(stats[i][2]), InkUI.rect(sx + 110, sy, 100, 48), 30)
	InkUI.rule(root, x, 831, 420)
	_fact(root, "出身", game_state.get_origin_data().display_name, x, 842, 300)
	var free := can_switch_origin()
	origin_btn = InkUI.text_button(root, "换出身" if free else "已定", InkUI.rect(x + 330, 842, 90, 38), 24, InkUI.GOLD, next_origin)
	origin_btn.disabled = not free
	origin_btn.tooltip_text = "刚开局可以换，做过事就定下来了" if free else "出身仅限开局选定"
	_fact(root, "门派", _sect_text(), x, 878, 344)
	_fact(root, "善恶", "%s %s" % [game_state.get_morality_tier()["title"], "0" if game_state.morality == 0 else "%+d" % game_state.morality], x, 914, 180)
	_fact(root, "学识", str(game_state.knowledge_level), x + 270, 914, 80)
	_fact(root, "处世", "", x, 956, 0)
	stance_btns.clear()
	for i in range(GameStateStore.STANCE_ORDER.size()):
		var sid := GameStateStore.STANCE_ORDER[i]
		var on := sid == game_state.stance_id
		var b := InkUI.hit_area(root, InkUI.rect(x + 66 + i * 72, 952, 68, 46), pick_stance.bind(sid),
			"%s：%s。会影响门派收不收你" % [game_state.get_stance_label(sid), GameStateStore.STANCES[sid]["desc"]])
		InkUI.image(b, "ink/button_red" if on else "ink/button_grey", InkUI.rect(0, 0, 68, 46))
		InkUI.label(b, game_state.get_stance_label(sid), InkUI.rect(0, 0, 68, 44), 26, Color("fff3dc") if on else InkUI.DIM, true, HORIZONTAL_ALIGNMENT_CENTER)
		stance_btns[sid] = b


## 属性丹吃得越多越不管用，这里说清楚吃到哪了
func _pill_text(attr: String) -> String:
	for pid: String in GameStateStore.ATTRIBUTE_PILLS:
		var def: Dictionary = GameStateStore.ATTRIBUTE_PILLS[pid]
		if str(def["attr"]) == attr:
			var st := game_state.get_pill_status(pid)
			return "%s 已服 %d / %d 颗，%s" % [def["name"], st["count"], st["cap"], "再吃没有用了" if st["locked"] else "下一颗有 %d%% 药效" % st["next_efficacy_pct"]]
	return ""


func _fact(root: Control, key: String, text: String, x: float, y: float, w: float) -> void:
	InkUI.label(root, key, InkUI.rect(x, y, 70, 38), 26, InkUI.GOLD)
	InkUI.label(root, text, InkUI.rect(x + 76, y, w, 38), 26)


func _sect_text() -> String:
	var sid := sects.home_sect_id() if sects != null else ""
	if sid == "":
		return "江湖散人"
	var s := sects.get_sect(sid)
	if not sects.is_member(sid):
		return s.display_name + " · 出师弟子"
	var idx := s.rank_index(sects.get_rank(sid))
	return s.display_name + ("" if idx < 0 else " · " + str(s.ranks[idx].get("label", "")))


static func _pct(v: float) -> String:
	return ("%.1f" % (v * 100.0)).trim_suffix(".0") + "%"


func _fill_gear(root: Control) -> void:
	InkUI.image(root, "ink/panel_right", InkUI.rect(1364, 146, 560, 896))
	var x := 1402.0
	InkUI.label(root, "装备", InkUI.rect(x, 194, 300, 56), 46, InkUI.CREAM, true)
	for i in range(GameStateStore.EQUIPMENT_SLOT_KEYS.size()):
		var key := GameStateStore.EQUIPMENT_SLOT_KEYS[i]
		var info: Array = SLOT_INFO[key]
		var worn := str(game_state.equipment_slots.get(key, ""))
		_slot(root, x + i * 97, 266, worn, item_icon(worn) if _items.has(worn) else str(info[1]))
		InkUI.label(root, str(info[0]), InkUI.rect(x + i * 97, 354, 88, 32), 21, InkUI.DIM, false, HORIZONTAL_ALIGNMENT_CENTER)
	InkUI.label(root, "背包", InkUI.rect(x, 410, 300, 56), 46, InkUI.CREAM, true)
	InkUI.label(root, "银两", InkUI.rect(x + 236, 422, 130, 44), 28, InkUI.GOLD, false, HORIZONTAL_ALIGNMENT_RIGHT)
	InkUI.label(root, str(game_state.silver), InkUI.rect(x + 376, 422, 100, 44), 28, InkUI.PAPER, false, HORIZONTAL_ALIGNMENT_RIGHT)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	InkUI.place(scroll, InkUI.rect(x, 480, 500, 288))
	var cells := maxi(BAG_MIN_CELLS, ceili(bag_items.size() / float(BAG_COLUMNS)) * BAG_COLUMNS)
	var grid := Control.new()
	grid.mouse_filter = Control.MOUSE_FILTER_PASS
	grid.custom_minimum_size = Vector2(476, floorf(cells / float(BAG_COLUMNS)) * 97 - 9) * InkUI.U
	scroll.add_child(grid)
	for i in range(cells):
		var it := bag_items[i] if i < bag_items.size() else ""
		_slot(grid, (i % BAG_COLUMNS) * 97, floorf(i / float(BAG_COLUMNS)) * 97, it, item_icon(it) if it != "" else "")

	InkUI.rule(root, x, 788, 476)
	detail_name_lbl = InkUI.label(root, selected, InkUI.rect(x, 806, 476, 46), 32, Color("f3dfa6"))
	var slot := GameStateStore.gear_slot_of(selected)
	gear_btn = null
	if slot != "":
		var worn := str(game_state.equipment_slots.get(slot, "")) == selected
		gear_btn = InkUI.text_button(root, "卸下" if worn else "佩戴", InkUI.rect(x + 366, 804, 110, 48), 28, InkUI.GOLD, toggle_gear)
	detail_desc_lbl = InkUI.wrapped_label(root, str((_items.get(selected, {}) as Dictionary).get("desc", "")), InkUI.rect(x, 852, 476, 70), 24, Color("d5cfbf"))
	detail_desc_lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP


func _slot(parent: Control, x: float, y: float, item_name: String, icon: String) -> void:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	var on := item_name != "" and item_name == selected
	sb.bg_color = Color("262b2c") if item_name != "" else Color("1d2122")
	sb.border_color = Color("ecd083") if on else Color("5a5b52")
	sb.set_border_width_all(2 if on else 1)
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	InkUI.place(p, InkUI.rect(x, y, 88, 88))
	if icon != "":
		InkUI.image(p, "items/" + icon, InkUI.rect(8, 8, 72, 72), Color.WHITE if item_name != "" else Color(1, 1, 1, 0.2))
	if item_name != "":
		InkUI.hit_area(parent, InkUI.rect(x, y, 88, 88), select.bind(item_name), item_name)
