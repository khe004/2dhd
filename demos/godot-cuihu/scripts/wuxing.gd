class_name Wuxing
extends RefCounted

## 五行（看板 #105）：每门内功、每招、每个对手属哪一行，生克，以及一招的五行真气够不够。
##
## 内部沿用原来的脉名：金刚=金、惊雷=木、玄阴=水、纯阳=火、厚土=土、归元=混元。
## 生克只管摧破，不管伤害；五行真气不够，只减威力，摧破本来就按真气多少算。

const MIXED := "guiyuan"
const CHARS := {"jingang": "金", "jinglei": "木", "xuanyin": "水", "chunyang": "火", "houtu": "土", "guiyuan": "元"}
const NAMES := {"jingang": "金", "jinglei": "木", "xuanyin": "水", "chunyang": "火", "houtu": "土", "guiyuan": "混元"}
const COLORS := {
	"jingang": Color("e6cf92"), "jinglei": Color("58b79c"), "xuanyin": Color("5a9fd8"),
	"chunyang": Color("ee8a3c"), "houtu": Color("bd8748"), "guiyuan": Color("dfe8ea"),
}
## 金克木，木克土，土克水，水克火，火克金
const COUNTERS := {"jingang": "jinglei", "jinglei": "houtu", "houtu": "xuanyin", "xuanyin": "chunyang", "chunyang": "jingang"}
const ADVANTAGE := 1.5
const DISADVANTAGE := 0.7
const MIXED_AS_OTHER := 0.80 # 混元顶替别的行，算几成
const OTHER_AS_MIXED := 0.60 # 反过来，最高的一行顶替混元，算几成
const MIN_FULFIL := 0.40 # 五行真气再不够，威力也剩四成

static var _rules: Dictionary = {} # skill_id -> [脉, 要多少真气]，来自 martial_meridians.json


## 一招属哪一行、要多少真气。空串是没有五行的招（凡品、轻功）
static func skill_rule(skill_id: String) -> Array:
	if _rules.is_empty():
		var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MartialMeridianSystem.DATA_PATH))
		for s: Dictionary in raw["skills"]:
			_rules[str(s["skill_id"])] = [str(s["vein_id"]), int(s.get("neili_req", 0))]
	return _rules.get(skill_id, ["", 0])


## 这个人使这一招是哪一行：没有五行的招跟着他自己最高的那一行
static func skill_vein(u: BattleUnit, skill_id: String) -> String:
	var v := str(skill_rule(skill_id)[0])
	return v if v != "" else u.vein


## 使这一行的招时，能用上多少真气
static func line(by_vein: Dictionary, vein: String) -> float:
	var mixed := float(by_vein.get(MIXED, 0.0))
	if vein == MIXED:
		var best := 0.0
		for v: String in by_vein:
			if v != MIXED:
				best = maxf(best, float(by_vein[v]))
		return mixed + OTHER_AS_MIXED * best
	return float(by_vein.get(vein, 0.0)) + MIXED_AS_OTHER * mixed


## 护体属哪一行：真气最高的那一行
static func top_vein(by_vein: Dictionary) -> String:
	var out := MIXED
	for v: String in by_vein:
		if float(by_vein[v]) > float(by_vein.get(out, 0.0)):
			out = v
	return out


## 够几成（0.4 到 1）。没有内力的单位（木桩、原型数值）不算这一项
static func fulfil(u: BattleUnit, skill_id: String) -> float:
	var rule := skill_rule(skill_id)
	if int(rule[1]) <= 0 or u.neili <= 0:
		return 1.0
	return MeridianPerks.fulfil(u, str(rule[0]), clampf(line(u.neili_by_vein, str(rule[0])) / float(rule[1]), MIN_FULFIL, 1.0))


static func matchup(attack_vein: String, ward_vein: String) -> float:
	if attack_vein == "" or ward_vein == "":
		return 1.0
	if COUNTERS.get(attack_vein, "") == ward_vein:
		return ADVANTAGE
	if COUNTERS.get(ward_vein, "") == attack_vein:
		return DISADVANTAGE
	return 1.0
