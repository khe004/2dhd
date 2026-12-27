class_name SectData
extends Resource

## 单个门派的静态配置（看板 #11）。全部来自 data/sects.json，框架代码里不出现任何具体门派名。

@export var sect_id: String = ""
@export var display_name: String = ""
@export var region_id: String = ""
@export var vein: String = "" # 本门主修脉系：jingang / jinglei / xuanyin / chunyang / guiyuan

# 拜师双门槛（SYSTEMS_PLAN.md 2.2）
@export var entry_min_morality: int = -100
@export var entry_max_morality: int = 100
@export var join_min_morality: int = -100
@export var join_max_morality: int = 100
@export var forbidden_stances: PackedStringArray = PackedStringArray()
@export var allowed_genders: PackedStringArray = PackedStringArray(["male", "female"])
@export var trial_required: bool = true
@export var trial_label: String = ""

# 本门专属特权：privilege -> 需要的声望档位（20/40/60/80/100），如丹房、高阶心法研习。
# 和 config.renown_tiers 的通用特权一起，都可以被门规暂停。
@export var privileges: Dictionary = {}

# 身份阶位，按顺序从低到高：[{id, label, min_renown}]
@export var ranks: Array[Dictionary] = []

@export var rules: Array[SectRuleData] = []

@export var daily_slots_per_month: int = 2 # 一个月办几件
@export var daily_offers_per_month: int = 2 # 摆出来几件让人挑，不少于要办的
@export var dailies: Array[SectDailyData] = []

# 门派剧情（兴衰分歧点）
@export var arc_id: String = ""
@export var arc_label: String = ""
@export var arc_min_rank: String = ""
@export var arc_min_renown: int = 0
@export var arc_min_months: int = 0 # 入门满几个月才办
@export var arc_prosper_flags: PackedStringArray = PackedStringArray()
@export var arc_decline_flags: PackedStringArray = PackedStringArray()

# 合法出师
@export var graduation_min_rank: String = ""
@export var graduation_min_renown: int = 0
@export var graduation_art: String = "" # 出师还要哪门心法练到几重，空着是没有这一条
@export var graduation_art_rank: int = 0
@export var graduation_requires_arc: bool = true
@export var graduation_exam_label: String = ""

# 叛师后的赎罪方式：[{id, label, silver?}]
@export var atonements: Array[Dictionary] = []


static func from_dict(d: Dictionary) -> SectData:
	var s := SectData.new()
	s.sect_id = str(d.get("id", ""))
	s.display_name = str(d.get("name", ""))
	s.region_id = str(d.get("region_id", ""))
	s.vein = str(d.get("vein", ""))

	var g: Dictionary = d.get("gates", {})
	s.entry_min_morality = int(g.get("entry_min_morality", -100))
	s.entry_max_morality = int(g.get("entry_max_morality", 100))
	s.join_min_morality = int(g.get("join_min_morality", -100))
	s.join_max_morality = int(g.get("join_max_morality", 100))
	s.forbidden_stances = PackedStringArray(g.get("forbidden_stances", []))
	s.allowed_genders = PackedStringArray(g.get("allowed_genders", ["male", "female"]))
	s.trial_required = bool(g.get("trial_required", true))
	s.trial_label = str(g.get("trial_label", ""))

	var pv: Dictionary = d.get("privileges", {})
	for k in pv.keys():
		s.privileges[str(k)] = int(pv[k])
	for rk in d.get("ranks", []):
		s.ranks.append((rk as Dictionary).duplicate(true))
	for rd in d.get("rules", []):
		s.rules.append(SectRuleData.from_dict(rd))

	var dl: Dictionary = d.get("dailies", {})
	s.daily_slots_per_month = int(dl.get("slots_per_month", 2))
	s.daily_offers_per_month = maxi(s.daily_slots_per_month, int(dl.get("offers_per_month", 0)))
	for dd in dl.get("pool", []):
		s.dailies.append(SectDailyData.from_dict(dd))

	var arc: Dictionary = d.get("arc", {})
	s.arc_id = str(arc.get("id", ""))
	s.arc_label = str(arc.get("label", ""))
	s.arc_min_rank = str(arc.get("min_rank", ""))
	s.arc_min_renown = int(arc.get("min_renown", 0))
	s.arc_min_months = int(arc.get("min_months", 0))
	s.arc_prosper_flags = PackedStringArray(arc.get("prosper_flags", []))
	s.arc_decline_flags = PackedStringArray(arc.get("decline_flags", []))

	var gr: Dictionary = d.get("graduation", {})
	s.graduation_min_rank = str(gr.get("min_rank", ""))
	s.graduation_min_renown = int(gr.get("min_renown", 0))
	s.graduation_art = str((gr.get("need_art", ["", 0]) as Array)[0])
	s.graduation_art_rank = int((gr.get("need_art", ["", 0]) as Array)[1])
	s.graduation_requires_arc = bool(gr.get("requires_arc_resolved", true))
	s.graduation_exam_label = str(gr.get("exam_label", ""))

	var bt: Dictionary = d.get("betrayal", {})
	for a in bt.get("atonement", []):
		s.atonements.append((a as Dictionary).duplicate(true))
	return s


func rank_index(rank_id: String) -> int:
	for i in ranks.size():
		if str(ranks[i].get("id", "")) == rank_id:
			return i
	return -1


func get_rule(rule_id: String) -> SectRuleData:
	for r in rules:
		if r.rule_id == rule_id:
			return r
	return null


func get_daily(daily_id: String) -> SectDailyData:
	for dd in dailies:
		if dd.daily_id == daily_id:
			return dd
	return null
