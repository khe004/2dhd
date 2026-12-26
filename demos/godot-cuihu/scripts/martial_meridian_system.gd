class_name MartialMeridianSystem
extends Node

## 武学点、五脉内力、1 主 3 副心法槽、六大经脉无损洗点与 3 槽流派预设（看板 #10）
## 规格见 WORLDVIEW.md 4.1 & SYSTEMS_PLAN.md 2.4 / 3 / 5.1：
## - 无传统人物经验升级：武学点 -> 招式/心法重数 (1-10重) -> 按品阶 (凡1/良2/上3/绝5/宗师8) 转化经脉点
## - 五脉内力：金刚→惊雷→玄阴→纯阳→金刚 四象环克 (+12%伤 / -8%受击) + 归元免疫克制并调和跨脉混挂
## - 六大经脉（任/督/阳/阴/带/冲）非战斗随时 0 消耗无损洗点，经脉点严格守恒
## - 3 槽一键流派预设（心法 + 6 招技能 + 六脉加点），非战斗一键切换

signal growth_changed()
signal primary_vein_changed(vein_id: String, art_id: String)
signal preset_applied(slot_index: int, preset_name: String)

const DATA_PATH := "res://data/martial_meridians.json"
const MAX_SUB_INTERNALS := 3
const LOADOUT_SLOTS := 6
const PRESET_SLOT_COUNT := 3
const MAX_RANK := 10
const INTERNAL_RANK_STEP := 0.14 # 心法每升一重，加成多一成四

const VEIN_ORDER: Array[String] = ["jingang", "jinglei", "xuanyin", "chunyang", "guiyuan"]
const MERIDIAN_ORDER: Array[String] = ["ren", "du", "yang", "yin", "dai", "chong"]

# 默认战斗基准白值（对齐 BattleUnit.setup_hero，确保未成长前基线清晰透明）
const BASE_HERO_HP := 1200
const BASE_HERO_QI := 300
const BASE_HERO_ATK := 148
const BASE_HERO_DEF := 58
const BASE_HERO_SPD := 135
const BASE_HERO_MOVE := 4

# 静态可查四象环克系数（默认值，加载 JSON 后同步）
static var counter_damage_mult: float = 1.12
static var countered_taken_mult: float = 0.92
static var conflict_qi_cost_step: float = 0.08

static var _static_vein_counters := {
	"jingang": "jinglei",
	"jinglei": "xuanyin",
	"xuanyin": "chunyang",
	"chunyang": "jingang",
	"guiyuan": "",
}

# 已加载的配置与强类型 Resource 字典
var schema_version: int = 0
var tier_meridian_points: Dictionary = {} # tier_id -> {label, points_per_rank, color_hex}
var veins_by_id: Dictionary = {}          # vein_id -> Dictionary
var internal_arts_by_id: Dictionary = {}  # art_id -> InternalArtData
var internal_art_order: Array[String] = []
var skills_by_id: Dictionary = {}         # skill_id -> SkillData
var skill_order: Array[String] = []
var meridians_by_id: Dictionary = {}      # meridian_id -> Dictionary

# 外部全局状态引用（统一指向 /root/GameState Autoload，杜绝武学点多份副本）
var game_state: GameStateStore = null
var _fallback_martial_points: int = 80

# 运行时养成状态（martial_points 唯一真理源为 /root/GameState）
var martial_points: int:
	get:
		var gs := get_game_state()
		return gs.martial_points if gs != null else _fallback_martial_points
	set(v):
		var clamped := maxi(0, v)
		var gs := get_game_state()
		if gs != null:
			gs.set_martial_points(clamped)
		else:
			_fallback_martial_points = clamped
var bonus_meridian_points: int = 0 # 未来多周目或奇遇直接赠予的经脉点
var learned_internal_ranks: Dictionary = {} # art_id -> int (1..10)
var learned_skill_ranks: Dictionary = {}    # skill_id -> int (1..10)

# 心法 1 主修 + 3 副挂槽 & 6 招装备技能
var primary_internal_id: String = "" # 空串 = 还没学过任何心法
var sub_internal_ids: Array[String] = []
var equipped_skill_ids: Array[String] = [] # 每格最多一招，按格子排

# 六大经脉已打通穴位数（meridian_id -> unlocked node count 0..5）
var meridian_unlocked_counts: Dictionary = {
	"ren": 0,
	"du": 0,
	"yang": 0,
	"yin": 0,
	"dai": 0,
	"chong": 0,
}

# 3 槽一键流派预设
var presets: Array[MeridianProfile] = []
var active_preset_index: int = 0
var has_player_modified_growth: bool = false


func _init() -> void:
	load_data()
	reset_to_starter_state(false)


func bind_game_state(p_game_state: GameStateStore) -> void:
	game_state = p_game_state


func get_game_state() -> GameStateStore:
	if game_state != null and is_instance_valid(game_state):
		return game_state
	var resolved := GameStateStore.get_singleton(self)
	if resolved != null:
		game_state = resolved
	return game_state


func load_data() -> bool:
	tier_meridian_points.clear()
	veins_by_id.clear()
	internal_arts_by_id.clear()
	internal_art_order.clear()
	skills_by_id.clear()
	skill_order.clear()
	meridians_by_id.clear()

	if not FileAccess.file_exists(DATA_PATH):
		push_error("MartialMeridianSystem: missing " + DATA_PATH)
		return false

	var raw_v: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if not (raw_v is Dictionary):
		push_error("MartialMeridianSystem: invalid JSON in " + DATA_PATH)
		return false
	var raw: Dictionary = raw_v
	schema_version = int(raw.get("schema_version", 0))

	var tmap: Dictionary = raw.get("tier_meridian_points", {})
	for tk in tmap.keys():
		tier_meridian_points[str(tk)] = (tmap[tk] as Dictionary).duplicate(true)

	var vcfg: Dictionary = raw.get("vein_counter_config", {})
	counter_damage_mult = float(vcfg.get("counter_damage_mult", 1.12))
	countered_taken_mult = float(vcfg.get("countered_taken_mult", 0.92))
	conflict_qi_cost_step = float(vcfg.get("conflict_qi_cost_step", 0.08))

	for v in raw.get("veins", []):
		if v is Dictionary:
			var vd: Dictionary = (v as Dictionary).duplicate(true)
			var vid := str(vd.get("vein_id", ""))
			if vid != "":
				veins_by_id[vid] = vd
				_static_vein_counters[vid] = str(vd.get("counters", ""))

	for a in raw.get("internal_arts", []):
		if a is Dictionary:
			var ad: Dictionary = a
			var res := InternalArtData.new()
			res.art_id = str(ad.get("art_id", ""))
			res.display_name = str(ad.get("display_name", res.art_id))
			res.vein_id = str(ad.get("vein_id", "guiyuan"))
			res.tier = str(ad.get("tier", "fan"))
			var tinfo: Dictionary = tier_meridian_points.get(res.tier, {"label": "凡品", "points_per_rank": 1})
			res.tier_label = str(tinfo.get("label", "凡品"))
			res.meridian_pts_per_rank = int(tinfo.get("points_per_rank", 1))
			res.max_rank = int(ad.get("max_rank", MAX_RANK))
			res.knowledge_req = int(ad.get("knowledge_req", 1))
			res.base_mp_cost = int(ad.get("base_mp_cost", 40))
			res.passive_summary = str(ad.get("passive_summary", ""))
			if ad.get("passive_bonuses") is Dictionary:
				res.passive_bonuses = (ad["passive_bonuses"] as Dictionary).duplicate(true)
			res.source_note = str(ad.get("source_note", ""))
			if res.art_id != "":
				internal_arts_by_id[res.art_id] = res
				internal_art_order.append(res.art_id)

	for s in raw.get("skills", []):
		if s is Dictionary:
			var sd: Dictionary = s
			var sres := SkillData.new()
			sres.skill_id = str(sd.get("skill_id", ""))
			sres.display_name = str(sd.get("display_name", sres.skill_id))
			sres.weapon_type = str(sd.get("weapon_type", "sword"))
			sres.vein_id = str(sd.get("vein_id", "guiyuan"))
			sres.tier = str(sd.get("tier", "fan"))
			var stinfo: Dictionary = tier_meridian_points.get(sres.tier, {"label": "凡品", "points_per_rank": 1})
			sres.tier_label = str(stinfo.get("label", "凡品"))
			sres.meridian_pts_per_rank = int(stinfo.get("points_per_rank", 1))
			sres.max_rank = int(sd.get("max_rank", MAX_RANK))
			sres.knowledge_req = int(sd.get("knowledge_req", 1))
			sres.base_mp_cost = int(sd.get("base_mp_cost", 35))
			sres.battle_skill_index = int(sd.get("battle_skill_index", 0))
			sres.qi_cost = int(sd.get("qi_cost", 0))
			sres.mult_base = float(sd.get("mult_base", 1.0))
			sres.rank_mult_step = float(sd.get("rank_mult_step", 0.03))
			sres.description = str(sd.get("description", ""))
			sres.learn_hint = str(sd.get("learn_hint", ""))
			sres.source_note = str(sd.get("source_note", ""))
			if sres.skill_id != "":
				skills_by_id[sres.skill_id] = sres
				skill_order.append(sres.skill_id)

	for m in raw.get("meridians", []):
		if m is Dictionary:
			var md: Dictionary = (m as Dictionary).duplicate(true)
			var mid := str(md.get("meridian_id", ""))
			if mid != "":
				meridians_by_id[mid] = md

	return true


func validate_data() -> Array[String]:
	var errs: Array[String] = []
	if schema_version != 1:
		errs.append("martial_meridians.json schema_version expected 1, got %d" % schema_version)

	var expected_tiers := {"fan": 1, "liang": 2, "shang": 3, "jue": 5, "zongshi": 8}
	for tk in expected_tiers.keys():
		if not tier_meridian_points.has(tk):
			errs.append("missing tier: " + tk)
		elif int((tier_meridian_points[tk] as Dictionary).get("points_per_rank", 0)) != int(expected_tiers[tk]):
			errs.append("tier %s points_per_rank mismatch" % tk)

	for vid in VEIN_ORDER:
		if not veins_by_id.has(vid):
			errs.append("missing vein: " + vid)

	var seen_veins := {}
	var seen_tiers := {}
	for aid in internal_art_order:
		var art: InternalArtData = internal_arts_by_id[aid]
		seen_veins[art.vein_id] = true
		seen_tiers[art.tier] = true
		if not veins_by_id.has(art.vein_id):
			errs.append("art %s references unknown vein %s" % [aid, art.vein_id])
		if art.source_note.strip_edges() == "":
			errs.append("art %s missing source_note for copyright audit" % aid)
	if seen_veins.size() < 5:
		errs.append("internal_arts do not cover all 5 veins")
	if seen_tiers.size() < 5:
		errs.append("internal_arts do not cover all 5 tiers")

	if skill_order.size() < 6:
		errs.append("skills count < 6")
	for sid in skill_order:
		var sk: SkillData = skills_by_id[sid]
		if sk.source_note.strip_edges() == "":
			errs.append("skill %s missing source_note" % sid)
		if sk.battle_skill_index < 0 or sk.battle_skill_index >= LOADOUT_SLOTS or int(BattleManager.skill_def(sid).get("index", -1)) != sk.battle_skill_index:
			errs.append("skill %s has no battle data for slot %d" % [sid, sk.battle_skill_index])

	for mid in MERIDIAN_ORDER:
		if not meridians_by_id.has(mid):
			errs.append("missing meridian: " + mid)
		else:
			var nodes: Array = (meridians_by_id[mid] as Dictionary).get("nodes", [])
			if nodes.size() < 5:
				errs.append("meridian %s has fewer than 5 acupoints" % mid)

	return errs


## 新的一局：什么都不会。心法和招式都在江湖里学，第一课在翠湖新手村（任务 #38，见 newbie_village.gd）
func reset_to_starter_state(emit_sig: bool = true) -> void:
	bonus_meridian_points = 0
	learned_internal_ranks.clear()
	learned_skill_ranks.clear()
	primary_internal_id = ""
	sub_internal_ids.clear()
	equipped_skill_ids.clear()
	for mid in MERIDIAN_ORDER:
		meridian_unlocked_counts[mid] = 0
	has_player_modified_growth = false
	_init_blank_presets()
	if emit_sig:
		primary_vein_changed.emit(get_primary_vein_id(), primary_internal_id)
		growth_changed.emit()


## 演示用的全套武学：五门心法、全部招式各 1 重。只给门禁、截图和 --demo-controls 用，玩家开局不会走到这里
func reset_to_showcase_state(emit_sig: bool = true) -> void:
	reset_to_starter_state(false)
	for aid in ["art_tuna_basic", "art_luohan_jingang", "art_taihua_yangqi", "art_emei_shierzhuang", "art_wudang_chunyang"]:
		learned_internal_ranks[aid] = 1
	for sid in skill_order:
		learned_skill_ranks[sid] = 1
	primary_internal_id = "art_wudang_chunyang"
	sub_internal_ids = ["art_tuna_basic"]
	equipped_skill_ids.clear()
	_tidy_loadout()
	_init_showcase_presets()
	if emit_sig:
		primary_vein_changed.emit(get_primary_vein_id(), primary_internal_id)
		growth_changed.emit()


func _init_blank_presets() -> void:
	presets.clear()
	for i in range(PRESET_SLOT_COUNT):
		presets.append(MeridianProfile.from_dict({"slot_index": i, "preset_name": "流派%s" % ["一", "二", "三"][i]}))
	active_preset_index = 0


func _init_showcase_presets() -> void:
	presets.clear()
	var defs: Array[Dictionary] = [
		{
			"slot_index": 0,
			"preset_name": "流派一 · 纯阳剑势",
			"primary_internal_id": "art_wudang_chunyang",
			"sub_internal_ids": ["art_tuna_basic", "art_taihua_yangqi"],
			"equipped_skill_ids": equipped_skill_ids.duplicate(),
			"meridian_allocations": {"ren": 2, "du": 1, "yang": 2, "yin": 0, "dai": 0, "chong": 0},
		},
		{
			"slot_index": 1,
			"preset_name": "流派二 · 玄阴续航",
			"primary_internal_id": "art_emei_shierzhuang",
			"sub_internal_ids": ["art_tuna_basic", "art_luohan_jingang"],
			"equipped_skill_ids": equipped_skill_ids.duplicate(),
			"meridian_allocations": {"ren": 0, "du": 1, "yang": 0, "yin": 2, "dai": 2, "chong": 0},
		},
		{
			"slot_index": 2,
			"preset_name": "流派三 · 金刚破阵",
			"primary_internal_id": "art_luohan_jingang",
			"sub_internal_ids": ["art_tuna_basic", "art_wudang_chunyang"],
			"equipped_skill_ids": equipped_skill_ids.duplicate(),
			"meridian_allocations": {"ren": 2, "du": 2, "yang": 0, "yin": 0, "dai": 0, "chong": 1},
		},
	]
	for d in defs:
		presets.append(MeridianProfile.from_dict(d))
	active_preset_index = 0


# ------------------------------------------------------------------ 五脉四象环克与归元免疫
## 静态五脉对抗结算（供 BattleManager 与 UI 共同调用）：
## - 克制方攻击：dmg_mult = 1.12 (+12% 伤)
## - 克制方受击（即被克制方攻击克制方）：taken_mult = 0.92 (-8% 受击)
## - 任一方为归元脉或空脉系：immune/neutral，攻守皆 1.00×
static func get_vein_matchup(attacker_vein: String, defender_vein: String) -> Dictionary:
	if attacker_vein == "" or defender_vein == "":
		return {"relation": "neutral", "label": "无脉系", "dmg_mult": 1.0, "taken_mult": 1.0, "total_mult": 1.0}
	if attacker_vein == "guiyuan" or defender_vein == "guiyuan":
		return {"relation": "immune", "label": "归元无相", "dmg_mult": 1.0, "taken_mult": 1.0, "total_mult": 1.0}
	if str(_static_vein_counters.get(attacker_vein, "")) == defender_vein:
		return {
			"relation": "advantage",
			"label": "四象克制 +12%",
			"dmg_mult": counter_damage_mult,
			"taken_mult": 1.0,
			"total_mult": counter_damage_mult,
		}
	if str(_static_vein_counters.get(defender_vein, "")) == attacker_vein:
		return {
			"relation": "disadvantage",
			"label": "受克减伤 -8%",
			"dmg_mult": 1.0,
			"taken_mult": countered_taken_mult,
			"total_mult": countered_taken_mult,
		}
	return {"relation": "neutral", "label": "气脉相平", "dmg_mult": 1.0, "taken_mult": 1.0, "total_mult": 1.0}


static func are_veins_conflicting(vein_a: String, vein_b: String) -> bool:
	if vein_a == "" or vein_b == "" or vein_a == "guiyuan" or vein_b == "guiyuan":
		return false
	return str(_static_vein_counters.get(vein_a, "")) == vein_b or str(_static_vein_counters.get(vein_b, "")) == vein_a


func get_vein_info(vein_id: String) -> Dictionary:
	return veins_by_id.get(vein_id, veins_by_id.get("guiyuan", {})) as Dictionary


func get_primary_art() -> InternalArtData:
	return internal_arts_by_id.get(primary_internal_id, null) as InternalArtData


func get_primary_vein_id() -> String:
	var art := get_primary_art()
	return art.vein_id if art != null else "guiyuan"


# ------------------------------------------------------------------ 武学点与升重 → 经脉点转化守恒
func add_martial_points(delta: int) -> int:
	var gs := get_game_state()
	if gs != null:
		gs.add_martial_points(delta)
	else:
		_fallback_martial_points = maxi(0, _fallback_martial_points + delta)
	growth_changed.emit()
	return martial_points


func learn_internal_art(art_id: String, initial_rank: int = 1) -> bool:
	if not internal_arts_by_id.has(art_id):
		return false
	if learned_internal_ranks.has(art_id):
		return false
	var art: InternalArtData = internal_arts_by_id[art_id]
	learned_internal_ranks[art_id] = clampi(initial_rank, 1, art.max_rank)
	has_player_modified_growth = true
	if primary_internal_id == "": # 学会的第一门心法直接作主修
		primary_internal_id = art_id
		primary_vein_changed.emit(get_primary_vein_id(), primary_internal_id)
	growth_changed.emit()
	return true


func learn_skill(skill_id: String) -> bool:
	if not skills_by_id.has(skill_id) or learned_skill_ranks.has(skill_id):
		return false
	learned_skill_ranks[skill_id] = 1
	_tidy_loadout()
	has_player_modified_growth = true
	growth_changed.emit()
	return true


## 这一招归哪一格：0 普攻、1 二式、2 三式、3 绝式、4 轻功、5 心法
func slot_of(skill_id: String) -> int:
	var sk := skills_by_id.get(skill_id) as SkillData
	return sk.battle_skill_index if sk != null else -1


## 这一格能装的全部招式，没学会的也算
func skills_for_slot(slot: int) -> Array[String]:
	return skill_order.filter(func(sid: String) -> bool: return slot_of(sid) == slot)


## 这一格现在装着哪一招，没有就是空串
func equipped_in_slot(slot: int) -> String:
	for sid in equipped_skill_ids:
		if slot_of(sid) == slot:
			return sid
	return ""


func needs_sword(skill_id: String) -> bool:
	return skills_by_id.has(skill_id) and (skills_by_id[skill_id] as SkillData).weapon_type == "sword"


func knows_sword_art() -> bool:
	return learned_skill_ranks.keys().any(func(sid: String) -> bool: return needs_sword(sid))


## 会这一招，但没佩剑，用不出来
func is_sword_missing(skill_id: String) -> bool:
	var gs := get_game_state()
	return needs_sword(skill_id) and gs != null and not gs.has_sword_equipped()


## 装上一招，换下同一格原来的那招。战斗中不能换
func equip_skill(skill_id: String, in_battle: bool = false) -> Dictionary:
	if in_battle:
		return {"ok": false, "reason": "in_battle_locked"}
	if not learned_skill_ranks.has(skill_id):
		return {"ok": false, "reason": "not_learned"}
	var old := equipped_in_slot(slot_of(skill_id))
	if old == skill_id:
		return {"ok": true, "replaced": ""}
	equipped_skill_ids.erase(old)
	equipped_skill_ids.append(skill_id)
	_tidy_loadout()
	has_player_modified_growth = true
	growth_changed.emit()
	return {"ok": true, "replaced": old}


## 每格只留一招，按格子排好；空着的格子装上学会的第一招
func _tidy_loadout() -> void:
	var out: Array[String] = []
	for slot in range(LOADOUT_SLOTS):
		var sid := equipped_in_slot(slot)
		if not learned_skill_ranks.has(sid):
			sid = ""
			for cand in skills_for_slot(slot):
				if learned_skill_ranks.has(cand):
					sid = cand
					break
		if sid != "":
			out.append(sid)
	equipped_skill_ids = out


## 心法或招式，按 id 自动分流
func learn(art_or_skill_id: String) -> bool:
	return learn_internal_art(art_or_skill_id) or learn_skill(art_or_skill_id)


func is_learned(art_or_skill_id: String) -> bool:
	return learned_internal_ranks.has(art_or_skill_id) or learned_skill_ranks.has(art_or_skill_id)


func display_name_of(art_or_skill_id: String) -> String:
	if internal_arts_by_id.has(art_or_skill_id):
		return (internal_arts_by_id[art_or_skill_id] as InternalArtData).display_name
	if skills_by_id.has(art_or_skill_id):
		return (skills_by_id[art_or_skill_id] as SkillData).display_name
	return art_or_skill_id


func get_internal_rank(art_id: String) -> int:
	return int(learned_internal_ranks.get(art_id, 0))


func get_internal_art_vein(art_id: String) -> String:
	var art := internal_arts_by_id.get(art_id) as InternalArtData
	return art.vein_id if art != null else ""


## 自废心法（叛师赎罪等剧情用）：删掉这门心法的修为；它若是主修，副挂第一门（没有副挂就按心法表顺序取
## 下一门已学心法）顶上主修；废功后经脉点不够时，从末位经脉起逐个退还穴位，保证经脉点守恒。
## 只剩最后一门心法时不允许废。
func forget_internal_art(art_id: String, in_battle: bool = false) -> Dictionary:
	if in_battle:
		return {"ok": false, "reason": "in_battle_locked"}
	if not learned_internal_ranks.has(art_id):
		return {"ok": false, "reason": "not_learned"}
	if learned_internal_ranks.size() <= 1:
		return {"ok": false, "reason": "last_art"}
	var old_rank := int(learned_internal_ranks[art_id])
	learned_internal_ranks.erase(art_id)
	sub_internal_ids.erase(art_id)
	var primary_changed := false
	if primary_internal_id == art_id:
		var nxt := ""
		if not sub_internal_ids.is_empty():
			nxt = sub_internal_ids[0]
			sub_internal_ids.remove_at(0)
		else:
			for aid in internal_art_order:
				if learned_internal_ranks.has(aid):
					nxt = aid
					break
		primary_internal_id = nxt
		primary_changed = true
	_scrub_art_from_presets(art_id)
	var refunded_nodes := 0
	while get_available_meridian_points() < 0:
		var undone := false
		for i in range(MERIDIAN_ORDER.size() - 1, -1, -1):
			var mid: String = MERIDIAN_ORDER[i]
			if get_meridian_unlocked_count(mid) > 0:
				meridian_unlocked_counts[mid] = get_meridian_unlocked_count(mid) - 1
				refunded_nodes += 1
				undone = true
				break
		if not undone:
			break
	has_player_modified_growth = true
	if primary_changed:
		primary_vein_changed.emit(get_primary_vein_id(), primary_internal_id)
	growth_changed.emit()
	return {
		"ok": true,
		"art_id": art_id,
		"old_rank": old_rank,
		"primary_internal_id": primary_internal_id,
		"primary_changed": primary_changed,
		"refunded_meridian_nodes": refunded_nodes,
	}


## 废掉的心法从三套预设里一并清掉：主修换成当前主修，副修去掉，免得预设卡还显示已废的心法
func _scrub_art_from_presets(art_id: String) -> void:
	for p in presets:
		if p == null:
			continue
		var subs := PackedStringArray()
		for sid in p.sub_internal_ids:
			if sid != art_id:
				subs.append(sid)
		p.sub_internal_ids = subs
		if p.primary_internal_id == art_id:
			p.primary_internal_id = primary_internal_id
			var idx := p.sub_internal_ids.find(primary_internal_id)
			if idx >= 0:
				p.sub_internal_ids.remove_at(idx)


func get_skill_rank(skill_id: String) -> int:
	return int(learned_skill_ranks.get(skill_id, 0))


func get_upgrade_cost_internal(art_id: String) -> int:
	var art := internal_arts_by_id.get(art_id) as InternalArtData
	if art == null:
		return 0
	var cur := get_internal_rank(art_id)
	if cur <= 0 or cur >= art.max_rank:
		return 0
	return art.base_mp_cost * cur


func get_upgrade_cost_skill(skill_id: String) -> int:
	var sk := skills_by_id.get(skill_id) as SkillData
	if sk == null:
		return 0
	var cur := get_skill_rank(skill_id)
	if cur <= 0 or cur >= sk.max_rank:
		return 0
	return sk.base_mp_cost * cur


func upgrade_internal_art(art_id: String, knowledge_level: int = 10) -> Dictionary:
	var art := internal_arts_by_id.get(art_id) as InternalArtData
	if art == null:
		return {"ok": false, "reason": "unknown_art"}
	var cur := get_internal_rank(art_id)
	if cur <= 0:
		return {"ok": false, "reason": "not_learned"}
	if cur >= art.max_rank:
		return {"ok": false, "reason": "max_rank"}
	if knowledge_level < art.knowledge_req:
		return {"ok": false, "reason": "knowledge_too_low", "required": art.knowledge_req}
	var cost := get_upgrade_cost_internal(art_id)
	var cur_mp := martial_points
	if cur_mp < cost:
		return {"ok": false, "reason": "insufficient_martial_points", "cost": cost, "have": cur_mp}

	var gs := get_game_state()
	if gs != null:
		if not gs.spend_martial_points(cost):
			return {"ok": false, "reason": "insufficient_martial_points", "cost": cost, "have": gs.martial_points}
	else:
		_fallback_martial_points -= cost
	learned_internal_ranks[art_id] = cur + 1
	has_player_modified_growth = true
	growth_changed.emit()
	return {
		"ok": true,
		"art_id": art_id,
		"new_rank": cur + 1,
		"mp_spent": cost,
		"meridian_pts_gained": art.meridian_pts_per_rank,
	}


func upgrade_skill(skill_id: String, knowledge_level: int = 10) -> Dictionary:
	var sk := skills_by_id.get(skill_id) as SkillData
	if sk == null:
		return {"ok": false, "reason": "unknown_skill"}
	var cur := get_skill_rank(skill_id)
	if cur <= 0:
		return {"ok": false, "reason": "not_learned"}
	if cur >= sk.max_rank:
		return {"ok": false, "reason": "max_rank"}
	if knowledge_level < sk.knowledge_req:
		return {"ok": false, "reason": "knowledge_too_low", "required": sk.knowledge_req}
	var cost := get_upgrade_cost_skill(skill_id)
	var cur_mp := martial_points
	if cur_mp < cost:
		return {"ok": false, "reason": "insufficient_martial_points", "cost": cost, "have": cur_mp}

	var gs := get_game_state()
	if gs != null:
		if not gs.spend_martial_points(cost):
			return {"ok": false, "reason": "insufficient_martial_points", "cost": cost, "have": gs.martial_points}
	else:
		_fallback_martial_points -= cost
	learned_skill_ranks[skill_id] = cur + 1
	has_player_modified_growth = true
	growth_changed.emit()
	return {
		"ok": true,
		"skill_id": skill_id,
		"new_rank": cur + 1,
		"mp_spent": cost,
		"meridian_pts_gained": sk.meridian_pts_per_rank,
	}


## 不花武学点升一重（闭关参悟，任务 #109）：没学会、到顶了都不升
func can_raise(art_or_skill_id: String) -> bool:
	if learned_internal_ranks.has(art_or_skill_id):
		return get_internal_rank(art_or_skill_id) < (internal_arts_by_id[art_or_skill_id] as InternalArtData).max_rank
	return learned_skill_ranks.has(art_or_skill_id) and get_skill_rank(art_or_skill_id) < (skills_by_id[art_or_skill_id] as SkillData).max_rank


func raise_rank(art_or_skill_id: String) -> bool:
	if not can_raise(art_or_skill_id):
		return false
	var ranks := learned_internal_ranks if learned_internal_ranks.has(art_or_skill_id) else learned_skill_ranks
	ranks[art_or_skill_id] = int(ranks[art_or_skill_id]) + 1
	has_player_modified_growth = true
	growth_changed.emit()
	return true


## 总经脉点 строго 由已习心法与招式的 (重数 × 品阶单重经脉点) + 额外赠点精确求和，杜绝浮点/增减漂移！
func get_total_meridian_points_earned() -> int:
	var total := bonus_meridian_points
	for aid in learned_internal_ranks.keys():
		var art := internal_arts_by_id.get(aid) as InternalArtData
		if art != null:
			total += maxi(0, int(learned_internal_ranks[aid])) * art.meridian_pts_per_rank
	for sid in learned_skill_ranks.keys():
		var sk := skills_by_id.get(sid) as SkillData
		if sk != null:
			total += maxi(0, int(learned_skill_ranks[sid])) * sk.meridian_pts_per_rank
	return total


func get_meridian_spent_points(meridian_id: String = "") -> int:
	if meridian_id != "":
		if not meridians_by_id.has(meridian_id):
			return 0
		var md: Dictionary = meridians_by_id[meridian_id]
		var nodes: Array = md.get("nodes", [])
		var cnt := clampi(int(meridian_unlocked_counts.get(meridian_id, 0)), 0, nodes.size())
		var s := 0
		for i in range(cnt):
			s += int((nodes[i] as Dictionary).get("cost", 1))
		return s
	var sum_all := 0
	for mid in MERIDIAN_ORDER:
		sum_all += get_meridian_spent_points(mid)
	return sum_all


func get_available_meridian_points() -> int:
	return get_total_meridian_points_earned() - get_meridian_spent_points()


func check_meridian_conservation() -> bool:
	var earned := get_total_meridian_points_earned()
	var spent := get_meridian_spent_points()
	var avail := get_available_meridian_points()
	return spent >= 0 and avail >= 0 and (avail + spent == earned)


# ------------------------------------------------------------------ 心法 1 主修 + 3 副挂槽与跨脉调和
func set_primary_internal(art_id: String, in_battle: bool = false) -> Dictionary:
	if in_battle:
		return {"ok": false, "reason": "in_battle_locked"}
	if not internal_arts_by_id.has(art_id) or get_internal_rank(art_id) <= 0:
		return {"ok": false, "reason": "not_learned"}
	if primary_internal_id == art_id:
		return {"ok": true, "vein_id": get_primary_vein_id(), "changed": false}

	# 若目标心法原本在副挂槽，自动移出副挂避免重复
	var old_primary := primary_internal_id
	if sub_internal_ids.has(art_id):
		sub_internal_ids.erase(art_id)
		if old_primary != "" and sub_internal_ids.size() < MAX_SUB_INTERNALS and not sub_internal_ids.has(old_primary):
			sub_internal_ids.append(old_primary)

	primary_internal_id = art_id
	has_player_modified_growth = true
	var new_vein := get_primary_vein_id()
	primary_vein_changed.emit(new_vein, primary_internal_id)
	growth_changed.emit()
	return {"ok": true, "vein_id": new_vein, "changed": true}


func set_sub_internal(slot_idx: int, art_id: String, in_battle: bool = false) -> Dictionary:
	if in_battle:
		return {"ok": false, "reason": "in_battle_locked"}
	if slot_idx < 0 or slot_idx >= MAX_SUB_INTERNALS:
		return {"ok": false, "reason": "invalid_slot"}
	if art_id == "":
		if slot_idx < sub_internal_ids.size():
			sub_internal_ids.remove_at(slot_idx)
			has_player_modified_growth = true
			growth_changed.emit()
		return {"ok": true, "sub_internal_ids": sub_internal_ids.duplicate()}
	if not internal_arts_by_id.has(art_id) or get_internal_rank(art_id) <= 0:
		return {"ok": false, "reason": "not_learned"}
	if art_id == primary_internal_id:
		return {"ok": false, "reason": "already_primary"}
	for i in range(sub_internal_ids.size()):
		if i != slot_idx and sub_internal_ids[i] == art_id:
			return {"ok": false, "reason": "duplicate_sub"}

	if slot_idx < sub_internal_ids.size():
		sub_internal_ids[slot_idx] = art_id
	else:
		if sub_internal_ids.size() >= MAX_SUB_INTERNALS:
			return {"ok": false, "reason": "sub_slots_full"}
		sub_internal_ids.append(art_id)

	has_player_modified_growth = true
	growth_changed.emit()
	return {"ok": true, "sub_internal_ids": sub_internal_ids.duplicate()}


func add_sub_internal(art_id: String, in_battle: bool = false) -> Dictionary:
	if in_battle:
		return {"ok": false, "reason": "in_battle_locked"}
	if sub_internal_ids.size() >= MAX_SUB_INTERNALS:
		return {"ok": false, "reason": "sub_slots_full"}
	return set_sub_internal(sub_internal_ids.size(), art_id, in_battle)


func remove_sub_internal(art_id: String, in_battle: bool = false) -> Dictionary:
	if in_battle:
		return {"ok": false, "reason": "in_battle_locked"}
	if not sub_internal_ids.has(art_id):
		return {"ok": false, "reason": "not_equipped"}
	sub_internal_ids.erase(art_id)
	has_player_modified_growth = true
	growth_changed.emit()
	return {"ok": true, "sub_internal_ids": sub_internal_ids.duplicate()}


## 校验 1 主 + 3 副跨脉冲突与归元调和：
## - 若任意副挂脉系与主修脉系（或副挂之间）呈四象互克关系，产生冲突数；
## - 若已装备归元脉心法（主修或副挂皆可），归元调和完全化解耗气惩罚！
func compute_internal_harmony() -> Dictionary:
	var p_art := get_primary_art()
	var p_vein := p_art.vein_id if p_art != null else "guiyuan"
	var has_guiyuan := (p_vein == "guiyuan")
	var sub_veins: Array[String] = []
	for sid in sub_internal_ids:
		var sa := internal_arts_by_id.get(sid) as InternalArtData
		if sa != null:
			sub_veins.append(sa.vein_id)
			if sa.vein_id == "guiyuan":
				has_guiyuan = true

	var raw_conflicts := 0
	for sv in sub_veins:
		if are_veins_conflicting(p_vein, sv):
			raw_conflicts += 1
	for i in range(sub_veins.size()):
		for j in range(i + 1, sub_veins.size()):
			if are_veins_conflicting(sub_veins[i], sub_veins[j]):
				raw_conflicts += 1

	var penalty := 0.0
	var status := "pure"
	var label := "气脉相合"
	if raw_conflicts > 0:
		if has_guiyuan:
			status = "harmonized"
			label = "归元调和（化解 %d 处跨脉冲突）" % raw_conflicts
			penalty = 0.0
		else:
			status = "conflict"
			penalty = float(raw_conflicts) * conflict_qi_cost_step
			label = "跨脉微逆（耗气 +%d%%）" % int(round(penalty * 100.0))

	return {
		"status": status,
		"label": label,
		"primary_vein": p_vein,
		"has_guiyuan": has_guiyuan,
		"raw_conflict_count": raw_conflicts,
		"qi_cost_penalty": penalty,
	}


# ------------------------------------------------------------------ 六大经脉穴位加点与 0 消耗无损洗点
func get_meridian_unlocked_count(meridian_id: String) -> int:
	return int(meridian_unlocked_counts.get(meridian_id, 0))


func get_meridian_next_node(meridian_id: String) -> Dictionary:
	if not meridians_by_id.has(meridian_id):
		return {}
	var nodes: Array = (meridians_by_id[meridian_id] as Dictionary).get("nodes", [])
	var cnt := get_meridian_unlocked_count(meridian_id)
	if cnt >= nodes.size():
		return {}
	return (nodes[cnt] as Dictionary).duplicate(true)


func allocate_meridian_node(meridian_id: String, in_battle: bool = false) -> Dictionary:
	if in_battle:
		return {"ok": false, "reason": "in_battle_locked"}
	if not meridians_by_id.has(meridian_id):
		return {"ok": false, "reason": "unknown_meridian"}
	var nodes: Array = (meridians_by_id[meridian_id] as Dictionary).get("nodes", [])
	var cnt := get_meridian_unlocked_count(meridian_id)
	if cnt >= nodes.size():
		return {"ok": false, "reason": "meridian_maxed"}
	var nxt: Dictionary = nodes[cnt]
	var cost := int(nxt.get("cost", 1))
	var avail := get_available_meridian_points()
	if avail < cost:
		return {"ok": false, "reason": "insufficient_meridian_points", "cost": cost, "available": avail}

	meridian_unlocked_counts[meridian_id] = cnt + 1
	has_player_modified_growth = true
	growth_changed.emit()
	return {
		"ok": true,
		"meridian_id": meridian_id,
		"unlocked_count": cnt + 1,
		"node_name": str(nxt.get("name", "")),
		"cost": cost,
		"available_after": get_available_meridian_points(),
	}


func deallocate_meridian_node(meridian_id: String, in_battle: bool = false) -> Dictionary:
	if in_battle:
		return {"ok": false, "reason": "in_battle_locked"}
	if not meridians_by_id.has(meridian_id):
		return {"ok": false, "reason": "unknown_meridian"}
	var cnt := get_meridian_unlocked_count(meridian_id)
	if cnt <= 0:
		return {"ok": false, "reason": "already_zero"}
	var nodes: Array = (meridians_by_id[meridian_id] as Dictionary).get("nodes", [])
	var refunded := int((nodes[cnt - 1] as Dictionary).get("cost", 1))
	meridian_unlocked_counts[meridian_id] = cnt - 1
	has_player_modified_growth = true
	growth_changed.emit()
	return {
		"ok": true,
		"meridian_id": meridian_id,
		"unlocked_count": cnt - 1,
		"refunded": refunded,
		"available_after": get_available_meridian_points(),
	}


## 非战斗随时 0 消耗无损洗点（经脉点严格守恒，银两消耗=0，损耗=0）
func reset_all_meridians(in_battle: bool = false) -> Dictionary:
	if in_battle:
		return {"ok": false, "reason": "in_battle_locked", "refunded": 0}
	var spent_before := get_meridian_spent_points()
	for mid in MERIDIAN_ORDER:
		meridian_unlocked_counts[mid] = 0
	has_player_modified_growth = true
	growth_changed.emit()
	return {
		"ok": true,
		"refunded": spent_before,
		"silver_cost": 0,
		"lost_points": 0,
		"available_after": get_available_meridian_points(),
		"total_earned": get_total_meridian_points_earned(),
	}


# ------------------------------------------------------------------ 3 槽一键流派预设
func save_preset(slot_index: int, custom_name: String = "", equipment_snapshot: Dictionary = {}) -> Dictionary:
	if slot_index < 0 or slot_index >= PRESET_SLOT_COUNT:
		return {"ok": false, "reason": "invalid_slot"}
	while presets.size() < PRESET_SLOT_COUNT:
		presets.append(MeridianProfile.new())

	var prof := MeridianProfile.new()
	prof.slot_index = slot_index
	if custom_name.strip_edges() != "":
		prof.preset_name = custom_name.strip_edges()
	else:
		var old_name := presets[slot_index].preset_name if presets[slot_index] != null else ""
		prof.preset_name = old_name if old_name != "" else ("流派 %d" % (slot_index + 1))
	prof.primary_internal_id = primary_internal_id
	var subs := PackedStringArray()
	for s in sub_internal_ids:
		subs.append(str(s))
	prof.sub_internal_ids = subs
	var sks := PackedStringArray()
	for k in equipped_skill_ids:
		sks.append(str(k))
	prof.equipped_skill_ids = sks
	var alloc := {}
	for mid in MERIDIAN_ORDER:
		alloc[mid] = get_meridian_unlocked_count(mid)
	prof.meridian_allocations = alloc
	prof.equipment_snapshot = equipment_snapshot.duplicate(true)

	presets[slot_index] = prof
	active_preset_index = slot_index
	growth_changed.emit()
	return {"ok": true, "slot_index": slot_index, "preset_name": prof.preset_name}


func apply_preset(slot_index: int, in_battle: bool = false) -> Dictionary:
	if in_battle:
		return {"ok": false, "reason": "in_battle_locked"}
	if slot_index < 0 or slot_index >= presets.size() or presets[slot_index] == null:
		return {"ok": false, "reason": "invalid_slot"}

	var prof: MeridianProfile = presets[slot_index]
	if prof.primary_internal_id == "": # 还没存过的空槽：不动现在的搭配
		return {"ok": false, "reason": "empty_preset"}
	# 1. 恢复主修与副挂心法（仅应用已掌握心法）
	if prof.primary_internal_id != "" and get_internal_rank(prof.primary_internal_id) > 0:
		primary_internal_id = prof.primary_internal_id
	var next_subs: Array[String] = []
	for s in prof.sub_internal_ids:
		var sid := str(s)
		if sid != "" and sid != primary_internal_id and get_internal_rank(sid) > 0 and not next_subs.has(sid):
			if next_subs.size() < MAX_SUB_INTERNALS:
				next_subs.append(sid)
	sub_internal_ids = next_subs

	# 2. 恢复 6 招装备技能
	if prof.equipped_skill_ids.size() > 0:
		var next_sks: Array[String] = []
		for k in prof.equipped_skill_ids:
			var kid := str(k)
			if learned_skill_ranks.has(kid):
				next_sks.append(kid)
		if next_sks.size() > 0:
			equipped_skill_ids = next_sks
			_tidy_loadout()

	# 3. 0 消耗清空六脉并严格在可用点数范围内回放预设穴位（守恒不超支）
	for mid in MERIDIAN_ORDER:
		meridian_unlocked_counts[mid] = 0
	var applied_nodes := 0
	for mid in MERIDIAN_ORDER:
		var want_cnt := maxi(0, int(prof.meridian_allocations.get(mid, 0)))
		for _step in range(want_cnt):
			var nxt := get_meridian_next_node(mid)
			if nxt.is_empty():
				break
			var cost := int(nxt.get("cost", 1))
			if get_available_meridian_points() < cost:
				break
			meridian_unlocked_counts[mid] = int(meridian_unlocked_counts[mid]) + 1
			applied_nodes += 1

	active_preset_index = slot_index
	has_player_modified_growth = true
	primary_vein_changed.emit(get_primary_vein_id(), primary_internal_id)
	preset_applied.emit(slot_index, prof.preset_name)
	growth_changed.emit()
	return {
		"ok": true,
		"slot_index": slot_index,
		"preset_name": prof.preset_name,
		"primary_internal_id": primary_internal_id,
		"primary_vein": get_primary_vein_id(),
		"applied_nodes": applied_nodes,
		"available_meridian_points": get_available_meridian_points(),
	}


# ------------------------------------------------------------------ 派生战斗属性汇总与 BattleUnit 挂钩
func compute_derived_stats(p_game_state: GameStateStore = null) -> Dictionary:
	var gs := p_game_state if p_game_state != null else get_game_state()
	var max_hp := BASE_HERO_HP
	var max_qi := BASE_HERO_QI
	var atk := BASE_HERO_ATK
	var def_stat := BASE_HERO_DEF
	var spd := BASE_HERO_SPD
	var base_move := BASE_HERO_MOVE
	var init_atb := 920.0
	var crit_rate := 0.0
	var crit_damage_mult := 1.50
	var dodge_rate := 0.0
	var combo_rate := 0.0
	var skill_mult_bonus := 0.0
	var front_dr_bonus := 0.0
	var qi_cost_reduction := 0.0
	var crit_atb_bonus := 0
	var kill_atb_refund := 0

	# 1. 先天四维成长增量（超出基础 10 点的每点增益；带脉未点前闪避恒为 0 保底零回归）
	var mp_efficiency_mult := 1.0
	if gs != null:
		var d_str := gs.get_attr_growth_above_base("strength")
		var d_cmp := gs.get_attr_growth_above_base("comprehension")
		var d_con := gs.get_attr_growth_above_base("constitution")
		var d_agi := gs.get_attr_growth_above_base("agility")
		atk += d_str * 4
		max_hp += d_con * 28
		max_qi += d_con * 8
		def_stat += d_con * 2
		spd += d_agi * 3
		if get_meridian_unlocked_count("dai") > 0:
			dodge_rate += float(d_agi) * 0.008
		mp_efficiency_mult = 1.0 + float(d_cmp) * 0.03

	# 2. 1 主修（100% 权重）+ 3 副挂心法（60% 权重），按重数线性成长
	var art_entries: Array[Dictionary] = []
	if primary_internal_id != "" and internal_arts_by_id.has(primary_internal_id):
		art_entries.append({"id": primary_internal_id, "weight": 1.0})
	for sid in sub_internal_ids:
		if internal_arts_by_id.has(sid):
			art_entries.append({"id": sid, "weight": 0.60})

	var neili_by_vein := {}
	for entry in art_entries:
		var aid := str(entry["id"])
		var w := float(entry["weight"])
		var art: InternalArtData = internal_arts_by_id[aid]
		var rank := maxi(1, get_internal_rank(aid))
		neili_by_vein[art.vein_id] = float(neili_by_vein.get(art.vein_id, 0.0)) + Ward.art_neili(art.tier, rank, w)
		var scale := w * (1.0 + float(rank - 1) * INTERNAL_RANK_STEP)
		var b := art.passive_bonuses
		max_hp += int(round(float(b.get("max_hp", 0)) * scale))
		max_qi += int(round(float(b.get("max_qi", 0)) * scale))
		atk += int(round(float(b.get("atk", 0)) * scale))
		def_stat += int(round(float(b.get("def", 0)) * scale))
		spd += int(round(float(b.get("spd", 0)) * scale))
		crit_rate += float(b.get("crit_rate", 0.0)) * scale
		front_dr_bonus += float(b.get("front_dr_bonus", 0.0)) * scale
		qi_cost_reduction += float(b.get("qi_cost_reduction", 0.0)) * scale

	# 3. 六大经脉已打通穴位汇总
	for mid in MERIDIAN_ORDER:
		if not meridians_by_id.has(mid):
			continue
		var nodes: Array = (meridians_by_id[mid] as Dictionary).get("nodes", [])
		var cnt := clampi(get_meridian_unlocked_count(mid), 0, nodes.size())
		for i in range(cnt):
			var b: Dictionary = (nodes[i] as Dictionary).get("bonuses", {})
			max_hp += int(b.get("max_hp", 0))
			max_qi += int(b.get("max_qi", 0))
			atk += int(b.get("atk", 0))
			def_stat += int(b.get("def", 0))
			spd += int(b.get("spd", 0))
			base_move += int(b.get("base_move", 0))
			init_atb += float(b.get("init_atb", 0.0))
			crit_rate += float(b.get("crit_rate", 0.0))
			crit_damage_mult += float(b.get("crit_damage_mult", 0.0))
			dodge_rate += float(b.get("dodge_rate", 0.0))
			combo_rate += float(b.get("combo_rate", 0.0))
			skill_mult_bonus += float(b.get("skill_mult_bonus", 0.0))
			front_dr_bonus += float(b.get("front_dr_bonus", 0.0))
			qi_cost_reduction += float(b.get("qi_cost_reduction", 0.0))
			crit_atb_bonus = maxi(crit_atb_bonus, int(b.get("crit_atb_bonus", 0)))
			kill_atb_refund = maxi(kill_atb_refund, int(b.get("kill_atb_refund", 0)))

	# 4. 跨脉冲突耗气惩罚 vs 归元调和与阴脉减耗
	var harmony := compute_internal_harmony()
	var qi_cost_mult := clampf(1.0 + float(harmony["qi_cost_penalty"]) - qi_cost_reduction, 0.70, 1.40)

	var neili := Ward.total_neili(neili_by_vein)
	var con := gs.get_attr_growth_above_base("constitution") if gs != null else 0

	return {
		"neili": int(neili["value"]),
		"neili_vein": str(neili["vein"]),
		"ward_regen": Ward.REGEN + Ward.REGEN_PER_CON * float(con),
		"max_hp": max_hp,
		"max_qi": max_qi,
		"atk": atk,
		"def_stat": def_stat,
		"spd": spd,
		"base_move": base_move,
		"init_atb": minf(BattleUnit.ATB_MAX, init_atb),
		"crit_rate": clampf(crit_rate, 0.0, 0.75),
		"crit_damage_mult": crit_damage_mult,
		"dodge_rate": clampf(dodge_rate, 0.0, 0.55),
		"combo_rate": clampf(combo_rate, 0.0, 0.65),
		"skill_mult_bonus": skill_mult_bonus,
		"front_dr_bonus": clampf(front_dr_bonus, 0.0, 0.40),
		"qi_cost_mult": qi_cost_mult,
		"crit_atb_bonus": crit_atb_bonus,
		"kill_atb_refund": kill_atb_refund,
		"mp_efficiency_mult": mp_efficiency_mult,
		"qi_vein": get_primary_vein_id(),
		"harmony": harmony,
	}


func apply_to_battle_unit(unit: BattleUnit, p_game_state: GameStateStore = null) -> Dictionary:
	var gs := p_game_state if p_game_state != null else get_game_state()
	var stats := compute_derived_stats(gs)
	if unit == null:
		return stats
	if gs != null and gs.character_name != "":
		unit.unit_name = gs.character_name
	Ward.setup(unit, int(stats["neili"]), int(stats["neili"]), str(stats["neili_vein"]), float(stats["ward_regen"]))
	unit.max_hp = int(stats["max_hp"])
	unit.hp = unit.max_hp
	unit.max_qi = int(stats["max_qi"])
	unit.qi = unit.max_qi
	unit.atk = int(stats["atk"])
	unit.def_stat = int(stats["def_stat"])
	unit.spd = int(stats["spd"])
	unit.base_move = int(stats["base_move"])
	unit.atb = minf(BattleUnit.ATB_MAX, float(stats["init_atb"]))
	unit.qi_vein = str(stats["qi_vein"])
	unit.crit_rate = float(stats["crit_rate"])
	unit.crit_damage_mult = float(stats["crit_damage_mult"])
	unit.dodge_rate = float(stats["dodge_rate"])
	unit.combo_rate = float(stats["combo_rate"])
	unit.qi_cost_mult = float(stats["qi_cost_mult"])
	unit.skill_mult_bonus = float(stats["skill_mult_bonus"])
	unit.front_dr_bonus = float(stats["front_dr_bonus"])
	unit.crit_atb_bonus = float(stats["crit_atb_bonus"])
	unit.kill_atb_refund = float(stats["kill_atb_refund"])
	return stats


## 将当前主修脉系同步至 QiAuraVFX（五脉低饱和国风斗气视觉预设）
func sync_qi_aura_vfx(vfx: QiAuraVFX, immediate: bool = false) -> bool:
	if vfx == null:
		return false
	return vfx.apply_vein_preset(get_primary_vein_id(), immediate)


# ------------------------------------------------------------------ 存档导入导出（供 GameState SaveSlotData 调用）
func export_state() -> Dictionary:
	var preset_dicts: Array[Dictionary] = []
	for p in presets:
		if p != null:
			preset_dicts.append(p.to_dict())
	return {
		"martial_points": martial_points,
		"bonus_meridian_points": bonus_meridian_points,
		"learned_internal_ranks": learned_internal_ranks.duplicate(true),
		"learned_skill_ranks": learned_skill_ranks.duplicate(true),
		"primary_internal_id": primary_internal_id,
		"sub_internal_ids": sub_internal_ids.duplicate(),
		"equipped_skill_ids": equipped_skill_ids.duplicate(),
		"meridian_unlocked_counts": meridian_unlocked_counts.duplicate(true),
		"presets": preset_dicts,
		"active_preset_index": active_preset_index,
		"has_player_modified_growth": has_player_modified_growth,
	}


func import_state(raw: Dictionary) -> bool:
	if raw.is_empty():
		return false
	if raw.has("martial_points"):
		martial_points = maxi(0, int(raw.get("martial_points", 0)))
	bonus_meridian_points = maxi(0, int(raw.get("bonus_meridian_points", 0)))

	learned_internal_ranks.clear()
	if raw.get("learned_internal_ranks") is Dictionary:
		var ir: Dictionary = raw["learned_internal_ranks"]
		for k in ir.keys():
			if internal_arts_by_id.has(str(k)):
				learned_internal_ranks[str(k)] = clampi(int(ir[k]), 1, MAX_RANK)

	learned_skill_ranks.clear()
	if raw.get("learned_skill_ranks") is Dictionary:
		var sr: Dictionary = raw["learned_skill_ranks"]
		for k in sr.keys():
			if skills_by_id.has(str(k)):
				learned_skill_ranks[str(k)] = clampi(int(sr[k]), 1, MAX_RANK)

	# 空串是正常值：还没学心法就存的档。记录的主修对不上时，退回已学的第一门
	primary_internal_id = str(raw.get("primary_internal_id", ""))
	if not learned_internal_ranks.has(primary_internal_id):
		primary_internal_id = ""
		for aid in internal_art_order:
			if learned_internal_ranks.has(aid):
				primary_internal_id = aid
				break

	sub_internal_ids.clear()
	for s in raw.get("sub_internal_ids", []):
		var sid := str(s)
		if sid != primary_internal_id and learned_internal_ranks.has(sid) and not sub_internal_ids.has(sid):
			if sub_internal_ids.size() < MAX_SUB_INTERNALS:
				sub_internal_ids.append(sid)

	equipped_skill_ids.clear()
	for k in raw.get("equipped_skill_ids", []):
		if learned_skill_ranks.has(str(k)):
			equipped_skill_ids.append(str(k))
	_tidy_loadout()

	for mid in MERIDIAN_ORDER:
		meridian_unlocked_counts[mid] = 0
	if raw.get("meridian_unlocked_counts") is Dictionary:
		var mc: Dictionary = raw["meridian_unlocked_counts"]
		for mid in MERIDIAN_ORDER:
			var want := maxi(0, int(mc.get(mid, 0)))
			for _i in range(want):
				var nxt := get_meridian_next_node(mid)
				if nxt.is_empty():
					break
				if get_available_meridian_points() < int(nxt.get("cost", 1)):
					break
				meridian_unlocked_counts[mid] = int(meridian_unlocked_counts[mid]) + 1

	presets.clear()
	for pd in raw.get("presets", []):
		if pd is Dictionary:
			presets.append(MeridianProfile.from_dict(pd as Dictionary))
	if presets.size() < PRESET_SLOT_COUNT:
		_init_blank_presets()

	active_preset_index = clampi(int(raw.get("active_preset_index", 0)), 0, presets.size() - 1)
	has_player_modified_growth = bool(raw.get("has_player_modified_growth", false))
	primary_vein_changed.emit(get_primary_vein_id(), primary_internal_id)
	growth_changed.emit()
	return true
