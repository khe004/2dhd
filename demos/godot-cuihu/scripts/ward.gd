class_name Ward
extends RefCounted

## 护体真气（看板 #103，设计见战斗体系文档）。
##
## 每一击先算摧破、再算伤害：摧破 = 招式系数 × 出招人的内力。打完护体还在，这一下只剩三成伤害；
## 这一下正好打破，或者本来就在破体，伤害全额。破体撑过自己两个回合，之后从三成护体重新聚起。
## 主角和敌人同一套规则。护体上限是 0 的（木桩、原型数值）当作没有护体，伤害照旧。

const HELD_MULT := 0.30 # 护体没破时，伤害剩几成
const BROKEN_TURNS := 2
const RESTART := 0.30 # 破体过后从几成重新聚起
const REGEN := 0.10 # 没破时每回合回几成
const REGEN_PER_CON := 0.005 # 根骨超过 10 的每一点多回多少

## 内力：心法品级给的底子，每升一重线性长，十重正好翻倍
const TIER_NEILI := {"fan": 20.0, "liang": 30.0, "shang": 40.0, "jue": 55.0, "zongshi": 70.0}
const SUB_WEIGHT := 0.60 # 副修只算六成
const MIN_NEILI := 10

## 摧破系数：巧招低、重招高
const BREAK_COEFF := {
	"basic_thrust": 0.30, "bare_fist": 0.40, "taiyi_sword": 0.30, "wudang_fist": 0.50,
	"dragon_pierce": 0.50, "liuyun_sword": 0.40, "cotton_palm": 0.50, "tiger_claw": 0.90,
	"cuihu_sweep": 0.60, "liangyi_sword": 0.60, "iron_palm": 1.20,
	"sword_array_ult": 0.70, "taiji_sword": 0.90, "zhenwu_sword": 0.50, "taiji_fist": 1.10,
	"tongbei_fist": 0.45, "xiewan_hand": 0.40, "tiebi_kao": 0.90, "kaibei_hand": 1.60,
}
## 拳劲：拳掌每打中一次攒一层，每层让拳掌摧破多一成；一回合没用拳掌掉一层
const FISTS: Array[String] = ["bare_fist", "wudang_fist", "cotton_palm", "tiger_claw", "iron_palm", "taiji_fist", "tongbei_fist", "xiewan_hand", "tiebi_kao", "kaibei_hand"]
const FIST_BREAK := 0.10
const MAX_FIST_FORCE := 5
const ENEMY_BREAK := 0.50
const ENEMY_BREAK_HEAVY := 0.80

const DEFAULT_COLOR := Color("a9cfd6")


## 一门心法给多少内力（weight：主修 1，副修 0.6）
static func art_neili(tier: String, rank: int, weight: float) -> float:
	return float(TIER_NEILI.get(tier, 20.0)) * weight * (1.0 + float(maxi(1, rank) - 1) / 9.0)


## 各行真气合成一个数：最高的那一行 + 混元的八成。返回 {"value": int, "vein": String}，vein 是护体的五行
static func total_neili(by_vein: Dictionary) -> Dictionary:
	var best := 0.0
	for v: String in by_vein:
		if v != Wuxing.MIXED:
			best = maxf(best, float(by_vein[v]))
	var mixed := float(by_vein.get(Wuxing.MIXED, 0.0))
	return {"value": maxi(MIN_NEILI, roundi(best + Wuxing.MIXED_AS_OTHER * mixed)), "vein": Wuxing.top_vein(by_vein)}


## by_vein 不给，就当全部内力都在 vein 这一行（敌人）
static func setup(u: BattleUnit, neili: int, max_ward: int, vein: String = "", regen: float = REGEN, by_vein: Variant = null) -> void:
	u.neili = neili
	u.neili_by_vein = by_vein if by_vein is Dictionary else {vein: float(neili)}
	u.vein = vein
	u.max_ward = max_ward
	u.ward = max_ward
	u.ward_shown = max_ward
	u.ward_broken = 0
	u.ward_event = ""
	u.ward_regen = regen


## 这一招能打掉多少护体：系数 × 这一行的真气 × 生克
static func skill_power(attacker: BattleUnit, skill_id: String, target: BattleUnit = null) -> int:
	var vein := Wuxing.skill_vein(attacker, skill_id)
	var qi := float(attacker.neili)
	if Wuxing.skill_rule(skill_id)[0] != "" and attacker.neili > 0:
		qi = maxf(MIN_NEILI, Wuxing.line(attacker.neili_by_vein, vein))
	var force := 1.0 + FIST_BREAK * attacker.fist_force if FISTS.has(skill_id) else 1.0
	return roundi(qi * float(BREAK_COEFF.get(skill_id, 0.0)) * force * InnerArts.break_mult(attacker, target) * (Wuxing.matchup(vein, target.vein) if target != null else 1.0))


## 敌人的招式都随他自己的五行
static func enemy_power(attacker: BattleUnit, sk: Dictionary, target: BattleUnit = null) -> int:
	var coeff := float(sk.get("break", ENEMY_BREAK_HEAVY if bool(sk.get("heavy", false)) else ENEMY_BREAK))
	return roundi(float(attacker.neili) * coeff * InnerArts.break_mult(attacker, target) * (Wuxing.matchup(attacker.vein, target.vein) if target != null else 1.0))


## 这一下打上去会怎样，不改任何东西。state："none" 没有护体、"broken" 已在破体、"break" 这一下打破、"held" 打不破
static func preview(target: BattleUnit, power: int, raw_damage: int) -> Dictionary:
	var state := "held"
	if target.max_ward <= 0:
		state = "none"
	elif target.ward_broken > 0:
		state = "broken"
	elif power >= target.ward:
		state = "held" if MeridianPerks.holds(target) else "break"
	var dmg := maxi(1, roundi(float(raw_damage) * HELD_MULT)) if state == "held" else raw_damage
	return {"state": state, "damage": dmg}


## 能不能打出全额伤害：这一下打破，或者已经破着
static func opens(target: BattleUnit, power: int) -> bool:
	return str(preview(target, power, 1)["state"]) != "held"


## 真打上去：扣护体、记破体，返回最后的伤害。护体条和飘字等 apply_damage 那一刻才变
static func strike(target: BattleUnit, power: int, raw_damage: int) -> int:
	var r := preview(target, power, raw_damage)
	match str(r["state"]):
		"held":
			if power >= target.ward: # 大穴「不破」，只顶一次
				target.unbroken_used = true
				target.ward = maxi(1, roundi(target.max_ward * MeridianPerks.UNBROKEN_LEFT))
				target.ward_event = "unbroken"
			else:
				target.ward -= power
				target.ward_event = "held"
		"break":
			target.ward = 0
			target.ward_broken = InnerArts.broken_turns(target)
			InnerArts.end_buff(target) # 破体，运着的功也散了
			target.ward_event = "break"
	return int(r["damage"])


## 自己的回合结束：破体倒数，没破的回一点
static func end_turn(u: BattleUnit) -> void:
	if u.max_ward <= 0 or not u.is_alive:
		return
	if u.ward_broken > 0:
		u.ward_broken -= 1
		if u.ward_broken == 0:
			u.ward = maxi(1, roundi(u.max_ward * RESTART * InnerInjury.ward_mult(u)))
	else:
		u.ward = mini(u.max_ward, u.ward + maxi(1, roundi(u.max_ward * u.ward_regen * InnerInjury.ward_mult(u))))
	u.ward_shown = u.ward


## 能不能拦住从身边走开的人：木桩和没有护体的不会拦，破体的拦不住
static func can_block(u: BattleUnit) -> bool:
	return u.is_alive and u.unit_kind != "dummy" and u.max_ward > 0 and u.ward_broken == 0
