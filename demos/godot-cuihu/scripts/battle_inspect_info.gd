class_name BattleInspectInfo
extends RefCounted

## 战斗查看页要写的内容（看板 #131）。只读不改，数字全部用战斗里同一批函数现算，和真打出来的一致；
## 对手没有的东西（四维、暴击、装备）不编，直接不写。

const CENTER := Vector2i(7, 8) # 画范围图时假想的站位：盘面中间靠下，朝上出手
const UP := Vector2i(0, -1)


## 当前数值。每条 [图标, 名称, 数值, 和平时比（1 高了 / -1 低了 / 0 没变）]
static func stats(u: BattleUnit) -> Array:
	var atk := roundi(u.atk * u.get_atk_buff_mult())
	var def := roundi(u.get_effective_def())
	var move := u.get_effective_move_range()
	if u.unit_kind == "dummy":
		move = 0
	var out := [
		["sword", "攻击", str(atk), signi(atk - u.atk)],
		["shield", "防御", str(def), signi(def - u.def_stat)],
		["wing", "身速", str(u.spd), 0],
		["boot", "移动", "%d 格" % move, signi(move - u.base_move)],
	]
	if u.neili > 0:
		out.append(["drop", "内力", str(u.neili), 0])
	var front := u.get_effective_front_dr()
	if front > 0.0:
		out.append(["shield", "正面减伤", CharacterPage._pct(front), signi(roundi((front - u.front_dr_bonus) * 1000.0))])
	if u.is_player: # 只有主角会暴击、闪避、追击
		out.append(["burst", "暴击", CharacterPage._pct(u.crit_rate), 0])
		out.append(["burst", "暴击伤害", CharacterPage._pct(u.crit_damage_mult), 0])
		out.append(["swirl", "闪避", CharacterPage._pct(u.dodge_rate), 0])
		if u.combo_rate > 0.0:
			out.append(["twin", "追击", CharacterPage._pct(u.combo_rate), 0])
	return out


## 身上的状态。每条 {char 印上的字, vein 印的颜色, name, count, desc, good}
static func states(u: BattleUnit, hero_atk: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var add := func(ch: String, vein: String, title: String, count: String, desc: String, good: bool) -> void:
		out.append({"char": ch, "vein": vein, "name": title, "count": count, "desc": desc, "good": good})
	# 坏的写在前头
	if u.ward_broken > 0:
		add.call("破", "jingang", "破体", "%d 回合" % u.ward_broken, "没有护体，挨打吃全额伤害，也拦不住人", false)
	if u.stun_turns > 0:
		add.call("扣", "chunyang", "筋脉扣死", "", "下一回合动不了", false)
	elif u.pulse_locks > 0:
		add.call("扣", "chunyang", "扣脉", "%d 层" % u.pulse_locks, "满 %d 层停一回合" % (BattleUnit.PULSE_LOCK * (2 if u.is_boss else 1)), false)
	if u.mianjin > 0:
		var dmg := maxi(1, roundi(hero_atk * BattleManager.MIANJIN_MULT * u.mianjin))
		var hurt := InnerInjury.preview(u, dmg, 1.0) # 和发作时一样分内外
		var pay := "真气上限少 %d，气血掉 %d" % [hurt["wound"], hurt["outer"]] if int(hurt["wound"]) > 0 else "气血掉 %d" % hurt["outer"]
		add.call("绵", "guiyuan", "绵劲", "%d 层" % u.mianjin, "每回合开始%s，还有 %d 回合" % [pay, u.mianjin_turns], false)
	for id: String in Statuses.ORDER:
		var n := Statuses.layers(u, id)
		if n > 0:
			var info: Dictionary = Statuses.INFO[id]
			add.call(info["char"], info["vein"], info["name"], "%d 层" % n, status_effect(u, id, n), false)
	if u.inner_wound > 0:
		add.call("伤", "jinglei", "内伤", "", "真气上限少了 %d，护体也回得慢" % u.inner_wound, false)
	if u.armor_shred_turns > 0:
		add.call("甲", "jingang", "破甲", "%d 回合" % u.armor_shred_turns, "防御少 %s" % CharacterPage._pct(u.armor_shred_pct), false)
	if u.raging:
		add.call("狂", "chunyang", "发狂", "", "出手更快更狠，顾不上护身", true)
	if u.guard_turns > 0:
		add.call("架", "houtu", "架招", "%d 回合" % u.guard_turns, "正面少受 %s，出招多打 %s，侧面和背后照旧" % [CharacterPage._pct(u.guard_front_dr), CharacterPage._pct(u.guard_atk_buff)], true)
	if u.qi_buff_turns > 0:
		add.call("运", u.vein if u.vein != "" else "guiyuan", "运功", "%d 回合" % mini(u.qi_buff_turns, InnerArts.BUFF_TURNS), channel_effect(u) + "，破体就散", true)
	if u.guiyuan > 0:
		var does := "挡下 %s 伤害，每挡 %d 点耗 1 真气" % [CharacterPage._pct(WudangTriad.BLOCK * u.guiyuan), int(WudangTriad.DAMAGE_PER_QI)] if WudangTriad.has_qi(u) else "真气不到三成，每回合回 %s" % CharacterPage._pct(WudangTriad.REGAIN)
		add.call("归", "guiyuan", "归元", "%d / %d 层" % [u.guiyuan, WudangTriad.MAX_GUIYUAN], does + "。挨一下，一层化成太极", true)
	if u.taiji > 0:
		add.call("太", "guiyuan", "太极", "%d / %d 层" % [u.taiji, u.max_taiji], "少受 %s 伤害，贴身打来的力道还回去 %s" % [CharacterPage._pct(InnerArts.TAIJI_TAKE * u.taiji), CharacterPage._pct(WudangTriad.REFLECT * u.taiji)], true)
	if u.wuji > 0:
		add.call("无", "guiyuan", "无极", "%d / %d 层" % [u.wuji, WudangTriad.MAX_WUJI], "出招多打 %s。挨打时用一层，震掉身边每人 %s 气血" % [CharacterPage._pct(WudangTriad.WUJI_DEAL * u.wuji), CharacterPage._pct(WudangTriad.BURST)], true)
	if u.sword_qi > 0:
		add.call("剑", "jinglei", "剑气", "%d / %d 层" % [u.sword_qi, u.max_sword_qi], "武当绝式出手时引爆，每层威力 +%s" % CharacterPage._pct(BattleManager.SWORD_QI_MULT), true)
	if u.fist_force > 0:
		add.call("劲", "houtu", "拳劲", "%d / %d 层" % [u.fist_force, Ward.MAX_FIST_FORCE], "拳掌摧破 +%s，一回合不用拳掌掉一层" % CharacterPage._pct(Ward.FIST_BREAK * u.fist_force), true)
	if u.next_hit_bonus > 0.0:
		add.call("蓄", "chunyang", "蓄势", "", "下一招多打 %s" % CharacterPage._pct(u.next_hit_bonus), true)
	if u.qinggong_buff_turns > 0:
		add.call("轻", "xuanyin", "轻身", "%d 回合" % u.qinggong_buff_turns, "多走 2 格", true)
	if u.move_bonus + u.next_move_bonus > 0:
		add.call("轻", "xuanyin", "脚下生风", "", "这一回合多走 %d 格" % u.move_bonus if u.move_bonus > 0 else "下一回合多走 %d 格" % u.next_move_bonus, true)
	return out


## 运功那三回合里一直有的好处（起手那一下的不算）
static func channel_effect(u: BattleUnit) -> String:
	var c := InnerArts.channel(u)
	var out := PackedStringArray()
	if c.has("deal"):
		out.append("伤害多 %s" % CharacterPage._pct(float(c["deal"]) - 1.0))
	if c.has("break"):
		out.append("摧破多 %s" % CharacterPage._pct(float(c["break"]) - 1.0))
	if c.has("guard"):
		out.append("对方摧破少 %s" % CharacterPage._pct(1.0 - float(c["guard"])))
	if c.has("ward_cap"):
		out.append("护体上限多 %s" % CharacterPage._pct(float(c["ward_cap"])))
	if c.has("cost_mult"):
		out.append("出招真气少 %s" % CharacterPage._pct(1.0 - float(c["cost_mult"])))
	for id: String in c.get("hit", {}):
		out.append("打中叠%s %d 层" % [Statuses.INFO[id]["name"], int(c["hit"][id])])
	if InnerArts.fronts(u, InnerArts.LUOHAN, 10):
		out.append("不吃卸劲和封步")
	return "、".join(out)


## n 层状态现在会怎样
static func status_effect(u: BattleUnit, id: String, n: int) -> String:
	match id:
		"burn":
			return "每回合开始烧掉 %s 护体，没护体就烧 %s 气血" % [CharacterPage._pct(Statuses.BURN_WARD * n), CharacterPage._pct(Statuses.BURN_HP * n)]
		"slack":
			return "打出去的伤害少 %s" % CharacterPage._pct(Statuses.SLACK_DEAL * n)
		"bleed":
			return "每走一格掉 %s 气血" % CharacterPage._pct(Statuses.BLEED_STEP * n)
		"poison":
			return "每回合开始掉 %s 气血，回血少 %s" % [CharacterPage._pct(Statuses.POISON_HP * n), CharacterPage._pct(Statuses.POISON_HEAL * n)]
		"frost":
			return "真气少回 %s%s" % [CharacterPage._pct(Statuses.FROST_QI * n), "，招式冷却停转" if u != null and Statuses.is_frozen(u) else "，满 %d 层冷却停转" % int(Statuses.INFO["frost"]["max"])]
		"root":
			return "少走 %d 格" % n
		"coil":
			return "走不动，每回合勒掉 %s 气血。轻功能脱身" % CharacterPage._pct(BeastMoves.COIL_HP)
	return ""


## 护体的五行怕什么、不怕什么
static func ward_matchup(u: BattleUnit) -> String:
	if u.max_ward <= 0 or not Wuxing.COUNTERS.has(u.vein):
		return ""
	for v: String in Wuxing.COUNTERS:
		if Wuxing.COUNTERS[v] == u.vein:
			return "护体怕%s行招式，不怕%s行" % [Wuxing.NAMES[v], Wuxing.NAMES[Wuxing.COUNTERS[u.vein]]]
	return ""


## 这个人的全部招式。主角是六个出招格，空格子也占一个；对手是出招表，练内功的再加一个运功
static func moves(u: BattleUnit, bm: BattleManager) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if u.is_player:
		for i in range(bm.skills.size()):
			out.append(_hero_move(i, u, bm))
		return out
	for i in range(u.enemy_skill_ids.size()):
		out.append(_enemy_move(u.enemy_skill_ids[i], u, i))
	if u.front_art != "":
		out.append(_channel_move(u))
	return out


static func _hero_move(i: int, u: BattleUnit, bm: BattleManager) -> Dictionary:
	var sk := bm.skills[i]
	if not bm.is_skill_learned(i):
		return {"empty": true, "name": "", "index": i}
	var sid := str(sk["id"])
	var ms := bm.martial_system
	var light := sk.has("stamina_cost")
	var mult := float(sk["mult"])
	var vein := Wuxing.skill_vein(u, sid) if mult > 0.0 and u.neili > 0 else ""
	var m := {
		"id": sid, "index": i, "name": str(sk["name"]), "tag": str(sk["tag"]), "vein": vein,
		"icon": str(sk.get("glyph", sid)), "color": BattleSkillSlot.color_of(i),
		"pool": "精力" if light else "真气",
		"cost": bm.get_stamina_cost(i) if light else bm.get_effective_skill_qi_cost(i),
		"gain": int(sk["qi_gain"]), "cd": int(sk["cd"]), "left": bm.skill_cooldowns[i],
		"attack": 0, "break": 0, "inner": 0.0, "desc": "", "lines": BattleScrollPanel.effect_lines(sk, u),
		"perks": [], "rank": 0, "blocked": "没佩剑，用不了" if bm.is_sword_missing(i) else "",
	}
	if mult > 0.0:
		m["attack"] = roundi(u.atk * BattleManager.power_mult(u, sk) * InnerArts.deal_mult(u, Wuxing.skill_vein(u, sid)) * (1.0 + u.next_hit_bonus))
		m["break"] = Ward.skill_power(u, sid)
		m["inner"] = float(InnerInjury.SHARE.get(sid, 0.0))
	if ms != null and ms.skills_by_id.has(sid):
		m["desc"] = (ms.skills_by_id[sid] as SkillData).description
		if i != 5: # 运功随内功走，自己没有重数
			m["rank"] = ms.effective_skill_rank(sid)
			for p: Array in MovePerks.TABLE.get(sid, []):
				m["perks"].append([int(p[0]), str(p[1]), int(m["rank"]) >= int(p[0])])
	else:
		m["desc"] = str(sk["desc"])
	_explain_marks(m, sk.get("apply", {}))
	m.merge(_hero_shape(i, bm))
	return m


static func _enemy_move(sid: String, u: BattleUnit, i: int) -> Dictionary:
	var sk := EnemyAI.get_skill(sid)
	var mult := float(sk.get("mult", 0.0))
	var lines: Array[String] = []
	var m := {
		"id": sid, "index": i, "name": str(sk["name"]), "tag": "", "vein": u.vein if mult > 0.0 else "", "icon": "", "color": Color("d8674e"),
		"pool": "真气", "cost": int(sk["qi_cost"]), "gain": int(sk["qi_gain"]), "cd": int(sk["cd"]), "left": int(u.enemy_cooldowns.get(sid, 0)),
		"attack": 0, "break": 0, "inner": 0.0, "desc": "", "lines": lines, "perks": [], "rank": 0, "blocked": "",
	}
	if mult > 0.0:
		m["attack"] = roundi(u.atk * mult * WudangTriad.spend_mult(u, sk) * u.get_atk_buff_mult() * InnerArts.deal_mult(u, u.vein) * (1.0 + u.next_hit_bonus))
		m["break"] = Ward.enemy_power(u, sk)
		m["inner"] = InnerInjury.enemy_share(sk) if u.front_art != "" else float(sk.get("inner", 0.0))
	match str(sk["shape"]):
		"SINGLE":
			m["tag"] = "身前一格"
		"ROW_3":
			m["tag"] = "身前一排三格"
		"LINE_2":
			m["tag"] = "直线两格，前后都打"
		"REACH_2":
			m["tag"] = "隔一格刺人，贴身打不着"
		"LEAP_ROW_3":
			m["tag"] = "跃到 %d 至 %d 格外，再扫一排三格" % [int(sk["leap_min"]), int(sk["leap_max"])]
		"THROW":
			m["tag"] = "暗器，直线 %d 至 %d 格，头一个人挡下" % [int(sk["range_min"]), int(sk["range_max"])]
		"SELF":
			m["tag"] = "架招"
	if sk.has("leap_behind"):
		lines.append("会跃到人背后出手")
	if m["gain"] > 0:
		lines.append("出招后回真气 %d" % m["gain"])
	if sk.has("knockback"):
		lines.append("打退 %d 格，撞上东西多打 %s" % [int(sk["knockback"]), CharacterPage._pct(float(sk.get("blocked_bonus", 0.15)))])
	if sk.has("flank_armor_shred"):
		lines.append("打中侧面或背后，破甲 %s" % CharacterPage._pct(float(sk["flank_armor_shred"])))
	if sk.has("guard_turns"):
		lines.append("架招 %d 回合：正面少受 %s，出招多打 %s" % [int(sk["guard_turns"]), CharacterPage._pct(float(sk["front_dr"])), CharacterPage._pct(float(sk["atk_buff"]))])
		lines.append("回气血 %d" % int(sk["heal"]))
		lines.append("气血不到 %s 才会用" % CharacterPage._pct(float(sk["hp_threshold"])))
	if sk.has("spare_pct"):
		lines.append("留手，打不倒人")
	if int(sk.get("guiyuan", 0)) > 0 and u.vein == Wuxing.MIXED:
		lines.append("打中攒归元 %d 层" % int(sk["guiyuan"]))
	if bool(sk.get("taiji", false)):
		lines.append("用光太极，每层威力 +%s，变成无极" % CharacterPage._pct(InnerArts.TAIJI_DEAL))
	var marks: Dictionary = sk.get("apply", {})
	for id: String in marks:
		lines.append("打中叠%s %d 层" % [Statuses.INFO[id]["name"], int(marks[id])])
	_explain_marks(m, marks)
	m.merge(_enemy_shape(sk))
	return m


## 对手运功：和主角第六格同一套
static func _channel_move(u: BattleUnit) -> Dictionary:
	var c := InnerArts.channel_def(u.front_art, int(u.art_ranks.get(u.front_art, 0)))
	var lines: Array[String] = []
	lines.assign(c["notes"])
	if int(c["qi_gain"]) > 0:
		lines.append("回真气 %d" % int(c["qi_gain"]))
	return {
		"id": "qi_channel", "index": 5, "name": InnerArts.name_of(u.front_art), "tag": str(c["tag"]), "vein": u.vein, "icon": "qi_channel",
		"color": BattleSkillSlot.color_of(5), "pool": "真气", "cost": int(c["qi_cost"]), "gain": int(c["qi_gain"]), "cd": int(c["cd"]), "left": u.channel_cd,
		"attack": 0, "break": 0, "inner": 0.0, "desc": "", "lines": lines, "perks": [], "rank": 0, "blocked": "",
		"hit": [], "reach": [], "radius": 0,
	}


## 会叠的状态是什么意思，一样写一行
static func _explain_marks(m: Dictionary, marks: Dictionary) -> void:
	for id: String in marks:
		(m["lines"] as Array).append("%s一层：%s" % [Statuses.INFO[id]["name"], status_effect(null, id, 1)])


## 范围图：hit 是会打到的格子，reach 是够得着的格子，都以出手的人为 (0,0)、朝上
static func _hero_shape(i: int, bm: BattleManager) -> Dictionary:
	var sk := bm.skills[i]
	var mode := str(sk["target_mode"])
	var rng := int(sk["range"])
	var reach: Array[Vector2i] = []
	var hit: Array[Vector2i] = []
	match mode:
		"GROUND_CELL", "EMPTY_CELL":
			reach = _ring(1, rng)
	if mode != "EMPTY_CELL" and str(sk["aoe_type"]) != "SELF":
		for c in bm.compute_skill_aoe_cells(i, CENTER, UP, CENTER + UP * rng):
			hit.append(c - CENTER)
	return _framed(hit, reach)


static func _enemy_shape(sk: Dictionary) -> Dictionary:
	var shape := str(sk["shape"])
	var reach: Array[Vector2i] = []
	var hit: Array[Vector2i] = []
	match shape:
		"SELF":
			pass
		"THROW":
			for d in range(int(sk["range_min"]), int(sk["range_max"]) + 1):
				hit.append(UP * d)
		"LEAP_ROW_3": # 画跳得最远的一下
			reach = _ring(int(sk["leap_min"]), int(sk["leap_max"]))
			for c in EnemyAI.compute_shape_cells(shape, CENTER + UP * int(sk["leap_max"]), UP):
				hit.append(c - CENTER)
		_:
			for c in EnemyAI.compute_shape_cells(shape, CENTER, UP):
				hit.append(c - CENTER)
	return _framed(hit, reach)


static func _ring(from: int, to: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in range(-to, to + 1):
		for x in range(-to, to + 1):
			var d := absi(x) + absi(y)
			if d >= from and d <= to:
				out.append(Vector2i(x, y))
	return out


static func _framed(hit: Array[Vector2i], reach: Array[Vector2i]) -> Dictionary:
	var r := 0
	for c: Vector2i in hit + reach:
		r = maxi(r, maxi(absi(c.x), absi(c.y)))
	return {"hit": hit, "reach": reach, "radius": 0 if r == 0 else maxi(2, r)}


## 胜负条件：[怎么赢, 怎么输]
static func win_lose(bm: BattleManager) -> PackedStringArray:
	var win := "打倒所有对手"
	var pct := int(bm._encounter_rule("yield_hp_pct"))
	if pct > 0:
		win = "把对手的气血打到 %d%%" % pct if bm.dummies.size() == 1 else "把每个对手的气血打到 %d%%" % pct
	var rounds := int(bm._encounter_rule("survive_rounds"))
	if rounds > 0:
		win = "撑过 %d 回合，或%s" % [rounds, win]
	for d in bm.dummies:
		if d.scripted:
			win = "接下 %d 招，或%s" % [d.enemy_skill_ids.size(), win]
			break
	return PackedStringArray([win, "%s气血见底" % bm.hero.unit_name])
