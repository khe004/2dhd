class_name WudangTriad
extends RefCounted

## 武当的归元、太极、无极（看板 #150）：借力打力。主角和对手同一套规则，没有几率。
##
## 归元（收）：混元招打中就攒。真气过三成时替自己挡伤，挡下的力道耗真气；真气不到三成时每回合回真气。
## 太极（化）：每挨一下，一层归元化成一层太极。太极减伤，贴身打来的力道还回去一截。
## 无极（发）：太极剑、太极拳、纯阳功把太极变成无极。无极加伤害；挨打时震伤身边一圈，震一次少一层。
##
## 一下打来先按手里现有的层数算（挡、减、还、震），算完再转层。被闪开的不算挨打。

const MAX_GUIYUAN := 3
const MAX_WUJI := 3
const LOW_QI := 0.30 # 真气高过这个就挡伤，不到就回气
const BLOCK := 0.20 # 每层归元挡几成
const DAMAGE_PER_QI := 2.0 # 一点真气挡几点伤害
const REGAIN := 0.10 # 真气低的时候每回合回几成
const TURNS_PER_ROUND := 2 # 一回合最多几层归元化成太极
const REFLECT := 0.05 # 每层太极还回去几成力道
const REFLECT_BREAK := 0.10 # 还回去的力道，每层带对方自己几成摧破
const WUJI_DEAL := 0.12 # 每层无极多打多少
const BURST := 0.05 # 无极震伤身边的人，按气血上限算，头目减半


static func clear(u: BattleUnit) -> void:
	u.guiyuan = 0
	u.guiyuan_turned = 0
	u.wuji = 0
	u.wuji_burst = false


static func has_qi(u: BattleUnit) -> bool:
	return u.max_qi > 0 and u.qi > u.max_qi * LOW_QI


# ------------------------------------------------------------------ 攒

static func add_guiyuan(u: BattleUnit, n: int) -> int:
	var had := u.guiyuan
	u.guiyuan = clampi(had + n, 0, MAX_GUIYUAN)
	return u.guiyuan - had


static func add_wuji(u: BattleUnit, n: int) -> int:
	var had := u.wuji
	u.wuji = clampi(had + n, 0, MAX_WUJI)
	return u.wuji - had


## 太极满了，多出来的变成无极
static func add_taiji(u: BattleUnit, n: int) -> void:
	var over := maxi(0, u.taiji + n - u.max_taiji)
	u.taiji += n - over
	add_wuji(u, over)


## 太极用掉，用几层得几层无极。keep 是留下几层
static func turn_to_wuji(u: BattleUnit, keep: int = 0) -> void:
	var used := maxi(0, u.taiji - keep)
	u.taiji -= used
	add_wuji(u, used)


static func begin_turn(u: BattleUnit) -> void:
	u.guiyuan_turned = 0
	u.wuji_burst = false
	if u.guiyuan > 0 and u.max_qi > 0 and not has_qi(u):
		u.qi = mini(u.max_qi, u.qi + roundi(u.max_qi * REGAIN * Statuses.qi_mult(u)))


## 破体：归元散光，太极剩一半
static func shatter(u: BattleUnit) -> void:
	u.guiyuan = 0
	u.taiji /= 2


# ------------------------------------------------------------------ 挨打

## 归元挡下多少，不改任何东西。返回 {"damage": 还剩多少, "qi": 耗多少真气}
static func preview_block(u: BattleUnit, layers: int, damage: int) -> Dictionary:
	if layers <= 0 or damage <= 1 or not has_qi(u):
		return {"damage": damage, "qi": 0}
	var stopped := mini(roundi(damage * BLOCK * layers), int(u.qi * DAMAGE_PER_QI))
	return {"damage": maxi(1, damage - stopped), "qi": ceili(stopped / DAMAGE_PER_QI)}


## 一下打在身上：先过护体，剩下的归元再挡。破体会打散归元，但这一下还按打散之前的层数挡
static func strike(u: BattleUnit, power: int, raw: int) -> int:
	var layers := u.guiyuan
	var r := preview_block(u, layers, Ward.strike(u, power, raw))
	u.qi -= int(r["qi"])
	return int(r["damage"])


## 打完转层：有归元就化成太极；没有归元、练着太极功的，每回合也能攒 1 层
static func after_hit(u: BattleUnit) -> void:
	if not u.is_alive:
		return
	if u.guiyuan > 0 and u.guiyuan_turned < TURNS_PER_ROUND:
		u.guiyuan -= 1
		u.guiyuan_turned += 1
		add_taiji(u, 1)
	elif u.guiyuan == 0:
		InnerArts.feed_taiji(u)


## 还回去的力道（还没过对方的护体）。force 是打来的外伤，没算挨打人的护体
static func reflect_damage(layers: int, force: float) -> int:
	return roundi(force * REFLECT * layers)


static func reflect_break(layers: int, power: int) -> int:
	return roundi(power * REFLECT_BREAK * layers)


## 无极震一下，身边每个人掉多少气血
static func burst_damage(foe: BattleUnit) -> int:
	return maxi(1, roundi(foe.max_hp * BURST * (0.5 if foe.is_boss else 1.0)))


static func is_near(a: BattleUnit, b: BattleUnit) -> bool:
	var d := (a.grid_cell - b.grid_cell).abs()
	return maxi(d.x, d.y) == 1


# ------------------------------------------------------------------ 出招

static func deal_mult(u: BattleUnit) -> float:
	return 1.0 + WUJI_DEAL * u.wuji


## 用光太极、用光无极的招，威力乘多少。sk 是主角或对手的招式数据
static func spend_mult(u: BattleUnit, sk: Dictionary) -> float:
	var m := 1.0
	if bool(sk.get("taiji", false)):
		m += (InnerArts.TAIJI_DEAL + float(sk.get("taiji_deal", 0.0))) * u.taiji
	return m + float(sk.get("wuji_deal", 0.0)) * u.wuji


## 出完招用掉的层数，没打中也用掉
static func spend(u: BattleUnit, sk: Dictionary) -> void:
	if sk.has("wuji_deal"):
		u.wuji = 0
	if bool(sk.get("taiji", false)):
		turn_to_wuji(u, int(sk.get("taiji_keep", 0)))


## 打中以后得几层归元：招式自带的，加上混元招打到卸劲或灼烧的人多得 1 层。marked 是出手前就有
static func gain_of(sk: Dictionary, vein: String, marked: bool) -> int:
	return int(sk.get("guiyuan", 0)) + (1 if marked and vein == Wuxing.MIXED else 0)
