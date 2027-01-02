class_name MeridianPerks
extends RefCounted

## 大穴圆满的特效在战斗里怎么算（看板 #149）。名字和说明在 martial_meridians.json，数字在这里，改一边要改另一边。
## 归一的伤害、镇岳、绵长、轻身、追风是单纯加属性，走 json 里的 bonuses，不在这里。
## 身上有哪些特效记在 BattleUnit.meridian_perks，开战和换心法时重抄，只有主角有。

const SWITCH_DEAL := 0.08 # 换招：和上一招不同
const THRIFT_AT := 0.30 # 守中：真气不到几成
const THRIFT_COST := 0.70
const ALLFLOW_FILL := 0.50 # 归一：缺的五行真气补上几成
const ROCK_TAKE := 0.90 # 磐石
const UNBROKEN_LEFT := 0.10 # 不破：护体留几成
const PRESS_CRIT := 0.15 # 趁势
const OPENING_DEAL := 0.12 # 开门
const TIDE_QI := 40 # 回潮
const SURGE_QI := 100 # 潮生：每用掉多少真气
const SURGE_WARD := 0.05
const SLIP_DODGE := 0.20 # 脱身
const SIEGE_BREAK := 1.15 # 破阵


static func has(u: BattleUnit, id: String) -> bool:
	return u != null and u.meridian_perks.has(id)


## 换招、开门：这一招的威力乘多少
static func deal_mult(u: BattleUnit, skill_id: String, target: BattleUnit) -> float:
	var m := 1.0
	if has(u, "switch") and u.last_move_id != "" and u.last_move_id != skill_id:
		m += SWITCH_DEAL
	if has(u, "opening") and target != null and target.ward_broken > 0:
		m *= 1.0 + OPENING_DEAL
	return m


static func take_mult(u: BattleUnit) -> float:
	return ROCK_TAKE if u.steady else 1.0


static func cost_mult(u: BattleUnit) -> float:
	return THRIFT_COST if has(u, "thrift") and u.qi < u.max_qi * THRIFT_AT else 1.0


## 趁势：对这个人多几成暴击
static func crit_bonus(u: BattleUnit, target: BattleUnit) -> float:
	return PRESS_CRIT if has(u, "press") and Statuses.layers(target, "burn") > 0 else 0.0


static func break_mult(u: BattleUnit) -> float:
	return SIEGE_BREAK if has(u, "siege") else 1.0


## 归一：别行的招，真气缺的补上一半
static func fulfil(u: BattleUnit, vein: String, share: float) -> float:
	return share + (1.0 - share) * ALLFLOW_FILL if vein != Wuxing.MIXED and has(u, "allflow") else share


## 不破还没用过，这一下破不了体
static func holds(u: BattleUnit) -> bool:
	return has(u, "unbroken") and not u.unbroken_used


## 潮生：记下用掉的真气，攒够就回护体。返回回了多少
static func spend_qi(u: BattleUnit, cost: int) -> int:
	if not has(u, "surge") or cost <= 0:
		return 0
	u.surge_qi += cost
	var times := u.surge_qi / SURGE_QI
	u.surge_qi %= SURGE_QI
	if times == 0 or u.ward_broken > 0:
		return 0
	var had := u.ward
	u.ward = mini(u.max_ward, u.ward + roundi(u.max_ward * SURGE_WARD * times))
	u.ward_shown = u.ward
	return u.ward - had


## 轮到自己：上一回合留下的磐石、脱身到此为止
static func begin_turn(u: BattleUnit) -> void:
	u.steady = false
	u.evade_bonus = 0.0


## 回合收尾：没走动也没用过轻功，磐石起效
static func end_turn(u: BattleUnit, moved: bool) -> void:
	u.steady = has(u, "rock") and not moved


## 穿云：追击叠什么。招式自己不带状态的，叠 1 层流血
static func follow_marks(sk: Dictionary) -> Dictionary:
	var own: Dictionary = sk.get("apply", {})
	return {"bleed": 1} if own.is_empty() and not sk.has("mianjin") and not sk.has("pulse") else own


static func landed(u: BattleUnit) -> void:
	if has(u, "slip"):
		u.evade_bonus = SLIP_DODGE
