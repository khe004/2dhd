class_name EnemyAI
extends RefCounted

## 敌方战棋 AI 与敌方招式结算（任务 #3，规格见 docs/STORY_OUTLINE.md 第 4 节）。
##
## 遭遇数据来自 res://data/encounter_tables.json。招式形状（shape）：
##   SINGLE      面前 1 格单体
##   ROW_3       面前一排 3 格（中心 + 左右）
##   LINE_2      直线 2 格穿透
##   REACH_2     正前方第 2 格单体（隔一格点刺）
##   LEAP_ROW_3  跃至目标邻格（距自身 leap_min~leap_max 格）后横扫面前一排 3 格，附击退
##   THROW       暗器：直线上 range_min~range_max 格内的头一个人，中间有人（不论敌友）就被挡下
##   SELF        自身
##
## 友方（遭遇表的 allies）用同一套招式表和决策，只是对手换成敌人。对手不止一个时每个都算一遍，挑分最高的。
##
## AI 四层优先级：
##   （练着内功的人在 P1 之后先想内功：能打出全额伤害就出招，否则该运功运功、该调息调息，见 _plan_art）
##   P1 保命架招：带 SELF 招式的（雷彪的铁臂横江等）血量低于该招 hp_threshold 且招式就绪 → 走到距目标 1~2 格、朝向目标施放
##   P2 寻侧背打点：遍历 BFS 可达格 × 可用招式 × 四向，score = 伤害 × 朝向偏好 + 击退加分 - 误伤友军
##   P3 职业走位：近战找与友军成夹角的格，枪兵保持直线 2 格
##   P4 逼近调息：打不到就朝目标走满移动力，朝向目标、回气 +20

const DATA_PATH := "res://data/encounter_tables.json"
const DEF_COEFF := 0.55
const MIN_DAMAGE := 28.0
const REST_QI_GAIN := 20
const CHANNEL := "@channel" # 练着内功的人运功、调息，不在招式表里
const REST := "@rest"
const TIRED_QI := 40
const TAIJI_WARD := 0.50 # 练太极功的，护体剩几成以下才运功
const ALLY_PREF := 0.75
const RANGED_AT := {"ranged_poker": 2, "thrower": 3} # 远的站几格外最顺手
const DIR_PREF := {"FRONT": 1.00, "SIDE": 1.10, "BACK": 1.20}

static var _data: Dictionary = {}


static func load_data() -> Dictionary:
	if not _data.is_empty():
		return _data
	var f := FileAccess.open(DATA_PATH, FileAccess.READ)
	if f == null:
		push_error("EnemyAI: cannot open " + DATA_PATH)
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		_data = parsed
	return _data


static func get_encounter(encounter_id: String) -> Dictionary:
	var encs: Dictionary = load_data().get("encounters", {})
	return encs.get(encounter_id, {})


## 通用数据驱动战斗胜利奖励发放（读取 encounter_tables.json 的 victory_rewards，支持首胜 flag 与按江湖年历每日限次）
static func grant_encounter_victory_rewards(encounter_id: String, gs: GameStateStore) -> Dictionary:
	var enc := get_encounter(encounter_id)
	if enc.is_empty() or not enc.has("victory_rewards"):
		return {"handled": false}
	var vr: Dictionary = enc["victory_rewards"]
	var source := str(vr.get("source", encounter_id))
	var win_flag := str(vr.get("win_count_flag", ""))
	if gs != null and win_flag != "":
		gs.set_flag(win_flag, int(gs.get_flag(win_flag, 0)) + 1)

	var first_flag := str(vr.get("first_victory_flag", ""))
	var daily_key := str(vr.get("daily_key", ""))
	var daily_limit := int(vr.get("daily_limit", 0))
	var tier := "repeat"
	var pack: Dictionary = {}

	if gs != null and first_flag != "" and not bool(gs.get_flag(first_flag, false)) and vr.has("first_victory"):
		tier = "first"
		pack = vr["first_victory"] as Dictionary
		gs.set_flag(first_flag, true)
		if daily_key != "":
			gs.record_daily_usage(daily_key, 1)
	elif gs != null and daily_key != "" and daily_limit > 0 and gs.get_daily_usage_count(daily_key) < daily_limit and vr.has("daily_victory"):
		tier = "daily"
		pack = vr["daily_victory"] as Dictionary
		gs.record_daily_usage(daily_key, 1)
	elif first_flag == "" and daily_key == "" and vr.has("default_victory"):
		tier = "default"
		pack = vr["default_victory"] as Dictionary
	elif gs != null and daily_key != "" and daily_limit > 0 and gs.get_daily_usage_count(daily_key) < daily_limit:
		gs.record_daily_usage(daily_key, 1) # 后山野兽只头一回给武学点，当天照样不再出来

	var granted: Dictionary = {}
	var toast := str(vr.get("repeat_toast", ""))
	if not pack.is_empty():
		var mp := int(pack.get("martial_points", 0))
		var ag := int(pack.get("silver", 0))
		var mor := int(pack.get("morality", 0))
		var item_name := str(pack.get("item", ""))
		if gs != null and (mp != 0 or ag != 0 or mor != 0 or item_name != ""):
			granted = gs.grant_rewards(mp, ag, mor, source, item_name)
		toast = str(pack.get("toast", toast))

	return {
		"handled": true,
		"tier": tier,
		"granted": granted,
		"toast": toast,
	}


static func get_skill(skill_id: String) -> Dictionary:
	var sk: Dictionary = load_data().get("enemy_skills", {})
	return sk.get(skill_id, {})


static func is_skill_ready(unit: BattleUnit, skill_id: String) -> bool:
	var sk := get_skill(skill_id)
	if sk.is_empty():
		return false
	return int(unit.enemy_cooldowns.get(skill_id, 0)) <= 0 and unit.qi >= int(sk.get("qi_cost", 0))


# ------------------------------------------------------------------ 招式形状
static func compute_shape_cells(shape: String, caster_cell: Vector2i, dir: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var perp := Vector2i(-dir.y, dir.x)
	match shape:
		"SINGLE":
			out.append(caster_cell + dir)
		"ROW_3", "LEAP_ROW_3":
			for lat: int in [-1, 0, 1]:
				out.append(caster_cell + dir + perp * lat)
		"LINE_2":
			out.append(caster_cell + dir)
			out.append(caster_cell + dir * 2)
		"REACH_2":
			out.append(caster_cell + dir * 2)
		"SELF":
			out.append(caster_cell)
	var clipped: Array[Vector2i] = []
	for c in out:
		if BattleStage.is_in_bounds(c):
			clipped.append(c)
	return clipped


# ------------------------------------------------------------------ 伤害
## 敌方出招打主角：base = max(28, atk × 倍率 × (1+架招增攻) - 有效防御 × 0.55)，再按朝向与正面减伤（督脉+架招上限70%）结算
static func estimate_enemy_damage(attacker: BattleUnit, defender: BattleUnit, skill_id: String, from_cell: Vector2i) -> Dictionary:
	var sk := get_skill(skill_id)
	var mult := float(sk.get("mult", 0.0))
	var rel := BattleUnit.compute_attack_relation(from_cell, defender.grid_cell, defender.facing_dir)
	if mult <= 0.0:
		return {"damage": 0, "relation": rel, "front_dr": 0.0}
	var def_eff := float(defender.get_effective_def()) * DEF_COEFF
	var base := maxf(MIN_DAMAGE, float(attacker.atk) * mult * WudangTriad.spend_mult(attacker, sk) * attacker.get_atk_buff_mult() - def_eff) * InnerArts.deal_mult(attacker, attacker.vein) * (1.0 + attacker.next_hit_bonus) * InnerArts.take_mult(defender)
	var rel_type := str(rel["type"])
	var total := apply_guard_reduction(defender, rel_type, base, float(rel["mult"]))
	var front_dr := defender.get_effective_front_dr() if rel_type == "FRONT" else 0.0
	return {"damage": total, "relation": rel, "base": base, "front_dr": front_dr}


## 铁臂架招与督脉正面减伤协调叠加（上限 <= 0.70）：正面 ×(1 - front_dr)，侧/背照常按 1.15 / 1.30 结算，不叠第二次倍率
static func apply_guard_reduction(defender: BattleUnit, rel_type: String, base_with_qi: float, dir_mult: float) -> int:
	if rel_type == "FRONT":
		var front_dr := defender.get_effective_front_dr()
		if front_dr > 0.0:
			return maxi(1, int(round(base_with_qi * 1.00 * (1.0 - front_dr))))
	return int(round(base_with_qi * dir_mult))


# ------------------------------------------------------------------ 决策
## 返回行动计划：
## {"tier": "P1".."P4", "move_to": Vector2i, "skill_id": String, "dir": Vector2i,
##  "target": BattleUnit, "leap_to": Vector2i, "aoe": Array[Vector2i], "score": float}
static func plan_turn(unit: BattleUnit, mgr: BattleManager) -> Dictionary:
	if unit.scripted and not unit.is_ally and not unit.script_done():
		return _plan_script(unit, mgr)
	var foes := mgr.get_foes(unit)
	var target := _nearest(unit, foes) # 架招和逼近认最近的那个
	var occ := mgr.get_occupied_cells(unit)
	var reach := mgr.grid.compute_reachable_cells(unit.grid_cell, unit.get_effective_move_range(), occ, mgr.get_pressed_cells(unit))
	var candidates: Array[Vector2i] = [unit.grid_cell]
	var held := BeastMoves.held_by(unit, mgr) # 缠着人就不走开
	for c in reach:
		if held == null:
			candidates.append(c)

	# P1 保命架招
	var guard_id := _guard_skill(unit)
	if guard_id != "" and unit.guard_turns <= 0 and is_skill_ready(unit, guard_id):
		var g := get_skill(guard_id)
		if float(unit.hp) <= float(unit.max_hp) * float(g.get("hp_threshold", 0.55)):
			var best_c := unit.grid_cell
			var best_d := 999
			for c in candidates:
				var dist := BattleGrid.manhattan(c, target.grid_cell)
				var cost := absi(dist - 1) * 10 + BattleGrid.manhattan(c, unit.grid_cell)
				if dist >= 1 and dist <= 2:
					cost -= 100
				if cost < best_d:
					best_d = cost
					best_c = c
			var self_cells: Array[Vector2i] = [best_c]
			return {"tier": "P1", "target": target, "move_to": best_c, "skill_id": guard_id,
				"dir": _cardinal(target.grid_cell - best_c), "leap_to": BattleGrid.INVALID_CELL,
				"aoe": self_cells, "score": 9999.0}

	# P2 / P3：枚举可达格 × 招式 × 方向
	var best: Dictionary = {}
	for foe in foes:
		var hit := _best_attack(unit, foe, candidates, occ, mgr)
		if not hit.is_empty() and foe.is_ally: # 主角才是正主，分差不多时先打主角
			hit["score"] = float(hit["score"]) * ALLY_PREF
		if not hit.is_empty() and (best.is_empty() or float(hit["score"]) > float(best["score"])):
			best = hit
	var art := _plan_art(unit, best)
	if art == REST or (art == CHANNEL and not best.is_empty()): # 够得着人的原地运，够不着的边走边运
		var spot := unit.grid_cell
		if art == CHANNEL and InnerArts.wants_neighbours(unit): # 贴到人身边再运
			var near := 999
			for c in candidates:
				var steps := BattleGrid.manhattan(c, unit.grid_cell)
				var gap := (c - (best["target"] as BattleUnit).grid_cell).abs()
				if maxi(gap.x, gap.y) == 1 and steps < near:
					near = steps
					spot = c
		return _self_plan(unit, target, spot, art)
	if not best.is_empty():
		return best

	# P3 职业走位 + P4 逼近调息：打不到时按职业挑落脚格，到位后朝向目标回气
	var move_c := unit.grid_cell
	var move_score := -INF
	for c in candidates:
		var sc := -float(BattleGrid.manhattan(c, target.grid_cell)) * 10.0 + _role_bonus(unit, c, target, mgr)
		if RANGED_AT.has(unit.ai_role):
			sc = -float(absi(BattleGrid.manhattan(c, target.grid_cell) - int(RANGED_AT[unit.ai_role]))) * 10.0 + _role_bonus(unit, c, target, mgr)
		if sc > move_score:
			move_score = sc
			move_c = c
	if art == CHANNEL:
		return _self_plan(unit, target, move_c, art)
	var no_cells: Array[Vector2i] = []
	return {"tier": "P4", "target": target, "move_to": move_c, "skill_id": "", "dir": _cardinal(target.grid_cell - move_c),
		"leap_to": BattleGrid.INVALID_CELL, "aoe": no_cells, "score": 0.0}


static func _self_plan(unit: BattleUnit, target: BattleUnit, cell: Vector2i, what: String) -> Dictionary:
	var self_cells: Array[Vector2i] = [cell]
	return {"tier": "ART", "target": target, "move_to": cell, "skill_id": what, "dir": _cardinal(target.grid_cell - cell),
		"leap_to": BattleGrid.INVALID_CELL, "aoe": self_cells, "score": 0.0}


## 练着内功的人这回合要不要运功、调息，都不要就是空串。best 是这回合最好的一招
static func _plan_art(unit: BattleUnit, best: Dictionary) -> String:
	if unit.front_art == "":
		return ""
	if not best.is_empty() and Ward.opens(best["target"], Ward.enemy_power(unit, get_skill(str(best["skill_id"])), best["target"])):
		return "" # 能打破、或者正破着，先出招
	if unit.rested == 0 and unit.qi < TIRED_QI and not (InnerArts.is_nourish(unit.front_art) and InnerArts.can_channel(unit)) or Statuses.wants_rest(unit):
		return REST
	if not InnerArts.can_channel(unit) or unit.qi_buff_turns > 0 or unit.next_hit_bonus > 0.0:
		return ""
	if unit.front_art == InnerArts.TAIJI and (unit.ward_broken > 0 or float(unit.ward) >= unit.max_ward * TAIJI_WARD):
		return ""
	if InnerArts.is_nourish(unit.front_art) and not InnerArts.needs_nourish(unit, InnerArts.NOURISH_QI / 2):
		return ""
	return CHANNEL


static func _nearest(unit: BattleUnit, foes: Array[BattleUnit]) -> BattleUnit:
	var best := foes[0]
	for f in foes:
		if BattleGrid.manhattan(f.grid_cell, unit.grid_cell) < BattleGrid.manhattan(best.grid_cell, unit.grid_cell):
			best = f
	return best


static func _best_attack(unit: BattleUnit, target: BattleUnit, candidates: Array[Vector2i], occ: Dictionary, mgr: BattleManager) -> Dictionary:
	var best: Dictionary = {}
	var best_score := 0.0
	var holding := BeastMoves.held_by(unit, mgr) != null
	for sid_v in unit.enemy_skill_ids:
		var sid := str(sid_v)
		var sk := get_skill(sid)
		var shape := str(sk.get("shape", ""))
		if shape == "SELF" or not is_skill_ready(unit, sid) or (holding and not BeastMoves.keeps_hold(sk)):
			continue
		if unit.ward_broken > 0 and (sk.get("apply", {}) as Dictionary).has(BeastMoves.COIL): # 破着体缠不住人
			continue
		if shape == "LEAP_ROW_3":
			var leap := _best_leap(unit, target, sid, sk, mgr, occ)
			if not leap.is_empty() and float(leap["score"]) > best_score:
				best_score = float(leap["score"])
				best = leap
			continue
		for cand in candidates:
			for d in BattleGrid.CARDINAL_DIRS:
				var cells := throw_cells(sk, cand, d, occ) if shape == "THROW" else compute_shape_cells(shape, cand, d)
				if not cells.has(target.grid_cell):
					continue
				var est := estimate_enemy_damage(unit, target, sid, cand)
				var rel_t := str((est["relation"] as Dictionary)["type"])
				var sc := float(est["damage"]) * float(DIR_PREF[rel_t])
				sc -= 40.0 * float(_allies_in(cells, unit, mgr))
				sc += _role_bonus(unit, cand, target, mgr)
				if (sk.get("apply", {}) as Dictionary).has(BeastMoves.COIL): # 缠上以后每回合都疼，折进这一招里
					sc += target.max_hp * BeastMoves.COIL_HP * 2.0
				sc -= 0.5 * float(BattleGrid.manhattan(cand, unit.grid_cell)) # 同分时少走几步
				if sc > best_score:
					best_score = sc
					best = {"tier": "P2", "target": target, "move_to": cand, "skill_id": sid, "dir": d,
						"leap_to": BattleGrid.INVALID_CELL, "aoe": cells, "score": sc}
	return best


## 暗器打得到的那一格：直线上头一个人；太近、太远、没人都是空。occ 不含出手的人自己
static func throw_cells(sk: Dictionary, from: Vector2i, dir: Vector2i, occ: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for i in range(1, int(sk.get("range_max", 4)) + 1):
		if occ.has(from + dir * i):
			if i >= int(sk.get("range_min", 2)):
				out.append(from + dir * i)
			break
	return out


## 按顺序出招的对手：下一招是什么就出什么。走得到就走过去，走不到就施展轻功落到身边，所以每一招都到得了；
## 招式带 leap_behind 的一定跃到主角背后，背后站不了人就落在身侧。
## 只管一对一：四面都被别人占住时落不下来，招式会放空
static func _plan_script(unit: BattleUnit, mgr: BattleManager) -> Dictionary:
	var target := mgr.hero
	var occ := mgr.get_occupied_cells(unit)
	var sid := unit.enemy_skill_ids[unit.script_step]
	var shape := str(get_skill(sid).get("shape", ""))
	var plan := {"tier": "P2", "target": target, "move_to": unit.grid_cell, "skill_id": sid, "dir": _cardinal(target.grid_cell - unit.grid_cell),
		"leap_to": BattleGrid.INVALID_CELL, "score": 1.0}
	var behind := bool(get_skill(sid).get("leap_behind", false))
	var found := shape == "SELF"
	if not found and not behind:
		var cells: Array[Vector2i] = [unit.grid_cell]
		cells.append_array(mgr.grid.compute_reachable_cells(unit.grid_cell, unit.get_effective_move_range(), occ, mgr.get_pressed_cells(unit)))
		var best := 999
		for c in cells:
			for d in BattleGrid.CARDINAL_DIRS:
				var steps := BattleGrid.manhattan(c, unit.grid_cell)
				if steps < best and compute_shape_cells(shape, c, d).has(target.grid_cell):
					best = steps
					plan["move_to"] = c
					plan["dir"] = d
					found = true
	if not found:
		var best := 999
		for d in BattleGrid.CARDINAL_DIRS:
			var land: Vector2i = target.grid_cell - d
			if not BattleStage.is_in_bounds(land) or occ.has(land):
				continue
			var cost := BattleGrid.manhattan(land, unit.grid_cell)
			if behind: # d 和主角面朝同一边，就是站在他背后
				cost = {"BACK": 0, "SIDE": 1}.get(str(BattleUnit.compute_attack_relation(land, target.grid_cell, target.facing_dir)["type"]), 2)
			if cost < best:
				best = cost
				plan["leap_to"] = land
				plan["dir"] = d
		if plan["leap_to"] == unit.grid_cell: # 已经站在那儿了，转个身就出招
			plan["leap_to"] = BattleGrid.INVALID_CELL
	var from: Vector2i = plan["move_to"] if plan["leap_to"] == BattleGrid.INVALID_CELL else plan["leap_to"]
	plan["aoe"] = compute_shape_cells(shape, from, plan["dir"])
	return plan


static func _best_leap(unit: BattleUnit, target: BattleUnit, sid: String, sk: Dictionary, mgr: BattleManager, occ: Dictionary) -> Dictionary:
	var lmin := int(sk.get("leap_min", 2))
	var lmax := int(sk.get("leap_max", 3))
	var best: Dictionary = {}
	var best_sc := 0.0
	for d in BattleGrid.CARDINAL_DIRS:
		var land: Vector2i = target.grid_cell - d # 落在目标身侧，面朝 d
		if not BattleStage.is_in_bounds(land) or occ.has(land):
			continue
		var dist := BattleGrid.manhattan(unit.grid_cell, land)
		if dist < lmin or dist > lmax:
			continue
		var cells := compute_shape_cells("LEAP_ROW_3", land, d)
		var est := estimate_enemy_damage(unit, target, sid, land)
		var rel_t := str((est["relation"] as Dictionary)["type"])
		var sc := float(est["damage"]) * float(DIR_PREF[rel_t])
		# 击退加分：身后被挡会追加撞击伤，身后空着能把人推离友军夹击也算收益
		var behind: Vector2i = target.grid_cell + d
		if not BattleStage.is_in_bounds(behind) or occ.has(behind):
			sc += float(est["damage"]) * float(sk.get("blocked_bonus", 0.15))
		else:
			sc += 18.0
		sc -= 40.0 * float(_allies_in(cells, unit, mgr))
		if sc > best_sc:
			best_sc = sc
			best = {"tier": "P2", "target": target, "move_to": unit.grid_cell, "skill_id": sid, "dir": d,
				"leap_to": land, "aoe": cells, "score": sc}
	return best


static func _allies_in(cells: Array[Vector2i], unit: BattleUnit, mgr: BattleManager) -> int:
	var n := 0
	for c in cells:
		var u := mgr.get_unit_at_cell(c)
		if u != null and u != unit and u.is_friend() == unit.is_friend():
			n += 1
	return n


## P3 职业走位加分
static func _role_bonus(unit: BattleUnit, cell: Vector2i, target: BattleUnit, mgr: BattleManager) -> float:
	var bonus := 0.0
	var to_target := target.grid_cell - cell
	match unit.ai_role:
		"ranged_poker":
			# 枪兵：恰好直线 2 格最舒服，贴脸扣分
			if (to_target.x == 0 or to_target.y == 0) and BattleGrid.manhattan(cell, target.grid_cell) == 2:
				bonus += 30.0
			elif BattleGrid.manhattan(cell, target.grid_cell) == 1:
				bonus -= 12.0
		"thrower":
			# 扔暗器的：站开三格以上，别让人贴上来
			if to_target.x == 0 or to_target.y == 0:
				bonus += 10.0
			for foe in mgr.get_foes(unit):
				if BattleGrid.manhattan(cell, foe.grid_cell) == 1:
					bonus -= 40.0
			if BattleGrid.manhattan(cell, target.grid_cell) >= 3:
				bonus += 15.0
		"aggressive_melee", "boss_bruiser":
			# 近战：与友军从不同方向贴住目标，形成夹角
			if BattleGrid.manhattan(cell, target.grid_cell) == 1:
				var my_side := target.grid_cell - cell
				for other in mgr.all_units:
					if other == unit or not other.is_alive or other.is_friend() != unit.is_friend():
						continue
					if BattleGrid.manhattan(other.grid_cell, target.grid_cell) == 1:
						var their_side := target.grid_cell - other.grid_cell
						if their_side != my_side:
							bonus += 25.0
							break
	return bonus


static func _cardinal(v: Vector2i) -> Vector2i:
	if v == Vector2i.ZERO:
		return Vector2i(-1, 0)
	if absi(v.x) >= absi(v.y):
		return Vector2i(1, 0) if v.x > 0 else Vector2i(-1, 0)
	return Vector2i(0, 1) if v.y > 0 else Vector2i(0, -1)


## 单位会的第一个架招（SELF 形状），没有返回空串
static func _guard_skill(unit: BattleUnit) -> String:
	for sid in unit.enemy_skill_ids:
		if str(get_skill(sid).get("shape", "")) == "SELF":
			return sid
	return ""
