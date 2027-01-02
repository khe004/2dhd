class_name MovePerks
extends RefCounted

## 招式练到几重的特效（看板 #114）。上品以上在四、七、十重，凡品良品在五、十重。
## 每条是 [几重, 说明, 改什么]：数字往招式数据上加，字典（叠状态）按项加，"worn" 是装着就有的。
## 改完的招式数据直接放进出招格，战斗里其余地方照常读，不用知道重数。

const TABLE := {
	"basic_thrust": [[5, "装着就有：剑法伤害 +5%", {"worn": {"sword": 0.05}}]],
	"wudang_fist": [[5, "装着就有：拳掌伤害 +5%", {"worn": {"fist": 0.05}}]],
	"taiyi_sword": [
		[5, "装着就有：武当剑法伤害 +7%", {"worn": {"wudang_sword": 0.07}}],
		[10, "打破体的敌人，多叠 1 层剑气", {"broken_sword_qi": 1}],
	],
	"liuyun_sword": [
		[5, "下一回合多走 1 格", {"next_move": 1}],
		[10, "打中叠 1 层灼烧", {"apply": {"burn": 1}}],
	],
	"cotton_palm": [
		[5, "打中再叠 1 层卸劲", {"apply": {"slack": 1}}],
		[10, "绵劲多留两回合", {"mianjin_turns": 2}],
	],
	"dragon_pierce": [
		[5, "打中叠 1 层流血", {"apply": {"bleed": 1}}],
		[10, "背后出手，流血再多叠 1 层", {"back_apply": {"bleed": 1}}],
	],
	"cuihu_sweep": [
		[5, "打中叠 1 层封步", {"apply": {"root": 1}}],
		[10, "打中三人以上，伤害 +20%", {"crowd_bonus": 0.20}],
	],
	"heyun_step": [
		[5, "下一招加成 25% 变 35%", {"next_hit": 0.10}],
		[10, "落在敌人背后，冷却少一回合", {"behind_cd": 1}],
	],
	"snow_qinggong": [
		[5, "下一回合多走 1 格", {"next_move": 1}],
		[10, "落地清掉自己 2 层负面状态", {"cleanse": 2}],
	],
	"liangyi_sword": [
		[4, "每一剑多叠 1 层剑气", {"sword_qi": 2}],
		[7, "剑气叠满时，冷却少一回合", {"full_cd": 1}],
		[10, "装着就有：剑气上限变 7 层", {"worn": {"sword_qi_cap": 2}}],
	],
	"taiji_sword": [
		[4, "冷却少一回合", {"cd": -1}],
		[7, "每层太极加的伤害，一成变一成半", {"taiji_deal": 0.05}],
		[10, "打完留 1 层太极", {"taiji_keep": 1}],
	],
	"zhenwu_sword": [
		[4, "出手距离 3 格变 4 格", {"range": 1}],
		[7, "打中叠 3 层灼烧", {"apply": {"burn": 3}}],
		[10, "引爆剑气，每层再加 5%", {"detonate_bonus": 0.05}],
	],
	"tiger_claw": [
		[4, "冷却少一回合", {"cd": -1}],
		[7, "打中再叠 2 层卸劲", {"apply": {"slack": 2}}],
		[10, "对破体的敌人，一爪就扣住脉门", {"broken_lock": 1}],
	],
	"iron_palm": [
		[4, "打退两格变三格", {"knockback": 1}],
		[7, "撞上墙或人，叠 2 层封步", {"wall_root": 2}],
		[10, "引爆绵劲，每层再加一成", {"mianjin_bonus": 0.10}],
	],
	"taiji_fist": [
		[4, "出手距离 3 格变 4 格", {"range": 1}],
		[7, "打中的人各叠 2 层卸劲", {"apply": {"slack": 2}}],
		[10, "每打中一人，护体回一成", {"hit_ward": 0.10}],
	],
	"sword_array_ult": [
		[4, "冷却少一回合", {"cd": -1}],
		[7, "打中叠 2 层流血", {"apply": {"bleed": 2}}],
		[10, "打流血的敌人，伤害 +20%", {"bleed_bonus": 0.20}],
	],
	"tongbei_fist": [[5, "装着就有：拳掌伤害 +5%", {"worn": {"fist": 0.05}}]],
	"xiewan_hand": [
		[5, "打中一人，护体回一成", {"hit_ward": 0.10}],
		[10, "打中再叠 1 层卸劲", {"apply": {"slack": 1}}],
	],
	"tiebi_kao": [
		[5, "撞上墙或人，再叠 2 层封步", {"wall_root": 2}],
		[10, "撞退两格变三格", {"knockback": 1}],
	],
	"kaibei_hand": [
		[4, "冷却少一回合", {"cd": -1}],
		[7, "打中叠 2 层流血", {"apply": {"bleed": 2}}],
		[10, "护体满时，多四成变多六成", {"ward_crush": 0.20}],
	],
	"tiyun_zong": [
		[4, "5 格变 6 格", {"range": 1}],
		[7, "落地后这回合不受贴身牵制", {"slip": 1}],
		[10, "每场第一次不耗精力", {"first_free": 1}],
	],
}


## 练到 rank 重时这一招的数据
static func apply(def: Dictionary, rank: int) -> Dictionary:
	var out := def.duplicate()
	for p: Array in TABLE.get(str(def["id"]), []):
		if rank < int(p[0]):
			continue
		for key: String in p[2]:
			var v: Variant = p[2][key]
			if v is Dictionary:
				var d := (out.get(key, {}) as Dictionary).duplicate()
				for k: String in v:
					d[k] = d.get(k, 0) + v[k]
				out[key] = d
			else:
				out[key] = out.get(key, 0) + v
	return out


## 装着就有的，几招加在一起。weapon 是 "sword"、"fist"、"wudang_sword"、"sword_qi_cap"
static func worn(loadout: Array[Dictionary]) -> Dictionary:
	var out := {}
	for def in loadout:
		var w: Dictionary = def.get("worn", {})
		for k: String in w:
			out[k] = out.get(k, 0) + w[k]
	return out


## 装着的招给 skill_id 加多少伤害
static func worn_bonus(w: Dictionary, skill_id: String) -> float:
	var kind := weapon_of(skill_id)
	var b := float(w.get(kind, 0.0)) + float(w.get("all", 0.0))
	if kind == "sword" and BattleManager.WUDANG_SKILLS.has(skill_id):
		b += float(w.get("wudang_sword", 0.0))
	return b


static var _weapons: Dictionary = {}


static func weapon_of(skill_id: String) -> String:
	if _weapons.is_empty():
		var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MartialMeridianSystem.DATA_PATH))
		for s: Dictionary in raw["skills"]:
			_weapons[str(s["skill_id"])] = str(s["weapon_type"])
	return "fist" if skill_id == "bare_fist" else str(_weapons.get(skill_id, ""))
