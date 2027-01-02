class_name SectManager
extends Node

## 通用门派框架（看板 #11，规格见 STORY_OUTLINE.md 第 1 节、SYSTEMS_PLAN.md 2.2）。
##
## 一条门派生命周期：入山 → 拜师考核 → 拜师（外门）→ 师门日常 / 守门规 / 积声望 → 晋升
## → 门派剧情分歧（昌盛 / 衰落）→ 合法出师；或触犯死律 / 私投他派 → 叛师（声望清零、敌对、追杀、赎罪）。
##
## 所有门派差异（门槛、阶位、门规、日常池、剧情、出师条件、赎罪方式）都来自 data/sects.json，
## 本脚本不出现任何具体门派名。玩家状态通过鸭子类型读写（接口见 SectPlayerProfile），
## 正式游戏里绑定 #10 的 GameState，门禁里可以绑定干净的 SectPlayerProfile。

signal sect_joined(sect_id: String)
signal sect_left(sect_id: String, reason: String)
signal rank_changed(sect_id: String, rank_id: String)
signal renown_changed(sect_id: String, renown: int)
signal rule_violated(sect_id: String, rule_id: String, result: Dictionary)
signal dailies_dispatched(sect_id: String, daily_ids: Array)
signal daily_completed(sect_id: String, daily_id: String, rewards: Dictionary)
signal fortune_changed(sect_id: String, fortune: String)
signal graduated(sect_id: String)
signal betrayed(sect_id: String, reason: String)
signal atoned(sect_id: String, method_id: String)
signal hunt_ended(sect_id: String, reason: String)

const DATA_PATH := "res://data/sects.json"
const SUPPORTED_SCHEMA := 2
## 旧存档（任务 #57 之前）：门忠和支持度分开记，读入时换算成声望
const LEGACY_SAVE_SCHEMA := 1
## 存档版本：4 起门派按月过日子（任务 #109），一回差事一个月。3 是按旬过（任务 #101），1、2 里的日子是一季三十天、一天派一回差事
const SAVE_SCHEMA := 4
const START_MONTH := 3 # 新开的一局从头一年四月起，按月数是第 3 个（正月是 0）

const STATUS_NONE := "none"
const STATUS_MEMBER := "member"
const STATUS_GRADUATED := "graduated"
const STATUS_BETRAYED := "betrayed"
const STATUS_EXPELLED := "expelled"

const FORTUNE_NEUTRAL := "neutral"
const FORTUNE_PROSPER := "prosper"
const FORTUNE_DECLINE := "decline"

const VALID_STANCES: Array[String] = ["gangzheng", "renshan", "zhongyong", "panni", "weiwo"]
const VALID_GENDERS: Array[String] = ["male", "female"]
const VALID_SEVERITIES: Array[String] = ["minor", "major", "death"]
const VALID_FORTUNES: Array[String] = ["neutral", "prosper", "decline"]
const VALID_STATUSES: Array[String] = ["none", "member", "graduated", "betrayed", "expelled"]
# 与 GameState.advance_day() 的江湖年历一致
const CALENDAR_DAYS_PER_SEASON := GameStateStore.DAYS_PER_SEASON
const DAYS_PER_MONTH := GameStateStore.DAYS_PER_MONTH
const DAYS_PER_XUN := 10 # 只在换算旧存档时用
const CALENDAR_SEASONS_PER_YEAR := 4

var schema_version: int = 0
var sects_by_id: Dictionary = {} # sect_id -> SectData
var sect_order: Array[String] = []

# 全局刻度（config 段）
var renown_tiers: Array[Dictionary] = [] # [{pct, label, unlocks}]，按 pct 升序
var renown_cap_by_fortune: Dictionary = {FORTUNE_NEUTRAL: 80, FORTUNE_PROSPER: 100, FORTUNE_DECLINE: 60}
var prosper_gain_mult: float = 1.25
var join_initial_renown: int = 20
var betrayal_affinity: int = -80
var expel_affinity: int = -40

var saved_today: int = 1 # 刚读进来的存档里，换算以前的今天
var current_day: int = 1
var _raw_duplicate_ids: Array[String] = []
var player_state: Object = null
var martial_sink: Object = null # 带 add_martial_points(delta) 的对象（#10 的 MartialMeridianSystem）

# sect_id -> 运行时状态，见 _new_state()
var states: Dictionary = {}


func _init() -> void:
	player_state = SectPlayerProfile.new()


# ------------------------------------------------------------------ 数据

func load_data(path: String = DATA_PATH) -> bool:
	if not FileAccess.file_exists(path):
		push_error("[SectManager] 找不到门派数据：%s" % path)
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("[SectManager] 门派数据不是 JSON 对象：%s" % path)
		return false
	return load_from_dict(parsed)


func load_from_dict(root: Dictionary) -> bool:
	schema_version = int(root.get("schema_version", 0))
	sects_by_id.clear()
	sect_order.clear()
	renown_tiers.clear()

	var cfg: Dictionary = root.get("config", {})
	for t in cfg.get("renown_tiers", []):
		renown_tiers.append((t as Dictionary).duplicate(true))
	renown_tiers.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("pct", 0)) < int(b.get("pct", 0)))
	var caps: Dictionary = cfg.get("renown_cap", {})
	for k in [FORTUNE_NEUTRAL, FORTUNE_PROSPER, FORTUNE_DECLINE]:
		if caps.has(k):
			renown_cap_by_fortune[k] = int(caps[k])
	prosper_gain_mult = float(cfg.get("prosper_gain_mult", prosper_gain_mult))
	join_initial_renown = int(cfg.get("join_initial_renown", join_initial_renown))
	betrayal_affinity = int(cfg.get("betrayal_affinity", betrayal_affinity))
	expel_affinity = int(cfg.get("expel_affinity", expel_affinity))

	_raw_duplicate_ids.clear()
	for sd in root.get("sects", []):
		var s := SectData.from_dict(sd)
		if s.sect_id == "" or sects_by_id.has(s.sect_id):
			_raw_duplicate_ids.append(s.sect_id)
			continue
		sects_by_id[s.sect_id] = s
		sect_order.append(s.sect_id)
	reset_states()
	return not sects_by_id.is_empty()


func validate_data() -> Array[String]:
	var errs: Array[String] = []
	if schema_version != SUPPORTED_SCHEMA:
		errs.append("schema_version=%d，应为 %d" % [schema_version, SUPPORTED_SCHEMA])
	if renown_tiers.size() != 5:
		errs.append("renown_tiers 应为 5 档，实际 %d" % renown_tiers.size())
	var expect_pct := [20, 40, 60, 80, 100]
	for i in mini(renown_tiers.size(), 5):
		if int(renown_tiers[i].get("pct", 0)) != expect_pct[i]:
			errs.append("renown_tiers[%d].pct 应为 %d" % [i, expect_pct[i]])
	var cap_n := int(renown_cap_by_fortune[FORTUNE_NEUTRAL])
	var cap_p := int(renown_cap_by_fortune[FORTUNE_PROSPER])
	var cap_d := int(renown_cap_by_fortune[FORTUNE_DECLINE])
	if not (cap_d < cap_n and cap_n <= cap_p and cap_p == 100):
		errs.append("renown_cap 应满足 decline < neutral <= prosper = 100")
	var tier_pcts: Array[int] = []
	var tier_unlocks: Array[String] = []
	for t in renown_tiers:
		tier_pcts.append(int(t.get("pct", 0)))
		for u in t.get("unlocks", []):
			if tier_unlocks.has(str(u)):
				errs.append("renown_tiers 特权 %s 重复" % u)
			tier_unlocks.append(str(u))
	if not _raw_duplicate_ids.is_empty():
		errs.append("门派 id 重复或为空：%s" % str(_raw_duplicate_ids))
	for sid in sect_order:
		var s: SectData = sects_by_id[sid]
		var p := "sect[%s]" % sid
		if s.display_name == "":
			errs.append(p + " 缺 name")
		if s.entry_max_morality < s.entry_min_morality or s.join_max_morality < s.join_min_morality:
			errs.append(p + " 善恶门槛上下限颠倒")
		if s.join_min_morality < s.entry_min_morality:
			errs.append(p + " join_min_morality 不能低于 entry_min_morality")
		if s.join_max_morality > s.entry_max_morality:
			errs.append(p + " join_max_morality 不能高于 entry_max_morality")
		if s.allowed_genders.is_empty():
			errs.append(p + " allowed_genders 为空，任何人都拜不了师")
		if s.daily_slots_per_month <= 0:
			errs.append(p + " daily_slots_per_month 必须大于 0")
		if s.arc_min_renown > cap_n:
			errs.append(p + " 剧情触发声望高于中性上限，剧情永远触发不了")
		for pk in s.privileges.keys():
			if tier_unlocks.has(str(pk)):
				errs.append(p + " 专属特权 %s 与通用特权重名" % pk)
			if not tier_pcts.has(int(s.privileges[pk])):
				errs.append(p + " 专属特权 %s 的档位 %d 不是 20/40/60/80/100" % [pk, int(s.privileges[pk])])
		var seen_ids: Dictionary = {}
		for rk in s.ranks:
			_check_dup(seen_ids, "rank:" + str(rk.get("id", "")), p, errs)
		for r in s.rules:
			_check_dup(seen_ids, "rule:" + r.rule_id, p, errs)
			for sp in r.suspend_privileges:
				if not tier_unlocks.has(sp) and not s.privileges.has(sp):
					errs.append(p + " 门规 %s 暂停了未定义的特权 %s" % [r.rule_id, sp])
		for dd in s.dailies:
			_check_dup(seen_ids, "daily:" + dd.daily_id, p, errs)
		for a in s.atonements:
			_check_dup(seen_ids, "atone:" + str(a.get("id", "")), p, errs)
		for st in s.forbidden_stances:
			if not VALID_STANCES.has(st):
				errs.append(p + " 未知立场 " + st)
		for gd in s.allowed_genders:
			if not VALID_GENDERS.has(gd):
				errs.append(p + " 未知性别 " + gd)
		if s.ranks.is_empty():
			errs.append(p + " 至少要有一个阶位")
		var last_renown := -1
		for rk in s.ranks:
			var ms := int(rk.get("min_renown", 0))
			if ms < last_renown:
				errs.append(p + " 阶位 min_renown 必须递增")
			last_renown = ms
		for r in s.rules:
			if not VALID_SEVERITIES.has(r.severity):
				errs.append(p + " 门规 %s severity 非法" % r.rule_id)
			if r.triggers.is_empty():
				errs.append(p + " 门规 %s 没有触发事件" % r.rule_id)
		if s.dailies.size() < 3:
			errs.append(p + " 师门日常至少 3 类（STORY_OUTLINE 第 2 节）")
		for dd in s.dailies:
			if dd.min_rank != "" and s.rank_index(dd.min_rank) < 0:
				errs.append(p + " 日常 %s 引用未知阶位 %s" % [dd.daily_id, dd.min_rank])
		for rk_ref in [s.arc_min_rank, s.graduation_min_rank]:
			if rk_ref != "" and s.rank_index(rk_ref) < 0:
				errs.append(p + " 引用未知阶位 " + rk_ref)
		if s.graduation_requires_arc and s.graduation_min_renown > cap_d:
			errs.append(p + " 出师声望要求高于衰落上限，衰落线将无法出师")
		if s.atonements.is_empty():
			errs.append(p + " 缺叛师赎罪方式")
	return errs


func _check_dup(seen: Dictionary, key: String, prefix: String, errs: Array[String]) -> void:
	if key.ends_with(":") or seen.has(key):
		errs.append(prefix + " id 重复或为空：" + key)
	seen[key] = true


func get_sect(sect_id: String) -> SectData:
	return sects_by_id.get(sect_id, null)


func reset_states() -> void:
	states.clear()
	for sid in sect_order:
		states[sid] = _new_state()
	sync_day_to_calendar()


## 门派日期以玩家的江湖年历为准（读档、重置后都要对齐，否则年历回退时门派时间会冻结）
func sync_day_to_calendar() -> void:
	if player_state == null:
		return
	var cal: Variant = player_state.get("world_calendar")
	if typeof(cal) == TYPE_DICTIONARY:
		current_day = calendar_to_day(cal)


## 存档读入用的安全转型：null / 数组 / 字典等非数值一律回退默认值，不让 int() 报错
static func to_int(v: Variant, default_val: int = 0) -> int:
	match typeof(v):
		TYPE_INT:
			return v
		TYPE_FLOAT:
			return _float_to_int(v, default_val)
		TYPE_BOOL:
			return 1 if v else 0
		TYPE_STRING, TYPE_STRING_NAME:
			var t := str(v)
			if t.is_valid_int() and t.lstrip("+-").length() <= 18:
				return t.to_int()
			if t.is_valid_float():
				return _float_to_int(t.to_float(), default_val)
	return default_val


## 坏档里的 NaN / 无穷 / 超出整数范围的数一律当默认值，免得溢出成极大值
static func _float_to_int(f: float, default_val: int) -> int:
	if not is_finite(f) or absf(f) > 9.0e15:
		return default_val
	return int(f)


static func to_float(v: Variant, default_val: float = 0.0) -> float:
	match typeof(v):
		TYPE_INT:
			return float(v)
		TYPE_FLOAT:
			return v if is_finite(v) else default_val
		TYPE_STRING, TYPE_STRING_NAME:
			if str(v).is_valid_float() and is_finite(str(v).to_float()):
				return str(v).to_float()
	return default_val


static func to_bool(v: Variant, default_val: bool = false) -> bool:
	match typeof(v):
		TYPE_BOOL:
			return v
		TYPE_INT:
			return v != 0
		TYPE_FLOAT:
			return v != 0.0 if is_finite(v) else default_val
	return default_val


func _new_state() -> Dictionary:
	return {
		"status": STATUS_NONE,
		"trial_passed": false,
		"rank": "",
		"master_id": "",
		"renown": 0.0,
		"fortune": FORTUNE_NEUTRAL,
		"arc_started": false,
		"arc_resolved": false,
		"affinity": 0,
		"hunted": false,
		"offense_counts": {},
		"suspensions": {}, # privilege -> 解禁日（不含）
		"confined_until": 0,
		"dispatch_day": -1,
		"dailies_today": [],
		"dailies_done": [],
		"dailies_recent": [], # 最近派过的差事（新的在后），派差时先避开它们
		"joined_day": 0,
		"scene_seed": 0, # 差事情景从第几个轮起
	}


func get_state(sect_id: String) -> Dictionary:
	return states.get(sect_id, {})


# ------------------------------------------------------------------ 玩家与时间

## 绑定玩家状态。传 null 时退回 SectPlayerProfile。玩家状态若带江湖年历（GameState.world_calendar /
## calendar_advanced），门派的日期就跟着年历走，不再单独计日。
func bind_player(state: Object, p_martial_sink: Object = null) -> void:
	if player_state != null and player_state.has_signal("calendar_advanced") and player_state.is_connected("calendar_advanced", _on_calendar_advanced):
		player_state.disconnect("calendar_advanced", _on_calendar_advanced)
	player_state = state if state != null else SectPlayerProfile.new()
	martial_sink = p_martial_sink
	sync_day_to_calendar()
	if player_state.has_signal("calendar_advanced"):
		player_state.connect("calendar_advanced", _on_calendar_advanced)


static func calendar_to_day(cal: Dictionary) -> int:
	var year := maxi(1, int(cal.get("year", 1)))
	var season := clampi(int(cal.get("season_index", 0)), 0, CALENDAR_SEASONS_PER_YEAR - 1)
	var day := clampi(int(cal.get("day", 1)), 1, CALENDAR_DAYS_PER_SEASON)
	return ((year - 1) * CALENDAR_SEASONS_PER_YEAR + season) * CALENDAR_DAYS_PER_SEASON + day


func _on_calendar_advanced(cal: Dictionary) -> void:
	var d := calendar_to_day(cal)
	if d > current_day:
		advance_day(d - current_day)


static func month_index(day: int) -> int:
	return floori((day - 1) / float(DAYS_PER_MONTH))


## 这一天是不是就在眼下这个月里。差事、赏赐、帮忙都按月算
func in_this_month(day: int) -> bool:
	return day >= 0 and month_index(day) == month_index(current_day)


## 下个月初一是第几天；多过几个月就往后数
func month_start(ahead: int = 1) -> int:
	return (month_index(current_day) + ahead) * DAYS_PER_MONTH + 1


## 入门以来过了几个月
func months_since_join(sect_id: String) -> int:
	return month_index(current_day) - month_index(int(states.get(sect_id, {}).get("joined_day", current_day)))


## 几天写成「一个月」「两个月」，不满一个月的零头也算一个月
static func months_text(days: int) -> String:
	const N := ["零", "一", "两", "三", "四", "五", "六", "七", "八", "九", "十"]
	var n := maxi(1, ceili(days / float(DAYS_PER_MONTH)))
	return (N[n] if n < N.size() else str(n)) + "个月"


func set_day(day: int) -> void:
	current_day = day


func advance_day(days: int = 1) -> void:
	current_day += maxi(0, days)
	for sid in sect_order:
		var st: Dictionary = states[sid]
		var sus: Dictionary = st["suspensions"]
		for k in sus.keys():
			if int(sus[k]) <= current_day:
				sus.erase(k)


func _p_get(key: String, default_val: Variant) -> Variant:
	if player_state == null:
		return default_val
	var v: Variant = player_state.get(key)
	return default_val if v == null else v


func _p_morality() -> int:
	return int(_p_get("morality", 0))


func _p_set_flag(key: String, value: Variant) -> void:
	if player_state != null and player_state.has_method("set_flag"):
		player_state.call("set_flag", key, value)


## 公共奖励只写一处：GameState 有 grant_rewards() 就走它（唯一真理源），否则分别加；
## 武学点优先写玩家状态，玩家状态没有这个接口时才交给 martial_sink，避免双写。
func _grant_public_rewards(rewards: Dictionary, source: String) -> void:
	var silver := int(rewards.get("silver", 0))
	var mp := int(rewards.get("martial_points", 0))
	var study := int(rewards.get("study", 0))
	if study > 0 and player_state.has_method("advance_knowledge_progressive"):
		player_state.call("advance_knowledge_progressive", GameStateStore.STUDY_KEY, study)
	if silver == 0 and mp == 0:
		return
	if player_state.has_method("grant_rewards"):
		player_state.call("grant_rewards", mp, silver, 0, source)
		return
	if silver != 0 and player_state.has_method("add_silver"):
		player_state.call("add_silver", silver)
	if mp != 0:
		if player_state.has_method("add_martial_points"):
			player_state.call("add_martial_points", mp)
		elif martial_sink != null and martial_sink.has_method("add_martial_points"):
			martial_sink.call("add_martial_points", mp)


# ------------------------------------------------------------------ 拜师双门槛

func can_enter(sect_id: String) -> Dictionary:
	var s := get_sect(sect_id)
	if s == null:
		return {"ok": false, "reason": "unknown_sect", "detail": sect_id}
	var st: Dictionary = states[sect_id]
	if st["status"] == STATUS_BETRAYED and st["hunted"]:
		return {"ok": false, "reason": "hunted", "detail": "%s 正在追杀叛徒，不得入山" % s.display_name}
	var m := _p_morality()
	if m < s.entry_min_morality or m > s.entry_max_morality:
		return {"ok": false, "reason": "entry_morality", "detail": "善恶 %+d 不在入山范围 [%+d, %+d]" % [m, s.entry_min_morality, s.entry_max_morality]}
	return {"ok": true, "reason": "ok", "detail": ""}


func check_join(sect_id: String) -> Dictionary:
	var s := get_sect(sect_id)
	if s == null:
		return {"ok": false, "reasons": ["unknown_sect"]}
	var reasons: Array[String] = []
	var enter := can_enter(sect_id)
	if not enter["ok"]:
		reasons.append(str(enter["reason"]))
	var st: Dictionary = states[sect_id]
	match str(st["status"]):
		STATUS_MEMBER:
			reasons.append("already_member")
		STATUS_GRADUATED:
			reasons.append("already_graduated")
		STATUS_BETRAYED:
			reasons.append("betrayed_this_sect")
		STATUS_EXPELLED:
			reasons.append("expelled_from_this_sect")
	var m := _p_morality()
	if m < s.join_min_morality or m > s.join_max_morality:
		reasons.append("join_morality")
	if s.forbidden_stances.has(str(_p_get("stance_id", ""))):
		reasons.append("stance_forbidden")
	if not s.allowed_genders.has(str(_p_get("gender", ""))):
		reasons.append("gender_restricted")
	if s.trial_required and not st["trial_passed"]:
		reasons.append("trial_not_passed")
	var other := home_sect_id() # 出师的也算有师父，别派只能去做客
	if other != "" and other != sect_id:
		reasons.append("member_of_other_sect")
	return {"ok": reasons.is_empty(), "reasons": reasons}


## 拜师考核通过（考核本身的演武 / 问答由门派内容实现，通过后调用这里）
func pass_trial(sect_id: String) -> bool:
	if get_sect(sect_id) == null or not can_enter(sect_id)["ok"]:
		return false
	states[sect_id]["trial_passed"] = true
	return true


func join_sect(sect_id: String) -> Dictionary:
	var chk := check_join(sect_id)
	if not chk["ok"]:
		return chk
	var s := get_sect(sect_id)
	var st: Dictionary = states[sect_id]
	st["status"] = STATUS_MEMBER
	st["rank"] = str(s.ranks[0].get("id", ""))
	st["renown"] = float(join_initial_renown)
	st["joined_day"] = current_day
	st["scene_seed"] = current_day
	st["affinity"] = maxi(int(st["affinity"]), 20)
	_p_set_flag("sect_%s_member" % sect_id, true)
	sect_joined.emit(sect_id)
	rank_changed.emit(sect_id, st["rank"])
	renown_changed.emit(sect_id, get_renown(sect_id))
	return chk


## 当前在籍（未出师、未叛出）的门派，同一时间只能有一个
func active_sect_id() -> String:
	for sid in sect_order:
		if states[sid]["status"] == STATUS_MEMBER:
			return sid
	return ""


## 玩家报得出口的师门：在籍的优先，没有就看出师的（出师不算离开师门）；叛出、被逐的不算，返回空串。
## 出师过好几派时按 sect_order 取第一个
func home_sect_id() -> String:
	var active := active_sect_id()
	if active != "":
		return active
	for sid in sect_order:
		if states[sid]["status"] == STATUS_GRADUATED:
			return sid
	return ""


## 同门换师：换到本门另一位师父名下，不算叛师
func change_master(sect_id: String, master_id: String) -> bool:
	if not is_member(sect_id):
		return false
	states[sect_id]["master_id"] = master_id
	return true


func is_member(sect_id: String) -> bool:
	return states.has(sect_id) and states[sect_id]["status"] == STATUS_MEMBER


# ------------------------------------------------------------------ 声望、阶位

func get_renown(sect_id: String) -> int:
	return int(floor(float(states.get(sect_id, {}).get("renown", 0.0)) + 0.0001))


func get_rank(sect_id: String) -> String:
	return str(states.get(sect_id, {}).get("rank", ""))


func get_fortune(sect_id: String) -> String:
	return str(states.get(sect_id, {}).get("fortune", FORTUNE_NEUTRAL))


func get_renown_cap(sect_id: String) -> int:
	return int(renown_cap_by_fortune.get(get_fortune(sect_id), 80))


func get_gain_mult(sect_id: String) -> float:
	return prosper_gain_mult if get_fortune(sect_id) == FORTUNE_PROSPER else 1.0


## 推升声望（师门日常、门派大比、地区助人任务都走这里），返回实际增加量
func grant_renown(sect_id: String, amount: int, _source: String = "") -> float:
	# 出师的人还算半个门里人，替山里出力照样涨声望
	if not is_member(sect_id) and get_state(sect_id).get("status", "") != STATUS_GRADUATED or amount == 0:
		return 0.0
	var st: Dictionary = states[sect_id]
	var before: float = st["renown"]
	var delta := float(amount) * (get_gain_mult(sect_id) if amount > 0 else 1.0)
	st["renown"] = clampf(before + delta, 0.0, float(get_renown_cap(sect_id)))
	renown_changed.emit(sect_id, get_renown(sect_id))
	return float(st["renown"]) - before


## 已解锁的声望档位（20/40/60/80/100）
func get_unlocked_tiers(sect_id: String) -> Array[int]:
	var out: Array[int] = []
	var sup := get_renown(sect_id)
	for t in renown_tiers:
		var pct := int(t.get("pct", 0))
		if sup >= pct and pct <= get_renown_cap(sect_id):
			out.append(pct)
	return out


## 某项门派特权当前能不能用：档位已解锁、没有被门规暂停、人还在门里（出师弟子保留特权）
func is_privilege_available(sect_id: String, privilege: String) -> bool:
	if not states.has(sect_id):
		return false
	var st: Dictionary = states[sect_id]
	if st["status"] != STATUS_MEMBER and st["status"] != STATUS_GRADUATED:
		return false
	if is_suspended(sect_id, privilege):
		return false
	var s := get_sect(sect_id)
	if s.privileges.has(privilege):
		return get_renown(sect_id) >= int(s.privileges[privilege])
	var unlocked := get_unlocked_tiers(sect_id)
	for t in renown_tiers:
		if unlocked.has(int(t.get("pct", 0))) and (t.get("unlocks", []) as Array).has(privilege):
			return true
	return false


func is_suspended(sect_id: String, privilege: String) -> bool:
	var sus: Dictionary = states.get(sect_id, {}).get("suspensions", {})
	return sus.has(privilege) and int(sus[privilege]) > current_day


func is_confined(sect_id: String) -> bool:
	return int(states.get(sect_id, {}).get("confined_until", 0)) > current_day


## 下一个阶位的配置，已是最高阶位返回空字典
func get_next_rank(sect_id: String) -> Dictionary:
	var s := get_sect(sect_id)
	if s == null:
		return {}
	var idx := s.rank_index(get_rank(sect_id))
	return s.ranks[idx + 1] if idx >= 0 and idx + 1 < s.ranks.size() else {}


func get_promotion_target(sect_id: String) -> String:
	if not is_member(sect_id):
		return ""
	var nxt := get_next_rank(sect_id)
	if nxt.is_empty():
		return ""
	if get_renown(sect_id) >= int(nxt.get("min_renown", 0)):
		return str(nxt.get("id", ""))
	return ""


## 晋升一级（门派大比 / 师父考校通过时调用），条件不够返回 false
func try_promote(sect_id: String) -> bool:
	var target := get_promotion_target(sect_id)
	if target == "":
		return false
	states[sect_id]["rank"] = target
	rank_changed.emit(sect_id, target)
	return true


func _rank_at_least(sect_id: String, rank_id: String) -> bool:
	if rank_id == "":
		return true
	var s := get_sect(sect_id)
	return s.rank_index(get_rank(sect_id)) >= s.rank_index(rank_id)


# ------------------------------------------------------------------ 师门日常派发

## 按月确定性派发差事：同一门派同一个月结果固定；只从当前阶位能领的日常里抽，
## 并先避开前三个月派过的（池子小就少避几个月，至少留够一个月的量），所以同一件最短隔四个月
func dispatch_dailies(sect_id: String) -> Array[String]:
	var out: Array[String] = []
	if not is_member(sect_id):
		return out
	var st: Dictionary = states[sect_id]
	if in_this_month(int(st["dispatch_day"])):
		for d in st["dailies_today"]:
			out.append(str(d))
		return out
	var s := get_sect(sect_id)
	var eligible: Array[String] = []
	for dd in s.dailies:
		if _rank_at_least(sect_id, dd.min_rank):
			eligible.append(dd.daily_id)
	var recent: Array = st["dailies_recent"]
	var avoid := clampi(eligible.size() - s.daily_offers_per_month, 0, s.daily_offers_per_month * 3)
	for i in range(maxi(0, recent.size() - avoid), recent.size()):
		eligible.erase(str(recent[i]))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s#%d" % [sect_id, month_index(current_day)])
	for i in range(eligible.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := eligible[i]
		eligible[i] = eligible[j]
		eligible[j] = tmp
	var n := mini(s.daily_offers_per_month, eligible.size())
	if not eligible.slice(0, n).any(func(id: String) -> bool: return s.get_daily(id).walk):
		# 抽到的全是坐着办的，换一件要出门走的进来：先从还没轮到的里头找，没有就挑隔得最久的那件
		var walks := (eligible.slice(n) as Array) + recent.filter(func(id: Variant) -> bool: return s.get_daily(str(id)) != null and _rank_at_least(sect_id, s.get_daily(str(id)).min_rank))
		var at := walks.find_custom(func(id: Variant) -> bool: return s.get_daily(str(id)).walk)
		if at >= 0 and n > 0:
			eligible[n - 1] = str(walks[at])
	for i in n:
		out.append(eligible[i])
	st["dispatch_day"] = current_day
	st["dailies_today"] = out.duplicate()
	st["dailies_done"] = []
	for id in out:
		recent.erase(id)
		recent.append(id)
	dailies_dispatched.emit(sect_id, out)
	return out


func complete_daily(sect_id: String, daily_id: String) -> Dictionary:
	if not is_member(sect_id):
		return {"ok": false, "reason": "not_member"}
	if is_confined(sect_id):
		return {"ok": false, "reason": "confined"}
	var st: Dictionary = states[sect_id]
	if not in_this_month(int(st["dispatch_day"])):
		dispatch_dailies(sect_id)
	if not (st["dailies_today"] as Array).has(daily_id):
		return {"ok": false, "reason": "not_dispatched_today"}
	if (st["dailies_done"] as Array).has(daily_id):
		return {"ok": false, "reason": "already_done"}
	if (st["dailies_done"] as Array).size() >= get_sect(sect_id).daily_slots_per_month:
		return {"ok": false, "reason": "month_full"}
	var dd := get_sect(sect_id).get_daily(daily_id)
	if dd == null:
		return {"ok": false, "reason": "unknown_daily"}
	(st["dailies_done"] as Array).append(daily_id)
	var gained := grant_renown(sect_id, dd.renown_gain, "daily:" + daily_id)
	var rewards := {
		"renown": gained,
		"silver": dd.silver,
		"martial_points": dd.martial_points,
		"study": dd.study,
	}
	_grant_public_rewards(rewards, "sect_daily:%s:%s" % [sect_id, daily_id])
	daily_completed.emit(sect_id, daily_id, rewards)
	return {"ok": true, "reason": "ok", "rewards": rewards}


# ------------------------------------------------------------------ 门规与受罚

## 上报一件江湖事（如 kill_innocent），所有在籍门派按各自门规处罚。返回每条触发的处罚结果
func report_deed(deed_tag: String) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	for sid in sect_order:
		if not is_member(sid):
			continue
		var s: SectData = sects_by_id[sid]
		for r in s.rules:
			if r.triggers.has(deed_tag):
				results.append(_apply_rule_penalty(sid, r))
				if not is_member(sid):
					break
	return results


func _apply_rule_penalty(sect_id: String, r: SectRuleData) -> Dictionary:
	var st: Dictionary = states[sect_id]
	var counts: Dictionary = st["offense_counts"]
	counts[r.rule_id] = int(counts.get(r.rule_id, 0)) + 1
	var res := {"sect_id": sect_id, "rule_id": r.rule_id, "severity": r.severity, "count": counts[r.rule_id], "outcome": "punished"}
	if r.severity == SectRuleData.SEVERITY_DEATH:
		betray(sect_id, "death_rule:" + r.rule_id)
		res["outcome"] = "betrayed"
	else:
		if r.renown_delta != 0:
			grant_renown(sect_id, r.renown_delta, "rule:" + r.rule_id)
		var sus: Dictionary = st["suspensions"]
		for p in r.suspend_privileges:
			sus[p] = maxi(int(sus.get(p, 0)), _penalty_until(r.suspend_days))
		if r.confine_days > 0:
			st["confined_until"] = maxi(int(st["confined_until"]), _penalty_until(r.confine_days))
			res["confine_place"] = r.confine_place
		if r.expel_after > 0 and int(counts[r.rule_id]) >= r.expel_after:
			_expel(sect_id, "repeat:" + r.rule_id)
			res["outcome"] = "expelled"
	rule_violated.emit(sect_id, r.rule_id, res)
	return res


## 罚期按整月算，到下个月或再下个月初一为止，免得差几天又要多坐一个月
func _penalty_until(days: int) -> int:
	return month_start(ceili(days / float(DAYS_PER_MONTH)))


func _expel(sect_id: String, reason: String) -> void:
	var st: Dictionary = states[sect_id]
	st["status"] = STATUS_EXPELLED
	st["affinity"] = mini(int(st["affinity"]), expel_affinity)
	_p_set_flag("sect_%s_member" % sect_id, false)
	_p_set_flag("sect_%s_expelled" % sect_id, true)
	sect_left.emit(sect_id, "expelled:" + reason)


# ------------------------------------------------------------------ 门派剧情与兴衰

func can_trigger_arc(sect_id: String) -> Dictionary:
	if not is_member(sect_id):
		return {"ok": false, "reason": "not_member"}
	var s := get_sect(sect_id)
	if states[sect_id]["arc_resolved"]:
		return {"ok": false, "reason": "arc_resolved"}
	if not _rank_at_least(sect_id, s.arc_min_rank):
		return {"ok": false, "reason": "rank_too_low"}
	if get_renown(sect_id) < s.arc_min_renown:
		return {"ok": false, "reason": "renown_too_low"}
	if months_since_join(sect_id) < s.arc_min_months:
		return {"ok": false, "reason": "too_soon"}
	return {"ok": true, "reason": "ok", "arc_id": s.arc_id}


## 开启门派剧情：满足 can_trigger_arc 时记下"已开启"。开启后剧情中途声望掉档（例如剧情里犯了门规）
## 也能正常落定结局，不会卡死在半路
func start_arc(sect_id: String) -> bool:
	if is_arc_started(sect_id):
		return true
	if not can_trigger_arc(sect_id)["ok"]:
		return false
	states[sect_id]["arc_started"] = true
	return true


func is_arc_started(sect_id: String) -> bool:
	return is_member(sect_id) and bool(states[sect_id].get("arc_started", false)) and not bool(states[sect_id]["arc_resolved"])


## 门派剧情结局落定：prosper 解锁 100 档且声望获取 +25%，decline 上限锁 60 档
func resolve_arc(sect_id: String, outcome: String) -> bool:
	if outcome != FORTUNE_PROSPER and outcome != FORTUNE_DECLINE:
		return false
	if not is_arc_started(sect_id) and not can_trigger_arc(sect_id)["ok"]:
		return false
	var s := get_sect(sect_id)
	var st: Dictionary = states[sect_id]
	st["arc_resolved"] = true
	st["arc_started"] = true
	st["fortune"] = outcome
	st["renown"] = minf(float(st["renown"]), float(get_renown_cap(sect_id)))
	for f in (s.arc_prosper_flags if outcome == FORTUNE_PROSPER else s.arc_decline_flags):
		_p_set_flag(f, true)
	_p_set_flag("sect_%s_fortune" % sect_id, outcome)
	fortune_changed.emit(sect_id, outcome)
	renown_changed.emit(sect_id, get_renown(sect_id))
	return true


# ------------------------------------------------------------------ 合法出师

## 出师要的那门心法练到了没有。没接武学系统（单跑门派规则）时不管
func graduation_art_ready(sect_id: String) -> bool:
	var s := get_sect(sect_id)
	return s.graduation_art == "" or martial_sink == null or not martial_sink.has_method("get_internal_rank") or int(martial_sink.call("get_internal_rank", s.graduation_art)) >= s.graduation_art_rank


func check_graduation(sect_id: String) -> Dictionary:
	if not is_member(sect_id):
		return {"ok": false, "reason": "not_member"}
	var s := get_sect(sect_id)
	if is_confined(sect_id):
		return {"ok": false, "reason": "confined"}
	if s.graduation_requires_arc and not states[sect_id]["arc_resolved"]:
		return {"ok": false, "reason": "arc_unresolved"}
	if not _rank_at_least(sect_id, s.graduation_min_rank):
		return {"ok": false, "reason": "rank_too_low"}
	if get_renown(sect_id) < s.graduation_min_renown:
		return {"ok": false, "reason": "renown_too_low"}
	if not graduation_art_ready(sect_id):
		return {"ok": false, "reason": "art_too_low"}
	return {"ok": true, "reason": "ok"}


## 出师大考结果：通过则合法下山，保留全部所学。一辈子只有一个师门，往后去别派只能做客（SectGuest）
func graduate(sect_id: String, exam_passed: bool) -> Dictionary:
	var chk := check_graduation(sect_id)
	if not chk["ok"]:
		return chk
	if not exam_passed:
		return {"ok": false, "reason": "exam_failed"}
	states[sect_id]["status"] = STATUS_GRADUATED
	_p_set_flag("sect_%s_member" % sect_id, false)
	_p_set_flag("sect_%s_graduated" % sect_id, true)
	graduated.emit(sect_id)
	sect_left.emit(sect_id, "graduated")
	return {"ok": true, "reason": "ok"}


# ------------------------------------------------------------------ 叛师与赎罪

## 强行叛师（触犯死律、私投他派或玩家主动叛出）：声望清零、原派敌对、执事追杀
func betray(sect_id: String, reason: String = "renounce") -> bool:
	if not is_member(sect_id):
		return false
	var st: Dictionary = states[sect_id]
	st["status"] = STATUS_BETRAYED
	st["renown"] = 0.0
	st["affinity"] = betrayal_affinity
	st["hunted"] = true
	st["dailies_today"] = []
	_p_set_flag("sect_%s_member" % sect_id, false)
	_p_set_flag("sect_%s_betrayed" % sect_id, true)
	_p_set_flag("sect_%s_hunting" % sect_id, true)
	renown_changed.emit(sect_id, 0)
	betrayed.emit(sect_id, reason)
	sect_left.emit(sect_id, "betrayed:" + reason)
	return true


## 私投他派：先按新门派的拜师门槛预检（忽略"已在别派"这一条），通过了才叛出原门派再拜入；
## 预检不过时原门派不受影响
func defect_to(new_sect_id: String) -> Dictionary:
	var cur := active_sect_id()
	if cur == "" or cur == new_sect_id:
		return {"ok": false, "reasons": ["no_current_sect"]}
	if get_sect(new_sect_id) == null:
		return {"ok": false, "reasons": ["unknown_sect"]}
	var pre := check_join(new_sect_id)
	var blocking: Array[String] = []
	for r in pre["reasons"]:
		if r != "member_of_other_sect":
			blocking.append(r)
	if not blocking.is_empty():
		return {"ok": false, "reasons": blocking}
	betray(cur, "defect:" + new_sect_id)
	return join_sect(new_sect_id)


## 赎罪平息追杀：缴纳赎罪银，或自废一门心法（requires_forfeit_art 的方式必须传入要废的心法 id，
## 且绑定的武学系统确认玩家会这门心法、属于本门内功脉；绑定的武学系统有 forget_internal_art 时当场废掉）。
## 原派仍敌对，不能回归
func atone(sect_id: String, method_id: String, forfeited_art_id: String = "") -> Dictionary:
	var s := get_sect(sect_id)
	if s == null or states[sect_id]["status"] != STATUS_BETRAYED or not states[sect_id]["hunted"]:
		return {"ok": false, "reason": "not_hunted"}
	var method: Dictionary = {}
	for a in s.atonements:
		if str(a.get("id", "")) == method_id:
			method = a
	if method.is_empty():
		return {"ok": false, "reason": "unknown_method"}
	if bool(method.get("requires_forfeit_art", false)):
		if forfeited_art_id == "":
			return {"ok": false, "reason": "forfeit_art_required"}
		var knows := true
		for src in [martial_sink, player_state]:
			if src != null and src.has_method("get_internal_rank"):
				knows = int(src.call("get_internal_rank", forfeited_art_id)) > 0
				break
		if not knows:
			return {"ok": false, "reason": "art_not_learned"}
		if s.vein != "" and martial_sink != null and martial_sink.has_method("get_internal_art_vein"):
			if str(martial_sink.call("get_internal_art_vein", forfeited_art_id)) != s.vein:
				return {"ok": false, "reason": "art_not_sect_vein"}
	var cost := int(method.get("silver", 0))
	if cost > 0:
		if player_state == null or not player_state.has_method("spend_silver") or not bool(player_state.call("spend_silver", cost)):
			return {"ok": false, "reason": "not_enough_silver"}
	if not bool(method.get("requires_forfeit_art", false)):
		forfeited_art_id = ""
	if forfeited_art_id != "" and martial_sink != null and martial_sink.has_method("forget_internal_art"):
		var fr: Variant = martial_sink.call("forget_internal_art", forfeited_art_id)
		if fr is Dictionary and not bool((fr as Dictionary).get("ok", false)):
			if cost > 0 and player_state.has_method("add_silver"):
				player_state.call("add_silver", cost)
			return {"ok": false, "reason": "forfeit_failed:" + str((fr as Dictionary).get("reason", ""))}
	states[sect_id]["hunted"] = false
	_p_set_flag("sect_%s_hunting" % sect_id, false)
	if forfeited_art_id != "":
		_p_set_flag("sect_%s_forfeited_art" % sect_id, forfeited_art_id)
	atoned.emit(sect_id, method_id)
	return {"ok": true, "reason": "ok", "method": method_id, "forfeited_art_id": forfeited_art_id}


## 追杀解除但不算赎罪（例如执法堂屡次拿人不成，任务 #27）：仍是叛徒，只是不再被追
func end_hunt(sect_id: String, reason: String = "gave_up") -> bool:
	if not states.has(sect_id) or states[sect_id]["status"] != STATUS_BETRAYED or not states[sect_id]["hunted"]:
		return false
	states[sect_id]["hunted"] = false
	_p_set_flag("sect_%s_hunting" % sect_id, false)
	hunt_ended.emit(sect_id, reason)
	return true


# ------------------------------------------------------------------ 存档

func export_state() -> Dictionary:
	return {"schema_version": SAVE_SCHEMA, "current_day": current_day, "states": states.duplicate(true)}


## 读档：先整体校验再替换，任何结构错误都返回 false 且不动当前状态；
## 数值统一转整型并钳制到合法范围（JSON 会把整数读成浮点），未知门派 / 日常 / 枚举值丢弃或回退默认
func import_state(d: Dictionary) -> bool:
	var ver := to_int(d.get("schema_version", 0))
	if ver < LEGACY_SAVE_SCHEMA or ver > SAVE_SCHEMA:
		return false
	var saved: Variant = d.get("states", null)
	if typeof(saved) != TYPE_DICTIONARY:
		return false
	var new_states: Dictionary = {}
	for sid in sect_order:
		new_states[sid] = _new_state()
	for sid in (saved as Dictionary).keys():
		if not new_states.has(sid):
			continue
		var raw: Variant = saved[sid]
		if typeof(raw) != TYPE_DICTIONARY:
			return false
		new_states[sid] = _sanitize_state(str(sid), _upgrade_legacy_state(raw) if ver == LEGACY_SAVE_SCHEMA else raw)
	current_day = maxi(1, to_int(d.get("current_day", 1), 1))
	states = new_states
	saved_today = current_day
	sync_day_to_calendar()
	if ver < SAVE_SCHEMA:
		_upgrade_clock(DAYS_PER_XUN if ver == SAVE_SCHEMA - 1 else 1)
	return true


## 旧存档里的一个日子换到按月过：过去的每一回（turn 天，一旬或者一天）当作一个月，还没到的落在往后哪个月初一
func upgrade_day(day: int, turn: int) -> int:
	if day <= 0:
		return day
	if day > saved_today:
		return month_start(ceili((day - saved_today) / float(DAYS_PER_XUN)))
	return current_day - (floori((saved_today - 1) / float(turn)) - floori((day - 1) / float(turn))) * DAYS_PER_MONTH


## 旧存档：过了几回就算入门几个月，走到大典的补足七个月，免得声望早够了还要重等。
## 年历跟着往后拨到该到的月份（只往后不往前），山上的季节才对得上；然后日子逐个换算
func _upgrade_clock(turn: int) -> void:
	var earned := {}
	var ahead := 0
	for sid: String in sect_order:
		var st: Dictionary = states[sid]
		var just_joined: bool = int(st["joined_day"]) == saved_today and not st["arc_started"] and not st["arc_resolved"] # 头一夜还没过，次日清晨的事还等着他
		if st["status"] != STATUS_MEMBER or just_joined:
			continue
		earned[sid] = _earned_months(sid, turn)
		ahead = maxi(ahead, START_MONTH + int(earned[sid]) - month_index(current_day))
	if ahead > 0 and player_state != null and player_state.has_method("advance_day"):
		player_state.call("advance_day", ahead * DAYS_PER_MONTH, false)
		sync_day_to_calendar()
	for sid: String in sect_order:
		var st: Dictionary = states[sid]
		for key in ["dispatch_day", "confined_until", "joined_day"]:
			st[key] = upgrade_day(int(st[key]), turn)
		st["dispatch_day"] = maxi(-1, int(st["dispatch_day"]))
		for k in (st["suspensions"] as Dictionary).keys():
			st["suspensions"][k] = upgrade_day(int(st["suspensions"][k]), turn)
		if earned.has(sid):
			# 至少算昨天入门的：头一夜早过完了，别又当成刚拜师
			st["joined_day"] = mini(int(st["joined_day"]), current_day - maxi(1, int(earned[sid]) * DAYS_PER_MONTH))


func _earned_months(sect_id: String, turn: int) -> int:
	var st: Dictionary = states[sect_id]
	var s := get_sect(sect_id)
	if st["arc_resolved"]:
		return s.arc_min_months + 1
	if st["arc_started"]:
		return s.arc_min_months
	var turns := floori((saved_today - 1) / float(turn)) - floori((int(st["joined_day"]) - 1) / float(turn))
	if turn == 1: # 那时候一天一回，几天就能攒够声望：按声望走到哪了算
		var span := float(maxi(1, s.arc_min_renown - join_initial_renown))
		turns = roundi(clampf((float(st["renown"]) - join_initial_renown) / span, 0.0, 1.0) * s.arc_min_months)
	return clampi(turns, 0, s.arc_min_months)


## 旧存档换算：晋升、大典、出师、特权以前都看支持度，所以声望直接取支持度，已经解锁的不会丢；
## 门忠不再单独记。叛出的门派以前只清门忠，现在声望一并清零
func _upgrade_legacy_state(raw: Dictionary) -> Dictionary:
	var out := raw.duplicate(true)
	out["renown"] = 0.0 if str(raw.get("status", "")) == STATUS_BETRAYED else to_float(raw.get("support", 0.0))
	if raw.get("dailies_today") is Array:
		out["dailies_recent"] = (raw["dailies_today"] as Array).duplicate() # 旧档没记派过什么，至少明天别撞今天的
	return out


func _sanitize_state(sect_id: String, raw: Dictionary) -> Dictionary:
	var s := get_sect(sect_id)
	var st := _new_state()
	var status := str(raw.get("status", STATUS_NONE))
	st["status"] = status if VALID_STATUSES.has(status) else STATUS_NONE
	st["trial_passed"] = to_bool(raw.get("trial_passed", false))
	var rank := str(raw.get("rank", ""))
	st["rank"] = rank if s.rank_index(rank) >= 0 else (str(s.ranks[0].get("id", "")) if st["status"] == STATUS_MEMBER else "")
	st["master_id"] = str(raw.get("master_id", ""))
	var fortune := str(raw.get("fortune", FORTUNE_NEUTRAL))
	st["fortune"] = fortune if VALID_FORTUNES.has(fortune) else FORTUNE_NEUTRAL
	st["arc_resolved"] = to_bool(raw.get("arc_resolved", false)) and st["fortune"] != FORTUNE_NEUTRAL
	if not st["arc_resolved"]:
		st["fortune"] = FORTUNE_NEUTRAL
	st["arc_started"] = (to_bool(raw.get("arc_started", false)) or st["arc_resolved"]) and st["status"] != STATUS_NONE
	st["renown"] = clampf(to_float(raw.get("renown", 0.0)), 0.0, float(renown_cap_by_fortune.get(st["fortune"], 80)))
	st["affinity"] = clampi(to_int(raw.get("affinity", 0), 0), -100, 100)
	st["hunted"] = to_bool(raw.get("hunted", false)) and st["status"] == STATUS_BETRAYED
	var counts: Dictionary = {}
	var raw_counts: Variant = raw.get("offense_counts", {})
	if typeof(raw_counts) == TYPE_DICTIONARY:
		for k in raw_counts.keys():
			if s.get_rule(str(k)) != null:
				counts[str(k)] = maxi(0, to_int(raw_counts[k]))
	st["offense_counts"] = counts
	var sus: Dictionary = {}
	var raw_sus: Variant = raw.get("suspensions", {})
	if typeof(raw_sus) == TYPE_DICTIONARY:
		for k in raw_sus.keys():
			sus[str(k)] = to_int(raw_sus[k])
	st["suspensions"] = sus
	st["confined_until"] = to_int(raw.get("confined_until", 0), 0)
	st["dispatch_day"] = to_int(raw.get("dispatch_day", -1), -1)
	st["joined_day"] = to_int(raw.get("joined_day", 0), 0)
	st["scene_seed"] = to_int(raw.get("scene_seed", raw.get("joined_day", 0)), 0)
	for key in ["dailies_today", "dailies_done", "dailies_recent"]:
		var ids: Array = []
		var raw_ids: Variant = raw.get(key, [])
		if typeof(raw_ids) == TYPE_ARRAY:
			for id in raw_ids:
				if s.get_daily(str(id)) != null:
					ids.append(str(id))
		st[key] = ids
	return st
