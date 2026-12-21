class_name SectManager
extends Node

## 通用门派框架（看板 #11，规格见 STORY_OUTLINE.md 第 1 节、SYSTEMS_PLAN.md 2.2）。
##
## 一条门派生命周期：入山 → 拜师考核 → 拜师（外门）→ 师门日常 / 守门规 / 积门忠与支持度 → 晋升
## → 门派剧情分歧（昌盛 / 衰落）→ 合法出师；或触犯死律 / 私投他派 → 叛师（门忠清零、敌对、追杀、赎罪）。
##
## 所有门派差异（门槛、阶位、门规、日常池、剧情、出师条件、赎罪方式）都来自 data/sects.json，
## 本脚本不出现任何具体门派名。玩家状态通过鸭子类型读写（接口见 SectPlayerProfile），
## 正式游戏里绑定 #10 的 GameState，门禁里可以绑定干净的 SectPlayerProfile。

signal sect_joined(sect_id: String)
signal sect_left(sect_id: String, reason: String)
signal rank_changed(sect_id: String, rank_id: String)
signal support_changed(sect_id: String, support: int)
signal loyalty_changed(sect_id: String, loyalty: int)
signal rule_violated(sect_id: String, rule_id: String, result: Dictionary)
signal dailies_dispatched(sect_id: String, daily_ids: Array)
signal daily_completed(sect_id: String, daily_id: String, rewards: Dictionary)
signal fortune_changed(sect_id: String, fortune: String)
signal graduated(sect_id: String)
signal betrayed(sect_id: String, reason: String)
signal atoned(sect_id: String, method_id: String)

const DATA_PATH := "res://data/sects.json"
const SUPPORTED_SCHEMA := 1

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

var schema_version: int = 0
var sects_by_id: Dictionary = {} # sect_id -> SectData
var sect_order: Array[String] = []

# 全局刻度（config 段）
var support_tiers: Array[Dictionary] = [] # [{pct, label, unlocks}]，按 pct 升序
var support_cap_by_fortune: Dictionary = {FORTUNE_NEUTRAL: 80, FORTUNE_PROSPER: 100, FORTUNE_DECLINE: 60}
var prosper_gain_mult: float = 1.25
var join_initial_support: int = 20
var join_initial_loyalty: int = 10
var max_loyalty: int = 100
var betrayal_affinity: int = -80
var expel_affinity: int = -40

var current_day: int = 1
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
	support_tiers.clear()

	var cfg: Dictionary = root.get("config", {})
	for t in cfg.get("support_tiers", []):
		support_tiers.append((t as Dictionary).duplicate(true))
	support_tiers.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("pct", 0)) < int(b.get("pct", 0)))
	var caps: Dictionary = cfg.get("support_cap", {})
	for k in [FORTUNE_NEUTRAL, FORTUNE_PROSPER, FORTUNE_DECLINE]:
		if caps.has(k):
			support_cap_by_fortune[k] = int(caps[k])
	prosper_gain_mult = float(cfg.get("prosper_gain_mult", prosper_gain_mult))
	join_initial_support = int(cfg.get("join_initial_support", join_initial_support))
	join_initial_loyalty = int(cfg.get("join_initial_loyalty", join_initial_loyalty))
	max_loyalty = int(cfg.get("max_loyalty", max_loyalty))
	betrayal_affinity = int(cfg.get("betrayal_affinity", betrayal_affinity))
	expel_affinity = int(cfg.get("expel_affinity", expel_affinity))

	for sd in root.get("sects", []):
		var s := SectData.from_dict(sd)
		if s.sect_id == "" or sects_by_id.has(s.sect_id):
			continue
		sects_by_id[s.sect_id] = s
		sect_order.append(s.sect_id)
	reset_states()
	return not sects_by_id.is_empty()


func validate_data() -> Array[String]:
	var errs: Array[String] = []
	if schema_version != SUPPORTED_SCHEMA:
		errs.append("schema_version=%d，应为 %d" % [schema_version, SUPPORTED_SCHEMA])
	if support_tiers.size() != 5:
		errs.append("support_tiers 应为 5 档，实际 %d" % support_tiers.size())
	var expect_pct := [20, 40, 60, 80, 100]
	for i in mini(support_tiers.size(), 5):
		if int(support_tiers[i].get("pct", 0)) != expect_pct[i]:
			errs.append("support_tiers[%d].pct 应为 %d" % [i, expect_pct[i]])
	var cap_n := int(support_cap_by_fortune[FORTUNE_NEUTRAL])
	var cap_p := int(support_cap_by_fortune[FORTUNE_PROSPER])
	var cap_d := int(support_cap_by_fortune[FORTUNE_DECLINE])
	if not (cap_d < cap_n and cap_n <= cap_p and cap_p == 100):
		errs.append("support_cap 应满足 decline < neutral <= prosper = 100")
	for sid in sect_order:
		var s: SectData = sects_by_id[sid]
		var p := "sect[%s]" % sid
		if s.display_name == "":
			errs.append(p + " 缺 name")
		if s.join_min_morality < s.entry_min_morality:
			errs.append(p + " join_min_morality 不能低于 entry_min_morality")
		for st in s.forbidden_stances:
			if not VALID_STANCES.has(st):
				errs.append(p + " 未知立场 " + st)
		for gd in s.allowed_genders:
			if not VALID_GENDERS.has(gd):
				errs.append(p + " 未知性别 " + gd)
		if s.ranks.is_empty():
			errs.append(p + " 至少要有一个阶位")
		var last_support := -1
		for rk in s.ranks:
			var ms := int(rk.get("min_support", 0))
			if ms < last_support:
				errs.append(p + " 阶位 min_support 必须递增")
			last_support = ms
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
		if s.graduation_requires_arc and s.graduation_min_support > cap_d:
			errs.append(p + " 出师支持度要求高于衰落上限，衰落线将无法出师")
		if s.atonements.is_empty():
			errs.append(p + " 缺叛师赎罪方式")
	return errs


func get_sect(sect_id: String) -> SectData:
	return sects_by_id.get(sect_id, null)


func reset_states() -> void:
	states.clear()
	for sid in sect_order:
		states[sid] = _new_state()


func _new_state() -> Dictionary:
	return {
		"status": STATUS_NONE,
		"trial_passed": false,
		"rank": "",
		"master_id": "",
		"loyalty": 0,
		"support": 0.0,
		"fortune": FORTUNE_NEUTRAL,
		"arc_resolved": false,
		"affinity": 0,
		"hunted": false,
		"offense_counts": {},
		"suspensions": {}, # privilege -> 解禁日（不含）
		"confined_until": 0,
		"dispatch_day": -1,
		"dailies_today": [],
		"dailies_done": [],
		"joined_day": 0,
	}


func get_state(sect_id: String) -> Dictionary:
	return states.get(sect_id, {})


# ------------------------------------------------------------------ 玩家与时间

func bind_player(state: Object, p_martial_sink: Object = null) -> void:
	player_state = state if state != null else SectPlayerProfile.new()
	martial_sink = p_martial_sink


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


func _grant_public_rewards(rewards: Dictionary) -> void:
	var silver := int(rewards.get("silver", 0))
	if silver != 0 and player_state != null and player_state.has_method("add_silver"):
		player_state.call("add_silver", silver)
	var mp := int(rewards.get("martial_points", 0))
	if mp != 0:
		if martial_sink != null and martial_sink.has_method("add_martial_points"):
			martial_sink.call("add_martial_points", mp)
		elif player_state != null and player_state.has_method("add_martial_points"):
			player_state.call("add_martial_points", mp)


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
	var other := active_sect_id()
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
	st["loyalty"] = join_initial_loyalty
	st["support"] = float(join_initial_support)
	st["joined_day"] = current_day
	st["affinity"] = maxi(int(st["affinity"]), 20)
	_p_set_flag("sect_%s_member" % sect_id, true)
	sect_joined.emit(sect_id)
	rank_changed.emit(sect_id, st["rank"])
	support_changed.emit(sect_id, get_support(sect_id))
	return chk


## 当前在籍（未出师、未叛出）的门派，同一时间只能有一个
func active_sect_id() -> String:
	for sid in sect_order:
		if states[sid]["status"] == STATUS_MEMBER:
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


# ------------------------------------------------------------------ 门忠、支持度、阶位

func get_support(sect_id: String) -> int:
	return int(floor(float(states.get(sect_id, {}).get("support", 0.0)) + 0.0001))


func get_loyalty(sect_id: String) -> int:
	return int(states.get(sect_id, {}).get("loyalty", 0))


func get_rank(sect_id: String) -> String:
	return str(states.get(sect_id, {}).get("rank", ""))


func get_fortune(sect_id: String) -> String:
	return str(states.get(sect_id, {}).get("fortune", FORTUNE_NEUTRAL))


func get_support_cap(sect_id: String) -> int:
	return int(support_cap_by_fortune.get(get_fortune(sect_id), 80))


func get_gain_mult(sect_id: String) -> float:
	return prosper_gain_mult if get_fortune(sect_id) == FORTUNE_PROSPER else 1.0


## 推升支持度（师门日常、门派大比、地区助人任务都走这里），返回实际增加量
func grant_support(sect_id: String, amount: int, _source: String = "") -> float:
	if not is_member(sect_id) or amount == 0:
		return 0.0
	var st: Dictionary = states[sect_id]
	var before: float = st["support"]
	var delta := float(amount) * (get_gain_mult(sect_id) if amount > 0 else 1.0)
	st["support"] = clampf(before + delta, 0.0, float(get_support_cap(sect_id)))
	support_changed.emit(sect_id, get_support(sect_id))
	return float(st["support"]) - before


func add_loyalty(sect_id: String, delta: int) -> int:
	if not states.has(sect_id):
		return 0
	var st: Dictionary = states[sect_id]
	st["loyalty"] = clampi(int(st["loyalty"]) + delta, 0, max_loyalty)
	loyalty_changed.emit(sect_id, st["loyalty"])
	return st["loyalty"]


## 已解锁的支持度档位（20/40/60/80/100）
func get_unlocked_tiers(sect_id: String) -> Array[int]:
	var out: Array[int] = []
	var sup := get_support(sect_id)
	for t in support_tiers:
		var pct := int(t.get("pct", 0))
		if sup >= pct and pct <= get_support_cap(sect_id):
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
	var unlocked := get_unlocked_tiers(sect_id)
	for t in support_tiers:
		if unlocked.has(int(t.get("pct", 0))) and (t.get("unlocks", []) as Array).has(privilege):
			return true
	return false


func is_suspended(sect_id: String, privilege: String) -> bool:
	var sus: Dictionary = states.get(sect_id, {}).get("suspensions", {})
	return sus.has(privilege) and int(sus[privilege]) > current_day


func is_confined(sect_id: String) -> bool:
	return int(states.get(sect_id, {}).get("confined_until", 0)) > current_day


func get_promotion_target(sect_id: String) -> String:
	if not is_member(sect_id):
		return ""
	var s := get_sect(sect_id)
	var idx := s.rank_index(get_rank(sect_id))
	if idx < 0 or idx + 1 >= s.ranks.size():
		return ""
	var nxt: Dictionary = s.ranks[idx + 1]
	if get_support(sect_id) >= int(nxt.get("min_support", 0)) and get_loyalty(sect_id) >= int(nxt.get("min_loyalty", 0)):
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

## 按天确定性派发今日日常：同一门派同一天结果固定，跨天轮换；只从当前阶位能领的日常里抽
func dispatch_dailies(sect_id: String) -> Array[String]:
	var out: Array[String] = []
	if not is_member(sect_id):
		return out
	var st: Dictionary = states[sect_id]
	if int(st["dispatch_day"]) == current_day:
		for d in st["dailies_today"]:
			out.append(str(d))
		return out
	var s := get_sect(sect_id)
	var eligible: Array[String] = []
	for dd in s.dailies:
		if _rank_at_least(sect_id, dd.min_rank):
			eligible.append(dd.daily_id)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s#%d" % [sect_id, current_day])
	for i in range(eligible.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := eligible[i]
		eligible[i] = eligible[j]
		eligible[j] = tmp
	for i in mini(s.daily_slots_per_day, eligible.size()):
		out.append(eligible[i])
	st["dispatch_day"] = current_day
	st["dailies_today"] = out.duplicate()
	st["dailies_done"] = []
	dailies_dispatched.emit(sect_id, out)
	return out


func complete_daily(sect_id: String, daily_id: String) -> Dictionary:
	if not is_member(sect_id):
		return {"ok": false, "reason": "not_member"}
	if is_confined(sect_id):
		return {"ok": false, "reason": "confined"}
	var st: Dictionary = states[sect_id]
	if int(st["dispatch_day"]) != current_day:
		dispatch_dailies(sect_id)
	if not (st["dailies_today"] as Array).has(daily_id):
		return {"ok": false, "reason": "not_dispatched_today"}
	if (st["dailies_done"] as Array).has(daily_id):
		return {"ok": false, "reason": "already_done"}
	var dd := get_sect(sect_id).get_daily(daily_id)
	(st["dailies_done"] as Array).append(daily_id)
	add_loyalty(sect_id, dd.loyalty_gain)
	var gained := grant_support(sect_id, dd.support_gain, "daily:" + daily_id)
	var rewards := {
		"loyalty": dd.loyalty_gain,
		"support": gained,
		"silver": dd.silver,
		"martial_points": dd.martial_points,
	}
	_grant_public_rewards(rewards)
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
		if r.loyalty_delta != 0:
			add_loyalty(sect_id, r.loyalty_delta)
		if r.support_delta != 0:
			grant_support(sect_id, r.support_delta, "rule:" + r.rule_id)
		var sus: Dictionary = st["suspensions"]
		for p in r.suspend_privileges:
			sus[p] = maxi(int(sus.get(p, 0)), current_day + r.suspend_days)
		if r.confine_days > 0:
			st["confined_until"] = maxi(int(st["confined_until"]), current_day + r.confine_days)
			res["confine_place"] = r.confine_place
		if r.expel_after > 0 and int(counts[r.rule_id]) >= r.expel_after:
			_expel(sect_id, "repeat:" + r.rule_id)
			res["outcome"] = "expelled"
	rule_violated.emit(sect_id, r.rule_id, res)
	return res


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
	if get_support(sect_id) < s.arc_min_support:
		return {"ok": false, "reason": "support_too_low"}
	return {"ok": true, "reason": "ok", "arc_id": s.arc_id}


## 门派剧情结局落定：prosper 解锁 100 档且支持度获取 +25%，decline 上限锁 60 档
func resolve_arc(sect_id: String, outcome: String) -> bool:
	if outcome != FORTUNE_PROSPER and outcome != FORTUNE_DECLINE:
		return false
	if not can_trigger_arc(sect_id)["ok"]:
		return false
	var s := get_sect(sect_id)
	var st: Dictionary = states[sect_id]
	st["arc_resolved"] = true
	st["fortune"] = outcome
	st["support"] = minf(float(st["support"]), float(get_support_cap(sect_id)))
	for f in (s.arc_prosper_flags if outcome == FORTUNE_PROSPER else s.arc_decline_flags):
		_p_set_flag(f, true)
	_p_set_flag("sect_%s_fortune" % sect_id, outcome)
	fortune_changed.emit(sect_id, outcome)
	support_changed.emit(sect_id, get_support(sect_id))
	return true


# ------------------------------------------------------------------ 合法出师

func check_graduation(sect_id: String) -> Dictionary:
	if not is_member(sect_id):
		return {"ok": false, "reason": "not_member"}
	var s := get_sect(sect_id)
	if s.graduation_requires_arc and not states[sect_id]["arc_resolved"]:
		return {"ok": false, "reason": "arc_unresolved"}
	if not _rank_at_least(sect_id, s.graduation_min_rank):
		return {"ok": false, "reason": "rank_too_low"}
	if get_support(sect_id) < s.graduation_min_support:
		return {"ok": false, "reason": "support_too_low"}
	return {"ok": true, "reason": "ok"}


## 出师大考结果：通过则合法下山，保留全部所学，可再拜他派兼学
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

## 强行叛师（触犯死律、私投他派或玩家主动叛出）：门忠清零、原派敌对、执事追杀
func betray(sect_id: String, reason: String = "renounce") -> bool:
	if not is_member(sect_id):
		return false
	var st: Dictionary = states[sect_id]
	st["status"] = STATUS_BETRAYED
	st["loyalty"] = 0
	st["affinity"] = betrayal_affinity
	st["hunted"] = true
	st["dailies_today"] = []
	_p_set_flag("sect_%s_member" % sect_id, false)
	_p_set_flag("sect_%s_betrayed" % sect_id, true)
	_p_set_flag("sect_%s_hunting" % sect_id, true)
	loyalty_changed.emit(sect_id, 0)
	betrayed.emit(sect_id, reason)
	sect_left.emit(sect_id, "betrayed:" + reason)
	return true


## 私投他派：先叛出当前门派，再拜入新门派（拜师门槛照常校验）
func defect_to(new_sect_id: String) -> Dictionary:
	var cur := active_sect_id()
	if cur == "" or cur == new_sect_id:
		return {"ok": false, "reasons": ["no_current_sect"]}
	betray(cur, "defect:" + new_sect_id)
	return join_sect(new_sect_id)


## 赎罪平息追杀：自废一门本门高阶心法（由调用方执行废功）或缴纳赎罪银。原派仍敌对，不能回归
func atone(sect_id: String, method_id: String) -> Dictionary:
	var s := get_sect(sect_id)
	if s == null or states[sect_id]["status"] != STATUS_BETRAYED or not states[sect_id]["hunted"]:
		return {"ok": false, "reason": "not_hunted"}
	var method: Dictionary = {}
	for a in s.atonements:
		if str(a.get("id", "")) == method_id:
			method = a
	if method.is_empty():
		return {"ok": false, "reason": "unknown_method"}
	var cost := int(method.get("silver", 0))
	if cost > 0:
		if player_state == null or not player_state.has_method("spend_silver") or not bool(player_state.call("spend_silver", cost)):
			return {"ok": false, "reason": "not_enough_silver"}
	states[sect_id]["hunted"] = false
	_p_set_flag("sect_%s_hunting" % sect_id, false)
	atoned.emit(sect_id, method_id)
	return {"ok": true, "reason": "ok", "method": method_id}


# ------------------------------------------------------------------ 存档

func export_state() -> Dictionary:
	return {"schema_version": SUPPORTED_SCHEMA, "current_day": current_day, "states": states.duplicate(true)}


func import_state(d: Dictionary) -> bool:
	if int(d.get("schema_version", 0)) != SUPPORTED_SCHEMA:
		return false
	current_day = int(d.get("current_day", 1))
	reset_states()
	var saved: Dictionary = d.get("states", {})
	for sid in saved.keys():
		if not states.has(sid):
			continue
		var st: Dictionary = states[sid]
		for k in (saved[sid] as Dictionary).keys():
			if st.has(k):
				st[k] = saved[sid][k]
		st["support"] = float(st["support"])
	return true
