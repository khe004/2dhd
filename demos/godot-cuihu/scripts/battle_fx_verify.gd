class_name BattleFxVerify
extends RefCounted

## 看板 #136 无头门禁：--verify-battle-fx
## 负面状态有就画、没了就收，一次最多两样；正面光环一次一圈；
## 斗气跟着运功走：纯阳功闪动、太极功游走，增益散了、人倒了就收，人越多越淡。


static func run(main_node: Node) -> void:
	var tree := main_node.get_tree()
	await tree.process_frame
	await tree.process_frame
	var failures: Array[String] = []
	var stats := {"passed": 0}
	var check := func(cond: bool, label: String, detail: String = "") -> void:
		if cond:
			stats["passed"] = int(stats["passed"]) + 1
			print("[BATTLE_FX_OK] %s %s" % [label, detail])
		else:
			print("[BATTLE_FX_FAIL] %s FAILED %s" % [label, detail])
			failures.append(label)

	var bm: BattleManager = main_node.get("battle_manager")
	bm.set_encounter("heifeng_bandits")
	bm.enter_battle(-1, true)
	bm.set_simulation_frozen(true)
	await tree.process_frame
	var hero := bm.hero
	var foe := bm.dummies[0]
	var missing: Array[String] = []
	for u in bm.all_units:
		for kind in [StatusFx, BoonFx, QiOrbFx]:
			if _count(u, kind) != 1:
				missing.append("%s %s" % [u.unit_name, kind.get_global_name()])
	check.call(missing.is_empty(), "everyone_has_one_of_each", str(missing))

	# ---------- 1. 负面状态
	var fx := _find(foe, StatusFx) as StatusFx
	_clear(foe)
	check.call(StatusFx.active(foe).is_empty(), "clean_unit_shows_nothing")
	var bad: Array[String] = []
	for id: String in StatusFx.KINDS:
		_clear(foe)
		_give(foe, id)
		if StatusFx.active(foe) != ([id] as Array[String]):
			bad.append("%s -> %s" % [id, StatusFx.active(foe)])
		_step(fx, 0.5)
		if _visible(fx._layers.get(id, [])) != (3 if StatusFx.ON_GROUND.has(id) else 2):
			bad.append("%s 没画全" % id)
		_clear(foe)
		_step(fx, 0.5)
		if _visible(fx._layers[id]) != 0:
			bad.append("%s 没收掉" % id)
	check.call(bad.is_empty(), "each_ailment_shows_and_clears", "%d 种 %s" % [StatusFx.KINDS.size(), bad])
	bad.clear()
	for id: String in Statuses.ORDER:
		if not StatusFx.KINDS.has(id):
			bad.append(id)
	check.call(bad.is_empty(), "no_ailment_without_effect", str(bad))
	foe.statuses = {"burn": 2, "poison": 2, "frost": 2}
	var seen := {}
	var most := 0
	for i in range(60):
		_step(fx, 0.1)
		var now := 0
		for id: String in fx._layers:
			if float(fx._seen[id]) > 0.99:
				now += 1
				seen[id] = true
		most = maxi(most, now)
	check.call(most == StatusFx.SHOWN and seen.size() == 3, "three_ailments_take_turns", "同时 %d，轮到过 %s" % [most, seen.keys()])
	foe.is_alive = false
	_step(fx, 0.5)
	check.call(StatusFx.active(foe).is_empty() and _lit(fx) == 0, "fallen_unit_shows_no_ailment")
	foe.is_alive = true
	_clear(foe)

	# ---------- 2. 正面光环
	var ring := _find(foe, BoonFx) as BoonFx
	_step(ring, 5.0)
	check.call(ring.showing() == "", "no_ring_by_default")
	foe.guard_turns = 2
	_step(ring, 0.5)
	check.call(ring.showing() == "guard" and _visible(ring._layers["guard"]) == 3, "guard_ring")
	foe.qinggong_buff_turns = 2
	_step(ring, 0.5)
	check.call(ring.showing() == "guard" or ring.showing() == "qinggong", "two_boons_one_ring", ring.showing())
	_step(ring, 1.0)
	var lit := 0
	for id: String in ring._layers:
		lit += 1 if float(ring._seen[id]) > 0.0 else 0
	check.call(lit == 1, "only_one_ring_drawn", str(lit))
	foe.guard_turns = 0
	foe.qinggong_buff_turns = 0
	_step(ring, 1.0)
	check.call(ring.showing() == "" and _visible(ring._layers["guard"]) == 0, "ring_goes_out")
	foe.max_hp = 1000
	foe.hp = 500
	foe.apply_heal(20)
	check.call(ring.showing() == "", "small_heal_is_quiet")
	foe.apply_heal(200)
	check.call(ring.showing() == "heal", "big_heal_lights_ring")
	_step(ring, BoonFx.HEAL_SEC + 0.1)
	check.call(ring.showing() == "", "heal_ring_is_brief")
	bm._apply_guard_stance(foe, {"guard_turns": 2, "heal": 300})
	_step(ring, 0.5)
	var first := ring.showing()
	_step(ring, BoonFx.HEAL_SEC)
	check.call(first == "heal" and ring.showing() == "guard" and ring._t - float(ring._born["guard"]) < 0.6, "guard_ring_waits_for_heal", "%s 之后 %s" % [first, ring.showing()])
	foe.apply_heal(300)
	foe.is_alive = false
	_step(ring, 0.5)
	check.call(_lit(ring) == 0, "fallen_unit_has_no_ring")
	foe.is_alive = true
	foe.guard_turns = 0

	# ---------- 3. 斗气跟着运功
	var orb := _find(hero, QiOrbFx) as QiOrbFx
	hero.qi_buff_turns = 0
	_step(orb, 1.0)
	check.call(orb.styles.is_empty() and _visible(orb._layers) == 0, "no_ball_before_channel")
	var arts: Array[String] = []
	for art: String in [InnerArts.CHUNYANG, InnerArts.TAIJI, InnerArts.EMEI]:
		hero.front_art = art
		hero.art_ranks = {art: 1}
		bm._start_hero_channel()
		_step(orb, 1.0)
		var want := str(QiOrbFx.BY_ART.get(art, ""))
		if (orb.styles != ([want] as Array[String])) if want != "" else not orb.styles.is_empty():
			arts.append("%s 是 %s" % [art, orb.styles])
		hero.qi_aura_vfx.set_guard_mode(true)
		if is_zero_approx(hero.qi_aura_vfx._target_strength) != (want != ""):
			arts.append("%s 的旧气光 %.2f" % [art, hero.qi_aura_vfx._target_strength])
		if _visible(orb._layers) != (3 if want != "" else 0):
			arts.append("%s 画了 %d 层" % [art, _visible(orb._layers)])
		InnerArts.end_buff(hero)
		_step(orb, 1.0)
		if _visible(orb._layers) != 0:
			arts.append("%s 散了还在" % art)
	check.call(arts.is_empty(), "ball_follows_channel", str(arts))
	hero.front_art = InnerArts.CHUNYANG
	hero.qi_buff_turns = 2
	hero.is_alive = false
	_step(orb, 1.0)
	check.call(QiOrbFx.active(hero).is_empty() and _lit(orb) == 0, "fallen_unit_has_no_ball")
	hero.is_alive = true
	hero.max_ward = 40
	hero.ward = 1
	_step(orb, 1.0)
	var before := _lit(orb)
	Ward.strike(hero, 200, 100) # 被打破体，运着的功散掉
	_step(orb, 1.0)
	check.call(before == 3 and hero.ward == 0 and _lit(orb) == 0, "ball_goes_with_broken_ward", "%d 层" % before)
	foe.front_art = InnerArts.TAIJI
	foe.art_ranks = {InnerArts.TAIJI: 1}
	foe.qi = foe.max_qi
	await bm._enemy_channel(foe, false, bm._cast_generation)
	var theirs := _find(foe, QiOrbFx) as QiOrbFx
	_step(theirs, 1.0)
	check.call(theirs.styles == (["taiji"] as Array[String]) and _lit(theirs) == 3 and is_zero_approx(foe.qi_aura_vfx._target_strength), "foe_channels_the_same_ball")

	# ---------- 4. 换内功、重开、退场
	var ms: MartialMeridianSystem = main_node.get("martial_meridian_system")
	ms.learn_internal_art(InnerArts.CHUNYANG)
	ms.learn_internal_art(InnerArts.EMEI)
	ms.set_primary_internal(InnerArts.CHUNYANG, false)
	ms.sub_internal_ids.assign([InnerArts.EMEI])
	bm.restart_battle(true)
	bm._start_hero_channel()
	hero.qi_buff_turns = 3
	_step(orb, 1.0)
	before = _lit(orb)
	var swapped := bm.switch_front_art(InnerArts.EMEI)
	_step(orb, 1.0)
	check.call(before == 3 and swapped and _lit(orb) == 0, "switching_art_drops_the_ball", "%d 层，换成 %s" % [before, swapped])
	for leave: bool in [false, true]:
		foe = bm.dummies[0]
		foe.statuses = {"burn": 2}
		foe.max_hp = 1000
		foe.hp = 100
		foe.apply_heal(300)
		foe.front_art = InnerArts.CHUNYANG
		foe.qi_buff_turns = 2
		var all: Array[Node] = [_find(foe, StatusFx), _find(foe, BoonFx), _find(foe, QiOrbFx)]
		for n in all:
			_step(n, 0.5)
		var on := all.filter(func(n: Node) -> bool: return _lit(n) > 0).size()
		if leave:
			bm.exit_battle_immediate()
			var t: float = all[2]._t
			_step(all[2], 0.5)
			check.call(on == 3 and is_equal_approx(all[2]._t, t), "effects_rest_outside_battle")
			bm.enter_battle(-1, true)
		else:
			bm.restart_battle(true)
		for n in all:
			_step(n, 0.05)
		var left := all.filter(func(n: Node) -> bool: return _lit(n) > 0).size()
		check.call(on == 3 and left == 0, "nothing_carries_over_%s" % ("reentry" if leave else "restart"), "%d 套亮着，之后剩 %d 套" % [on, left])
	bm.set_simulation_frozen(true)
	check.call(int(QiOrbFx.look("chunyang")["motion"]) == 0 and int(QiOrbFx.look("taiji")["motion"]) == 1, "chunyang_flashes_taiji_roams")
	var low := 9.0
	var high := 0.0
	for i in range(300):
		var v := QiOrbFx.flash_at("chunyang", i * 0.01)
		low = minf(low, v)
		high = maxf(high, v)
	check.call(low < 0.3 and high > 0.95 and high <= 1.0, "flash_dims_and_peaks", "%.2f 到 %.2f" % [low, high])

	# ---------- 5. 叠几种、人多
	orb.forced = true
	orb.styles = ["chunyang", "taiji", "jade", "rose"]
	_step(orb, 1.0)
	check.call(orb._shown.size() == QiOrbFx.MAX_STACK and orb._layers.size() == 3, "stack_shares_one_ball", "%d 种，%d 层" % [orb._shown.size(), orb._layers.size()])
	var alone := orb._strength
	for u in bm.all_units:
		var o := _find(u, QiOrbFx) as QiOrbFx
		o.forced = true
		o.styles = ["jade"]
	_step(orb, 1.0)
	check.call(orb._strength < alone and orb._strength >= QiOrbFx.CROWD_LOW, "crowd_dims_each_ball", "%.2f 降到 %.2f" % [alone, orb._strength])
	var bent := 0
	for m in orb._layers.slice(0, 2):
		var size := (m.mesh as QuadMesh).size
		if not is_equal_approx(size.x, size.y) or not is_equal_approx(m.position.y, float((m.material_override as ShaderMaterial).get_shader_parameter("heart")) * BattleUnit.PIXEL_SIZE):
			bent += 1
	check.call(bent == 0, "ball_is_round_and_centred")

	# ---------- 青锋直刺：六帧按顺序放完，收招后换回原来的表
	hero.set_grid_cell(Vector2i(7, 5), true)
	foe.set_grid_cell(Vector2i(8, 5), true)
	foe.hp = foe.max_hp
	bm._begin_hero_turn()
	var played: Array[int] = []
	var cast := bm.execute_hero_skill(0, Vector2i(8, 5))
	var give_up := Time.get_ticks_msec() + 10000
	while bm.phase == BattleManager.Phase.ANIMATING and Time.get_ticks_msec() < give_up:
		if hero.active_sheet == "thrust" and (played.is_empty() or played[-1] != hero.anim_frame):
			played.append(hero.anim_frame)
			if not is_equal_approx((hero.sprite_mesh.mesh as QuadMesh).size.x, PlayerController.CELL_W_SWORD * BattleUnit.PIXEL_SIZE):
				played.append(-1)
		await tree.process_frame
	check.call(bool(cast["executed"]) and bm.phase != BattleManager.Phase.ANIMATING and played == ([0, 1, 2, 3, 4, 5] as Array[int]) and hero.active_sheet != "thrust", "thrust_plays_six_frames_in_order", str(played))
	# 其余八招剑法各用刺、扫、运剑里的一张，打中前后都不能露出别的出招表
	var own: Dictionary = {}
	for sk: Dictionary in bm.skills:
		own[str(sk["id"])] = sk
	bm.set_combat_rng_override(0.99) # 不闪避、不暴击，每招都打中
	for row: Array in [
		["taiyi_sword", "thrust", [0, 2, 3, 5]], ["liuyun_sword", "thrust", [0, 1, 2, 3, 4, 5]], ["dragon_pierce", "thrust", [0, 1, 2, 3, 4, 5]],
		["liangyi_sword", "sweep", [0, 1, 2, 3, 4, 3, 5]], ["cuihu_sweep", "sweep", [0, 1, 2, 3, 4, 3, 5]],
		["sword_array_ult", "form", [0, 1, 3, 4, 5]], ["taiji_sword", "form", [0, 1, 2, 1, 3, 4, 5]], ["zhenwu_sword", "form", [0, 1, 3, 4, 5]],
	]:
		var def: Dictionary = BattleManager.WUDANG_SKILLS.get(row[0], own.get(row[0], {}))
		bm.set_skill_slot(def)
		bm.skill_cooldowns.fill(0)
		foe.set_grid_cell(Vector2i(8, 5), true)
		foe.hp = foe.max_hp
		hero.sword_qi = 0
		hero.qi = hero.max_qi
		bm._begin_hero_turn()
		var seen_cols: Array[int] = []
		var wide := true
		var strays := 0
		var sent := bm.execute_hero_skill(int(def["index"]), Vector2i(8, 5))
		give_up = Time.get_ticks_msec() + 20000
		while bm.phase == BattleManager.Phase.ANIMATING and Time.get_ticks_msec() < give_up:
			if hero.active_sheet == row[1]:
				wide = wide and is_equal_approx((hero.sprite_mesh.mesh as QuadMesh).size.x, PlayerController.CELL_W_SWORD * BattleUnit.PIXEL_SIZE)
				if seen_cols.is_empty() or seen_cols[-1] != hero.anim_frame:
					seen_cols.append(hero.anim_frame)
			elif hero.active_sheet != "walk":
				strays += 1
			await tree.process_frame
		check.call(bool(sent["executed"]) and foe.is_alive and foe.hp < foe.max_hp and strays == 0 and wide and str(seen_cols) == str(row[2]) and hero.active_sheet == "walk" and bm.phase != BattleManager.Phase.ANIMATING, "%s_uses_%s_frames" % [row[0], row[1]], str(seen_cols))
	bm.clear_combat_rng_hooks()
	var cell := Vector2i(int(PlayerController.CELL_W_SWORD), 96)
	for k: String in BattleUnit.SWORD_SHEETS:
		foe.set_sheet(k)
		check.call(hero.has_sword_sheet(k) and not foe.has_sword_sheet(k) and foe.active_sheet == "combat", "only_hero_has_%s_sheet" % k, foe.active_sheet)
		for part: String in ["sheet", "normal"]:
			var pic := TextureLoader.load_tex("swordsman_%s_%s.png" % [k, part]).get_image()
			var empty: Array[Vector2i] = []
			for r in range(4):
				for c in range(PlayerController.SWORD_COLS):
					if pic.get_region(Rect2i(Vector2i(c, r) * cell, cell)).get_used_rect().size == Vector2i.ZERO:
						empty.append(Vector2i(c, r))
			check.call(pic.get_size() == cell * Vector2i(PlayerController.SWORD_COLS, 4) and empty.is_empty(), "%s_%s_fills_every_cell" % [k, part], str(empty))
	if failures.is_empty():
		print("[BATTLE_FX_VERIFY_PASS] All %d battle fx checks passed!" % stats["passed"])
		tree.quit(0)
	else:
		push_error("[BATTLE_FX_VERIFY_FAIL] %d failed: %s" % [failures.size(), failures])
		tree.quit(1)


static func _find(u: BattleUnit, kind: Script) -> Node:
	for c in u.get_children():
		if is_instance_of(c, kind):
			return c
	return null


static func _count(u: BattleUnit, kind: Script) -> int:
	return u.get_children().filter(func(c: Node) -> bool: return is_instance_of(c, kind)).size()


## 自己推着走，不等真的时间
static func _step(n: Node, sec: float) -> void:
	for i in range(ceili(sec / 0.05)):
		n._process(0.05)


static func _visible(layers: Array) -> int:
	return layers.filter(func(m: MeshInstance3D) -> bool: return m.visible).size()


## 这套效果现在亮着几片
static func _lit(fx: Node) -> int:
	return fx.get_children().filter(func(m: MeshInstance3D) -> bool: return m.visible).size()


static func _give(u: BattleUnit, id: String) -> void:
	match id:
		"ward_broken": u.ward_broken = 2
		"pulse_lock": u.pulse_locks = 1
		"mianjin": u.mianjin = 1
		"inner_wound": u.inner_wound = 10
		"armor_shred": u.armor_shred_turns = 2
		_: u.statuses = {id: 1}


static func _clear(u: BattleUnit) -> void:
	u.statuses = {}
	u.ward_broken = 0
	u.pulse_locks = 0
	u.stun_turns = 0
	u.mianjin = 0
	u.inner_wound = 0
	u.armor_shred_turns = 0
