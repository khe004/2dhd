class_name JianghuArts
extends RefCounted

## 江湖武学（看板 #148）：不属于哪一派，谁都能学，拜了师也能学。这里是新加的四招和百川诀的规则；
## 早先的五招（基础剑法、游龙穿云、翠湖横扫、翠湖剑阵、踏雪无痕）数据还在 BattleManager.SKILLS。
## 数值都是首版占位。演出在 jianghu_moves.gd。

const BAICHUAN := "art_baichuan"
const EARLIER: Array[String] = ["basic_thrust", "dragon_pierce", "cuihu_sweep", "sword_array_ult", "snow_qinggong"]

const BAICHUAN_DEAL := 0.03 # 百川诀：每装一门江湖武学多打多少
const BAICHUAN_LONER := 0.05 # 没有师门的人
const BAICHUAN_DEEP := 0.01 # 七重，每门再多
const BAICHUAN_FULL := 5 # 五个出招格全是江湖武学
const BAICHUAN_COST := 0.80 # 十重，装满时出招真气打几折

const SKILLS: Dictionary = {
	"tongbei_fist": {
		"index": 0, "key": "1", "id": "tongbei_fist", "name": "通背拳", "short_name": "通背拳",
		"tag": "直线 2 格 · 回气", "icon": "icon_skill_1_basic.png",
		"qi_cost": 0, "qi_gain": 25, "cd": 0, "range": 2,
		"target_mode": "CARDINAL_DIR", "aoe_type": "LINE_2", "mult": 0.90, "ends_turn": true,
		"desc": "劲从背上过，一拳打到身前 2 格，回真气 25。",
		"mini_aoe": [[2, 1], [2, 2]], "mini_origin": [2, 3],
	},
	"xiewan_hand": {
		"index": 1, "key": "2", "id": "xiewan_hand", "name": "市井卸腕散手", "short_name": "卸腕手",
		"tag": "单体 · 卸劲", "icon": "icon_skill_2_pierce.png", "banner": true,
		"qi_cost": 25, "qi_gain": 0, "cd": 1, "range": 1, "apply": {"slack": 2},
		"target_mode": "CARDINAL_DIR", "aoe_type": "SINGLE", "mult": 0.70, "ends_turn": true,
		"desc": "搭住手腕一拧，打中叠 2 层卸劲。",
		"mini_aoe": [[2, 1]], "mini_origin": [2, 2],
	},
	"tiebi_kao": {
		"index": 2, "key": "3", "id": "tiebi_kao", "name": "铁臂靠", "short_name": "铁臂靠",
		"tag": "单体 · 撞退", "icon": "icon_skill_3_sweep.png",
		"qi_cost": 45, "qi_gain": 0, "cd": 3, "range": 1, "knockback": 2, "wall_stun": 1,
		"target_mode": "CARDINAL_DIR", "aoe_type": "SINGLE", "mult": 1.35, "ends_turn": true, "cinematic": 1.40, "heavy": true,
		"desc": "整个人靠上去，把人撞退 2 格；撞上墙或别人，停一回合。",
		"mini_aoe": [[2, 1]], "mini_origin": [2, 2],
	},
	"kaibei_hand": {
		"index": 3, "key": "4", "id": "kaibei_hand", "name": "开碑手", "short_name": "开碑手",
		"tag": "单体 · 破护体", "icon": "icon_skill_4_ult.png",
		"qi_cost": 80, "qi_gain": 0, "cd": 4, "range": 1, "ward_crush": 0.40,
		"target_mode": "CARDINAL_DIR", "aoe_type": "SINGLE", "mult": 2.40, "ends_turn": true, "cinematic": 2.60, "heavy": true,
		"desc": "开碑裂石的一掌。对手护体越满，打得越重，最多多四成。",
		"mini_aoe": [[2, 1]], "mini_origin": [2, 2],
	},
}


static func is_jianghu(skill_id: String) -> bool:
	return SKILLS.has(skill_id) or EARLIER.has(skill_id)


## 护体剩得越多，开碑手打得越重。破体或者没有护体就没有加成
static func crush_mult(sk: Dictionary, defender: BattleUnit) -> float:
	if defender == null or not sk.has("ward_crush") or defender.max_ward <= 0 or defender.ward_broken > 0:
		return 1.0
	return 1.0 + float(sk["ward_crush"]) * clampf(float(defender.ward) / float(defender.max_ward), 0.0, 1.0)


## 百川诀的常驻：装着几门江湖武学，什么招都多打一点。并进 worn_perks，"all" 是加伤，"cost" 是省真气
static func worn(u: BattleUnit, equipped: Array[String], loner: bool) -> Dictionary:
	if not InnerArts.knows(u, BAICHUAN, 1):
		return {}
	var n := equipped.filter(is_jianghu).size()
	var each := (BAICHUAN_LONER if loner else BAICHUAN_DEAL) + (BAICHUAN_DEEP if InnerArts.knows(u, BAICHUAN, 7) else 0.0)
	var out := {"all": each * n}
	if n >= BAICHUAN_FULL and InnerArts.knows(u, BAICHUAN, 10):
		out["cost"] = BAICHUAN_COST
	return out
