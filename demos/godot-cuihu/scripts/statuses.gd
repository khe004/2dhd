class_name Statuses
extends RefCounted

## 五行状态（看板 #114）：每行一个，全部写死、没有几率。层数记在 BattleUnit.statuses 里。
## 自己的回合开始时灼烧、中毒发作，回合结束时每样掉 1 层；调息再各掉 1 层。

const ORDER: Array[String] = ["burn", "slack", "bleed", "poison", "frost", "root", "coil"]
const INFO := {
	"burn": {"name": "灼烧", "char": "灼", "vein": "chunyang", "max": 5},
	"slack": {"name": "卸劲", "char": "卸", "vein": "guiyuan", "max": 3},
	"bleed": {"name": "流血", "char": "血", "vein": "jingang", "max": 5},
	"poison": {"name": "中毒", "char": "毒", "vein": "jinglei", "max": 5},
	"frost": {"name": "寒霜", "char": "霜", "vein": "xuanyin", "max": 5},
	"root": {"name": "封步", "char": "封", "vein": "houtu", "max": 3},
	"coil": {"name": "缠身", "char": "缠", "vein": "xuanyin", "max": 3}, # 巨蟒专用，规则在 beast_moves.gd
}
const BURN_WARD := 0.04 # 每层烧掉几成护体
const BURN_HP := 0.02 # 没有护体可烧时，改烧气血
const SLACK_DEAL := 0.08
const BLEED_STEP := 0.01
const POISON_HP := 0.01
const POISON_HEAL := 0.10
const FROST_QI := 0.10
const REST_AT := 3 # 负面状态叠到几层，自动战斗和对手就想调息


static func layers(u: BattleUnit, id: String) -> int:
	return int(u.statuses.get(id, 0))


static func total(u: BattleUnit) -> int:
	var n := 0
	for id: String in u.statuses:
		n += int(u.statuses[id])
	return n


## 叠上去几层，返回真正加了几层。头目吃封步减半：最多 1 层
static func add(u: BattleUnit, id: String, n: int) -> int:
	if n <= 0 or not u.is_alive or InnerArts.is_immune(u, id):
		return 0
	var cap := 1 if id == "root" and u.is_boss else int(INFO[id]["max"])
	var had := layers(u, id)
	u.statuses[id] = mini(cap, had + n)
	return int(u.statuses[id]) - had


## 掉几层。n 是每样各掉几层
static func fade(u: BattleUnit, n: int = 1) -> void:
	for id: String in u.statuses.keys():
		u.statuses[id] = int(u.statuses[id]) - n
		if int(u.statuses[id]) <= 0:
			u.statuses.erase(id)


## 清掉一共 n 层，先清层数最多的那一样
static func cleanse(u: BattleUnit, n: int) -> void:
	for i in range(mini(n, total(u))):
		var most := ""
		for id: String in ORDER:
			if layers(u, id) > layers(u, most):
				most = id
		u.statuses[most] = layers(u, most) - 1
		if int(u.statuses[most]) <= 0:
			u.statuses.erase(most)


## 回合开始时发作。返回 {"hp", "burn_hp", "coil_hp", "ward"}：该掉多少，扣血由调用的人来（要跳字、判输赢）
static func upkeep(u: BattleUnit) -> Dictionary:
	var burn := layers(u, "burn")
	var hp := 0.0
	var ward := 0
	if burn > 0:
		if u.max_ward > 0 and u.ward_broken == 0 and u.ward > 0:
			ward = mini(u.ward, maxi(1, roundi(u.max_ward * BURN_WARD * burn)))
		else:
			hp += u.max_hp * BURN_HP * burn
	var burn_hp := roundi(hp)
	hp += u.max_hp * POISON_HP * layers(u, "poison")
	var coil_hp := roundi(u.max_hp * BeastMoves.COIL_HP) if BeastMoves.coiled(u) else 0
	return {"hp": roundi(hp) + coil_hp, "burn_hp": burn_hp, "coil_hp": coil_hp, "ward": ward}


## 该不该停下来调息：流血站着不动就不疼、缠身得挣开，都不算；刚调息过的先出手
static func wants_rest(u: BattleUnit) -> bool:
	return u.rested == 0 and total(u) - layers(u, "bleed") - layers(u, "coil") >= REST_AT


## 走了 cells 格，流血掉多少气血
static func bleed_cost(u: BattleUnit, cells: int) -> int:
	return roundi(u.max_hp * BLEED_STEP * layers(u, "bleed") * cells)


static func deal_mult(u: BattleUnit) -> float:
	return 1.0 - SLACK_DEAL * layers(u, "slack")


static func heal_mult(u: BattleUnit) -> float:
	return 1.0 - POISON_HEAL * layers(u, "poison")


static func qi_mult(u: BattleUnit) -> float:
	return 1.0 - FROST_QI * layers(u, "frost")


## 寒霜叠满：这一回合冷却停转
static func is_frozen(u: BattleUnit) -> bool:
	return layers(u, "frost") >= int(INFO["frost"]["max"])
