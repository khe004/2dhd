class_name GameStateStore
extends Node

## 全局角色成长状态与存档底座（看板 #10，规格见 WORLDVIEW.md 3-4 节 & SYSTEMS_PLAN.md 2.1/2.7/3/5.1）
## 已在 project.godot [autoload] 注册为全局单例 GameState（节点路径 /root/GameState），跨场景切换持久保留；
## 同时保留 GameStateStore.instance / GameState.instance 供 #11 门派框架与后续系统安全访问。
##
## 工程外观边界（Phase 3A 严格遵守）：
## - 复用单一 60 帧主角像素精灵基线（性别仅作用于称谓、对话文本与门派分流，不切换精灵表）
## - 5 槽装备仅影响数值、词条与战斗状态，不改 2D 纸娃娃外观

signal state_changed()
signal origin_applied(origin_id: String)
signal morality_changed(new_value: int, tier_title: String)
signal stance_changed(new_stance_id: String, stance_label: String)
signal calendar_advanced(calendar: Dictionary)
signal flag_changed(flag_key: String, value: Variant)
signal pill_consumed(pill_id: String, result: Dictionary)
signal stamina_changed()
signal martial_points_changed(new_value: int, delta: int)
signal rewards_granted(result: Dictionary)

static var instance: GameStateStore = null

const SAVE_DIR_DEFAULT := "user://saves"
const SINGLE_SPRITE_BASELINE := true
const EQUIPMENT_CHANGES_SPRITE_APPEARANCE := false
const BASE_ATTR_VALUE := 10
const DEFAULT_FREE_ATTR_POINTS := 6
const MORALITY_MIN := -100
const MORALITY_MAX := 100

# 属性丹生涯耐受上限防线（SYSTEMS_PLAN.md 2.7 & 3a）
const BASE_PILL_CAREER_CAP := 10
const PILL_FULL_EFFICACY_COUNT := 5
const PILL_HALF_EFFICACY_MULT := 0.50

const ATTR_KEYS: Array[String] = ["strength", "comprehension", "constitution", "agility"]
const ATTR_LABELS := {
	"strength": "膂力",
	"comprehension": "悟性",
	"constitution": "根骨",
	"agility": "身法",
}
const ATTR_DESCS := {
	"strength": "影响外功攻击与兵器负重",
	"comprehension": "影响学识研读与武学点效率",
	"constitution": "影响气血上限、真气与经脉韧性",
	"agility": "影响集气速度、闪避与精力上限",
}

const GENDER_LABELS := {
	"male": "男侠",
	"female": "女侠",
}
const GENDER_HONORIFICS := {
	"male": "少侠",
	"female": "女侠",
}

const EQUIPMENT_SLOT_KEYS: Array[String] = ["weapon", "robe", "bracer", "boots", "jade_pendant"]
const EQUIPMENT_SLOT_LABELS := {
	"weapon": "主兵刃",
	"robe": "衣袍",
	"bracer": "护腕/饰品",
	"boots": "履",
	"jade_pendant": "内佩玉",
}

# 善恶五档称号（WORLDVIEW.md 4.2 严格区间）
const MORALITY_TIERS: Array[Dictionary] = [
	{
		"id": "renowned_hero",
		"title": "侠名远扬",
		"min": 60,
		"max": 100,
		"desc": "正派请教与交易享额外优待；邪派主动戒备或拒收",
		"color": Color(0.24, 0.56, 0.36),
	},
	{
		"id": "righteous",
		"title": "正气",
		"min": 20,
		"max": 59,
		"desc": "满足所有正派拜师门槛，官府六扇门默认友善",
		"color": Color(0.26, 0.50, 0.58),
	},
	{
		"id": "ordinary",
		"title": "常人",
		"min": -19,
		"max": 19,
		"desc": "可自由游览大多数山门，可拜入中立派及门槛为 0 的正派",
		"color": Color(0.46, 0.42, 0.34),
	},
	{
		"id": "notorious",
		"title": "恶名",
		"min": -59,
		"max": -20,
		"desc": "正派拒绝拜师（部分严律门派亦拒入山）；邪派可接纳",
		"color": Color(0.68, 0.38, 0.20),
	},
	{
		"id": "villain",
		"title": "凶徒",
		"min": -100,
		"max": -60,
		"desc": "六扇门与正派高阶巡察主动缉拿；易获邪派赏识",
		"color": Color(0.72, 0.20, 0.18),
	},
]

# 五大处世立场（WORLDVIEW.md 4.2）
const STANCE_ORDER: Array[String] = ["gangzheng", "renshan", "zhongyong", "panni", "weiwo"]
const STANCES := {
	"gangzheng": {"id": "gangzheng", "label": "刚正", "desc": "守诺重义、嫉恶如仇，受正派名门器重"},
	"renshan": {"id": "renshan", "label": "仁善", "desc": "慈悲济世、轻财重人，易得医道与侠义相助"},
	"zhongyong": {"id": "zhongyong", "label": "中庸", "desc": "审时度势、不偏不倚，正邪中立皆可周旋"},
	"panni": {"id": "panni", "label": "叛逆", "desc": "不拘礼法、率性而为，易与奇门异士相投"},
	"weiwo": {"id": "weiwo", "label": "唯我", "desc": "顺我者昌、只问本心，部分名门正派敬而远之"},
}

const SEASON_NAMES: Array[String] = ["春", "夏", "秋", "冬"]
const SHICHEN_NAMES: Array[String] = ["子时", "丑时", "寅时", "卯时", "辰时", "巳时", "午时", "未时", "申时", "酉时", "戌时", "亥时"]

# 永久属性丹定义（全部采用传统中医养生/公版丹药命名）
const ATTRIBUTE_PILLS := {
	"pill_strength": {"id": "pill_strength", "name": "虎骨壮力丸", "attr": "strength", "base_gain": 2},
	"pill_comprehension": {"id": "pill_comprehension", "name": "灵台清心丹", "attr": "comprehension", "base_gain": 2},
	"pill_constitution": {"id": "pill_constitution", "name": "固本培元丹", "attr": "constitution", "base_gain": 2},
	"pill_agility": {"id": "pill_agility", "name": "轻身追风散", "attr": "agility", "base_gain": 2},
}

# 5 种自由出身模板（WORLDVIEW.md 3.1，按顺序索引）
var origins_by_id: Dictionary = {} # origin_id -> CharacterOriginData
var origin_order: Array[String] = []

# 角色核心档案
const HERO_NAME := "石小满" # Kai 2026-12-24 定，五种出身都用
const OLD_HERO_NAMES: Array[String] = ["", "清风侠客"] # 定名之前的默认名，读旧存档时换掉
var character_name: String = HERO_NAME
var gender: String = "male" # "male" | "female"（仅影响称谓/对话/门派分流，不换精灵）
var origin_id: String = "wulin_heir"
var start_region_id: String = "suzhou"
var free_attr_points_unspent: int = 0
var free_attr_alloc: Dictionary = {"strength": 0, "comprehension": 0, "constitution": 0, "agility": 0}
var pill_attr_bonuses: Dictionary = {"strength": 0, "comprehension": 0, "constitution": 0, "agility": 0}

# 经济、武学点、精力与学识（全项目唯一真理源）
var martial_points: int = 30
var silver: int = 120
var max_stamina: int = 100
var stamina: int = 100
var knowledge_level: int = 1
var inventory_items: Array[String] = []

# 新档初始态追踪（供「切换出身」调试守卫校验）
var total_martial_points_spent: int = 0
var total_rewards_granted_count: int = 0
var has_progressed_quest: bool = false

const PRACTICE_SWORD := "练功木剑"
static var _item_table: Dictionary = {}

# 5 槽装备（占位：只有兵器格起作用，决定能不能用剑法；都不加数值，不改 2D 纸娃娃外观）
var equipment_slots: Dictionary = {
	"weapon": "良品长剑",
	"robe": "青衫布袍",
	"bracer": "",
	"boots": "粗布快靴",
	"jade_pendant": "",
}

# 善恶值与五大处世立场
var morality: int = 0
var stance_id: String = "zhongyong"
var stance_scores: Dictionary = {
	"gangzheng": 0,
	"renshan": 0,
	"zhongyong": 10,
	"panni": 0,
	"weiwo": 0,
}

# 江湖年历（WorldCalendar）
var world_calendar: Dictionary = {
	"year": 1,
	"season_index": 1, # 第几个季度，只管算月份：1 是四月到六月。眼前的季节看 season_of
	"day": 1,
	"shichen_index": 4, # 辰时
}

# 全局 Flag（任务、奇遇、门派前置与剧情分支）
var global_flags: Dictionary = {}

# 属性丹生涯耐受状态（pill_id -> 已服颗数）
var pill_eaten_counts: Dictionary = {}
var pill_cap_bonus: int = 0 # 门派特权扩展（如药王谷 +2）

# 其他系统（门派、门派剧情等）挂进存档槽的导出 / 导入回调：key -> {"export": Callable, "import": Callable}
var _save_providers: Dictionary = {}


func _enter_tree() -> void:
	# 优先以注册在 /root/GameState 的真正 Autoload 作为全局权威实例
	if instance == null or get_parent() == get_tree().root:
		instance = self


func _exit_tree() -> void:
	if instance == self:
		instance = null


static func get_singleton(node_in_tree: Node = null) -> GameStateStore:
	if node_in_tree != null and node_in_tree.is_inside_tree():
		var root_gs := node_in_tree.get_tree().root.get_node_or_null("GameState")
		if root_gs is GameStateStore:
			return root_gs as GameStateStore
	return instance


func _init() -> void:
	_build_origin_catalog()
	reset_to_new_game(false)


## 重置为洁净新档初始态（供新开存档与无头门禁隔离测试调用，普通场景切换不会调用）
func reset_to_new_game(emit_signals: bool = true) -> void:
	character_name = HERO_NAME
	gender = "male"
	pill_attr_bonuses = {"strength": 0, "comprehension": 0, "constitution": 0, "agility": 0}
	pill_eaten_counts.clear()
	pill_cap_bonus = 0
	morality = 0
	stance_id = "zhongyong"
	stance_scores = {
		"gangzheng": 0,
		"renshan": 0,
		"zhongyong": 10,
		"panni": 0,
		"weiwo": 0,
	}
	world_calendar = {
		"year": 1,
		"season_index": 1,
		"day": 1,
		"shichen_index": 4,
	}
	global_flags.clear()
	inventory_items.clear()
	equipment_slots = {
		"weapon": "良品长剑",
		"robe": "青衫布袍",
		"bracer": "",
		"boots": "粗布快靴",
		"jade_pendant": "",
	}
	total_martial_points_spent = 0
	total_rewards_granted_count = 0
	has_progressed_quest = false
	apply_origin("wulin_heir", HERO_NAME, "male", {}, emit_signals)


func _build_origin_catalog() -> void:
	origins_by_id.clear()
	origin_order.clear()
	var defs: Array[Dictionary] = [
		{
			"origin_id": "wulin_heir",
			"display_name": "武林世家遗子",
			"start_region_id": "suzhou",
			"start_town_label": "江南·姑苏城",
			"bonus_strength": 0,
			"bonus_comprehension": 2,
			"bonus_constitution": 1,
			"bonus_agility": 0,
			"starting_silver": 120,
			"starting_knowledge": 1,
			"starting_martial_points": 27,
			"starting_internal_art_id": "art_tuna_basic",
			"starting_items": ["良品长剑"],
			"perk_tag": "名门之后 · 悟性出众",
			"description": "曾出身江南名门，家道中落，只带一柄良品长剑入江湖。",
		},
		{
			"origin_id": "border_orphan",
			"display_name": "边关游侠孤儿",
			"start_region_id": "changan",
			"start_town_label": "关中·长安坊",
			"bonus_strength": 2,
			"bonus_comprehension": 0,
			"bonus_constitution": 0,
			"bonus_agility": 1,
			"starting_silver": 80,
			"starting_knowledge": 1,
			"starting_martial_points": 25,
			"starting_internal_art_id": "art_luohan_jingang",
			"starting_items": ["粗铁朴刀", "行军干粮"],
			"perk_tag": "边塞筋骨 · 官府拘束低",
			"description": "自幼长于关中边镇，体魄雄健，不拘清规，官府盘查拘束较低。",
		},
		{
			"origin_id": "poor_scholar",
			"display_name": "落魄书香寒士",
			"start_region_id": "luoyang",
			"start_town_label": "中原·洛阳城",
			"bonus_strength": 0,
			"bonus_comprehension": 3,
			"bonus_constitution": 0,
			"bonus_agility": 0,
			"starting_silver": 60,
			"starting_knowledge": 2,
			"starting_martial_points": 30,
			"starting_internal_art_id": "art_tuna_basic",
			"starting_items": ["经史札记", "青衫布袍"],
			"perk_tag": "饱读诗书 · 学识 Lv.2",
			"description": "落第游历中原，自幼熟读经史典籍，研读高阶秘籍事半功倍。",
		},
		{
			"origin_id": "market_peddler",
			"display_name": "市井货郎",
			"start_region_id": "luoyang_south",
			"start_town_label": "中原·洛阳南市",
			"bonus_strength": 0,
			"bonus_comprehension": 0,
			"bonus_constitution": 1,
			"bonus_agility": 2,
			"starting_silver": 150,
			"starting_knowledge": 1,
			"starting_martial_points": 20,
			"starting_internal_art_id": "art_taihua_yangqi",
			"starting_items": ["轻便布履", "江湖货单"],
			"perk_tag": "市井通达 · 传闻费用折扣",
			"description": "走街串巷熟稔茶肆消息，脚程轻快，打听江湖传闻享费用折扣。",
		},
		{
			"origin_id": "mountain_herbalist",
			"display_name": "山野采药猎户",
			"start_region_id": "chengdu_west",
			"start_town_label": "巴蜀·成都西郊",
			"bonus_strength": 1,
			"bonus_comprehension": 0,
			"bonus_constitution": 2,
			"bonus_agility": 0,
			"starting_silver": 70,
			"starting_knowledge": 1,
			"starting_martial_points": 22,
			"starting_internal_art_id": "art_emei_shierzhuang",
			"starting_items": ["采药镰", "猎弓"],
			"perk_tag": "山林百草 · 采集辨药 Lv.2",
			"description": "常年攀行川蜀深山，气血根骨扎实，通晓草木药性与野外追踪。",
		},
	]
	for d in defs:
		var od := CharacterOriginData.new()
		od.origin_id = str(d["origin_id"])
		od.display_name = str(d["display_name"])
		od.start_region_id = str(d["start_region_id"])
		od.start_town_label = str(d["start_town_label"])
		od.bonus_strength = int(d["bonus_strength"])
		od.bonus_comprehension = int(d["bonus_comprehension"])
		od.bonus_constitution = int(d["bonus_constitution"])
		od.bonus_agility = int(d["bonus_agility"])
		od.starting_silver = int(d["starting_silver"])
		od.starting_knowledge = int(d["starting_knowledge"])
		od.starting_martial_points = int(d["starting_martial_points"])
		od.starting_internal_art_id = str(d["starting_internal_art_id"])
		var items := PackedStringArray()
		for it in d["starting_items"]:
			items.append(str(it))
		od.starting_items = items
		od.perk_tag = str(d["perk_tag"])
		od.description = str(d["description"])
		origins_by_id[od.origin_id] = od
		origin_order.append(od.origin_id)


func get_origin_data(p_origin_id: String = "") -> CharacterOriginData:
	var oid := origin_id if p_origin_id == "" else p_origin_id
	return origins_by_id.get(oid, null) as CharacterOriginData


func get_all_origins() -> Array[CharacterOriginData]:
	var out: Array[CharacterOriginData] = []
	for oid in origin_order:
		var od := origins_by_id.get(oid) as CharacterOriginData
		if od != null:
			out.append(od)
	return out


## 出身仅影响前期落脚点与起步资源，永不限制后续入派（WORLDVIEW.md 3.1）
func origin_restricts_sect_join(_sect_id: String = "") -> bool:
	return false


func apply_origin(
	p_origin_id: String,
	custom_name: String = "",
	p_gender: String = "",
	p_free_alloc: Dictionary = {},
	emit_signals: bool = true
) -> bool:
	if not origins_by_id.has(p_origin_id):
		return false
	var od: CharacterOriginData = origins_by_id[p_origin_id]
	origin_id = od.origin_id
	start_region_id = od.start_region_id
	if custom_name.strip_edges() != "":
		character_name = custom_name.strip_edges()
	if p_gender in ["male", "female"]:
		gender = p_gender

	# 校验先天自由加点
	var alloc := {"strength": 0, "comprehension": 0, "constitution": 0, "agility": 0}
	var used_free := 0
	for k in ATTR_KEYS:
		var v := maxi(0, int(p_free_alloc.get(k, 0)))
		alloc[k] = v
		used_free += v
	free_attr_alloc = alloc
	free_attr_points_unspent = maxi(0, DEFAULT_FREE_ATTR_POINTS - used_free)

	martial_points = od.starting_martial_points
	silver = od.starting_silver
	knowledge_level = od.starting_knowledge
	max_stamina = 100
	stamina = max_stamina

	var keep_practice_sword := inventory_items.has(PRACTICE_SWORD) # 学完剑再改出身，剑不能没了
	inventory_items.clear()
	for it in od.starting_items:
		inventory_items.append(str(it))

	# 按出身更新基础装备槽标签（不改变 2D 角色精灵外观）
	if keep_practice_sword:
		inventory_items.append(PRACTICE_SWORD)
	equipment_slots["weapon"] = ""
	for it in inventory_items:
		if gear_slot_of(it) == "weapon" and (equipment_slots["weapon"] == "" or (gear_kind_of(it) == "sword" and not has_sword_equipped())):
			equipment_slots["weapon"] = it
	equipment_slots["robe"] = "青衫布袍"
	equipment_slots["boots"] = "轻便布履" if od.origin_id == "market_peddler" else "粗布快靴"

	# 出身特性标记（供公共江湖与后续门派系统查询）
	set_flag("origin_" + od.origin_id, true, false)
	if od.origin_id == "market_peddler":
		set_flag("rumor_discount_pct", 20, false)
	elif od.origin_id == "mountain_herbalist":
		set_flag("herbalism_level", 2, false)
	elif od.origin_id == "border_orphan":
		set_flag("guard_scrutiny_reduced", true, false)

	if emit_signals:
		origin_applied.emit(origin_id)
		state_changed.emit()
	return true


func set_character_identity(p_name: String, p_gender: String) -> void:
	if p_name.strip_edges() != "":
		character_name = p_name.strip_edges()
	if p_gender in ["male", "female"]:
		gender = p_gender
	state_changed.emit()


func get_gender_label() -> String:
	return str(GENDER_LABELS.get(gender, "男侠"))


func get_honorific() -> String:
	return str(GENDER_HONORIFICS.get(gender, "少侠"))


# ------------------------------------------------------------------ 先天四维与装备（不改纸娃娃）
func get_attr(attr_key: String) -> int:
	if not ATTR_KEYS.has(attr_key):
		return 0
	var od := get_origin_data()
	var origin_b := int(od.get_bonus_dict().get(attr_key, 0)) if od != null else 0
	var free_b := int(free_attr_alloc.get(attr_key, 0))
	var pill_b := int(pill_attr_bonuses.get(attr_key, 0))
	return BASE_ATTR_VALUE + origin_b + free_b + pill_b


func get_all_attrs() -> Dictionary:
	return {
		"strength": get_attr("strength"),
		"comprehension": get_attr("comprehension"),
		"constitution": get_attr("constitution"),
		"agility": get_attr("agility"),
	}


func get_attr_growth_above_base(attr_key: String) -> int:
	return maxi(0, get_attr(attr_key) - BASE_ATTR_VALUE)


func allocate_free_attr(attr_key: String, amount: int = 1) -> bool:
	if not ATTR_KEYS.has(attr_key) or amount <= 0 or free_attr_points_unspent < amount:
		return false
	free_attr_alloc[attr_key] = int(free_attr_alloc.get(attr_key, 0)) + amount
	free_attr_points_unspent -= amount
	state_changed.emit()
	return true


## 装备 5 槽接口：严格不改变 2D 纸娃娃外观（WORLDVIEW.md 3.2）。换下来的回背包；传空名字就是卸下
func equip_item(slot_key: String, item_name: String) -> bool:
	if not EQUIPMENT_SLOT_KEYS.has(slot_key):
		return false
	var old := str(equipment_slots[slot_key])
	if item_name != "" and (gear_slot_of(item_name) != slot_key or (old != item_name and not inventory_items.has(item_name))):
		return false
	if old != "" and not inventory_items.has(old):
		inventory_items.append(old)
	equipment_slots[slot_key] = item_name
	state_changed.emit()
	return true


## 这件东西穿戴在哪一格，不能装备就是空（data/ui_items.json 的 slot）
static func gear_slot_of(item_name: String) -> String:
	return str(_item_info(item_name).get("slot", ""))


static func gear_kind_of(item_name: String) -> String:
	return str(_item_info(item_name).get("kind", ""))


static func _item_info(item_name: String) -> Dictionary:
	if _item_table.is_empty():
		_item_table = (JSON.parse_string(FileAccess.get_file_as_string("res://data/ui_items.json")) as Dictionary)["items"]
	return _item_table.get(item_name, {})


## 剑法要佩着剑才能用
func has_sword_equipped() -> bool:
	return gear_kind_of(str(equipment_slots["weapon"])) == "sword"


func _owns_sword() -> bool:
	return has_sword_equipped() or inventory_items.any(func(it: String) -> bool: return gear_kind_of(it) == "sword")


## 拿到练功木剑；身上没有别的剑就直接佩上
func receive_practice_sword() -> void:
	_add_practice_sword()
	state_changed.emit()


func _add_practice_sword() -> void:
	var first := not _owns_sword()
	if not inventory_items.has(PRACTICE_SWORD):
		inventory_items.append(PRACTICE_SWORD)
	if first:
		var old := str(equipment_slots["weapon"])
		if old != "" and not inventory_items.has(old):
			inventory_items.append(old)
		equipment_slots["weapon"] = PRACTICE_SWORD


## 装备还只是名字的旧存档：兵器格里的书、布鞋、药镰挪回背包；会剑法却没有剑的，补一把木剑
func _tidy_old_gear(martial_system: Node) -> void:
	for sk in EQUIPMENT_SLOT_KEYS:
		var it := str(equipment_slots[sk])
		if it != "" and gear_slot_of(it) != sk:
			equipment_slots[sk] = ""
			if not inventory_items.has(it):
				inventory_items.append(it)
	if martial_system is MartialMeridianSystem and (martial_system as MartialMeridianSystem).knows_sword_art() and not _owns_sword():
		_add_practice_sword() # 读档读完会统一发一次变化信号


# ------------------------------------------------------------------ 权威奖励分发 / 武学点 / 银两 / 精力 / 学识
func set_martial_points(value: int) -> int:
	var old_val := martial_points
	martial_points = maxi(0, value)
	if martial_points != old_val:
		martial_points_changed.emit(martial_points, martial_points - old_val)
		state_changed.emit()
	return martial_points


func add_martial_points(delta: int) -> int:
	var old_val := martial_points
	martial_points = maxi(0, martial_points + delta)
	var actual := martial_points - old_val
	if actual != 0:
		martial_points_changed.emit(martial_points, actual)
		state_changed.emit()
	return martial_points


func spend_martial_points(cost: int) -> bool:
	if cost < 0 or martial_points < cost:
		return false
	if cost == 0:
		return true
	martial_points -= cost
	total_martial_points_spent += cost
	martial_points_changed.emit(martial_points, -cost)
	state_changed.emit()
	return true


## 权威奖励发放唯一入口：悬赏/任务/奇遇/切磋统一写入 GameState，杜绝多处副本不同步
func grant_rewards(
	martial_pts: int,
	silver_delta: int,
	morality_delta: int,
	source: String = "",
	item_name: String = ""
) -> Dictionary:
	var mp_before := martial_points
	var ag_before := silver
	var mor_before := morality
	var item_added := ""

	if martial_pts != 0:
		martial_points = maxi(0, martial_points + martial_pts)
	if silver_delta != 0:
		silver = maxi(0, silver + silver_delta)
	if morality_delta != 0:
		morality = clampi(morality + morality_delta, MORALITY_MIN, MORALITY_MAX)
	if item_name != "" and not inventory_items.has(item_name):
		inventory_items.append(item_name)
		item_added = item_name

	if martial_pts != 0 or silver_delta != 0 or morality_delta != 0 or item_added != "":
		total_rewards_granted_count += 1

	var res := {
		"source": source,
		"martial_points_delta": martial_points - mp_before,
		"silver_delta": silver - ag_before,
		"morality_delta": morality - mor_before,
		"item": item_added,
		"martial_points": martial_points,
		"silver": silver,
		"morality": morality,
	}
	if martial_points != mp_before:
		martial_points_changed.emit(martial_points, martial_points - mp_before)
	if morality != mor_before:
		var tier := get_morality_tier(morality)
		morality_changed.emit(morality, str(tier["title"]))
	rewards_granted.emit(res)
	state_changed.emit()
	return res


func mark_quest_progressed(quest_id: String = "") -> void:
	has_progressed_quest = true
	if quest_id != "":
		global_flags["quest_progressed_" + quest_id] = true
	state_changed.emit()


## 是否仍处于允许自由切换出身的新档初始态（未花费武学点、未推进悬赏任务、未获得奖励）
func is_fresh_origin_state() -> bool:
	return total_martial_points_spent <= 0 and total_rewards_granted_count <= 0 and not has_progressed_quest


func add_silver(delta: int) -> int:
	silver = maxi(0, silver + delta)
	state_changed.emit()
	return silver


func spend_silver(cost: int) -> bool:
	if cost < 0 or silver < cost:
		return false
	silver -= cost
	state_changed.emit()
	return true


func modify_stamina(delta: int) -> int:
	stamina = clampi(stamina + delta, 0, max_stamina)
	state_changed.emit()
	return stamina


## 疾行时一点点耗、一点点回：只通知精力条，不惊动别的系统
func drift_stamina(delta: int) -> void:
	stamina = clampi(stamina + delta, 0, max_stamina)
	stamina_changed.emit()


## 上限变了：满着的还是满的，没满的不白送
func set_max_stamina(value: int) -> void:
	if value == max_stamina:
		return
	stamina = value if stamina >= max_stamina else mini(stamina, value)
	max_stamina = value
	stamina_changed.emit()


func add_knowledge_level(delta: int) -> int:
	knowledge_level = clampi(knowledge_level + delta, 1, 10)
	state_changed.emit()
	return knowledge_level


func add_item(item_name: String) -> void:
	if item_name != "" and not inventory_items.has(item_name):
		inventory_items.append(item_name)
		state_changed.emit()


# ------------------------------------------------------------------ 善恶值（5 档称号 + 双门槛辅助）
func set_morality(value: int) -> int:
	morality = clampi(value, MORALITY_MIN, MORALITY_MAX)
	var tier := get_morality_tier(morality)
	morality_changed.emit(morality, str(tier["title"]))
	state_changed.emit()
	return morality


func add_morality(delta: int) -> int:
	return set_morality(morality + delta)


static func get_morality_tier_for(val: int) -> Dictionary:
	var clamped := clampi(val, MORALITY_MIN, MORALITY_MAX)
	for t in MORALITY_TIERS:
		if clamped >= int(t["min"]) and clamped <= int(t["max"]):
			return t
	return MORALITY_TIERS[2]


func get_morality_tier(val: int = 9999) -> Dictionary:
	var use_val := morality if val == 9999 else val
	return get_morality_tier_for(use_val)


func get_morality_title() -> String:
	return str(get_morality_tier()["title"])


## 双门槛校验辅助（对齐 WORLDVIEW.md 4.2 & WORLD_MAP.md Schema，供 #11 SectManager 调用）
func can_enter_sect(entry_min_morality: int, entry_max_morality: int = MORALITY_MAX) -> bool:
	return morality >= entry_min_morality and morality <= entry_max_morality


func can_join_sect(
	join_min_morality: int,
	join_max_morality: int = MORALITY_MAX,
	forbidden_stances: Array = [],
	required_gender: String = ""
) -> Dictionary:
	if morality < join_min_morality:
		return {
			"allowed": false,
			"reason": "morality_too_low",
			"detail": "善恶值不足（当前 %+d，需 ≥ %+d）" % [morality, join_min_morality],
		}
	if morality > join_max_morality:
		return {
			"allowed": false,
			"reason": "morality_too_high",
			"detail": "善恶值过高（当前 %+d，需 ≤ %+d）" % [morality, join_max_morality],
		}
	for fs in forbidden_stances:
		if str(fs) == stance_id:
			return {
				"allowed": false,
				"reason": "stance_forbidden",
				"detail": "处世立场「%s」与该派门规相悖" % get_stance_label(),
			}
	if required_gender != "" and required_gender != gender:
		return {
			"allowed": false,
			"reason": "gender_restricted",
			"detail": "该分流仅限%s弟子" % str(GENDER_LABELS.get(required_gender, required_gender)),
		}
	return {
		"allowed": true,
		"reason": "ok",
		"detail": "满足拜师入门门槛",
	}


func check_sect_morality_gates(entry_min_morality: int, join_min_morality: int, entry_max_morality: int = MORALITY_MAX, join_max_morality: int = MORALITY_MAX) -> Dictionary:
	return {
		"morality": morality,
		"title": get_morality_title(),
		"can_enter": can_enter_sect(entry_min_morality, entry_max_morality),
		"can_join": morality >= join_min_morality and morality <= join_max_morality,
		"entry_min_morality": entry_min_morality,
		"join_min_morality": join_min_morality,
	}


# ------------------------------------------------------------------ 五大处世立场
func set_stance(p_stance_id: String) -> bool:
	if not STANCES.has(p_stance_id):
		return false
	stance_id = p_stance_id
	stance_scores[p_stance_id] = maxi(int(stance_scores.get(p_stance_id, 0)), 10)
	stance_changed.emit(stance_id, get_stance_label())
	state_changed.emit()
	return true


func shift_stance_affinity(p_stance_id: String, delta: int) -> String:
	if not STANCES.has(p_stance_id):
		return stance_id
	stance_scores[p_stance_id] = int(stance_scores.get(p_stance_id, 0)) + delta
	# 若某一立场倾向严格高于当前立场，则自然漂移
	var best_id := stance_id
	var best_score := int(stance_scores.get(stance_id, 0))
	for sid in STANCE_ORDER:
		var sc := int(stance_scores.get(sid, 0))
		if sc > best_score:
			best_score = sc
			best_id = sid
	if best_id != stance_id:
		stance_id = best_id
		stance_changed.emit(stance_id, get_stance_label())
	state_changed.emit()
	return stance_id


func get_stance_label(p_stance_id: String = "") -> String:
	var sid := stance_id if p_stance_id == "" else p_stance_id
	var info: Dictionary = STANCES.get(sid, STANCES["zhongyong"])
	return str(info["label"])


# ------------------------------------------------------------------ 江湖年历（WorldCalendar）
## 一年四季，一季三个月，一个月三十天（任务 #101；以前一季只有三十天，旧存档的日子落在当季头一个月）
const DAYS_PER_SEASON := 90
const DAYS_PER_MONTH := 30
const MONTH_NAMES: Array[String] = ["正月", "二月", "三月", "四月", "五月", "六月", "七月", "八月", "九月", "十月", "冬月", "腊月"]


## 第几个月（1 到 12，正月是春天头一个月）
static func month_of(cal: Dictionary) -> int:
	return clampi(int(cal.get("season_index", 0)), 0, 3) * 3 + floori((clampi(int(cal.get("day", 1)), 1, DAYS_PER_SEASON) - 1) / float(DAYS_PER_MONTH)) + 1


## 眼前是什么季节（0春 1夏 2秋 3冬）：比年历的季度晚一个月，二月才开春，八月才落叶，冬月才下雪。
## season_index 只管算月份，画面、人物说的话、日期前面那个字都看这里（看板 #117）
static func season_of(cal: Dictionary) -> int:
	return posmod(month_of(cal) - 2, 12) / 3


static func day_of_month(cal: Dictionary) -> int:
	return (clampi(int(cal.get("day", 1)), 1, DAYS_PER_SEASON) - 1) % DAYS_PER_MONTH + 1


## 「四月初一」「六月廿一」
static func date_text(cal: Dictionary) -> String:
	const D := ["十", "一", "二", "三", "四", "五", "六", "七", "八", "九"]
	var d := day_of_month(cal)
	var name: String = "二十" if d == 20 else ("三十" if d == 30 else ["初", "十", "廿"][floori((d - 1) / 10.0) if d % 10 == 0 else floori(d / 10.0)] + D[d % 10])
	return MONTH_NAMES[month_of(cal) - 1] + name


func advance_shichen(steps: int = 1) -> Dictionary:
	if steps <= 0:
		return world_calendar
	var sh := int(world_calendar["shichen_index"]) + steps
	var extra_days := int(floor(float(sh) / 12.0))
	world_calendar["shichen_index"] = posmod(sh, 12)
	if extra_days > 0:
		advance_day(extra_days, false)
	calendar_advanced.emit(world_calendar)
	state_changed.emit()
	return world_calendar


func advance_day(days: int = 1, emit_sig: bool = true) -> Dictionary:
	if days <= 0:
		return world_calendar
	var d := int(world_calendar["day"]) - 1 + days
	var extra_seasons := int(floor(float(d) / float(DAYS_PER_SEASON)))
	world_calendar["day"] = posmod(d, DAYS_PER_SEASON) + 1
	if extra_seasons > 0:
		var s := int(world_calendar["season_index"]) + extra_seasons
		var extra_years := int(floor(float(s) / 4.0))
		world_calendar["season_index"] = posmod(s, 4)
		world_calendar["year"] = int(world_calendar["year"]) + extra_years
	if emit_sig:
		calendar_advanced.emit(world_calendar)
		state_changed.emit()
	return world_calendar


func get_calendar_text() -> String:
	var yr := int(world_calendar["year"])
	var sh_idx := clampi(int(world_calendar["shichen_index"]), 0, 11)
	var yr_str := "元年" if yr == 1 else "第%d年" % yr
	return "江湖%s · %s · %s · %s" % [yr_str, SEASON_NAMES[season_of(world_calendar)], date_text(world_calendar), SHICHEN_NAMES[sh_idx]]


func get_calendar_day_stamp() -> String:
	return "%d-%d-%d" % [
		int(world_calendar.get("year", 1)),
		int(world_calendar.get("season_index", 1)),
		int(world_calendar.get("day", 1)),
	]


func get_daily_usage_count(daily_key: String) -> int:
	if daily_key == "":
		return 0
	var rec: Variant = global_flags.get("daily_" + daily_key, null)
	if rec is Dictionary:
		var rd: Dictionary = rec
		if str(rd.get("day", "")) == get_calendar_day_stamp():
			return int(rd.get("count", 0))
	return 0


func record_daily_usage(daily_key: String, delta: int = 1) -> int:
	if daily_key == "" or delta <= 0:
		return 0
	var stamp := get_calendar_day_stamp()
	var next_count := get_daily_usage_count(daily_key) + delta
	set_flag("daily_" + daily_key, {"day": stamp, "count": next_count})
	return next_count


## 读书的进度，书院诵读、门派抄经和静室读经记在同一处，在哪读都接得上
const STUDY_KEY := "ly_shuyuan_study_progress"

## 通用逐级递增修习进度（复用 global_flags 保持存档兼容）
## 升到 lv+1 级需累计 lv+1 次（0->1 需 1 次、1->2 需 2 次……满 10 级共需 55 次）
func get_progressive_count(progress_key: String) -> int:
	if progress_key == "":
		return 0
	return maxi(0, int(global_flags.get("prog_" + progress_key, 0)))


func advance_knowledge_progressive(progress_key: String, delta_steps: int = 1, max_level: int = 10) -> Dictionary:
	if knowledge_level >= max_level:
		return {
			"leveled_up": false,
			"at_max": true,
			"level": knowledge_level,
			"prev_level": knowledge_level,
			"progress": 0,
			"required": 0,
		}
	var prev_lv := knowledge_level
	var cur_prog := get_progressive_count(progress_key) + maxi(1, delta_steps)
	var leveled_up := false
	while knowledge_level < max_level:
		var req := maxi(1, knowledge_level + 1)
		if cur_prog >= req:
			cur_prog -= req
			knowledge_level = clampi(knowledge_level + 1, 1, max_level)
			leveled_up = true
		else:
			break
	if knowledge_level >= max_level:
		cur_prog = 0
	set_flag("prog_" + progress_key, cur_prog)
	var next_req := 0 if knowledge_level >= max_level else maxi(1, knowledge_level + 1)
	return {
		"leveled_up": leveled_up,
		"at_max": false,
		"level": knowledge_level,
		"prev_level": prev_lv,
		"progress": cur_prog,
		"required": next_req,
	}


# ------------------------------------------------------------------ 全局 Flag
func set_flag(key: String, value: Variant = true, emit_sig: bool = true) -> void:
	global_flags[key] = value
	if emit_sig:
		flag_changed.emit(key, value)
		state_changed.emit()


func get_flag(key: String, default_val: Variant = false) -> Variant:
	return global_flags.get(key, default_val)


func has_flag(key: String) -> bool:
	return global_flags.has(key)


func clear_flag(key: String) -> void:
	if global_flags.has(key):
		global_flags.erase(key)
		flag_changed.emit(key, null)
		state_changed.emit()


# ------------------------------------------------------------------ 属性丹生涯耐受上限防线（痛点 a）
func get_pill_career_cap() -> int:
	return BASE_PILL_CAREER_CAP + maxi(0, pill_cap_bonus)


func set_pill_cap_bonus(bonus: int) -> void:
	pill_cap_bonus = maxi(0, bonus)
	state_changed.emit()


func get_pill_status(pill_id: String) -> Dictionary:
	var count := int(pill_eaten_counts.get(pill_id, 0))
	var cap := get_pill_career_cap()
	var next_eff := 0.0
	if count < PILL_FULL_EFFICACY_COUNT:
		next_eff = 1.0
	elif count < cap:
		next_eff = PILL_HALF_EFFICACY_MULT
	return {
		"pill_id": pill_id,
		"count": count,
		"cap": cap,
		"locked": count >= cap,
		"next_efficacy_pct": int(round(next_eff * 100.0)),
	}


## 服用永久属性丹：前 5 颗 100% 药效，第 6-10 颗（含特权扩容上限内）50% 药效，满上限后锁定拦截！
func consume_attribute_pill(pill_id: String, attr_key_override: String = "", base_gain_override: int = -1) -> Dictionary:
	var def: Dictionary = ATTRIBUTE_PILLS.get(pill_id, {})
	var attr_key := attr_key_override if attr_key_override != "" else str(def.get("attr", ""))
	var base_gain := base_gain_override if base_gain_override > 0 else int(def.get("base_gain", 2))
	if not ATTR_KEYS.has(attr_key):
		return {
			"consumed": false,
			"reason": "invalid_attr",
			"efficacy_pct": 0,
			"actual_gain": 0,
			"count_after": int(pill_eaten_counts.get(pill_id, 0)),
			"cap": get_pill_career_cap(),
			"locked": false,
		}

	var cur_count := int(pill_eaten_counts.get(pill_id, 0))
	var cap := get_pill_career_cap()
	if cur_count >= cap:
		var blocked := {
			"consumed": false,
			"reason": "career_cap_reached",
			"efficacy_pct": 0,
			"actual_gain": 0,
			"count_after": cur_count,
			"cap": cap,
			"locked": true,
		}
		pill_consumed.emit(pill_id, blocked)
		return blocked

	var eff_mult := 1.0 if cur_count < PILL_FULL_EFFICACY_COUNT else PILL_HALF_EFFICACY_MULT
	var actual_gain := maxi(1, int(round(float(base_gain) * eff_mult)))
	pill_eaten_counts[pill_id] = cur_count + 1
	pill_attr_bonuses[attr_key] = int(pill_attr_bonuses.get(attr_key, 0)) + actual_gain

	var res := {
		"consumed": true,
		"reason": "ok",
		"attr": attr_key,
		"efficacy_pct": int(round(eff_mult * 100.0)),
		"actual_gain": actual_gain,
		"count_after": cur_count + 1,
		"cap": cap,
		"locked": (cur_count + 1) >= cap,
	}
	pill_consumed.emit(pill_id, res)
	state_changed.emit()
	return res


func get_total_pills_consumed() -> int:
	var total := 0
	for k in pill_eaten_counts.keys():
		total += int(pill_eaten_counts[k])
	return total


# ------------------------------------------------------------------ 存档序列化（JSON + Resource SaveSlotData）
func export_save_slot(slot_id: String = "slot_1", martial_system: Node = null) -> SaveSlotData:
	var slot := SaveSlotData.new()
	slot.schema_version = SaveSlotData.CURRENT_SCHEMA_VERSION
	slot.slot_id = slot_id
	slot.saved_at_iso = Time.get_datetime_string_from_system(true)
	slot.character_data = {
		"character_name": character_name,
		"gender": gender,
		"origin_id": origin_id,
		"start_region_id": start_region_id,
		"free_attr_points_unspent": free_attr_points_unspent,
		"free_attr_alloc": free_attr_alloc.duplicate(true),
		"pill_attr_bonuses": pill_attr_bonuses.duplicate(true),
		"martial_points": martial_points,
		"silver": silver,
		"max_stamina": max_stamina,
		"stamina": stamina,
		"knowledge_level": knowledge_level,
		"inventory_items": inventory_items.duplicate(),
		"morality": morality,
		"stance_id": stance_id,
		"stance_scores": stance_scores.duplicate(true),
		"total_martial_points_spent": total_martial_points_spent,
		"total_rewards_granted_count": total_rewards_granted_count,
		"has_progressed_quest": has_progressed_quest,
	}
	slot.world_calendar = world_calendar.duplicate(true)
	slot.global_flags = global_flags.duplicate(true)
	slot.pill_tolerance = {
		"counts": pill_eaten_counts.duplicate(true),
		"cap_bonus": pill_cap_bonus,
	}
	slot.equipment_slots = equipment_slots.duplicate(true)
	if martial_system != null and martial_system.has_method("export_state"):
		slot.martial_meridian = (martial_system.call("export_state") as Dictionary).duplicate(true)
	for key in _save_providers.keys():
		var exp_cb: Callable = (_save_providers[key] as Dictionary)["export"]
		if exp_cb.is_valid():
			var data: Variant = exp_cb.call()
			if data is Dictionary:
				slot.system_states[key] = (data as Dictionary).duplicate(true)
	return slot


## 其他系统把自己的状态挂进存档槽（任务 #23）：export 返回 Dictionary；import 收到存档里那份 Dictionary，
## 旧存档里没有这一项时收到空字典，由系统自己决定怎么处理（一般是回到初始状态）
func register_save_provider(key: String, exporter: Callable, importer: Callable) -> void:
	if key == "":
		return
	_save_providers[key] = {"export": exporter, "import": importer}


func unregister_save_provider(key: String) -> void:
	_save_providers.erase(key)


func has_save_provider(key: String) -> bool:
	return _save_providers.has(key)


## 存档里的名字；定名之前的默认名换成现在的，自己起的名字不动
static func saved_name(cd: Dictionary) -> String:
	var n := str(cd.get("character_name", ""))
	return HERO_NAME if n in OLD_HERO_NAMES else n


func import_save_slot(slot: SaveSlotData, martial_system: Node = null) -> bool:
	if slot == null:
		return false
	var cd := slot.character_data
	if cd.is_empty():
		return false

	character_name = saved_name(cd)
	gender = str(cd.get("gender", "male"))
	origin_id = str(cd.get("origin_id", "wulin_heir"))
	if not origins_by_id.has(origin_id):
		origin_id = "wulin_heir"
	start_region_id = str(cd.get("start_region_id", get_origin_data().start_region_id))
	free_attr_points_unspent = int(cd.get("free_attr_points_unspent", 0))

	free_attr_alloc = {"strength": 0, "comprehension": 0, "constitution": 0, "agility": 0}
	if cd.get("free_attr_alloc") is Dictionary:
		for k in ATTR_KEYS:
			free_attr_alloc[k] = int((cd["free_attr_alloc"] as Dictionary).get(k, 0))

	pill_attr_bonuses = {"strength": 0, "comprehension": 0, "constitution": 0, "agility": 0}
	if cd.get("pill_attr_bonuses") is Dictionary:
		for k in ATTR_KEYS:
			pill_attr_bonuses[k] = int((cd["pill_attr_bonuses"] as Dictionary).get(k, 0))

	if cd.has("martial_points"):
		martial_points = maxi(0, int(cd.get("martial_points", 0)))
	elif slot.martial_meridian.has("martial_points"):
		martial_points = maxi(0, int(slot.martial_meridian.get("martial_points", 0)))
	silver = maxi(0, int(cd.get("silver", 0)))
	total_martial_points_spent = maxi(0, int(cd.get("total_martial_points_spent", 0)))
	total_rewards_granted_count = maxi(0, int(cd.get("total_rewards_granted_count", 0)))
	has_progressed_quest = bool(cd.get("has_progressed_quest", false))
	max_stamina = maxi(1, int(cd.get("max_stamina", 100)))
	stamina = clampi(int(cd.get("stamina", max_stamina)), 0, max_stamina)
	knowledge_level = clampi(int(cd.get("knowledge_level", 1)), 1, 10)

	inventory_items.clear()
	for it in cd.get("inventory_items", []):
		inventory_items.append(str(it))

	morality = clampi(int(cd.get("morality", 0)), MORALITY_MIN, MORALITY_MAX)
	stance_id = str(cd.get("stance_id", "zhongyong"))
	if not STANCES.has(stance_id):
		stance_id = "zhongyong"
	if cd.get("stance_scores") is Dictionary:
		for sid in STANCE_ORDER:
			stance_scores[sid] = int((cd["stance_scores"] as Dictionary).get(sid, 0))

	if not slot.world_calendar.is_empty():
		world_calendar = {
			"year": maxi(1, int(slot.world_calendar.get("year", 1))),
			"season_index": clampi(int(slot.world_calendar.get("season_index", 1)), 0, 3),
			"day": clampi(int(slot.world_calendar.get("day", 1)), 1, DAYS_PER_SEASON),
			"shichen_index": clampi(int(slot.world_calendar.get("shichen_index", 4)), 0, 11),
		}

	global_flags = slot.global_flags.duplicate(true)

	pill_eaten_counts.clear()
	if slot.pill_tolerance.get("counts") is Dictionary:
		var src_p: Dictionary = slot.pill_tolerance["counts"]
		for pk in src_p.keys():
			pill_eaten_counts[str(pk)] = maxi(0, int(src_p[pk]))
	pill_cap_bonus = maxi(0, int(slot.pill_tolerance.get("cap_bonus", 0)))

	for sk in EQUIPMENT_SLOT_KEYS:
		equipment_slots[sk] = str(slot.equipment_slots.get(sk, ""))

	if martial_system != null and not slot.martial_meridian.is_empty() and martial_system.has_method("import_state"):
		martial_system.call("import_state", slot.martial_meridian)
	_tidy_old_gear(null if slot.martial_meridian.is_empty() else martial_system) # 存档里没有武学，就不知道会不会剑法

	for key in _save_providers.keys():
		var imp_cb: Callable = (_save_providers[key] as Dictionary)["import"]
		if imp_cb.is_valid():
			var raw_sys: Variant = slot.system_states.get(key, {})
			imp_cb.call((raw_sys as Dictionary).duplicate(true) if raw_sys is Dictionary else {})

	state_changed.emit()
	return true


func save_to_json(file_path: String = "", martial_system: Node = null, slot_id: String = "slot_1") -> Dictionary:
	var target_path := file_path
	if target_path == "":
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SAVE_DIR_DEFAULT))
		target_path = "%s/%s.json" % [SAVE_DIR_DEFAULT, slot_id]
	else:
		var base_dir := target_path.get_base_dir()
		if base_dir != "":
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(base_dir))

	return write_slot_json(export_save_slot(slot_id, martial_system), target_path)


## 先写临时文件再改名换上去：写到一半断电或磁盘满，原来的存档还在
static func write_slot_json(slot: SaveSlotData, target_path: String) -> Dictionary:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(target_path.get_base_dir()))
	var json_str := JSON.stringify(slot.to_dict(), "\t")
	var tmp_path := target_path + ".tmp"
	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "path": target_path, "error": FileAccess.get_open_error()}
	var stored := f.store_string(json_str)
	f.flush()
	var write_err := f.get_error()
	f.close()
	if not stored or write_err != OK:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_path))
		return {"ok": false, "path": target_path, "error": write_err}
	var err := DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp_path), ProjectSettings.globalize_path(target_path))
	return {"ok": err == OK, "path": target_path, "error": err, "bytes": json_str.length()}


func load_from_json(file_path: String, martial_system: Node = null) -> Dictionary:
	if not FileAccess.file_exists(file_path):
		return {"ok": false, "reason": "file_not_found", "path": file_path}
	var txt := FileAccess.get_file_as_string(file_path)
	var parsed: Variant = JSON.parse_string(txt)
	if not (parsed is Dictionary):
		return {"ok": false, "reason": "invalid_json", "path": file_path}
	var slot := SaveSlotData.from_dict(parsed as Dictionary)
	var ok := import_save_slot(slot, martial_system)
	return {"ok": ok, "path": file_path, "slot_id": slot.slot_id}


func save_to_resource(file_path: String = "", martial_system: Node = null, slot_id: String = "slot_1") -> Dictionary:
	var target_path := file_path
	if target_path == "":
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SAVE_DIR_DEFAULT))
		target_path = "%s/%s.tres" % [SAVE_DIR_DEFAULT, slot_id]
	else:
		var base_dir := target_path.get_base_dir()
		if base_dir != "":
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(base_dir))

	var slot := export_save_slot(slot_id, martial_system)
	var err := ResourceSaver.save(slot, target_path)
	return {"ok": err == OK, "path": target_path, "error": err}


func load_from_resource(file_path: String, martial_system: Node = null) -> Dictionary:
	if not FileAccess.file_exists(file_path):
		return {"ok": false, "reason": "file_not_found", "path": file_path}
	var res := ResourceLoader.load(file_path, "", ResourceLoader.CACHE_MODE_IGNORE)
	if not (res is SaveSlotData):
		return {"ok": false, "reason": "invalid_resource", "path": file_path}
	var ok := import_save_slot(res as SaveSlotData, martial_system)
	return {"ok": ok, "path": file_path, "slot_id": (res as SaveSlotData).slot_id}


static func delete_save_file(file_path: String) -> bool:
	if not FileAccess.file_exists(file_path):
		return true
	var abs_p := ProjectSettings.globalize_path(file_path)
	return DirAccess.remove_absolute(abs_p) == OK
