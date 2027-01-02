class_name InnerArts
extends RefCounted

## 内功在战斗里的效果（看板 #114），主角和有名有姓的对手用同一套。
##
## 运功（第六格）只看前台那一门，分两类：养气的不耗真气、回真气；发力的耗真气，换三回合强增益。
## 破体时增益立刻散掉。练到几重的特效分「运功」和「常驻」：运功的要放在前台，常驻的在运转就有。

const TUNA := "art_tuna_basic"
const TAIHUA := "art_taihua_yangqi"
const LUOHAN := "art_luohan_jingang"
const HOUTU := "art_houtu"
const EMEI := "art_emei_shierzhuang"
const CHUNYANG := "art_wudang_chunyang"
const TAIJI := "art_wudang_taiji"
const DANDING := "art_quanzhen_danding"
const YIJIN := "art_yijin_xisuijing"
const BAICHUAN := JianghuArts.BAICHUAN
const XUANYIN := "art_xuanyin" # 只有对手会

const BUFF_TURNS := 3
const HEAL := 120
const COST := 40
const NOURISH_QI := 60
const REST_QI := 60
const REST_HP := 60
const REST_WARD := 0.15
const REST_STAMINA := 15
const TAIJI_TAKE := 0.05 # 每层太极少受多少伤害
const TAIJI_DEAL := 0.10 # 太极剑、太极拳每层多加多少
const REFLECT := 0.20

## 前台运功：cost 真气、qi 回多少、cd、next 下一招加伤；
## 三回合增益：deal 伤害、break 摧破、guard 对方摧破你时打几折、cost_mult 出招真气
const CHANNEL := {
	TUNA: {"qi": NOURISH_QI, "cd": 3, "next": 0.25, "tag": "心法 · 养气", "note": "下一招 +25%"},
	TAIHUA: {"qi": NOURISH_QI, "cd": 2, "tag": "心法 · 养气"},
	LUOHAN: {"break": 1.30, "tag": "心法 · 摧破", "note": "摧破 +30%"},
	HOUTU: {"ward_cap": 0.50, "tag": "心法 · 护体", "note": "护体上限 +50%"},
	EMEI: {"cost_mult": 0.50, "tag": "心法 · 省真气", "note": "出招真气减半"},
	CHUNYANG: {"deal": 1.25, "tag": "心法 · 增伤", "note": "出招增伤 25%"},
	TAIJI: {"guard": 0.70, "ward": 0.40, "taiji": 2, "tag": "心法 · 守势", "note": "护体回四成，太极 2 层"},
	DANDING: {"deal": 1.15, "break": 1.15, "tag": "心法 · 攻势", "note": "伤害、摧破 +15%"},
	YIJIN: {"mend": 0.30, "once": true, "tag": "心法 · 护体", "note": "破体也能聚起三成护体"},
	BAICHUAN: {"qi": NOURISH_QI, "cd": 3, "cool": 1, "tag": "心法 · 养气", "note": "别的招冷却少一回合"},
	XUANYIN: {"hit": {"frost": 1}, "tag": "心法 · 寒劲", "note": "打中叠寒霜"},
}
const PLAIN := {"deal": 1.25, "tag": "心法 · 增伤", "note": "出招增伤 25%"} # 孤立测试没有内功时
const NAMES := {XUANYIN: "玄阴诀"}

## 各重特效：[几重, 哪一类, 说明]
const PERKS := {
	TUNA: [[5, "运功", "多回 15 真气"]],
	TAIHUA: [[5, "运功", "多回 15 真气"], [10, "常驻", "每回合回 5 真气"]],
	LUOHAN: [[5, "常驻", "护体多一成"], [10, "运功", "不吃卸劲和封步"]],
	HOUTU: [[5, "运功", "再叠身边敌人 1 层封步"], [10, "常驻", "调息多回一成半护体"]],
	EMEI: [[4, "运功", "清掉自己 2 层负面状态"], [7, "常驻", "每回合回 10 真气"], [10, "常驻", "真气过半时少受一成伤害"]],
	CHUNYANG: [[4, "运功", "身边一圈敌人各叠 2 层灼烧"], [7, "常驻", "火行招式伤害 +10%"], [10, "常驻", "打中灼烧的敌人，回 10 真气"]],
	TAIJI: [[4, "常驻", "开打自带 1 层太极"], [7, "常驻", "太极上限变 5 层"], [10, "常驻", "太极叠满时挨打，还回两成伤害"]],
	BAICHUAN: [[1, "常驻", "每装一门江湖武学，伤害多 3%；没有师门多 5%"], [4, "运功", "多回 15 真气"], [7, "常驻", "每门江湖武学再多加 1% 伤害"], [10, "常驻", "五格全是江湖武学，出招真气少两成"]],
	DANDING: [[4, "常驻", "调息多回三成"], [7, "常驻", "绝式少耗两成真气"], [10, "常驻", "每场第一次绝式不耗真气"]],
	YIJIN: [[4, "运功", "清光自己的负面状态"], [7, "常驻", "破体少一回合"], [10, "常驻", "每场一次，气血见底时不倒，回三成"]],
}


static var _names: Dictionary = {}


static func name_of(art: String) -> String:
	if _names.is_empty():
		_names = NAMES.duplicate()
		var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MartialMeridianSystem.DATA_PATH))
		for a: Dictionary in raw["internal_arts"]:
			_names[str(a["art_id"])] = str(a["display_name"])
	return str(_names.get(art, "运功"))


static func setup(u: BattleUnit, front: String, ranks: Dictionary) -> void:
	u.front_art = front
	u.art_ranks = ranks
	u.max_taiji = 5 if knows(u, TAIJI, 7) else 3
	if knows(u, LUOHAN, 5):
		u.max_ward = roundi(u.max_ward * 1.1)
		u.ward = u.max_ward
		u.ward_shown = u.ward


## 开打时自带的
static func open_battle(u: BattleUnit) -> void:
	if knows(u, TAIJI, 4):
		u.taiji = 1


## 在运转、而且练到了 rank 重
static func knows(u: BattleUnit, art: String, rank: int) -> bool:
	return int(u.art_ranks.get(art, 0)) >= rank


static func fronts(u: BattleUnit, art: String, rank: int = 1) -> bool:
	return u.front_art == art and knows(u, art, rank)


static func channel(u: BattleUnit) -> Dictionary:
	return CHANNEL.get(u.front_art, PLAIN)


## 运功期间的某一项增益，没在运功就是 fallback
static func buff(u: BattleUnit, key: String, fallback: Variant) -> Variant:
	return channel(u).get(key, fallback) if u.qi_buff_turns > 0 else fallback


static func is_nourish(art: String) -> bool:
	return (CHANNEL.get(art, PLAIN) as Dictionary).has("qi")


## 第六格的数据：随前台内功变
static func channel_def(art: String, rank: int) -> Dictionary:
	var c: Dictionary = CHANNEL.get(art, PLAIN)
	var notes: Array[String] = ["气血 +%d" % HEAL]
	if c.has("note"):
		notes.append(str(c["note"]))
	var out := {"tag": c["tag"], "range": 0, "qi_cost": 0 if c.has("qi") else COST, "qi_gain": 0, "cd": int(c.get("cd", 4)), "notes": notes}
	if c.has("qi"):
		out["qi_gain"] = int(c["qi"]) + (15 if (art in [TUNA, TAIHUA] and rank >= 5) or (art == BAICHUAN and rank >= 4) else 0)
	elif not c.has("once"):
		notes.append("持续三回合")
	return out


static func can_channel(u: BattleUnit) -> bool:
	return u.front_art != "" and u.channel_cd == 0 and u.qi >= (0 if is_nourish(u.front_art) else COST)


## 身边有人才划算的运功：纯阳功四重烧一圈、厚土诀五重封一圈
static func wants_neighbours(u: BattleUnit) -> bool:
	return fronts(u, CHUNYANG, 4) or fronts(u, HOUTU, 5)


## 运功的真气进出。养气的先养内伤、把上限抬回来，再加真气。返回实际回了多少
static func channel_qi(u: BattleUnit, cost: int, gain: int) -> int:
	if is_nourish(u.front_art):
		InnerInjury.heal(u, InnerInjury.NOURISH_HEAL)
	u.qi = maxi(0, u.qi - cost)
	var had := u.qi
	u.qi = mini(u.max_qi, u.qi + gain)
	return u.qi - had


## 养气的功值不值得运：真气离没受伤时的上限差得够多，内伤也算在里面
static func needs_nourish(u: BattleUnit, gap: int) -> bool:
	return InnerInjury.full_qi(u) - u.qi >= gap


## 运起功来：回血、起增益。真气的进出在 channel_qi
static func start_channel(u: BattleUnit, ring: Array[BattleUnit]) -> void:
	end_buff(u)
	var c := channel(u)
	u.apply_heal(HEAL, 0)
	u.next_hit_bonus = maxf(u.next_hit_bonus, float(c.get("next", 0.0)))
	if not c.has("qi") and not c.has("once"):
		u.qi_buff_turns = BUFF_TURNS + 1 # 出手这一回合不算
	if c.has("ward_cap"):
		u.ward_bonus = roundi(u.max_ward * float(c["ward_cap"]))
		u.max_ward += u.ward_bonus
		if u.ward_broken == 0:
			u.ward += u.ward_bonus
	if c.has("ward") and u.ward_broken == 0:
		u.ward = mini(u.max_ward, u.ward + roundi(u.max_ward * float(c["ward"])))
	if c.has("mend"):
		u.ward_broken = 0
		u.ward = mini(u.max_ward, u.ward + roundi(u.max_ward * float(c["mend"])))
	u.ward_shown = u.ward
	u.taiji = mini(u.max_taiji, u.taiji + int(c.get("taiji", 0)))
	if fronts(u, EMEI, 4):
		Statuses.cleanse(u, 2)
	if fronts(u, YIJIN, 4):
		u.statuses.clear()
	for foe in ring:
		if fronts(u, CHUNYANG, 4):
			Statuses.add(foe, "burn", 2)
		if fronts(u, HOUTU, 5):
			Statuses.add(foe, "root", 1)


## 增益散掉：到点、破体、换前台都走这里
static func end_buff(u: BattleUnit) -> void:
	u.qi_buff_turns = 0
	if u.ward_bonus > 0:
		u.max_ward -= u.ward_bonus
		u.ward = mini(u.ward, u.max_ward)
		u.ward_bonus = 0


static func begin_turn(u: BattleUnit) -> void:
	u.taiji_fed = false
	u.qi = mini(u.max_qi, u.qi + roundi(((5 if knows(u, TAIHUA, 10) else 0) + (10 if knows(u, EMEI, 7) else 0)) * Statuses.qi_mult(u)))
	if u.channel_cd > 0 and not Statuses.is_frozen(u):
		u.channel_cd -= 1


static func end_turn(u: BattleUnit) -> void:
	u.rested = maxi(0, u.rested - 1)
	if u.qi_buff_turns > 0:
		u.qi_buff_turns -= 1
		if u.qi_buff_turns == 0:
			end_buff(u)


## 调息：真气、气血、护体、精力都回一点，负面状态各掉 1 层。返回真正回了多少 {"hp", "qi"}
static func rest(u: BattleUnit) -> Dictionary:
	var k := 1.3 if knows(u, DANDING, 4) else 1.0
	var hp := u.hp
	var qi := u.qi
	InnerInjury.heal(u, InnerInjury.REST_HEAL * k)
	u.apply_heal(roundi(REST_HP * k), roundi(REST_QI * k) + (MeridianPerks.TIDE_QI if MeridianPerks.has(u, "tide") else 0))
	if u.max_ward > 0 and u.ward_broken == 0:
		u.ward = mini(u.max_ward, u.ward + roundi(u.max_ward * (REST_WARD * k + (0.15 if knows(u, HOUTU, 10) else 0.0))))
		u.ward_shown = u.ward
	u.stamina = mini(u.max_stamina, u.stamina + roundi(REST_STAMINA * k))
	Statuses.fade(u)
	u.rested = 2 # 这回合收尾掉 1，隔一回合才又想调息
	return {"hp": u.hp - hp, "qi": u.qi - qi}


## 挨了一下：练太极功的每回合攒 1 层
static func feed_taiji(u: BattleUnit) -> void:
	if not u.taiji_fed and u.is_alive and knows(u, TAIJI, 1):
		u.taiji_fed = true
		u.taiji = mini(u.max_taiji, u.taiji + 1)


static func reflects(u: BattleUnit) -> bool:
	return u.taiji >= u.max_taiji and knows(u, TAIJI, 10)


static func is_immune(u: BattleUnit, status: String) -> bool:
	return status in ["slack", "root"] and u.qi_buff_turns > 0 and fronts(u, LUOHAN, 10)


## 易筋洗髓经十重：每场一次不倒
static func second_wind(u: BattleUnit) -> bool:
	if u.second_wind_used or not knows(u, YIJIN, 10):
		return false
	u.second_wind_used = true
	return true


## 打出去的伤害乘多少（vein 是这一招的五行）
static func deal_mult(u: BattleUnit, vein: String) -> float:
	var m := float(buff(u, "deal", 1.0)) * Statuses.deal_mult(u)
	return m * (1.10 if vein == "chunyang" and knows(u, CHUNYANG, 7) else 1.0)


## 受到的伤害乘多少
static func take_mult(u: BattleUnit) -> float:
	var m := (1.0 - TAIJI_TAKE * u.taiji) * MeridianPerks.take_mult(u)
	return m * (0.90 if knows(u, EMEI, 10) and u.qi * 2 > u.max_qi else 1.0)


## 摧破乘多少：出招人的增益 × 挨打人的守势
static func break_mult(u: BattleUnit, target: BattleUnit) -> float:
	return MeridianPerks.break_mult(u) * float(buff(u, "break", 1.0)) * (float(buff(target, "guard", 1.0)) if target != null else 1.0)


static func broken_turns(u: BattleUnit) -> int:
	return Ward.BROKEN_TURNS - (1 if knows(u, YIJIN, 7) else 0)
