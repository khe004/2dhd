class_name TriadVerify
extends RefCounted

## 看板 #147 无头门禁：--verify-triad。归元、太极、无极（规则在 wudang_triad.gd）：
## 挡伤回气、挨打化太极、反震、无极震一圈、各招的联动，主角和对手都一样；最后用自动出招比四套武当打法。

const SONG := "wudang_spar_song"
const FIGHTS := 8
## 打法 -> [前台内功, 四个出招格]
const BUILDS := {
	"柔剑": [InnerArts.TAIJI, ["taiyi_sword", "liuyun_sword", "liangyi_sword", "taiji_sword"]],
	"刚剑": [InnerArts.CHUNYANG, ["taiyi_sword", "liuyun_sword", "liangyi_sword", "zhenwu_sword"]],
	"柔拳": [InnerArts.TAIJI, ["wudang_fist", "cotton_palm", "iron_palm", "taiji_fist"]],
	"刚拳": [InnerArts.CHUNYANG, ["wudang_fist", "tiger_claw", "iron_palm", "taiji_fist"]],
}
const SIM_RANK := 6
const SIM_HP := 2
const SIM_ATK := 1.4
const SIM_FOES := ["wudang_spar_song", "wudang_arena_tiebi", "wudang_arena_heipao_frost", "wudang_ring_shen", "wudang_spar_array", "road_robbers"]

static var _bm: BattleManager
static var _ms: MartialMeridianSystem


static func run(main_node: Node) -> void:
	var tree := main_node.get_tree()
	await tree.process_frame
	_bm = main_node.get("battle_manager")
	_ms = main_node.get("martial_meridian_system")
	WardVerify._bm = _bm
	WardVerify._main = main_node
	NewbieVerify._bm = _bm
	var gs: GameStateStore = main_node.get("game_state")
	var failures: Array[String] = []
	var stats := {"passed": 0}
	var check := func(ok: bool, label: String, detail: String = "") -> void:
		if ok:
			stats["passed"] = int(stats["passed"]) + 1
			print("[TRIAD_OK] %s %s" % [label, detail])
		else:
			failures.append(label)
			push_error("[TRIAD_FAIL] %s %s" % [label, detail])
	_bm.use_prototype_hero_stats = false
	_bm.set_combat_rng_override(0.99)
	gs.reset_to_new_game(false)
	_ms.reset_to_showcase_state(false)
	gs.receive_practice_sword()

	# ---------- 1. 归元：真气过三成挡伤，不到三成回气
	_wear("刚剑", 1)
	WardVerify._enter(SONG)
	var hero := _bm.hero
	var foe := _bm.dummies[0]
	_plain(hero)
	hero.qi = hero.max_qi
	var free := WudangTriad.strike(hero, 0, 100)
	hero.guiyuan = 2
	var blocked := WudangTriad.strike(hero, 0, 100)
	check.call(free == 100 and blocked == 60 and hero.max_qi - hero.qi == 20, "guiyuan_blocks_for_qi", "挡完 %d，耗真气 %d" % [blocked, hero.max_qi - hero.qi])
	hero.qi = floori(hero.max_qi * 0.3)
	var low := hero.qi
	check.call(WudangTriad.strike(hero, 0, 100) == 100 and hero.qi == low, "low_qi_does_not_block")
	InnerArts.begin_turn(hero)
	check.call(hero.qi == low + roundi(hero.max_qi * 0.1), "low_qi_comes_back", "%d>%d" % [low, hero.qi])
	hero.qi = hero.max_qi / 2
	InnerArts.begin_turn(hero)
	check.call(hero.qi == hero.max_qi / 2, "enough_qi_does_not_grow")

	# ---------- 2. 挨打转层：一回合最多两层，不用练太极功
	hero.guiyuan = 3
	hero.taiji = 0
	for i in range(3):
		_foe_hits(foe, hero)
	check.call(hero.guiyuan == 1 and hero.taiji == 2, "two_layers_turn_per_round", "归元 %d，太极 %d" % [hero.guiyuan, hero.taiji])
	InnerArts.begin_turn(hero)
	_foe_hits(foe, hero)
	check.call(hero.guiyuan == 0 and hero.taiji == 3, "next_round_turns_again")
	InnerArts.begin_turn(hero)
	_foe_hits(foe, hero)
	check.call(hero.taiji == 3, "no_free_taiji_without_the_art")
	hero.guiyuan = 1
	_foe_hits(foe, hero)
	check.call(hero.taiji == 3 and hero.wuji == 1, "overflow_becomes_wuji", str(hero.wuji))
	hero.guiyuan = 1
	hero.wuji = 0
	hero.dodge_rate = 1.0
	_bm.set_combat_rng_override(0.0)
	_foe_hits(foe, hero)
	_bm.set_combat_rng_override(0.99)
	hero.dodge_rate = 0.0
	check.call(hero.guiyuan == 1, "dodged_hits_do_not_count")

	# ---------- 3. 破体：归元散光，太极剩一半，破的那一下还是挡
	Ward.setup(hero, 50, 10)
	hero.qi = hero.max_qi
	hero.guiyuan = 3
	hero.taiji = 3
	var through := WudangTriad.strike(hero, 50, 100)
	check.call(through == 40 and hero.guiyuan == 0 and hero.taiji == 1 and hero.ward_broken > 0, "breaking_scatters", "%d 归元 %d 太极 %d" % [through, hero.guiyuan, hero.taiji])

	# ---------- 4. 太极：减伤，贴身才反震，要过对方护体，不会打倒人
	_plain(hero)
	hero.taiji = 3
	check.call(is_equal_approx(InnerArts.take_mult(hero), 0.82), "taiji_softens")
	Ward.setup(foe, 50, 0)
	foe.hp = foe.max_hp
	_foe_hits(foe, hero)
	var bare := foe.max_hp - foe.hp
	Ward.setup(foe, 50, 9999)
	foe.hp = foe.max_hp
	_foe_hits(foe, hero)
	var warded := foe.max_hp - foe.hp
	check.call(bare > 0 and warded > 0 and absf(warded - bare * 0.3) <= 1.5 and foe.ward < 9999, "reflect_goes_through_ward", "没护体 %d，有护体 %d，护体磨掉 %d" % [bare, warded, 9999 - foe.ward])
	foe.hp = foe.max_hp
	_foe_hits(foe, hero, 2)
	check.call(foe.hp == foe.max_hp, "far_attackers_are_safe")
	foe.hp = 1
	_foe_hits(foe, hero)
	check.call(foe.is_alive and foe.hp == 1, "reflect_never_kills")
	foe.statuses.clear()
	hero.art_ranks[InnerArts.TAIJI] = 10
	foe.hp = foe.max_hp
	_foe_hits(foe, hero)
	check.call(Statuses.layers(foe, "slack") == 1, "taiji_ten_slacks_the_reflected")
	hero.art_ranks.erase(InnerArts.TAIJI)

	# ---------- 5. 无极：加伤害；挨打震一圈，一回合一次，头目减半，不会打倒人
	_plain(hero)
	hero.wuji = 3
	check.call(is_equal_approx(WudangTriad.deal_mult(hero), 1.36), "wuji_hits_harder")
	foe.hp = foe.max_hp
	foe.is_boss = false
	_foe_hits(foe, hero)
	_foe_hits(foe, hero)
	check.call(hero.wuji == 2 and foe.max_hp - foe.hp == roundi(foe.max_hp * 0.05), "wuji_bursts_once_a_round", "掉 %d，剩 %d 层" % [foe.max_hp - foe.hp, hero.wuji])
	InnerArts.begin_turn(hero)
	foe.hp = foe.max_hp
	foe.is_boss = true
	_foe_hits(foe, hero)
	check.call(foe.max_hp - foe.hp == roundi(foe.max_hp * 0.025), "boss_takes_half")
	foe.is_boss = false
	InnerArts.begin_turn(hero)
	foe.hp = 1
	_foe_hits(foe, hero)
	check.call(foe.is_alive and hero.wuji == 0, "burst_never_kills")
	WardVerify._leave()

	# ---------- 6. 每一招的联动。[招, 出手前主角的层数, 对手身上的状态, 出手后主角的层数]
	var rows := [
		["wudang_fist", [0, 0, 0], {}, [1, 0, 0]],
		["cotton_palm", [0, 0, 0], {}, [1, 0, 0]],
		["cotton_palm", [0, 0, 0], {"burn": 2}, [2, 0, 0]],
		["liangyi_sword", [0, 0, 0], {}, [2, 0, 0]],
		["liangyi_sword", [0, 0, 0], {"slack": 1}, [3, 0, 0]],
		["taiji_sword", [0, 3, 0], {}, [0, 0, 3]],
		["taiji_sword", [0, 2, 0], {"slack": 1}, [1, 0, 2]],
		["taiji_fist", [0, 2, 0], {}, [0, 0, 2]],
		["zhenwu_sword", [0, 1, 3], {}, [0, 1, 0]],
		["iron_palm", [0, 1, 3], {}, [0, 1, 0]],
		["taiyi_sword", [1, 1, 1], {}, [1, 1, 1]],
		["qi_channel", [0, 3, 0], {}, [0, 0, 3]],
		["qi_channel", [0, 0, 0], {}, [0, 0, 1]],
	]
	for row: Array in rows:
		var hit := _cast(str(row[0]), row[1], row[2])
		var now := [_bm.hero.guiyuan, _bm.hero.taiji, _bm.hero.wuji]
		check.call(now == row[3], "%s_%s" % [row[0], "marked" if not (row[2] as Dictionary).is_empty() else "clean"], "%s>%s %s" % [row[1], now, hit.statuses])
		if row[0] == "liangyi_sword" and (row[2] as Dictionary).is_empty():
			check.call(Statuses.layers(hit, "burn") == 1 and Statuses.layers(hit, "slack") == 1, "liangyi_burns_and_slacks")
		WardVerify._leave()
	for spec: Array in [["taiyi_sword", 1, 1], ["taiyi_sword", 0, 0], ["liangyi_sword", 1, 1]]: # 带无极的火行招才多烧一层，两仪剑只有自己那一层
		var burnt := Statuses.layers(_cast(str(spec[0]), [0, 0, spec[1]], {}), "burn")
		check.call(burnt == int(spec[2]), "wuji_%d_%s_burn" % [spec[1], spec[0]], str(burnt))
		WardVerify._leave()
	_wear("柔剑", 1)
	WardVerify._enter(SONG)
	WardVerify._face(_bm.dummies[0])
	_bm.hero.taiji = 0
	_bm.hero.qi = _bm.hero.max_qi
	_bm.execute_hero_skill(5, _bm.hero.grid_cell, Vector2i.ZERO, true)
	check.call(_bm.hero.guiyuan == 2 and _bm.hero.taiji == 2, "taiji_channel_gives_both")
	WardVerify._leave()
	# 鹤云步：落在两个人身边攒两层
	_ms.learned_skill_ranks["heyun_step"] = 1
	_ms.equip_skill("heyun_step")
	WardVerify._enter("wudang_spar_array")
	WardVerify._face(_bm.dummies[0])
	_bm.hero.set_grid_cell(Vector2i(6, 5), true)
	_bm.dummies[0].set_grid_cell(Vector2i(8, 5), true)
	_bm.dummies[1].set_grid_cell(Vector2i(8, 6), true)
	_bm.hero.guiyuan = 0
	_bm._begin_hero_turn()
	_bm.execute_hero_skill(4, Vector2i(7, 5), Vector2i.ZERO, true)
	check.call(_bm.hero.grid_cell == Vector2i(7, 5) and _bm.hero.guiyuan == 2, "heyun_gathers_beside_foes", str(_bm.hero.guiyuan))
	WardVerify._leave()

	# ---------- 7. 武当的对手用同一套：云手攒归元，挨打化太极，太极剑变无极；预告和真打一样
	WardVerify._enter("wudang_grad_qingxu")
	hero = _bm.hero
	foe = _bm.dummies[0]
	WardVerify._face(foe)
	foe.enemy_skill_ids.assign(["wd_white_snake"])
	foe.guiyuan = 0
	await _bm._execute_bandit_turn(foe, true)
	check.call(foe.guiyuan == 1, "qingxu_gathers_guiyuan", str(foe.guiyuan))
	WardVerify._face(foe)
	foe.taiji = 0
	foe.guiyuan = 2
	foe.qi = foe.max_qi
	var est := _bm.estimate_damage(hero, foe, 0, hero.grid_cell)
	var hp := foe.hp
	_bm.execute_hero_skill(0, foe.grid_cell, Vector2i(1, 0), true)
	check.call(hp - foe.hp == int(est["damage"]) and foe.guiyuan == 1 and foe.taiji == 1, "preview_counts_the_block", "%d / %d" % [hp - foe.hp, est["damage"]])
	WardVerify._face(foe)
	foe.taiji = 3
	hp = hero.hp
	_bm.execute_hero_skill(0, foe.grid_cell, Vector2i(1, 0), true)
	check.call(hero.hp < hp and Statuses.layers(hero, "slack") >= 0, "qingxu_reflects", str(hp - hero.hp))
	foe.enemy_skill_ids.assign(["wd_taiji_sweep"])
	foe.enemy_cooldowns = {}
	foe.qi = foe.max_qi
	foe.taiji = 3
	foe.wuji = 0
	Ward.setup(hero, 50, 9999)
	foe.ward_broken = 0
	await _bm._execute_bandit_turn(foe, true)
	check.call(foe.wuji == 3 and foe.taiji == 0, "qingxu_turns_taiji_to_wuji", "%d %d" % [foe.taiji, foe.wuji])
	_bm.restart_battle()
	check.call(_bm.hero.guiyuan + _bm.hero.wuji + _bm.dummies[0].guiyuan + _bm.dummies[0].wuji == 0, "restart_clears")
	WardVerify._leave()

	# ---------- 8. 四套打法比一比：都打得过，差得不能太多，状态真的用上了
	_bm.clear_combat_rng_hooks()
	var pace := {} # 打法 -> 六场加起来平均几回合
	var only := OS.get_environment("TRIAD_BUILD") # 调数值时几套分开同时跑
	for build: String in BUILDS:
		if only != "" and build != only:
			continue
		_wear(build, SIM_RANK)
		pace[build] = 0.0
		for eid: String in SIM_FOES:
			var wins := 0
			var left := 0
			var rounds := 0
			var t0 := Time.get_ticks_msec()
			for i in range(FIGHTS):
				_bm.set_encounter(eid)
				main_node.call("_enter_battle_immediate", false) # 先打乱站位再开打，主角的回合不能抢先开始
				_bm.set_simulation_frozen(true)
				NewbieVerify._shuffle_opening(3000 + i)
				for d in _bm.dummies: # 现成的对手几下就倒，分不出高低，放大了再比
					d.max_hp *= SIM_HP
					d.hp = d.max_hp
					d.atk = roundi(d.atk * SIM_ATK)
					d.neili = roundi(d.neili * 1.5)
					d.neili_by_vein = {d.vein: float(d.neili)}
					d.max_ward = roundi(d.max_ward * 1.5)
					d.ward = d.max_ward
				if NewbieVerify._simulate():
					wins += 1
					left += _bm.hero.hp * 100 / _bm.hero.max_hp
				rounds += _bm.round_number
				WardVerify._leave()
			pace[build] += float(rounds) / FIGHTS
			check.call(wins >= FIGHTS - 1, "%s_beats_%s" % [build, eid], "%d/%d" % [wins, FIGHTS])
			print("[TRIAD_SIM] %s %s：%d/%d 胜，平均剩 %d%%，%.1f 回合，用时 %.1f 秒" % [build, eid, wins, FIGHTS, left / maxi(1, wins), float(rounds) / FIGHTS, (Time.get_ticks_msec() - t0) / 1000.0])

	if only == "":
		var fast: float = pace.values().min()
		var slow: float = pace.values().max()
		check.call(slow <= fast * 1.5, "builds_stay_close", str(pace))

	var total := int(stats["passed"]) + failures.size()
	if failures.is_empty():
		print("[TRIAD_VERIFY_PASS] All %d triad checks passed!" % total)
		tree.quit(0)
	else:
		print("[TRIAD_VERIFY_FAIL] %d/%d failed: %s" % [failures.size(), total, str(failures)])
		tree.quit(1)


## 换上一套打法：两门内功都在转，谁在前台看打法
static func _wear(build: String, rank: int) -> void:
	var b: Array = BUILDS[build]
	for a: String in [InnerArts.TAIJI, InnerArts.CHUNYANG]:
		if not _ms.learned_internal_ranks.has(a):
			_ms.learn_internal_art(a)
		_ms.learned_internal_ranks[a] = rank
	_ms.primary_internal_id = b[0]
	_ms.sub_internal_ids.assign(["art_tuna_basic"])
	for sid: String in (b[1] as Array) + ["heyun_step"]:
		_ms.learned_skill_ranks[sid] = rank
		_ms.equip_skill(sid)


## 没有护体、没有状态，手里一层都没有
static func _plain(u: BattleUnit) -> void:
	Ward.setup(u, 50, 0)
	u.statuses.clear()
	u.taiji = 0
	WudangTriad.clear(u)
	u.hp = u.max_hp
	u.qi = u.max_qi


## 对手用普攻打主角一下，站在 gap 格外
static func _foe_hits(foe: BattleUnit, hero: BattleUnit, gap: int = 1) -> void:
	hero.hp = hero.max_hp
	hero.set_grid_cell(Vector2i(7, 5), true)
	hero.set_facing_dir(Vector2i(1, 0))
	foe.set_grid_cell(Vector2i(7 + gap, 5), true)
	var sid := "wd_sword_point"
	_bm._resolve_bandit_hit(foe, hero, sid, EnemyAI.get_skill(sid), Vector2i(-1, 0), {})


## 主角带着这几层、对手带着这些状态，出一招。返回挨打的人
static func _cast(sid: String, layers: Array, marks: Dictionary) -> BattleUnit:
	_wear("柔拳" if sid in ["wudang_fist", "cotton_palm", "taiji_fist", "iron_palm"] else "刚剑", 1)
	if sid != "qi_channel":
		_ms.learned_skill_ranks[sid] = 1
		_ms.equip_skill(sid)
	WardVerify._enter(SONG)
	var foe := _bm.dummies[0]
	WardVerify._face(foe)
	foe.hp = foe.max_hp
	foe.statuses = marks.duplicate()
	_bm.hero.guiyuan = layers[0]
	_bm.hero.taiji = layers[1]
	_bm.hero.wuji = layers[2]
	_bm.hero.qi = _bm.hero.max_qi
	for i in range(_bm.skills.size()):
		if str(_bm.skills[i]["id"]) == sid:
			var mode := str(_bm.skills[i]["target_mode"])
			_bm.execute_hero_skill(i, _bm.hero.grid_cell if mode == "SELF" else foe.grid_cell, Vector2i(1, 0), true)
	return foe
