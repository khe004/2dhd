class_name InnerInjury
extends RefCounted

## 内伤（看板 #118）：招式的伤害按比例分成外伤和内伤。外伤扣气血；内伤压低真气上限，压得越低，护体回得越慢。
## 内伤最多压掉七成真气，再多的照样算外伤。没练内功的人（喽啰、野兽、木桩）没有真气可伤，全算外伤。
## 主角和对手同一套规则，打完就清，不带出战斗。

const SHARE := {
	"basic_thrust": 0.10, "bare_fist": 0.10, "taiyi_sword": 0.10, "wudang_fist": 0.20,
	"dragon_pierce": 0.10, "liuyun_sword": 0.10, "cotton_palm": 0.70, "tiger_claw": 0.20,
	"cuihu_sweep": 0.20, "liangyi_sword": 0.20, "iron_palm": 0.30,
	"sword_array_ult": 0.10, "taiji_sword": 0.30, "zhenwu_sword": 0.10, "taiji_fist": 0.40,
	"tongbei_fist": 0.10, "xiewan_hand": 0.20, "tiebi_kao": 0.20, "kaibei_hand": 0.30,
}
const ENEMY_SHARE := 0.10 # 对手的招式没写 inner 时
const RATE := 2.0 # 伤掉一成气血的力道，换成内伤压两成真气
const MAX_WOUND := 0.70
const REST_HEAL := 0.15 # 调息养回几成
const NOURISH_HEAL := 0.20 # 吐纳诀、太华养气诀运一次功养回几成


static func can_wound(u: BattleUnit) -> bool:
	return u.front_art != "" and u.max_qi > 0


## 没受内伤时的真气上限
static func full_qi(u: BattleUnit) -> int:
	return u.max_qi + u.inner_wound


## 把一下伤害分开，不改任何东西。返回 {"outer": 扣气血多少, "wound": 压真气上限多少}
static func preview(u: BattleUnit, damage: int, share: float) -> Dictionary:
	if share <= 0.0 or damage <= 1 or not can_wound(u):
		return {"outer": damage, "wound": 0}
	var inner := damage * share
	var per := RATE * full_qi(u) / u.max_hp # 一点伤害压多少真气
	var room := maxi(0, roundi(full_qi(u) * MAX_WOUND) - u.inner_wound - u.pending_wound)
	var wound := mini(roundi(inner * per), room)
	return {"outer": maxi(1, damage - roundi(minf(inner, wound / per))), "wound": wound}


## 真打上去：内伤先记着，等 apply_damage 那一刻才落到真气上。返回扣气血多少
static func strike(u: BattleUnit, damage: int, share: float) -> int:
	var r := preview(u, damage, share)
	u.pending_wound += int(r["wound"])
	return int(r["outer"])


static func enemy_share(sk: Dictionary) -> float:
	return float(sk.get("inner", ENEMY_SHARE))


## 记着的内伤落下来，返回压了多少
static func settle(u: BattleUnit) -> int:
	var n := u.pending_wound
	u.pending_wound = 0
	u.inner_wound += n
	u.max_qi -= n
	u.qi = mini(u.qi, u.max_qi)
	return n


static func heal(u: BattleUnit, pct: float) -> void:
	var n := mini(u.inner_wound, roundi(full_qi(u) * pct))
	u.inner_wound -= n
	u.max_qi += n


static func clear(u: BattleUnit) -> void:
	u.inner_wound = 0
	u.pending_wound = 0


## 换了前台内功，真气上限重算过：内伤按原来的几成接着压
static func reapply(u: BattleUnit, pct: float) -> void:
	u.inner_wound = mini(roundi(u.max_qi * pct), roundi(u.max_qi * MAX_WOUND))
	u.max_qi -= u.inner_wound


## 伤了几成
static func severity(u: BattleUnit) -> float:
	return float(u.inner_wound) / maxi(1, full_qi(u))


## 护体回得多快：伤到头是平时的三成
static func ward_mult(u: BattleUnit) -> float:
	return 1.0 - severity(u)
