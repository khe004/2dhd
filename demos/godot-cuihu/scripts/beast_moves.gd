class_name BeastMoves
extends RefCounted

## 后山野兽的看家本事（看板 #119）：
## 发狂——遭遇表里带 rage 的，气血掉到 at% 以下就发狂：出手更快、扑得更狠，也不再顾着护身，整场一次。
## 缠身——被缠住的人走不动，每回合勒掉一截气血。用轻功脱身、打破它的护体、把它打退或者打停，都能挣开；调息能松一圈。

const COIL := "coil"
const COIL_HP := 0.06
const RAGE_ATB := 300.0
const RAGE_RIM := Color(1.0, 0.24, 0.12)
const HOLD_LEAN := 0.42 # 缠着人的时候身子贴过去多少米


static func coiled(u: BattleUnit) -> bool:
	return Statuses.layers(u, COIL) > 0


## 这一只正缠着谁，没缠着是 null
static func held_by(u: BattleUnit, mgr: BattleManager) -> BattleUnit:
	for foe in mgr.get_foes(u):
		if foe.coiled_by == u and coiled(foe):
			return foe
	return null


## 缠着人的时候不走开，也不用会把人打飞的招
static func keeps_hold(sk: Dictionary) -> bool:
	return not sk.has("knockback") and not sk.has("leap_min") and not (sk.get("apply", {}) as Dictionary).has(COIL)


## 每次出完手都看一眼：该松的松开，该发狂的发狂
static func react(mgr: BattleManager) -> void:
	for u in mgr.all_units:
		if u.coiled_by != null and not _still_held(u):
			_let_go(u, mgr)
	for d in mgr.dummies:
		if d.is_alive and not d.raging and not d.rage.is_empty() and d.hp * 100 <= d.max_hp * int(d.rage["at"]):
			_go_mad(d, mgr)


## 用轻功跳走，落在它身边也算挣开
static func slip(u: BattleUnit, mgr: BattleManager) -> void:
	if u.coiled_by != null:
		_let_go(u, mgr)


static func _still_held(u: BattleUnit) -> bool:
	var by := u.coiled_by
	return u.is_alive and coiled(u) and by.is_alive and by.ward_broken == 0 and by.stun_turns == 0 and BattleGrid.manhattan(u.grid_cell, by.grid_cell) == 1


static func _let_go(u: BattleUnit, mgr: BattleManager) -> void:
	u.coiled_by.set_lunge_offset(Vector3.ZERO)
	u.coiled_by = null
	u.statuses.erase(COIL)
	if u.is_alive:
		mgr.hud.spawn_floating_text(u.get_head_world_pos() + Vector3(0.0, 0.30, 0.0), mgr.camera, "挣开了", Color(0.70, 0.94, 1.00), true, false, 1)


static func _go_mad(d: BattleUnit, mgr: BattleManager) -> void:
	d.raging = true
	d.atk = roundi(d.atk * float(d.rage["atk"]))
	d.spd = roundi(d.spd * float(d.rage["spd"]))
	d.def_stat = roundi(d.def_stat * float(d.rage["def"]))
	d.base_move += int(d.rage["move"])
	d.atb = minf(BattleUnit.ATB_MAX - 1.0, d.atb + RAGE_ATB)
	var swap: Dictionary = d.rage["swap"]
	for i in range(d.enemy_skill_ids.size()):
		d.enemy_skill_ids[i] = str(swap.get(d.enemy_skill_ids[i], d.enemy_skill_ids[i]))
	d.enemy_cooldowns.clear()
	d.set_rim(RAGE_RIM, 0.9)
	mgr.hud.spawn_floating_text(d.get_head_world_pos() + Vector3(0.0, 0.30, 0.0), mgr.camera, "发狂了！", Color(1.00, 0.42, 0.26), true, false, 2)
	mgr.stage.trigger_camera_shake(0.14, 0.40)
